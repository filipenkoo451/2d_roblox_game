--!strict
-- Puts the whole UI on screen: picks the pixel scale, builds the HUD, and opens one window at a
-- time. App.mount(store, actions) is the only call the game needs; see
-- docs/design/ui/data-interface.md.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Dragons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent
local Context = require(UI:WaitForChild("Context"))
local HudView = require(UI:WaitForChild("HudView"))
local Format = require(UI:WaitForChild("Format"))
local Kit = require(UI:WaitForChild("Kit"))
local Parts = require(UI:WaitForChild("Parts"))
local Reveal = require(UI:WaitForChild("Reveal"))
local StarterPick = require(UI:WaitForChild("StarterPick"))
local Store = require(UI:WaitForChild("Store"))
local Types = require(UI:WaitForChild("Types"))
local SoundPlayer = require(UI.Parent:WaitForChild("SoundPlayer"))

local ScreenFolder = UI:WaitForChild("Screens")
local SCREENS: { [string]: Context.Screen } = {
	Dragons = require(ScreenFolder:WaitForChild("Dragons")),
	Gear = require(ScreenFolder:WaitForChild("Gear")),
	Eggs = require(ScreenFolder:WaitForChild("Eggs")),
	Pets = require(ScreenFolder:WaitForChild("Pets")),
	Quests = require(ScreenFolder:WaitForChild("Quests")),
	Bosses = require(ScreenFolder:WaitForChild("Bosses")),
	WorldBoss = require(ScreenFolder:WaitForChild("WorldBoss")),
	Codex = require(ScreenFolder:WaitForChild("Codex")),
	Ranks = require(ScreenFolder:WaitForChild("Ranks")),
	Worlds = require(ScreenFolder:WaitForChild("Worlds")),
	Shop = require(ScreenFolder:WaitForChild("Shop")),
	Summon = require(ScreenFolder:WaitForChild("Summon")),
	Settings = require(ScreenFolder:WaitForChild("Settings")),
}

local WINDOW = Vector2.new(Context.WIDTH + 16, Context.HEIGHT + 36)
local SIDEBAR = 48
local REVEAL_FROM = 5 -- Legendary
-- Buttons are off when a request can't work, so these sound right away.
local ACTION_SOUNDS = {
	equipGear = "Equip",
	unequipGear = "Equip",
	togglePet = "Equip",
	toggleTeam = "Equip",
	swapTeam = "Equip",
	placeEgg = "EggWobble",
	upgradeGear = "Upgrade",
	levelDragon = "Upgrade",
	levelAll = "Upgrade",
	fuseGear = "Merge",
	mergePet = "Merge",
	salvageGear = "Buy",
	claimQuest = "Buy",
	claimWeeklyQuest = "Buy",
	claimWeeklyBonus = "Buy",
	claimCodex = "Buy",
	claimDailyBonus = "Buy",
	claimLogin = "Buy",
} :: { [string]: string }
local EFFECTS = { "Stun", "Slow", "Weaken", "Burn" } -- in the order the cards show them
local GIFT_FROM_LEVEL = 3
local EARLY_STEPS = { Starter = true, Fight = true, FirstEgg = true, FirstGear = true } :: { [string]: boolean }
local C = Theme.Colors

local App = {}

export type App = {
	open: (screen: string, arg: any?) -> (),
	close: () -> (),
	setFighter: (index: number, fighter: Types.Fighter) -> (),
	showSkill: (skill: string, dragon: string, target: string, color: Color3, art: string?, element: string?) -> (),
	showWave: (text: string, color: Color3?) -> (),
	toast: (text: string, color: Color3?) -> (),
	showHatch: (dragon: Reveal.Prize) -> (),
	showBoss: (boss: Types.BossIntro) -> (),
	showWorld: (id: number) -> (), -- the first visit to a world
	showRush: (beaten: number, total: number, rewards: { Types.Reward }) -> (),
	showWorldBoss: (result: Types.WorldBossResult) -> (),
	setFightTimer: (seconds: number?) -> (), -- real seconds left in a world boss fight
	setBossHealth: (share: number?) -> (), -- 1 to 0; nil when no boss is fighting
	setSpecialFight: (on: boolean) -> (), -- world boss, Boss Rush or secret boss: no window opens by itself
	showRewards: (title: string, payout: Types.Payout) -> (),
	showPet: (id: string, isNew: boolean) -> (),
	showSummon: (prizes: { Reveal.Prize }) -> (),
	showWelcome: (gold: string, away: string, xp: string?, levels: number?) -> (),
	addEffect: (index: number, kind: string, seconds: number) -> (), -- "Slow", "Weaken", "Stun", "Burn"
	clearEffects: () -> (),
	showWarning: (warning: Types.SkillWarning?) -> (), -- nil takes it away early
	showGift: (title: string, item: string, reward: Types.Reward?) -> (),
	giftHatched: (art: string) -> (), -- this dragon comes from a gift, so its hatch scene says so
	destroy: () -> (),
}

-- Whole and half steps keep pixels even; tiny phones get the exact fraction so nothing is cut off.
function App.pixelScale(viewport: Vector2): number
	local fit = math.min(viewport.X / Theme.MIN_CANVAS.X, viewport.Y / Theme.MIN_CANVAS.Y)
	return if fit < 1 then fit else math.floor(fit * 2) / 2
end

function App.mount(store: Store.Store, actions: Types.Actions): App
	local gui = Kit.make("ScreenGui", {
		Name = "GameUi",
		DisplayOrder = 10,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	}, Players.LocalPlayer:WaitForChild("PlayerGui")) :: ScreenGui

	type Ticker = { owner: string, run: () -> () }
	local tickers: { Ticker } = {}
	local alive = true
	local fighters: { [number]: Types.Fighter } = {}
	local effects: { [number]: { [string]: number } } = {} -- seconds left of each one

	-- Rebuilt whenever the screen size changes.
	local kit: Kit.Kit
	local hud: HudView.Hud
	local layer: Frame
	local window: { name: string, arg: any?, root: Frame, at: Vector2, closeButton: GuiObject, refresh: (Context.Changed?) -> () }? = nil

	local starter: Frame? = nil

	local open: (name: string, arg: any?) -> ()
	local close: () -> ()

	local function stopTickers(owner: string)
		for i = #tickers, 1, -1 do
			if tickers[i].owner == owner then
				table.remove(tickers, i)
			end
		end
	end

	-- Keeps gamepad focus inside a window.
	local function trap(frame: ImageLabel): ImageLabel
		frame.SelectionGroup = true
		for _, side in { "SelectionBehaviorUp", "SelectionBehaviorDown", "SelectionBehaviorLeft", "SelectionBehaviorRight" } do
			(frame :: any)[side] = Enum.SelectionBehavior.Stop
		end
		return frame
	end

	local function context(owner: string, arg: any?): Context.Context
		return {
			kit = kit,
			store = store,
			arg = arg,
			dialog = function(title: string, w: number, h: number): (Frame, () -> ())
				assert(window, "A dialog needs an open window")
				local parent = window.root
				local old = parent:FindFirstChild("Dialog")
				if old then
					old:Destroy()
				end
				local dialog = kit:box(parent, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ZIndex = 3, Name = "Dialog" })
				local function closeDialog()
					dialog:Destroy()
					if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
						GuiService.SelectedObject = window and window.closeButton
					end
				end
				Kit.make("TextButton", {
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = C.ink,
					BackgroundTransparency = 0.35,
					BorderSizePixel = 0,
					Text = "",
					AutoButtonColor = false,
					Selectable = false,
				}, dialog).Activated:Connect(closeDialog)
				local at = window.at
				local frame = trap(kit:image(dialog, "panel", at.X + (WINDOW.X - w) // 2, at.Y + (WINDOW.Y - h) // 2, w, h, nil, { Active = true, ZIndex = 2 }))
				kit:text(frame, title, 12, 10, w - 60, 14, { color = C.gold, outline = true })
				local x = kit:button(frame, w - 40, 6, 34, 22, { color = C.red, onTap = closeDialog }, { Name = "Close" })
				kit:icon(x.root, "close", 13, 5)
				if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
					GuiService.SelectedObject = x.root
				end
				return kit:box(frame, 8, 32, w - 16, h - 40), closeDialog
			end,
			act = function(name: string, ...: any)
				local action = (actions :: any)[name] :: ((...any) -> ())?
				if action then
					if ACTION_SOUNDS[name] then
						SoundPlayer.play(ACTION_SOUNDS[name])
					end
					action(...)
				else
					hud.toast("Coming soon", C.gold)
				end
			end,
			saveVolumes = function(music, sounds)
				if actions.setVolumes then
					actions.setVolumes(music, sounds)
				end
			end,
			saveAmbient = function(on)
				if actions.setAmbient then
					actions.setAmbient(on)
				end
			end,
			open = function(name: string, openArg: any?)
				open(name, openArg)
			end,
			toggle = function(name: string)
				if window and window.name == name then
					close()
				else
					open(name)
				end
			end,
			now = function()
				return workspace:GetServerTimeNow()
			end,
			onTick = function(run: () -> ())
				table.insert(tickers, { owner = owner, run = run })
				run()
			end,
			findDragon = function(uid: string?): Types.Dragon?
				for _, dragon in store.state.dragons do
					if dragon.uid == uid then
						return dragon
					end
				end
				return nil
			end,
		}
	end

	function close()
		if not window then
			return
		end
		window.root:Destroy()
		window = nil
		stopTickers("window")
		hud.setActiveMenu(nil)
		GuiService.SelectedObject = nil -- otherwise gamepad buttons keep driving the menu
	end

	function open(name: string, arg: any?)
		local screen = SCREENS[name]
		assert(screen, "No screen called " .. name)
		close()

		-- Below the HUD layer, so the menu tiles stay usable as tabs.
		local root = kit:box(gui, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ZIndex = 1, Name = "Window" })
		Kit.make("TextButton", { -- darkens the battle; tapping it closes the window
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = 0.4,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
		}, root).Activated:Connect(close)

		local canvas = gui.AbsoluteSize / kit.k
		local top = math.max(GuiService.TopbarInset.Max.Y / kit.k, 40) + 1
		local x = math.max(SIDEBAR + 2, (canvas.X - WINDOW.X) / 2)
		local y = math.max(top, math.min(top + 30, (canvas.Y - WINDOW.Y) / 2))
		local frame = trap(kit:image(root, "panel", x, y, WINDOW.X, WINDOW.Y, nil, { Active = true, ZIndex = 2 }))
		kit:image(frame, screen.icon, 9, 6, 22, 22)
		kit:text(frame, screen.title, 36, 10, 300, 16, { size = 2, color = C.gold, outline = true })
		local closeButton = kit:button(frame, WINDOW.X - 40, 6, 34, 22, { color = C.red, onTap = close }, { Name = "Close" })
		kit:icon(closeButton.root, "close", 13, 5)

		local content = kit:box(frame, 8, 30, Context.WIDTH, Context.HEIGHT, { Name = "Content" })
		local ctx = context("window", arg)
		local view = { name = name, arg = arg, root = root, at = Vector2.new(x, y), closeButton = closeButton.root :: GuiObject, refresh = function(_: Context.Changed?) end }
		window = view
		view.refresh = screen.build(ctx, content)
		hud.setActiveMenu(name)
		if store.state.badges[name] and actions.menuSeen then
			actions.menuSeen(name)
		end
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService.SelectedObject = closeButton.root
		end
	end

	-- Full-screen moments play one after the other.
	local reveals: { () -> GuiObject } = {}
	local revealing = false

	-- Shows a waiting login gift once per visit, but never in someone's first few minutes. If
	-- something is on screen, or a special boss is fighting, it waits for the next chance.
	local offered = false
	local specialFight = false
	local offerWindow: any = nil -- the window it opened
	local function offerGift()
		local daily = store.state.daily
		local step = store.state.tutorial
		if step and step.id and EARLY_STEPS[step.id] then
			return -- one thing at a time
		end
		if offered or window or starter or revealing or specialFight or not alive then
			return
		end
		if daily and daily.login.canClaim and store.state.player.level >= GIFT_FROM_LEVEL then
			offered = true
			open("Quests", "Gifts")
			offerWindow = window
		end
	end

	local function nextReveal()
		local show = table.remove(reveals, 1)
		revealing = show ~= nil and alive
		if show and alive then
			show().Destroying:Once(function()
				task.defer(nextReveal)
			end)
		else
			offerGift()
		end
	end
	local function queueReveal(show: () -> GuiObject)
		table.insert(reveals, show)
		-- A login gift nobody asked for makes room, and comes back after the scene.
		local daily = store.state.daily
		if window and window == offerWindow and daily and daily.login.canClaim then
			close()
			offered = false
		end
		if not revealing then
			nextReveal()
		end
	end
	local gifted: { [string]: boolean } = {}
	local function showHatch(dragon: Reveal.Prize)
		-- Eggs hatch all the time. Only a new or a very rare dragon may stop the player.
		if dragon.isNew or (table.find(Theme.RarityOrder, dragon.rarity) or 0) >= REVEAL_FROM then
			queueReveal(function()
				return Reveal.hatch(kit, gui, dragon, nil, function()
					local gift = gifted[dragon.art] == true
					gifted[dragon.art] = nil
					return gift
				end)
			end)
		end
	end

	-- Shows or removes the starter choice to match the state.
	local function updateStarter()
		local needed = store.state.needsStarter
		if starter and not needed then
			local picked = starter:GetAttribute("Picked") :: string?
			starter:Destroy()
			starter = nil
			stopTickers("starter")
			if actions.setPaused then
				actions.setPaused(false)
			end
			if picked then
				local info = (Dragons.List :: any)[picked]
				showHatch({ name = info.displayName, art = picked, rarity = info.rarity, element = info.element, isNew = true })
			end
		elseif needed and not starter then
			close()
			if actions.setPaused then
				actions.setPaused(true) -- the choice closes after wave 3, so don't let the waves run on
			end
			starter = StarterPick.build(context("starter"), gui)
		end
	end

	local function drawEffects(index: number)
		local list = {}
		for _, kind in EFFECTS do
			if effects[index][kind] then
				table.insert(list, kind)
			end
		end
		hud.setEffects(index, list)
	end
	local function clearEffects()
		for i, list in effects do
			table.clear(list)
			drawEffects(i)
		end
	end
	local function tickEffects(seconds: number)
		if store.state.controls.paused then
			return
		end
		for i, list in effects do
			local over = false
			for kind, left in list do
				list[kind] = if left > seconds then left - seconds else nil :: any
				over = over or left <= seconds
			end
			if over then
				drawEffects(i)
			end
		end
	end

	local function rebuild()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then
			return
		end
		local reopen = window
		if window then
			close()
		end
		stopTickers("hud")
		if layer then
			layer:Destroy()
		end
		kit = Kit.new(App.pixelScale(size))
		layer = kit:box(gui, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ZIndex = 2, Name = "Hud" })
		local bar = GuiService.TopbarInset
		hud = HudView.build(context("hud"), layer, size / kit.k, bar.Min.X / kit.k + 4, bar.Max.Y / kit.k)
		for i, fighter in fighters do
			hud.setFighter(i, fighter)
		end
		for i in effects do
			drawEffects(i)
		end
		if reopen then
			open(reopen.name, reopen.arg)
		end
		if starter then
			starter:Destroy()
			starter = nil
			stopTickers("starter")
		end
		updateStarter()
	end
	rebuild()

	-- Dragging a desktop window fires many size changes; rebuild once they settle.
	local pending = 0
	local function queueRebuild()
		pending += 1
		local mine = pending
		task.delay(0.15, function()
			if alive and mine == pending then
				rebuild()
			end
		end)
	end
	local connections = {
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(queueRebuild),
		GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(queueRebuild),
		UserInputService.InputBegan:Connect(function(input)
			if window and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Backspace) then
				close()
			end
		end),
	}

	local stopListening = store:onChange(function(changed)
		hud.refresh(changed)
		if changed.needsStarter then
			updateStarter()
		end
		if changed.daily or changed.tutorial then
			offerGift()
		end
		if window then
			window.refresh(changed)
			hud.setActiveMenu(window.name)
		end
	end)

	task.spawn(function()
		while alive do
			tickEffects(task.wait(0.25))
			for _, ticker in table.clone(tickers) do
				ticker.run()
			end
		end
	end)

	return {
		open = open,
		close = close,
		setFighter = function(index, fighter)
			fighters[index] = fighter
			hud.setFighter(index, fighter)
		end,
		addEffect = function(index, kind, seconds)
			local list = effects[index] or {}
			effects[index] = list
			list[kind] = math.max(list[kind] or 0, seconds)
			drawEffects(index)
		end,
		clearEffects = clearEffects,
		showWarning = function(warning)
			hud.showWarning(warning)
		end,
		showSkill = function(...)
			hud.showSkill(...)
		end,
		showWave = function(...)
			hud.showWave(...)
		end,
		toast = function(...)
			hud.toast(...)
		end,
		showHatch = showHatch,
		showBoss = function(boss)
			-- An open menu or a hatching egg stays in front; a message is enough then.
			if window or revealing or starter then
				hud.toast((if boss.tier == "Secret" then "Secret boss: " else "Boss: ") .. boss.name)
			else
				Reveal.boss(kit, gui, boss)
			end
		end,
		showWorld = function(id)
			-- The player just tapped Travel on the map, so it is done with.
			if window and window.name == "Worlds" then
				close()
			end
			queueReveal(function()
				return Reveal.world(kit, gui, id)
			end)
		end,
		showRush = function(beaten, total, rewards)
			queueReveal(function()
				return Reveal.rewards(kit, gui, if beaten >= total then "Rush complete!" else "Rush over", rewards, beaten .. "/" .. total .. " bosses")
			end)
		end,
		showWorldBoss = function(result)
			hud.setFightTimer(nil)
			queueReveal(function()
				local share = result.share * 100
				local percent = if share >= 10 then string.format("%d%%", share) else string.format("%.1f%%", share)
				return Reveal.rewards(kit, gui, if result.rank then result.rank .. " rank!" else "No damage this time", result.rewards, `{Format.short(result.damage)} damage, {percent}`)
			end)
		end,
		setBossHealth = function(share)
			hud.setBossHealth(share)
		end,
		setSpecialFight = function(on)
			specialFight = on
			offerGift()
		end,
		setFightTimer = function(seconds)
			hud.setFightTimer(seconds)
		end,
		showRewards = function(title, payout)
			queueReveal(function()
				return Reveal.rewards(kit, gui, title, Parts.rewards(payout))
			end)
		end,
		showPet = function(id, isNew)
			queueReveal(function()
				return Reveal.pet(kit, gui, id, isNew)
			end)
		end,
		showSummon = function(prizes)
			queueReveal(function()
				return Reveal.summon(kit, gui, prizes)
			end)
		end,
		showWelcome = function(gold, away, xp, levels)
			queueReveal(function()
				return Reveal.welcome(kit, gui, gold, away, xp, levels)
			end)
		end,
		showGift = function(title, item, reward)
			queueReveal(function()
				return Reveal.gift(kit, gui, title, item, reward)
			end)
		end,
		giftHatched = function(art)
			gifted[art] = true
		end,
		destroy = function()
			alive = false
			stopListening()
			for _, connection in connections do
				connection:Disconnect()
			end
			gui:Destroy()
		end,
	}
end

return App
