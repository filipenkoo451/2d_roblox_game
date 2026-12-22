--!strict
-- The server world boss: when it comes, one fight per visit, what each damage rank pays, and
-- the best damage in this server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Arenas = require(Config:WaitForChild("Arenas"))
local Bosses = require(Config:WaitForChild("Bosses"))
local Theme = require(Config:WaitForChild("UiTheme"))
local WorldBoss = require(Config:WaitForChild("WorldBoss"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))

local C = Theme.Colors
local GEAR_ICON = "Helm"
local RIGHT = 254 -- where the right column starts
local RIGHT_W = Context.WIDTH - RIGHT
local NAME_LETTERS = 20 -- the longest Roblox name

-- Display names can hold any alphabet, so cut between characters, not bytes.
local function clip(name: string): string
	local cut = utf8.offset(name, NAME_LETTERS + 1)
	return string.upper(if cut then string.sub(name, 1, cut - 1) else name)
end

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local me = Players.LocalPlayer

	-- The boss in its arena --------------------------------------------------------------------
	local scene = kit:image(content, "card", 0, 0, 250, 146)
	for _, image in { Arenas.WorldBoss.far, Arenas.WorldBoss.near } do
		if image ~= "" then
			kit:picture(scene, image, nil, { Position = kit:at(0, 2, 0, 2), Size = kit:size(246, 142) })
		end
	end
	local picture = kit:image(scene, "dragon_shadow", 69, 32, 112, 112)
	local name = kit:text(scene, "", 0, 9, 250, 9, { align = "center", color = C.gold, outline = true })
	local title = kit:text(scene, "", 0, 22, 250, 9, { align = "center", outline = true })

	local clock = kit:text(content, "", 0, 153, 250, 9, { align = "center", outline = true })
	local facts: { TextLabel } = {}
	for i = 1, 3 do
		facts[i] = kit:text(content, "", 0, 154 + i * 11, 250, 9, { align = "center", color = C.muted })
	end
	local fight = kit:button(content, 0, 200, 250, 38, {
		color = C.green,
		onTap = function()
			ctx.act("startWorldBoss")
			ctx.toggle("WorldBoss") -- out of the way of the fight
		end,
	})

	-- What every rank pays, best first ---------------------------------------------------------
	local ranks = kit:image(content, "card", RIGHT, 0, RIGHT_W, 134)
	kit:text(ranks, "DAMAGE RANKS", 8, 7, 180, 9, { color = C.gold, outline = true })
	local lastText = kit:text(ranks, "", 130, 7, RIGHT_W - 138, 9, { align = "right", color = C.good })
	local marks: { [string]: ImageLabel } = {}
	for i, rank in WorldBoss.Ranks do
		local y = 19 + (#WorldBoss.Ranks - i) * 22
		marks[rank.name] = kit:image(ranks, "inset", 3, y, RIGHT_W - 6, 22)
		kit:text(ranks, string.upper(rank.name), 9, y + 3, 72, 9, { color = Theme.Rank[rank.name], outline = true })
		kit:text(ranks, if rank.share > 0 then `FROM {math.round(rank.share * 100)}%` else "ANY HIT", 9, y + 12, 72, 9, { color = C.muted })
		kit:image(ranks, "gem", 78, y + 3, 16, 16)
		kit:text(ranks, tostring(rank.gems), 96, y + 7, 24, 9)
		if rank.gear then
			kit:setReward(kit:image(ranks, "chest", 119, y + 2, 18, 18), { icon = GEAR_ICON, rarity = rank.gear })
			kit:text(ranks, string.upper(rank.gear), 139, y + 7, 74, 9, { color = Theme.Rarity[rank.gear] })
		end
		if rank.egg then
			kit:setReward(kit:image(ranks, "chest", 217, y + 2, 18, 18), { icon = "egg", rarity = rank.egg })
			kit:text(ranks, string.upper(rank.egg), 237, y + 7, 74, 9, { color = Theme.Rarity[rank.egg] })
		end
	end

	-- The best damage in this server -------------------------------------------------------------
	local board = kit:image(content, "card", RIGHT, 138, RIGHT_W, 102)
	kit:text(board, "TOP DAMAGE IN THIS SERVER", 8, 7, RIGHT_W - 16, 9, { color = C.gold, outline = true })
	local empty = kit:text(board, "NOBODY HAS FOUGHT IT YET", 0, 52, RIGHT_W, 9, { align = "center", color = C.muted })
	type Row = { place: TextLabel, name: TextLabel, damage: TextLabel, rank: TextLabel }
	local rows: { Row } = {}
	for i = 1, WorldBoss.BOARD_SIZE do
		local y = 23 + (i - 1) * 15
		rows[i] = {
			place = kit:text(board, i .. ".", 8, y, 18, 9, { color = C.muted }),
			name = kit:text(board, "", 28, y, NAME_LETTERS * Theme.TEXT + 2, 9),
			damage = kit:text(board, "", 188, y, 60, 9, { align = "right" }),
			rank = kit:text(board, "", 250, y, 58, 9, { align = "right" }),
		}
	end

	local function tick()
		local visit = state.worldBoss
		if not visit then
			return
		end
		clock.Text = if visit.here then "LEAVES IN " .. Format.time(visit.endsAt - ctx.now()) else "COMES IN " .. Format.time(visit.nextAt - ctx.now())
		clock.TextColor3 = if visit.here then C.good else C.white
	end

	local function refresh()
		local visit = state.worldBoss
		if not visit then
			return
		end
		local boss = Bosses.List[visit.bossId]
		if boss then
			kit:setBoss(picture, visit.bossId)
			name.Text = string.upper(boss.name)
			title.Text = string.upper(boss.title)
		end
		fight.setText(if visit.here and visit.canFight then "FIGHT!" elseif visit.here and visit.fought then "FOUGHT THIS VISIT" elseif visit.here then "FINISH YOUR FIGHT FIRST" else "NOT HERE YET")
		fight.setEnabled(visit.here and visit.canFight)

		local left, daily = visit.rewardsLeft, visit.rewardsPerDay
		local lines = { `ONE {WorldBoss.FIGHT_SECONDS} SECOND FIGHT PER VISIT`, "MORE DAMAGE, BETTER REWARD" }
		if left and daily and left > 0 then
			table.insert(lines, `{daily} FULL REWARDS A DAY: {left} LEFT`)
		elseif left and daily then
			lines = { `{daily} FULL REWARDS A DAY: 0 LEFT`, "NOW YOU GET 1 UNCOMMON GEAR", "YOUR DAMAGE STILL COUNTS" }
		end
		for i, fact in facts do
			fact.Text = lines[i] or ""
			fact.TextColor3 = if string.find(fact.Text, " LEFT", 1, true) then C.gold else C.muted
		end

		lastText.Text = if visit.lastRank then "YOUR LAST: " .. string.upper(visit.lastRank) else ""
		for rank, mark in marks do
			mark.Visible = rank == visit.lastRank
		end
		empty.Visible = #visit.board == 0
		for i, row in rows do
			local entry = visit.board[i]
			for _, label in { row.place, row.name, row.damage, row.rank } do
				label.Visible = entry ~= nil
			end
			if entry then
				row.name.Text = clip(entry.name)
				row.name.TextColor3 = if entry.name == me.DisplayName or entry.name == me.Name then C.gold else C.white
				row.damage.Text = Format.short(entry.damage)
				row.rank.Text = string.upper(entry.rank or "")
				row.rank.TextColor3 = Theme.Rank[entry.rank or ""] or C.white
			end
		end
		tick()
	end
	refresh()
	ctx.onTick(tick)
	return function(changed: Context.Changed?)
		if not changed or changed.worldBoss then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "WORLD BOSS", icon = "swords", build = build }
return screen
