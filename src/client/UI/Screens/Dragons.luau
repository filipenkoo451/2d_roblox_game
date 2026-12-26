--!strict
-- Dragon collection: pick a dragon, level it up, put it in the squad.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local BestSquad = require(Shared:WaitForChild("BestSquad"))
local CombatConfig = require(Shared:WaitForChild("CombatConfig"))
local MergeLook = require(Shared:WaitForChild("MergeLook"))
local Theme = require(Shared:WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Kit = require(UI:WaitForChild("Kit"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors

type Stage = { name: string, level: number }

-- The stages in order of level; empty until the config has them.
local STAGES: { Stage } = (CombatConfig :: any).Evolution or {}

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local selected: string = if typeof(ctx.arg) == "string" then ctx.arg else state.team[1] or ""

	-- What stops this dragon from leveling, besides Gold: the player's level or its stars.
	local function levelCap(dragon: Types.Dragon): "Player" | "Stars" | nil
		if dragon.level >= state.player.level then
			return "Player"
		end
		return if dragon.level >= dragon.maxLevel then "Stars" else nil
	end
	-- How the player's own level goes up, for dragons that have caught up with it.
	local function raiseLevel(): string
		local capped, world = Parts.levelCap(state)
		return if not capped then "WIN WAVES TO GO HIGHER" elseif world then `BEAT WORLD {world}'S BOSS` else "TOP LEVEL REACHED"
	end

	local squadText = kit:text(content, "", 2, 1, 160, 9, { color = C.gold })
	local countText = kit:text(content, "", 170, 1, 162, 9, { align = "right", color = C.muted })

	local refresh: () -> ()
	local canLevelAll = state.levelAll ~= nil
	local grid = kit:grid(content, 0, 14, 340, 186, 64, 74, function(cell)
		local uid = ""
		local slot = kit:tap(cell, "slot", 0, 0, 64, 74, nil, function()
			selected = uid
			refresh()
		end)
		local _, draw = kit:dragon(slot, 5, 5, 54)
		local level = kit:text(slot, "", 0, 60, 60, 9, { align = "right", outline = true })
		local mark = kit:image(slot, "check", 5, 5, 10, 8, C.good)
		local canLevel = kit:image(slot, "plus", 49, 5, 10, 10, C.good)
		local canMerge = kit:icon(slot, "dot", 4, 55)
		local ring = kit:image(slot, "select", -1, -1, 66, 76)
		return function(dragon: Types.Dragon)
			uid = dragon.uid
			kit:setSprite(slot, "slot", Theme.Rarity[dragon.rarity])
			draw(dragon.art, dragon.element, nil, dragon.tier)
			local _, ready = Parts.nextMerge(dragon)
			canMerge.Visible = ready
			level.Text = "LV" .. dragon.level
			canLevel.Visible = dragon.levelCost > 0 and levelCap(dragon) == nil and state.player.gold >= dragon.levelCost
			mark.Visible = table.find(state.team, dragon.uid) ~= nil
			ring.Visible = dragon.uid == selected
		end
	end)

	-- Levels the squad for as long as the Gold lasts. The server says what one tap would do.
	local levelAll: Kit.Button?
	local levelAllLabel: TextLabel
	local setAllCost: (string) -> ()
	local allPointer: GuiObject
	if canLevelAll then
		local button = kit:button(content, 0, 206, 226, 34, {
			color = C.green,
			onTap = function()
				ctx.act("levelAll")
			end,
		})
		levelAllLabel = kit:text(button.root, "", 0, 5, 226, 9, { align = "center", outline = true })
		setAllCost = Parts.price(kit, button, "coin", 226, 15, 12)
		levelAll = button
		allPointer = kit:pointer(button.root, 226, 34, "top") -- for the tutorial
	end

	-- One tap for the strongest squad. Off while the squad already is that.
	local bestSquad: { string }? = nil
	local equipBest = kit:button(content, if canLevelAll then 230 else 0, 206, if canLevelAll then 104 else 334, 34, {
		color = C.amber,
		onTap = function()
			if bestSquad then
				ctx.act("setTeam", bestSquad)
			end
		end,
	})
	local function findBest()
		local known = {}
		local waiting = false -- a squad member's hatch scene is still to come: leave the squad alone
		for _, dragon in state.dragons do
			if not ctx.isSurprise(dragon) then
				table.insert(known, dragon)
			elseif table.find(state.team, dragon.uid) then
				waiting = true
			end
		end
		bestSquad = if waiting then nil else BestSquad.pick(known :: any, state.gear :: any, state.team, state.teamSize)
		equipBest.setText(if bestSquad then "EQUIP BEST" else "BEST SQUAD")
		equipBest.setEnabled(bestSquad ~= nil)
	end

	-- Details of the chosen dragon.
	local card = kit:image(content, "card", 346, 0, 224, 240)
	local name = kit:text(card, "", 8, 8, 208, 10, { align = "center", outline = true })
	local stage = kit:image(card, "slot", 8, 22, 100, 96)
	local _, drawBig = kit:dragon(stage, 6, 4, 88)
	local rarityPill = kit:image(card, "pill", 114, 22, 102, 16)
	local rarityText = kit:text(rarityPill, "", 0, 0, 102, 16, { align = "center", outline = true })
	local elementIcon = kit:image(card, "fire", 114, 42, 16, 16)
	local elementText = kit:text(card, "", 134, 46, 82, 9)
	local roleText = kit:text(card, "", 116, 64, 100, 9, { color = C.muted })
	local setStars = kit:stars(card, 116, 80)
	local slotsText = kit:text(card, "", 116, 98, 100, 9, { color = C.muted })
	local stageText = kit:text(card, "", 116, 110, 100, 9, { color = C.good })
	local levelText = kit:text(card, "", 10, 124, 96, 9, { color = C.gold })
	local nextText = kit:text(card, "", 106, 124, 108, 9, { align = "right", color = C.muted })
	kit:image(card, "heart", 8, 138, 16, 16)
	local hpText = kit:text(card, "", 27, 142, 84, 9)
	kit:image(card, "swords", 114, 138, 16, 16)
	local powerText = kit:text(card, "", 133, 142, 84, 9)

	local levelUp = kit:button(card, 8, 156, 208, 30, {
		color = C.green,
		onTap = function()
			ctx.act("levelDragon", selected)
		end,
	})
	local levelLabel = kit:text(levelUp.root, "LEVEL UP", 0, 3, 208, 9, { align = "center", outline = true })
	local setCost = Parts.price(kit, levelUp, "coin", 208, 12, 12)

	-- What 5, 25 and 125 of this dragon become, and the button that does it.
	local function openMerge()
		local dragon = ctx.findDragon(selected)
		if not dragon then
			return
		end
		local uid, tier, copies = dragon.uid, dragon.tier or 0, dragon.copies or 1
		local goal, ready = Parts.nextMerge(dragon)
		local body, close = ctx.dialog("MERGE " .. string.upper(dragon.name), 452, 232)
		local cellW = 142
		for i, step in CombatConfig.MergeTiers do
			local color = MergeLook.Colors[i]
			local slot = kit:image(body, "slot", (i - 1) * (cellW + 5), 0, cellW, 134, color)
			local _, draw = kit:dragon(slot, 27, 5, 88)
			draw(dragon.art, dragon.element, nil, i)
			kit:text(slot, string.upper(step.name), 0, 95, cellW, 9, { align = "center", color = color, outline = true })
			kit:text(slot, `+{math.round((step.bonus - 1) * 100)}% HP + POWER`, 0, 107, cellW, 8, { align = "center", color = C.good })
			local text = if tier >= i then "DONE" elseif not Parts.canReach(dragon, step.copies) then "NOT YET" else `{math.min(copies, step.copies)}/{step.copies} COPIES`
			kit:text(slot, text, 0, 119, cellW, 8, { align = "center", color = if tier >= i or copies >= step.copies then C.gold else C.muted })
		end
		kit:text(body, "IT KEEPS ITS LEVEL, STARS AND GEAR", 0, 140, 436, 9, { align = "center", color = C.muted })
		kit:button(body, 0, 154, 436, 34, {
			text = if not goal then "RAINBOW IS THE TOP!" elseif ready then `MERGE INTO {string.upper(goal.name)}!` else `{goal.copies - copies} MORE {if goal.copies - copies == 1 then "COPY" else "COPIES"} FOR {string.upper(goal.name)}`,
			color = C.amber,
			onTap = function()
				close()
				ctx.act("mergeDragon", uid)
			end,
		}).setEnabled(ready)
	end
	local mergeButton = kit:button(card, 8, 188, 208, 22, { color = C.main, onTap = openMerge }, { Name = "Merge" })
	-- The squad is full: who makes room for the selected dragon?
	local function chooseWhoLeaves()
		local joins = selected
		local cellW = 104
		local w = #state.team * (cellW + 4) + 12
		local body, close = ctx.dialog("REPLACE WHICH DRAGON?", math.max(w, 260), 164)
		local left = (math.max(w, 260) - 16 - #state.team * (cellW + 4) + 4) // 2
		for i, uid in state.team do
			local dragon = ctx.findDragon(uid)
			if dragon then
				local slot = kit:tap(body, "slot", left + (i - 1) * (cellW + 4), 0, cellW, 122, Theme.Rarity[dragon.rarity], function()
					close()
					ctx.act("swapTeam", uid, joins)
				end)
				local _, draw = kit:dragon(slot, 20, 6, 64)
				draw(dragon.art, dragon.element, nil, dragon.tier)
				kit:text(slot, Parts.fullName(dragon), 3, 72, cellW - 6, 20, { align = "center", outline = true, wrap = true })
				kit:text(slot, "LV" .. dragon.level, 0, 94, cellW, 9, { align = "center", color = C.gold })
				kit:text(slot, Format.short(dragon.power), 0, 106, cellW, 9, { align = "center", color = C.muted })
			end
		end
	end
	local squad = kit:button(card, 8, 212, 102, 24, {
		color = C.blue,
		onTap = function()
			if table.find(state.team, selected) or #state.team < state.teamSize then
				ctx.act("toggleTeam", selected)
			else
				chooseWhoLeaves()
			end
		end,
	})
	kit:button(card, 114, 212, 102, 24, {
		text = "GEAR",
		icon = "helmet",
		iconSize = 16,
		onTap = function()
			ctx.open("Gear", selected)
		end,
	})

	function refresh()
		local dragons = Parts.byRarity(state.dragons)
		-- The squad comes first so it is always in reach.
		local ordered: { Types.Dragon } = {}
		for _, uid in state.team do
			local dragon = ctx.findDragon(uid)
			if dragon and not ctx.isSurprise(dragon) then
				table.insert(ordered, dragon)
			end
		end
		local inSquadNow = #ordered
		for _, dragon in dragons do
			if not table.find(state.team, dragon.uid) and not ctx.isSurprise(dragon) then
				table.insert(ordered, dragon)
			end
		end
		grid.set(ordered)
		squadText.Text = "SQUAD " .. inSquadNow .. "/" .. state.teamSize
		countText.Text = #ordered .. (if #ordered == 1 then " DRAGON" else " DRAGONS")

		local all = state.levelAll
		if levelAll and all then
			local cheapest: number? = nil
			local atMyLevel = false -- someone could go on if the player were a higher level
			for _, uid in state.team do
				local member = ctx.findDragon(uid)
				atMyLevel = atMyLevel or member ~= nil and levelCap(member) == "Player"
				if member and levelCap(member) == nil then
					cheapest = math.min(cheapest or member.levelCost, member.levelCost)
				end
			end
			if all.levels > 0 then
				levelAllLabel.Text = "LEVEL UP ALL  +" .. all.levels .. (if all.levels == 1 then " LEVEL" else " LEVELS")
				setAllCost(Format.short(all.gold))
			elseif cheapest then
				levelAllLabel.Text = "LEVEL UP ALL"
				setAllCost(Format.short(cheapest))
			else
				levelAllLabel.Text = if atMyLevel then "YOUR SQUAD IS AT YOUR LEVEL" else "YOUR SQUAD IS FULLY LEVELED"
				setAllCost(if atMyLevel then raiseLevel() else "STARS RAISE THE LIMIT")
			end
			levelAll.setEnabled(all.levels > 0)
			local step = state.tutorial
			allPointer.Visible = all.levels > 0 and step ~= nil and not step.done and step.id == "LevelUp"
		end

		local dragon = ctx.findDragon(selected) or ordered[1]
		card.Visible = dragon ~= nil
		if not dragon then
			return
		end
		selected = dragon.uid
		local color = Theme.Rarity[dragon.rarity]
		name.Text = Parts.fullName(dragon)
		name.TextColor3 = MergeLook.Colors[dragon.tier or 0] or C.white
		kit:setSprite(stage, "slot", color)
		drawBig(dragon.art, dragon.element, nil, dragon.tier)
		kit:setSprite(rarityPill, "pill", color)
		rarityText.Text = string.upper(dragon.rarity)
		kit:setSprite(elementIcon, string.lower(dragon.element))
		elementText.Text = string.upper(dragon.element)
		elementText.TextColor3 = Theme.Element[dragon.element]
		roleText.Text = string.upper(dragon.role)
		setStars(dragon.stars)
		slotsText.Text = dragon.gearSlots .. " GEAR SLOT" .. (if dragon.gearSlots == 1 then "" else "S")
		local levels = dragon.level .. "/" .. math.max(dragon.level, math.min(dragon.maxLevel, state.player.level))
		levelText.Text = (if #levels > 6 then "LV" else "LEVEL ") .. levels
		stageText.Text = string.upper(dragon.stage or "")
		nextText.Text = if dragon.stage then "FULLY GROWN" else ""
		if dragon.stage then
			for i = #STAGES, 1, -1 do
				if STAGES[i].level > dragon.level then
					nextText.Text = string.upper(STAGES[i].name) .. " LV" .. STAGES[i].level
				end
			end
		end
		hpText.Text = Format.short(dragon.hp)
		powerText.Text = Format.short(dragon.power)

		local goal, ready = Parts.nextMerge(dragon)
		-- Hidden for a dragon that can't get enough copies: no promise the game can't keep.
		mergeButton.root.Visible = goal ~= nil or dragon.tier == #CombatConfig.MergeTiers
		mergeButton.setText(if not goal then "RAINBOW" elseif ready then `MERGE: {string.upper(goal.name)}!` else `MERGE {dragon.copies or 1}/{goal.copies}`)
		mergeButton.setColor(if ready then C.amber else C.main)
		local cap = levelCap(dragon)
		local follows = dragon.levelCost == 0 -- the prototype squad levels with the player
		levelLabel.Text = if follows then "LEVELS UP" elseif cap == "Player" then "AT YOUR LEVEL" elseif cap then "MAX LEVEL" else "LEVEL UP"
		setCost(if follows then "WITH YOU" elseif cap == "Player" then raiseLevel() elseif cap then "NEEDS STARS" else Format.short(dragon.levelCost))
		levelUp.setEnabled(not follows and cap == nil and state.player.gold >= dragon.levelCost)
		local inSquad = table.find(state.team, dragon.uid) ~= nil
		squad.setText(if inSquad then "REMOVE" else "JOIN SQUAD")
		squad.setColor(if inSquad then C.red else C.blue)
		-- The squad can never be empty.
		squad.setEnabled(not inSquad or #state.team > 1)
	end
	refresh()
	findBest()
	return function(changed: Context.Changed?)
		if not changed or changed.dragons or changed.team or changed.gear then
			findBest()
		end
		if not changed or changed.dragons or changed.team or changed.player or changed.levelAll or changed.tutorial then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "DRAGONS", icon = "dragon", build = build }
return screen
