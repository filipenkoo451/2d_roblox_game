--!strict
-- Puts the whole UI on screen: picks the pixel scale, builds the HUD, and opens one window at a
-- time. App.mount(store, actions) is the only call the game needs; see
-- docs/design/ui/data-interface.md.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Dragons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Dragons"))
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent
local Context = require(UI:WaitForChild("Context"))
local EventNews = require(UI:WaitForChild("EventNews"))
local HudView = require(UI:WaitForChild("HudView"))
local Format = require(UI:WaitForChild("Format"))
local Kit = require(UI:WaitForChild("Kit"))
local Parts = require(UI:WaitForChild("Parts"))
local Reveal = require(UI:WaitForChild("Reveal"))
local Winter = require(UI:WaitForChild("Winter"))
local StarterPick = require(UI:WaitForChild("StarterPick"))
local Store = require(UI:WaitForChild("Store"))
local Tour = require(UI:WaitForChild("Tour"))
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
	Season = require(ScreenFolder:WaitForChild("Season")),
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
	setTeam = "Equip",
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
	claimSeason = "Buy",
	claimSeasonAll = "Buy",
	buySeasonItem = "Buy",
	chooseFlavor = "Merge",
} :: { [string]: string }
local EFFECTS = { "Stun", "Slow", "Weaken", "Burn" } -- in the order the cards show them
local GIFT_FROM_LEVEL = 3
local SCENE_GAP = 1 -- seconds between two scenes, so a tap for one never hits the next
local HATCH_WINDOWS = { Eggs = true, Bosses = true, Summon = true } :: { [string]: boolean } -- a hatch asked for here plays on top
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
	showMerge: (dragon: Reveal.Merged) -> (),
	showEvolved: (dragons: { Reveal.Evolved }) -> (),
	showBoss: (boss: Types.BossIntro) -> (),
	showWorld: (id: number) -> (), -- the first visit to a world
	showVictory: (world: number, rewards: Types.Payout) -> (), -- this world's boss was beaten for the first time
	showWorldCleared: (data: any) -> (), -- the battle view's call for the same win; the scene is already on its way
	waveCleared: (bossNext: boolean) -> (), -- a quiet moment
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
	isSurprise: (art: string) -> boolean, -- a new dragon whose hatch scene is still to come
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
	local window: { name: string, arg: any?, byGame: boolean?, root: Frame, at: Vector2, closeButton: GuiObject, refresh: (Context.Changed?) -> () }? = nil

	local rebuilding = false -- the screen changed size: windows come back without their animation
	local starter: Frame? = nil
	local tour: Tour.Tour? = nil
	-- New dragons whose hatch scene is still to come, and a message that would give them away.
	local surprise: { [string]: boolean | string } = {}

	local open: (name: string, arg: any?, byGame: boolean?) -> ()
	local close: () -> ()
	local nextScene: () -> ()

	local function stopTickers(owner: string)
		for i = #tickers, 1, -1 do
			if tickers[i].owner == owner then
				table.remove(tickers, i)
			end
		end
	end

	local function context(owner: string, arg: any?, ownKit: Kit.Kit?): Context.Context
		local kit = ownKit or kit
		return {
			kit = kit,
			store = store,
			arg = arg,
			isSurprise = function(dragon)
				return surprise[dragon.art] ~= nil
			end,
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
				local frame = kit:image(dialog, "panel", at.X + (WINDOW.X - w) // 2, at.Y + (WINDOW.Y - h) // 2, w, h, nil, { Active = true, ZIndex = 2 })
				Kit.trap(frame)
				kit:appear(frame)
				if ownKit then
					Winter.dress(ownKit, frame, w, h)
				end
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
		task.delay(SCENE_GAP / 2, nextScene) -- unless the player is only changing menus
	end

	-- `byGame`: the player didn't ask for this window, so a stray tap beside it doesn't close it.
	function open(name: string, arg: any?, byGame: boolean?)
		local screen = SCREENS[name]
		assert(screen, "No screen called " .. name)
		local switching = window ~= nil -- the battle is dark already
		close()

		-- Below the HUD layer, so the menu tiles stay usable as tabs.
		local root = kit:box(gui, 0, 0, 0, 0, { Size = UDim2.fromScale(1, 1), ZIndex = 1, Name = "Window" })
		local shade = Kit.make("TextButton", { -- darkens the battle; tapping it closes the window
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = C.ink,
			BackgroundTransparency = Theme.WINDOW_SHADE,
			BorderSizePixel = 0,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
		}, root) :: TextButton
		shade.Activated:Connect(function()
			if not byGame then
				close()
			end
		end)

		local canvas = gui.AbsoluteSize / kit.k
		local top = math.max(GuiService.TopbarInset.Max.Y / kit.k, 40) + 1
		local x = math.max(SIDEBAR + 2, (canvas.X - WINDOW.X) / 2)
		local y = math.max(top, math.min(top + 30, (canvas.Y - WINDOW.Y) / 2))
		local frame = kit:image(root, "panel", x, y, WINDOW.X, WINDOW.Y, nil, { Active = true, ZIndex = 2 })
		Kit.trap(frame)
		if not rebuilding then
			kit:appear(frame)
			if not switching and not GuiService.ReducedMotionEnabled then
				shade.BackgroundTransparency = 1
				TweenService:Create(shade, TweenInfo.new(0.16), { BackgroundTransparency = Theme.WINDOW_SHADE }):Play()
			end
		end
		local winterKit = if screen.winter then Winter.kit(kit.k) else nil
		if winterKit then
			Winter.dress(winterKit, frame, WINDOW.X, WINDOW.Y)
		end
		kit:image(frame, screen.icon, 9, 6, 22, 22)
		kit:text(frame, screen.title, 36, 10, 300, 16, { size = 2, color = C.gold, outline = true })
		local closeButton = kit:button(frame, WINDOW.X - 40, 6, 34, 22, { color = C.red, onTap = close }, { Name = "Close" })
		kit:icon(closeButton.root, "close", 13, 5)

		local content = kit:box(frame, 8, 30, Context.WIDTH, Context.HEIGHT, { Name = "Content" })
		local ctx = context("window", arg, winterKit)
		local view = { name = name, arg = arg, byGame = byGame, root = root, at = Vector2.new(x, y), closeButton = closeButton.root :: GuiObject, refresh = function(_: Context.Changed?) end }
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

	-- Full-screen moments play one after the other, with a pause between them, and never on top of an
	-- open menu. Only what the player asked for (a summon, a reward) shows right away: `now`.
	type Scene = { show: () -> GuiObject, now: boolean, art: string?, passive: boolean? }
	local scenes: { Scene } = {}
	local revealing = false
	local resting, restToken = false, 0
	local passive: GuiObject? = nil -- a strip that is only there to read

	-- The strip makes room for the "fight wave" button, which can come and go while it shows.
	local function placePassive()
		if passive then
			passive.Position = kit:at(0.5, -44, 0, if store.state.retry then 108 else 80)
		end
	end

	function nextScene()
		if not alive or revealing then
			return
		end
		local index: number? = nil
		for i, scene in scenes do
			if not index and (scene.now or not (window or starter or resting)) then
				index = i
			end
		end
		if not index then
			return
		end
		local scene = table.remove(scenes, index) :: Scene
		revealing = true
		local root = scene.show()
		passive = if scene.passive then root else nil
		placePassive()
		root.Destroying:Once(function()
			revealing, resting, passive = false, true, nil
			restToken += 1
			local token = restToken
			if scene.art and alive then
				local message = surprise[scene.art]
				surprise[scene.art] = nil
				hud.setSurprise(surprise)
				if window then
					window.refresh()
				end
				if typeof(message) == "string" then
					hud.toast(message)
				end
			end
			task.defer(nextScene) -- one the player asked for doesn't wait
			task.delay(SCENE_GAP, function()
				if token == restToken then
					resting = false
					nextScene()
				end
			end)
		end)
	end
	local function queueScene(show: () -> GuiObject, options: { now: boolean?, art: string?, passive: boolean? }?)
		local o = options or { now = nil, art = nil, passive = nil }
		table.insert(scenes, { show = show, now = o.now == true, art = o.art, passive = o.passive })
		if o.now and passive then
			passive:Destroy()
		end
		nextScene()
	end

	-- The tour of the menus, right after the starter came out of its egg. The fight waits for it.
	local function startTour(name: string, art: string, element: string)
		queueScene(function()
			if actions.setPaused then
				actions.setPaused(true)
			end
			hud.hush(math.huge, true)
			local new = Tour.start(kit, gui, hud.spot, { name = name, art = art, element = element }, hud.isOpen("Summon"))
			tour = new
			new.root.Destroying:Once(function()
				tour = nil
				if alive then
					hud.hush(0)
					if actions.setPaused then
						actions.setPaused(false)
					end
				end
			end)
			return new.root
		end)
	end

	-- The winter event's news, once per visit until the player took the event's first free gift.
	local newsShown = false
	local function eventIsNews(): boolean
		local season = store.state.season
		return not newsShown and (season or nil) ~= nil and not (season :: Types.Season).claimed.free["1"] and hud.isOpen("Season")
	end

	-- Shows the event's news or a waiting login gift, each once per visit, in the pause after a wave: never in someone's first
	-- few minutes, right before a boss, or while anything else is on screen or waiting.
	local offered = false
	local specialFight = false
	local function offerGift()
		local daily = store.state.daily
		local step = store.state.tutorial
		if step and step.id and EARLY_STEPS[step.id] then
			return -- one thing at a time
		end
		if window or starter or revealing or resting or #scenes > 0 or specialFight or not alive then
			return
		end
		if eventIsNews() then
			newsShown = true
			queueScene(function()
				return EventNews.show(kit, gui, store.state.season :: Types.Season, workspace:GetServerTimeNow(), function()
					open("Season")
				end)
			end)
		elseif not offered and daily and daily.login.canClaim and store.state.player.level >= GIFT_FROM_LEVEL then
			offered = true
			open("Quests", "Gifts", true)
		end
	end

	local evolvedBand: GuiObject? = nil
	local gifted: { [string]: boolean } = {}
	-- `known`: the player picked this dragon, so it may stand on the field before its egg opens.
	local function showHatch(dragon: Reveal.Prize, known: boolean?)
		-- Eggs hatch all the time. Only a new or a very rare dragon may stop the player.
		if dragon.isNew or (table.find(Theme.RarityOrder, dragon.rarity) or 0) >= REVEAL_FROM then
			local secret = dragon.isNew and not known
			if secret then
				surprise[dragon.art] = true
				hud.setSurprise(surprise)
			end
			queueScene(function()
				return Reveal.hatch(kit, gui, dragon, nil, function()
					local gift = gifted[dragon.art] == true
					gifted[dragon.art] = nil
					return gift
				end)
			end, { now = window ~= nil and HATCH_WINDOWS[window.name] == true, art = if secret then dragon.art else nil })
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
				showHatch({ name = info.displayName, art = picked, rarity = info.rarity, element = info.element, isNew = true }, true)
				startTour(info.displayName, picked, info.element)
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
		hud.setSurprise(surprise)
		for i, fighter in fighters do
			hud.setFighter(i, fighter)
		end
		for i in effects do
			drawEffects(i)
		end
		if reopen then
			rebuilding = true
			open(reopen.name, reopen.arg, reopen.byGame)
			rebuilding = false
		end
		if starter then
			starter:Destroy()
			starter = nil
			stopTickers("starter")
		end
		updateStarter()
		if tour then
			tour.redraw(kit, hud.spot)
			hud.hush(math.huge, true)
		end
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
		if changed.retry then
			placePassive()
		end
		if changed.needsStarter then
			updateStarter()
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
		toast = function(text, color)
			for art in surprise do
				local info = (Dragons.List :: any)[art]
				if info and string.find(string.lower(text), string.lower(info.displayName), 1, true) then
					surprise[art] = text -- it would name the dragon before its egg opens
					return
				end
			end
			hud.toast(text, color)
		end,
		showHatch = function(dragon)
			showHatch(dragon)
		end,
		showMerge = function(dragon)
			queueScene(function()
				return Reveal.merge(kit, gui, dragon)
			end, { now = true })
		end,
		-- Levels are bought in a window, so the band may lie on top of it. It blocks no tap.
		showEvolved = function(dragons)
			if evolvedBand then
				evolvedBand:Destroy()
			end
			local band = Reveal.evolved(kit, gui, dragons)
			evolvedBand = band
			band.Destroying:Once(function()
				if evolvedBand == band then
					evolvedBand = nil
				end
			end)
		end,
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
			queueScene(function()
				hud.hush(Reveal.WORLD_SECONDS)
				return Reveal.world(kit, gui, id)
			end, { passive = true })
		end,
		showVictory = function(world, rewards)
			queueScene(function()
				local squad = {}
				for _, uid in store.state.team do
					for _, dragon in store.state.dragons do
						if dragon.uid == uid then
							table.insert(squad, { art = dragon.art, element = dragon.element })
						end
					end
				end
				return Reveal.victory(kit, gui, world, squad, Parts.rewards(rewards))
			end)
		end,
		showWorldCleared = function(_data) end,
		waveCleared = function(bossNext)
			if not bossNext then
				task.delay(0.6, offerGift) -- a gift for this wave arrives first
			end
		end,
		showRush = function(beaten, total, rewards)
			queueScene(function()
				return Reveal.rewards(kit, gui, if beaten >= total then "Rush complete!" else "Rush over", rewards, beaten .. "/" .. total .. " bosses")
			end)
		end,
		showWorldBoss = function(result)
			hud.setFightTimer(nil)
			queueScene(function()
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
		end,
		setFightTimer = function(seconds)
			hud.setFightTimer(seconds)
		end,
		showRewards = function(title, payout)
			queueScene(function()
				return Reveal.rewards(kit, gui, title, Parts.rewards(payout))
			end, { now = true })
		end,
		showPet = function(id, isNew)
			queueScene(function()
				return Reveal.pet(kit, gui, id, isNew)
			end, { now = true })
		end,
		showSummon = function(prizes)
			queueScene(function()
				return Reveal.summon(kit, gui, prizes)
			end, { now = true })
		end,
		showWelcome = function(gold, away, xp, levels)
			queueScene(function()
				return Reveal.welcome(kit, gui, gold, away, xp, levels)
			end)
		end,
		showGift = function(title, item, reward)
			queueScene(function()
				return Reveal.gift(kit, gui, title, item, reward)
			end)
		end,
		isSurprise = function(art)
			return surprise[art] ~= nil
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
