-- Just enough of Roblox's client to build src/client/UI outside Studio, on a fake clock.
-- An unknown service or method raises an error, so gaps are never silent.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local FakeUi = {}

function FakeUi.new(root: string, viewport: any, topbar: any, overrides: any?)
	local clock = 0
	local waiting = {} -- { at, thread | fn, args }
	local renderSteps = {}

	local function spawnThread(fn, ...)
		local thread = if type(fn) == "thread" then fn else coroutine.create(fn)
		local ok, err = coroutine.resume(thread, ...)
		if not ok then
			error(tostring(err) .. "\n" .. debug.traceback(thread), 0)
		end
		return thread
	end

	local function signal()
		local s = { list = {} }
		function s:Connect(fn)
			local c = { Connected = true }
			function c:Disconnect()
				c.Connected = false
				local i = table.find(s.list, c)
				if i then
					table.remove(s.list, i)
				end
			end
			c.fn = fn
			table.insert(s.list, c)
			return c
		end
		function s:Once(fn)
			local c
			c = s:Connect(function(...)
				c:Disconnect()
				fn(...)
			end)
			return c
		end
		function s:Fire(...)
			for _, c in table.clone(s.list) do
				spawnThread(c.fn, ...) -- like Roblox, so a handler may yield
			end
		end
		return s
	end

	local task = {
		wait = function(t)
			local start = clock
			table.insert(waiting, { at = clock + math.max(t or 0, 1 / 60), run = coroutine.running() })
			coroutine.yield()
			return clock - start
		end,
		spawn = spawnThread,
		defer = function(fn, ...)
			table.insert(waiting, { at = clock, run = fn, args = { ... } })
		end,
		delay = function(t, fn, ...)
			table.insert(waiting, { at = clock + t, run = fn, args = { ... } })
		end,
	}

	-- Instances ------------------------------------------------------------------
	local EVENTS = { "Activated", "MouseButton1Down", "MouseButton1Up", "MouseLeave", "Destroying", "PlayerAdded", "PlayerRemoving", "InputBegan", "ChildAdded", "ChildRemoved" }
	local methods = {}
	local live = 0
	local meta = {}
	local function new(class, name)
		local self = { ClassName = class, props = { Name = name or class }, children = {}, events = {}, changed = {}, attributes = {} }
		live += 1
		return setmetatable(self, meta)
	end
	function meta.__index(self, key)
		if methods[key] then
			return methods[key]
		elseif table.find(EVENTS, key) then
			self.events[key] = self.events[key] or signal()
			return self.events[key]
		end
		local value = self.props[key]
		if value == nil then
			for _, child in self.children do
				if child.props.Name == key then
					return child
				end
			end
			if key == "Rotation" then
				return 0
			elseif key == "AnchorPoint" then
				return roblox.Vector2.new(0, 0)
			end
		end
		return value
	end
	function meta.__newindex(self, key, value)
		if key == "Parent" then
			local old = self.props.Parent
			if old then
				table.remove(old.children, table.find(old.children, self))
				if old.events.ChildRemoved then
					old.events.ChildRemoved:Fire(self)
				end
			end
			if value then
				table.insert(value.children, self)
				if value.events.ChildAdded then
					value.events.ChildAdded:Fire(self)
				end
			end
		end
		self.props[key] = value
		if self.changed[key] then
			self.changed[key]:Fire()
		end
	end
	function methods.GetPropertyChangedSignal(self, key)
		self.changed[key] = self.changed[key] or signal()
		return self.changed[key]
	end
	function methods.FindFirstChild(self, name)
		for _, child in self.children do
			if child.props.Name == name then
				return child
			end
		end
		return nil
	end
	function methods.WaitForChild(self, name, timeout)
		while timeout and not methods.FindFirstChild(self, name) do
			task.wait(0.1)
		end
		return methods.FindFirstChild(self, name) or error(`{self.props.Name} has no child {name}`, 2)
	end
	function methods.GetChildren(self)
		return table.clone(self.children)
	end
	function methods.ClearAllChildren(self)
		for _, child in table.clone(self.children) do
			child:Destroy()
		end
	end
	function methods.Destroy(self)
		if self.dead then
			return
		end
		rawset(self, "dead", true)
		if self.events.Destroying then
			self.events.Destroying:Fire()
		end
		for _, child in table.clone(self.children) do
			child:Destroy()
		end
		self.Parent = nil
		live -= 1
	end
	function methods.GetAttribute(self, key)
		return self.attributes[key]
	end
	function methods.SetAttribute(self, key, value)
		self.attributes[key] = value
		if self.attributeChanged and self.attributeChanged[key] then
			self.attributeChanged[key]:Fire()
		end
	end
	function methods.GetAttributeChangedSignal(self, key)
		if not rawget(self, "attributeChanged") then
			rawset(self, "attributeChanged", {})
		end
		self.attributeChanged[key] = self.attributeChanged[key] or signal()
		return self.attributeChanged[key]
	end
	function methods.GetServerTimeNow()
		return clock
	end

	-- Services --------------------------------------------------------------------
	local gui = new("PlayerGui", "PlayerGui")
	local localPlayer = new("Player", "Filip")
	gui.Parent = localPlayer
	local players = new("Players")
	players.props.LocalPlayer = localPlayer
	players.GetPlayers = nil
	rawset(players, "GetPlayers", function()
		return { localPlayer }
	end)
	local replicated = new("ReplicatedStorage")
	local tweens = {}
	local function lerp(a, b, t)
		if type(a) == "number" then
			return a + (b - a) * t
		end
		return a:Lerp(b, t)
	end
	local function ease(info, t)
		local u = if info.In then t else 1 - t
		local f = u
		if info.Style == "Back" then
			f = u * u * (2.70158 * u - 1.70158)
		elseif info.Style == "Quad" then
			f = u * u
		elseif info.Style == "Sine" then
			return (1 - math.cos(math.pi * t)) / 2
		end
		return if info.In then f else 1 - f
	end
	local services = {
		Players = players,
		ReplicatedStorage = replicated,
		GuiService = new("GuiService"),
		UserInputService = new("UserInputService"),
		MarketplaceService = new("MarketplaceService"),
		RunService = { RenderStepped = signal() },
		TweenService = {
			Create = function(_, target, info, goals)
				return {
					Cancel = function() end,
					Play = function()
						local from = {}
						for key, goal in goals do
							local now = target[key]
							from[key] = if now == nil and type(goal) == "number" then 0 else now
						end
						table.insert(tweens, { target = target, from = from, goals = goals, start = clock, info = info })
					end,
				}
			end,
		},
	}
	-- Roblox's own windows: SetCore fails at first, like in a real game.
	local coreCalls = 0
	services.StarterGui = new("StarterGui")
	rawset(services.StarterGui, "SetCore", function(self, name, value)
		coreCalls += 1
		assert(coreCalls > 2, "SetCore: " .. name .. " has not been registered by the CoreScripts")
		self[name] = value
	end)
	rawset(services.StarterGui, "SetCoreGuiEnabled", function(self, kind, enabled)
		self[tostring(kind)] = enabled
	end)
	services.TextChatService = new("TextChatService")
	for _, name in { "ChatWindowConfiguration", "ChatInputBarConfiguration" } do
		local config = new(name)
		config.Enabled = true
		config.IsFocused = false
		config.Parent = services.TextChatService
	end
	services.GuiService.TopbarInset = topbar
	services.UserInputService.PreferredInput = "Touch"
	renderSteps = services.RunService.RenderStepped

	-- The Rojo tree ---------------------------------------------------------------
	local sources = {}
	local function mount(dir, parent)
		for _, entry in fs.readDir(dir) do
			local path = dir .. "/" .. entry
			if fs.isDir(path) then
				local folder = new("Folder", entry)
				folder.Parent = parent
				mount(path, folder)
			elseif entry:match("%.luau$") and not entry:match("%.client%.luau$") then
				local module = new("ModuleScript", (entry:gsub("%.luau$", "")))
				module.Parent = parent
				sources[module] = path
			end
		end
	end
	local shared = new("Folder", "Shared")
	shared.Parent = replicated
	mount(root .. "/src/shared", shared)
	local client = new("Folder", "Client")
	mount(root .. "/src/client", client)

	local loaded = {}
	local env
	-- Sounds are only counted: `sounds.Tap` is how often it was asked for.
	local sounds, volumes = {}, { 1, 1 }
	local function heard(name)
		sounds[name] = (sounds[name] or 0) + 1
	end
	local soundPlayer = {
		play = heard,
		hatch = function(rarity)
			heard("Hatch" .. rarity)
		end,
		setMusicVolume = function(volume)
			volumes[1] = volume
		end,
		setEffectsVolume = function(volume)
			volumes[2] = volume
		end,
		getVolumes = function()
			return volumes[1], volumes[2]
		end,
	}
	local ambient = true
	local background = {
		getAmbient = function()
			return ambient
		end,
		setAmbient = function(on)
			ambient = on
		end,
		setWinter = function() end,
	}
	local function load(module)
		if module.props.Name == "SoundPlayer" then
			return soundPlayer
		elseif module.props.Name == "Background" then
			return background
		elseif loaded[module] == nil then
			local path = sources[module] or error("not a module: " .. tostring(module.props.Name))
			local scope = table.clone(env)
			scope.script = module
			local fn = luau.load(luau.compile(fs.readFile(path), { debugLevel = 1 }), { debugName = path, environment = scope, injectGlobals = false })
			loaded[module] = fn()
			if overrides and overrides[module.props.Name] then
				overrides[module.props.Name](loaded[module])
			end
		end
		return loaded[module]
	end
	env = {
		game = {
			GetService = function(_, name)
				return services[name] or error("FakeUi has no service " .. name)
			end,
		},
		workspace = { GetServerTimeNow = methods.GetServerTimeNow },
		Instance = {
			new = function(class)
				local inst = new(class)
				if class == "ScreenGui" then
					inst.props.AbsoluteSize = viewport
				end
				return inst
			end,
		},
		task = task,
		require = load,
		os = { clock = function()
			return clock
		end },
		Enum = setmetatable({}, {
			__index = function(_, key)
				if key == "PreferredInput" then
					return { Gamepad = "Gamepad", Touch = "Touch" }
				end
				return roblox.Enum[key]
			end,
		}),
		TweenInfo = { new = function(t, style, direction, repeats, back)
			return { Time = t or 1, Style = if style then style.Name else "Quad", In = direction ~= nil and direction.Name == "In", Loops = repeats == -1, Back = back == true }
		end },
	}
	for _, key in { "Color3", "UDim", "UDim2", "Vector2", "Rect", "ColorSequence", "NumberSequence", "ColorSequenceKeypoint", "NumberSequenceKeypoint" } do
		env[key] = roblox[key]
	end
	for key, value in { math = math, table = table, string = string, coroutine = coroutine, utf8 = utf8, assert = assert, error = error, pcall = pcall, print = print, select = select, setmetatable = setmetatable, tostring = tostring, tonumber = tonumber, type = type, typeof = typeof, next = next, pairs = pairs, ipairs = ipairs, unpack = unpack, rawget = rawget, rawset = rawset } do
		env[key] = value
	end

	local world = { sounds = sounds, client = client, gui = gui, player = localPlayer, services = services, load = load, spawn = spawnThread, instances = function()
		return live
	end }
	function world.advance(seconds)
		local stop = clock + seconds
		while clock < stop do
			clock = math.min(stop, clock + 1 / 60)
			table.sort(waiting, function(a, b)
				return a.at < b.at
			end)
			while waiting[1] and waiting[1].at <= clock do
				local item = table.remove(waiting, 1)
				spawnThread(item.run, table.unpack(item.args or {}))
			end
			for i = #tweens, 1, -1 do
				local tween = tweens[i]
				local t = (clock - tween.start) / tween.info.Time
				-- Endless tweens stop at their goal, unless a film needs them to go on (`world.film`).
				if tween.info.Loops and world.film then
					t %= if tween.info.Back then 2 else 1
					t = if t > 1 then 2 - t else math.min(t, 0.9999)
				else
					t = math.min(1, t)
				end
				local eased = ease(tween.info, t)
				if not tween.target.dead then
					for key, goal in tween.goals do
						tween.target[key] = lerp(tween.from[key], goal, eased)
					end
				end
				if t >= 1 then
					table.remove(tweens, i)
				end
			end
			renderSteps:Fire(1 / 60)
		end
	end
	return world
end

return FakeUi
