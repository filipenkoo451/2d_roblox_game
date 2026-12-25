--!strict
-- Connects the season screen to the server: State.season comes with the collection's "State"
-- messages, claims and purchases go out through CollectionRequest. Answers and errors:
-- docs/design/season/season.md. Nothing is decided here; the server checks every request.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Dragons = require(Config:WaitForChild("Dragons"))
local Season = require(Config:WaitForChild("Season"))
local App = require(script.Parent:WaitForChild("App"))
local Parts = require(script.Parent:WaitForChild("Parts"))
local Store = require(script.Parent:WaitForChild("Store"))
local Types = require(script.Parent:WaitForChild("Types"))
local SoundPlayer = require(script.Parent.Parent:WaitForChild("SoundPlayer"))

local RETRY = 0.25 -- after the server's TooFast
local TRIES = 6
local FIRST_STATE = 5 -- seconds to wait for a push before asking

local ERRORS = {
	NeedsPass = "That reward needs the season pass",
	NotReached = "Not reached yet: earn more Claw Canes",
	AlreadyClaimed = "You already have this reward",
	EggsFull = "Your egg bag is full: hatch some eggs first",
	ClaimDragonFirst = "Claim the pass dragon at level 1 first",
	Loading = "Still loading, try again",
	NotEnoughCanes = "Not enough Claw Canes",
	NeedsDragon = "Get this dragon first",
	SoldOut = "You have bought all of these",
	AlreadyChosen = "It already has this flavor",
	NoSeason = "This season is over",
	NothingToClaim = "You already have all of these",
} :: { [string]: string }

local SeasonLink = {}

function SeasonLink.start(store: Store.Store, actions: Types.Actions, app: App.App)
	local event = ReplicatedStorage:WaitForChild("CollectionEvent", math.huge) :: RemoteEvent
	local request = ReplicatedStorage:WaitForChild("CollectionRequest", math.huge) :: RemoteFunction

	local function ask(action: string, payload: any?): any
		local reply: any = nil
		for _ = 1, TRIES do
			local ok, answer = pcall(function()
				return request:InvokeServer(action, payload)
			end)
			reply = if ok and type(answer) == "table" then answer else { ok = false, error = "NoAnswer" }
			if reply.error ~= "TooFast" then
				return reply
			end
			task.wait(RETRY)
		end
		return reply
	end

	local function refused(reply: any)
		SoundPlayer.play("Deny")
		app.toast(ERRORS[reply.error or ""] or "That didn't work, try again")
	end

	local function info(): Season.SeasonInfo?
		local season = store.state.season
		return if season then Season.List[season.id] else nil
	end

	local function showDragon(id: string)
		local def = (Dragons.List :: any)[id]
		if def then
			app.showSummon({ { name = def.displayName, art = id, rarity = def.rarity, element = def.element, isNew = true } })
		end
	end

	-- One request after the other, so a double tap can't send the same claim twice.
	local busy = false
	local function alone(run: () -> ())
		if not busy then
			busy = true
			run()
			busy = false
		end
	end

	-- The pass dragon as the server gives it: a pass bought late starts with the look of its level.
	local function showPassDragon(season: Types.Season)
		local config = Season.List[season.id]
		showDragon(Season.formFor(config, season.level, season.flavor))
	end

	local function claim(track: string, level: number)
		alone(function()
			local config, season = info(), store.state.season
			if not config or not season then
				return
			end
			local reply = ask("ClaimSeason", { track = track, level = level })
			if not reply.ok then
				refused(reply)
				return
			end
			local reward = Season.reward(config, track, level)
			if reward.dragon then
				showPassDragon(season)
				return
			end
			local texts = {}
			for i, part in Parts.seasonRewards(reward) do
				texts[i] = "+" .. part.text
			end
			app.toast(table.concat(texts, ", "))
		end)
	end

	actions.claimSeason = claim
	actions.claimSeasonAll = function()
		local season = store.state.season
		local ready = if season then Parts.seasonReady(season) else {}
		if #ready == 1 then
			claim(ready[1].track, ready[1].level) -- says what it was
			return
		end
		alone(function()
			local reply = ask("ClaimAllSeason")
			if not reply.ok then
				refused(reply)
				return
			end
			if season and season.ownsPass and not season.claimed.pass["1"] then
				showPassDragon(season)
			end
			local text = if reply.given == 1 then "1 reward claimed!" else reply.given .. " rewards claimed!"
			app.toast(if reply.waiting == "EggsFull" then text .. " Hatch eggs to get the rest" else text)
		end)
	end
	actions.buySeasonItem = function(itemId)
		alone(function()
			local season = info()
			local reply = ask("BuySeasonItem", { itemId = itemId })
			if not reply.ok then
				refused(reply)
				return
			end
			local shop: { Season.ShopItem } = if season then season.shop else {}
			for _, item in shop do
				if item.id == itemId then
					if item.reward.dragon then
						showDragon(item.reward.dragon)
					else
						app.toast("+" .. Parts.seasonRewards(item.reward)[1].text)
					end
				end
			end
		end)
	end
	actions.chooseFlavor = function(flavor)
		alone(function()
			local season = info()
			local reply = ask("ChooseFlavor", { flavor = flavor })
			if not reply.ok then
				refused(reply)
			elseif season then
				showDragon(season.flavors[flavor])
			end
		end)
	end

	local heard = false
	local function apply(state: any)
		heard = true
		local before, now = store.state.season, state.season
		if not before and not now then
			return
		end
		store:patch({ season = now or false })
		-- Bought just now: the dragon joins right away.
		if before and now and not before.ownsPass and now.ownsPass and not now.claimed.pass["1"] then
			task.spawn(claim, "pass", 1)
		end
	end
	local function fetch()
		local reply = ask("GetState")
		if reply.ok and reply.state then
			apply(reply.state)
		end
	end

	event.OnClientEvent:Connect(function(kind: string, data: any)
		if kind == "State" then
			apply(data)
		end
	end)
	for _, season in Season.List do
		Players.LocalPlayer:GetAttributeChangedSignal("Pass_" .. season.passKey):Connect(fetch)
	end
	task.delay(FIRST_STATE, function()
		while not heard do
			fetch()
			task.wait(2)
		end
	end)
end

return SeasonLink
