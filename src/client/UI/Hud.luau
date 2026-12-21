--!strict
-- Connects the UI to the running game. The battle view calls the functions at the bottom;
-- systems that own data (saving, eggs, gear, summons...) call Hud.patch with their part of the
-- state and add their request to Hud.actions. See docs/design/ui/data-interface.md.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared")
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local UI = script.Parent
local App = require(UI:WaitForChild("App"))
local LiveState = require(UI:WaitForChild("LiveState"))
local Purchases = require(UI:WaitForChild("Purchases"))
local Store = require(UI:WaitForChild("Store"))
local Types = require(UI:WaitForChild("Types"))

local Hud = {}

local store = Store.new(LiveState.initial(player))
local app: App.App? = nil

-- Requests the screens can make. One that is missing shows "Coming soon" when tapped.
Hud.actions = {} :: Types.Actions

-- Replaces parts of the state, e.g. Hud.patch({ eggs = eggs, nests = nests }).
function Hud.patch(parts: { [string]: any })
	store:patch(parts)
end

-- The running UI, for showHatch, showSummon, open and close.
function Hud.app(): App.App
	assert(app, "Call Hud.init first")
	return app
end

-- Battle view --------------------------------------------------------------------------------

function Hud.init(send: (kind: string, value: any?) -> ())
	Hud.actions.setPaused = function(on)
		send("SetPaused", on)
	end
	Hud.actions.setSpeed = function()
		local speeds = CombatConfig.SPEEDS
		local index = table.find(speeds, store.state.controls.speed) or 1
		send("SetSpeed", speeds[index % #speeds + 1])
	end
	Hud.actions.setAuto = function(on)
		send("SetAuto", on)
	end
	Hud.actions.ultimate = function(index)
		send("Ultimate", index)
	end
	app = App.mount(store, Hud.actions)

	for _, name in { "Level", "XP", "XPNeeded", "Gold", "Gems", "StarDust", "Wave", "BestWave" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			store:patch(LiveState.fromAttributes(player, store.state))
		end)
	end
	Purchases.start(store, Hud.actions, app :: App.App)

	local function countPlayers()
		store:patch({ social = { online = #Players:GetPlayers(), friendsBoost = store.state.social.friendsBoost } })
	end
	Players.PlayerAdded:Connect(countPlayers)
	Players.PlayerRemoving:Connect(function()
		task.defer(countPlayers)
	end)
end

local fighters: { [number]: Types.Fighter } = {}
function Hud.updateCard(i: number, hp: number?, maxHp: number?, energy: number?)
	local f = fighters[i] or { hp = 0, maxHp = 1, energy = 0 }
	f = {
		hp = hp or f.hp,
		maxHp = maxHp or f.maxHp,
		energy = if energy then energy / CombatConfig.ENERGY_MAX else f.energy,
	}
	fighters[i] = f
	Hud.app().setFighter(i, f)
end

function Hud.setControls(data: { speed: number, auto: boolean, paused: boolean })
	store:patch({ controls = data })
end

function Hud.showWaveText(text: string, color: Color3)
	Hud.app().showWave(text, color)
end

function Hud.showSkillBanner(index: number)
	local def = CombatConfig.Team[index]
	Hud.app().showSkill(def.ultimate.name, def.name, def.ultimate.target, def.color, def.name)
end

function Hud.showToast(text: string)
	Hud.app().toast(text)
end

return Hud
