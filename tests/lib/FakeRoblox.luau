--!strict
-- Runs the game's real server code outside Roblox, on a fake clock.
-- It mounts src/ the way default.project.json does and stands in for the few Roblox
-- APIs the server uses, so an hour of play takes seconds and every run with the same
-- seed is identical. An API that isn't faked raises an error, so gaps are never silent.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local FRAME = 1 / 60 -- Roblox resumes waiting threads on a 60 Hz heartbeat

local FakeRoblox = {}

-- Signals ----------------------------------------------------------------------

local function newSignal()
	local signal = { listeners = {} :: { [any]: any } }
	function signal:Connect(callback)
		local connection = { Connected = true }
		function connection:Disconnect()
			connection.Connected = false
			signal.listeners[connection] = nil
		end
		signal.listeners[connection] = callback
		return connection
	end
	function signal:Once(callback)
		local connection
		connection = signal:Connect(function(...)
			connection:Disconnect()
			callback(...)
		end)
		return connection
	end
	return signal
end

-- Instances --------------------------------------------------------------------

local EVENTS = {
	RemoteEvent = { "OnServerEvent" },
	UnreliableRemoteEvent = { "OnServerEvent" },
	BindableEvent = { "Event" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	MarketplaceService = { "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished" },
	RunService = { "Heartbeat", "Stepped", "PreSimulation", "PostSimulation" },
}

local methods = {}
local instanceMeta = {}

function instanceMeta.__index(self, key)
	if key == "Parent" then
		return rawget(self, "_parent")
	end
	local method = methods[key]
	if method then
		return method
	end
	local child = rawget(self, "_children")[key]
	if child then
		return child
	end
	error(`FakeRoblox: {self.ClassName} "{self.Name}" has no "{key}". Add it to tests/lib/FakeRoblox.luau`, 2)
end

function instanceMeta.__newindex(self, key, value)
	if key ~= "Parent" then
		rawset(self, key, value)
		return
	end
	local old = rawget(self, "_parent")
	if old then
		old._children[self.Name] = nil
	end
	rawset(self, "_parent", value)
	if value then
		value._children[self.Name] = self
	end
end

local function newInstance(className: string, name: string?): any
	local instance = setmetatable({
		ClassName = className,
		Name = name or className,
		_children = {},
		_attributes = {},
	}, instanceMeta) :: any
	for _, event in EVENTS[className] or {} do
		rawset(instance, event, newSignal())
	end
	return instance
end

function methods:FindFirstChild(name)
	return self._children[name]
end

function methods:WaitForChild(name)
	return self._children[name] or error(`"{name}" never appears in {self.Name}`, 2)
end

function methods:GetChildren()
	local children = {}
	for _, child in self._children do
		table.insert(children, child)
	end
	return children
end

function methods:IsA(className)
	return self.ClassName == className
end

function methods:SetAttribute(name, value)
	self._attributes[name] = value
end

function methods:GetAttribute(name)
	return self._attributes[name]
end

function methods:Destroy()
	self.Parent = nil
end

-- World --------------------------------------------------------------------------

export type Event = { at: number, player: any, kind: string, data: any }

-- Saved data that outlives a server. Pass the same cloud to two starts to play a
-- player who rejoins or hops servers. While `failing` is true every call errors.
export type Cloud = {
	stores: { [string]: { [string]: any } },
	ordered: { [string]: { [string]: number } }, -- OrderedDataStores, for leaderboards
	orderedCalls: number, -- reads and writes of ordered stores, to check they stay within limits
	failing: boolean,
	latency: number,
}

function FakeRoblox.newCloud(): Cloud
	return { stores = {}, ordered = {}, orderedCalls = 0, failing = false, latency = 0.2 }
end

export type Options = {
	cloud: Cloud?,
	jobId: string?, -- servers sharing a cloud need different ids
	startAt: number?, -- seconds on the shared clock when this server boots
	studio: boolean?,
	noDataStores: boolean?, -- GetDataStore itself fails, as in an unpublished place
}

-- Loads the project and starts every server script. `seed` fixes all random rolls.
function FakeRoblox.start(seed: number?, options: Options?)
	local setup: Options = options or {}
	local cloud = setup.cloud or FakeRoblox.newCloud()
	local world = {
		now = 0,
		events = {} :: { Event }, -- everything the server sent to clients
		errors = {} :: { string }, -- every server error, as Studio's output would show
		friends = {} :: { [number]: { [number]: boolean } }, -- by user id
		friendsFail = false, -- the friends service is down
		shop = { prompts = {} :: { any }, ownedPasses = {} :: { [number]: boolean }, restricted = false },
		funnel = {} :: { any }, -- onboarding funnel steps logged (AnalyticsService)
	}
	local listeners: { (Event) -> () } = {}
	local sleeping: { { thread: thread, wakeAt: number, since: number } } = {}
	local rng = seed or 1

	local function random(): number
		-- Park-Miller: small, and the same on every machine.
		rng = (rng * 48271) % 2147483647
		return rng / 2147483647
	end
	for _ = 1, 10 do
		random() -- small seeds start out close together
	end
	local function randomBetween(low: number?, high: number?): number
		if not low then
			return random()
		end
		if not high then
			low, high = 1, low
		end
		return low :: number + math.floor(random() * (high :: number - low :: number + 1))
	end

	local function resume(thread: thread, ...)
		local ok, message = coroutine.resume(thread, ...)
		if not ok then
			table.insert(world.errors, debug.traceback(thread, tostring(message)))
		end
	end

	local function toThread(callback): thread
		return if type(callback) == "thread" then callback else coroutine.create(callback)
	end

	local fakeTask = {}
	function fakeTask.wait(seconds: number?): number
		table.insert(sleeping, {
			thread = coroutine.running(),
			wakeAt = world.now + (seconds or 0),
			since = world.now,
		})
		return coroutine.yield()
	end
	function fakeTask.spawn(callback, ...)
		local thread = toThread(callback)
		resume(thread, ...)
		return thread
	end
	function fakeTask.delay(seconds: number, callback, ...)
		local arguments = table.pack(...)
		local thread = coroutine.create(function()
			fakeTask.wait(seconds)
			callback(table.unpack(arguments, 1, arguments.n))
		end)
		resume(thread)
		return thread
	end
	function fakeTask.defer(callback, ...)
		return fakeTask.delay(0, callback, ...)
	end
	function fakeTask.cancel(thread: thread)
		for i, sleeper in sleeping do
			if sleeper.thread == thread then
				table.remove(sleeping, i)
				break
			end
		end
		coroutine.close(thread)
	end

	local function fire(signal, ...)
		for _, callback in table.clone(signal.listeners) do
			resume(coroutine.create(callback), ...)
		end
	end

	-- Instances: remotes record what they send.
	local game = newInstance("DataModel", "game")
	local services: { [string]: any } = {}
	function game.GetService(_, name: string)
		if not services[name] then
			services[name] = newInstance(name)
			services[name].Parent = game
		end
		return services[name]
	end

	local function sendable(value: any, path: string)
		-- Roblox silently drops or mangles these; in a test they should be loud.
		if type(value) == "function" or type(value) == "thread" then
			error(`Remote payload has a {type(value)} at {path}`, 0)
		elseif type(value) == "table" and getmetatable(value) == nil then
			local hasIndex, hasName = #value > 0, false
			for key, item in value do
				hasName = hasName or type(key) ~= "number"
				sendable(item, `{path}.{key}`)
			end
			if hasIndex and hasName then
				error(`Remote payload mixes list and named keys at {path}`, 0)
			end
		end
	end

	local function copy(value: any): any
		if type(value) ~= "table" or getmetatable(value) ~= nil then
			return value
		end
		local result = {}
		for key, item in value do
			result[key] = copy(item)
		end
		return result
	end

	local function send(player, kind, data)
		sendable(data, tostring(kind))
		local event = { at = world.now, player = player, kind = kind, data = copy(data) }
		table.insert(world.events, event)
		for _, listener in listeners do
			listener(event)
		end
	end

	game.JobId = setup.jobId or "server-1"
	local closing = {}
	function game.BindToClose(_, callback)
		table.insert(closing, callback)
	end

	local runService = game:GetService("RunService")
	function runService.IsStudio()
		return setup.studio == true
	end

	local guids = 0
	local httpService = game:GetService("HttpService")
	function httpService.GenerateGUID()
		guids += 1
		return `guid-{game.JobId}-{guids}`
	end

	local dataStoreService = game:GetService("DataStoreService")
	function dataStoreService.GetDataStore(_, name: string)
		if setup.noDataStores then
			error("You must publish this place to the web to access DataStore.", 0)
		end
		cloud.stores[name] = cloud.stores[name] or {}
		local values = cloud.stores[name]
		local store = {}
		function store.UpdateAsync(_, key: string, transform: (any) -> any)
			fakeTask.wait(cloud.latency)
			if cloud.failing then
				error("502: API Services rejected request with error.", 0)
			end
			local new = transform(copy(values[key]))
			if new ~= nil then
				sendable(new, key) -- a DataStore refuses the same values a remote does
				values[key] = copy(new)
			end
			return copy(values[key])
		end
		function store.GetAsync(_, key: string)
			fakeTask.wait(cloud.latency)
			if cloud.failing then
				error("502: API Services rejected request with error.", 0)
			end
			return copy(values[key])
		end
		return store
	end

	function dataStoreService.GetOrderedDataStore(_, name: string)
		if setup.noDataStores then
			error("You must publish this place to the web to access DataStore.", 0)
		end
		cloud.ordered[name] = cloud.ordered[name] or {}
		local values = cloud.ordered[name]
		local function call()
			cloud.orderedCalls += 1
			fakeTask.wait(cloud.latency)
			if cloud.failing then
				error("502: API Services rejected request with error.", 0)
			end
		end
		local store = {}
		function store.SetAsync(_, key: string, value: any)
			call()
			-- Roblox stores these as 64-bit whole numbers and refuses anything else.
			if type(value) ~= "number" or value ~= value or value % 1 ~= 0 or math.abs(value) >= 2 ^ 63 then
				error(`Ordered store {name} refuses {value}`, 0)
			end
			values[key] = value
		end
		function store.GetSortedAsync(_, ascending: boolean, size: number)
			call()
			local rows = {}
			for key, value in values do
				table.insert(rows, { key = key, value = value })
			end
			table.sort(rows, function(a, b)
				if ascending then
					return a.value < b.value
				end
				return a.value > b.value
			end)
			return {
				GetCurrentPage = function()
					return table.move(rows, 1, math.min(size, #rows), 1, {})
				end,
			}
		end
		return store
	end
	function dataStoreService.GetRequestBudgetForRequestType()
		return 100
	end

	-- Purchases and regional rules. Tests change `world.shop` to act as Roblox.
	local marketplace = game:GetService("MarketplaceService")
	function marketplace.PromptProductPurchase(_, player, id: number)
		table.insert(world.shop.prompts, { player = player, id = id })
	end
	function marketplace.PromptGamePassPurchase(_, player, id: number)
		table.insert(world.shop.prompts, { player = player, id = id })
	end
	function marketplace.GetPassOwnershipAsync(_, _player, id: number)
		local owned = world.shop.ownedPasses[id] == true
		return { Owned = owned, Active = owned }
	end
	game:GetService("PolicyService").GetPolicyInfoForPlayerAsync = function()
		return { ArePaidRandomItemsRestricted = world.shop.restricted }
	end
	game:GetService("AnalyticsService").LogEconomyEvent = function() end
	game:GetService("AnalyticsService").LogOnboardingFunnelStepEvent = function(_, player, step: number, name: string)
		table.insert(world.funnel, { player = player, step = step, name = name })
	end

	local players = game:GetService("Players")
	function players.GetPlayerByUserId(_, userId: number)
		for _, child in players._children do
			if child.UserId == userId then
				return child
			end
		end
		return nil
	end
	function players.GetNameFromUserIdAsync(_, userId: number)
		fakeTask.wait(0.1)
		return `Name{userId}`
	end
	function players.GetPlayers()
		local list = {}
		for _, child in players._children do
			table.insert(list, child)
		end
		return list
	end

	local fakeInstance = {}
	function fakeInstance.new(className: string, parent: any?)
		local instance = newInstance(className)
		if className == "RemoteEvent" or className == "UnreliableRemoteEvent" then
			function instance.FireClient(_, player, kind, data)
				send(player, kind, data)
			end
			function instance.FireAllClients(_, kind, data)
				for _, player in players:GetPlayers() do
					send(player, kind, data)
				end
			end
		end
		if className == "BindableEvent" then
			function instance.Fire(_, ...)
				fire(instance.Event, ...)
			end
		end
		instance.Parent = parent
		return instance
	end

	-- Scripts: mount the folders default.project.json lists.
	local environment: any
	local loaded: { [any]: any } = {}

	local function run(script)
		local chunk = luau.load(script._source, {
			debugName = script._path,
			environment = setmetatable({ script = script }, { __index = environment }) :: any,
			injectGlobals = false,
		})
		return chunk()
	end

	local function fakeRequire(module)
		if loaded[module] == nil then
			loaded[module] = { run(module) }
		end
		return loaded[module][1]
	end

	local serverScripts = {}
	local function mount(path: string, name: string, parent)
		if fs.isDir(path) then
			local folder
			for _, init in { "init.luau", "init.server.luau", "init.client.luau" } do
				if fs.isFile(`{path}/{init}`) then
					folder = mount(`{path}/{init}`, name, parent)
				end
			end
			if not folder then
				folder = newInstance("Folder", name)
				folder.Parent = parent
			end
			for _, entry in fs.readDir(path) do
				if not entry:match("^init%.") then
					mount(`{path}/{entry}`, entry, folder)
				end
			end
			return folder
		end
		if not path:match("%.luau$") then
			return nil
		end
		local isServer, isClient = path:match("%.server%.luau$"), path:match("%.client%.luau$")
		local className = if isServer then "Script" elseif isClient then "LocalScript" else "ModuleScript"
		local shortName = name:gsub("%.luau$", ""):gsub("%.server$", ""):gsub("%.client$", "")
		local script = newInstance(className, shortName)
		script._source = fs.readFile(path)
		script._path = path
		script.Parent = parent
		if isServer then
			table.insert(serverScripts, script)
		end
		return script
	end

	local function mountTree(node, parent)
		for name, child in node do
			if type(child) ~= "table" then
				continue
			end
			local instance = parent._children[name] or (if parent == game then game:GetService(name) else nil)
			if child["$path"] then
				instance = mount(child["$path"], name, parent)
			elseif not instance then
				instance = newInstance("Folder", name)
				instance.Parent = parent
			end
			mountTree(child, instance)
		end
	end

	environment = {
		game = game,
		task = fakeTask,
		Instance = fakeInstance,
		require = fakeRequire,
		math = setmetatable({ random = randomBetween, randomseed = function() end }, { __index = math }),
		os = setmetatable({
			clock = function()
				return world.now
			end,
			time = function()
				return 1_800_000_000 + math.floor((setup.startAt or 0) + world.now)
			end,
			date = function(format: string?, at: number?)
				return os.date(format, at or 1_800_000_000 + math.floor((setup.startAt or 0) + world.now))
			end,
		}, { __index = os }),
		Random = {
			new = function()
				return {
					NextNumber = function(_, low: number?, high: number?)
						local from = low or 0
						return from + random() * ((high or 1) - from)
					end,
					NextInteger = function(_, low: number, high: number)
						return randomBetween(low, high)
					end,
				}
			end,
		},
		typeof = function(value)
			return if type(value) == "table" and getmetatable(value) == instanceMeta then "Instance" else typeof(value)
		end,
		print = function() end,
		warn = function() end,
		Color3 = roblox.Color3,
		ColorSequence = roblox.ColorSequence,
		Vector2 = roblox.Vector2,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Enum = roblox.Enum,
	}
	for _, name in
		{
			"assert", "error", "getmetatable", "ipairs", "next", "pairs", "pcall", "rawequal", "rawget", "rawlen",
			"rawset", "select", "setmetatable", "tonumber", "tostring", "type", "unpack", "xpcall",
		}
	do
		environment[name] = (getfenv() :: any)[name]
	end
	environment.string, environment.table, environment.coroutine = string, table, coroutine
	environment.bit32, environment.buffer, environment.utf8, environment.debug = bit32, buffer, utf8, debug

	mountTree(serde.decode("json", fs.readFile("default.project.json")).tree, game)

	-- Test controls -------------------------------------------------------------

	-- Lets `seconds` pass. frameTime above 1/60 imitates a lagging server.
	function world.advance(seconds: number, frameTime: number?)
		local frame = frameTime or FRAME
		local stopAt = world.now + seconds
		while world.now < stopAt - 1e-9 do
			world.now += frame
			local due = {}
			for i = #sleeping, 1, -1 do
				if sleeping[i].wakeAt <= world.now + 1e-9 then
					table.insert(due, 1, table.remove(sleeping, i))
				end
			end
			for _, sleeper in due do
				resume(sleeper.thread, world.now - sleeper.since)
			end
			fire(runService.Heartbeat, frame)
		end
	end

	-- Lets time pass until `done()` is true. Returns false if `limit` seconds ran out.
	function world.advanceUntil(done: () -> boolean, limit: number): boolean
		local stopAt = world.now + limit
		while not done() do
			if world.now >= stopAt then
				return false
			end
			world.advance(FRAME)
		end
		return true
	end

	-- The account id of a name: the same name is the same account on every server.
	function world.userId(name: string): number
		local id = 0
		for char in name:gmatch(".") do
			id = id * 31 % 1_000_003 + char:byte()
		end
		return id
	end

	function world.befriend(a: string, b: string)
		local idA, idB = world.userId(a), world.userId(b)
		world.friends[idA] = world.friends[idA] or {}
		world.friends[idB] = world.friends[idB] or {}
		world.friends[idA][idB] = true
		world.friends[idB][idA] = true
	end

	function world.join(name: string)
		local player = newInstance("Player", name)
		player.UserId = world.userId(name)
		player.DisplayName = name
		-- Friends are set by the test: world.befriend(a, b).
		function player.IsFriendsWith(_, userId: number)
			fakeTask.wait(0.1)
			if world.friendsFail then
				error("HTTP 500", 0)
			end
			return (world.friends[player.UserId] or {})[userId] == true
		end
		function player.Kick(_, message: string?)
			rawset(player, "kicked", message or "")
			world.leave(player)
		end
		rawset(player, "kicked", false)
		player.Parent = players
		fire(players.PlayerAdded, player)
		return player
	end

	function world.leave(player)
		fire(players.PlayerRemoving, player)
		player.Parent = nil
	end

	-- Closes the server the way Roblox does: 30 seconds for BindToClose, then gone.
	function world.shutdown()
		for _, callback in closing do
			resume(coroutine.create(callback))
		end
		world.advance(30)
	end

	-- What an exploiter can do too: fire any remote with anything.
	function world.send(player, remoteName: string, ...)
		local remote = game:GetService("ReplicatedStorage"):WaitForChild(remoteName)
		fire(remote.OnServerEvent, player, ...)
	end

	-- Calls a RemoteFunction as a client. Returns the reply once the server has answered.
	function world.invoke(player, remoteName: string, ...): any
		local remote = game:GetService("ReplicatedStorage"):WaitForChild(remoteName)
		local reply
		local arguments = table.pack(...)
		resume(coroutine.create(function()
			reply = table.pack(remote.OnServerInvoke(player, table.unpack(arguments, 1, arguments.n)))
		end))
		world.advanceUntil(function()
			return reply ~= nil
		end, 10)
		return reply and reply[1]
	end

	-- Roblox delivers a receipt. The answer appears in the returned table when the server gives it.
	function world.receipt(player, productId: number, purchaseId: string): { decision: string? }
		local result = {} :: { decision: string? }
		resume(coroutine.create(function()
			local decision = marketplace.ProcessReceipt({
				PlayerId = player.UserId,
				ProductId = productId,
				PurchaseId = purchaseId,
			})
			result.decision = decision.Name
		end))
		return result
	end

	function world.onEvent(listener: (Event) -> ())
		table.insert(listeners, listener)
	end

	function world.eventsOf(kind: string, player: any?): { Event }
		local found = {}
		for _, event in world.events do
			if event.kind == kind and (player == nil or event.player == player) then
				table.insert(found, event)
			end
		end
		return found
	end

	-- Requires a ModuleScript by its place in the game, e.g. "ReplicatedStorage", "Shared", "CombatConfig".
	function world.module(service: string, ...: string)
		local instance = game:GetService(service)
		for _, name in { ... } do
			instance = instance:WaitForChild(name)
		end
		return fakeRequire(instance)
	end

	-- What is saved for a player right now, whichever store it is in.
	function world.saved(player): any
		for _, values in cloud.stores do
			for key, value in values do
				if key:find(tostring(player.UserId), 1, true) then
					return value
				end
			end
		end
		return nil
	end

	for _, script in serverScripts do
		resume(coroutine.create(run), script)
	end

	return world
end

return FakeRoblox
