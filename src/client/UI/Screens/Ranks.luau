--!strict
-- Leaderboards of the whole game: the best wave in each world, and the best damage against the
-- world boss.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Theme = require(Config:WaitForChild("UiTheme"))
local Worlds = require(Config:WaitForChild("Worlds"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors
local BOSS = "WorldBoss"
local GIVE_UP_AFTER = 6 -- seconds without an answer
local ASK_AGAIN = 60 -- the server reads the boards anew every 2 minutes
local MEDALS = { Theme.Rank.Gold, Theme.Rank.Silver, Theme.Rank.Bronze }

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local board = "Wave" .. math.clamp(state.wave.world, 1, #Worlds.List)
	local askedAt = 0
	local refresh: () -> ()

	local function pick(id: string)
		board, askedAt = id, os.clock()
		ctx.act("loadLeaderboard", id)
		refresh()
	end

	local drawTabs = Parts.worldTabs(kit, content, function(world)
		pick("Wave" .. world)
	end)
	local bossTab = kit:tap(content, "tile", 356, 0, 112, 28, C.red, function()
		pick(BOSS)
	end)
	kit:text(bossTab, "WORLD BOSS", 0, 10, 112, 9, { align = "center", outline = true })
	local bossRing = kit:image(bossTab, "select", -1, -1, 114, 30)

	local title = kit:text(content, "", 2, 36, 400, 9, { color = C.gold })
	local grid = kit:grid(content, 0, 49, 570, 154, 562, 19, function(cell)
		local plate = kit:image(cell, "inset", 0, 0, 562, 19)
		local medal = kit:image(plate, "crown", 5, 2, 15, 15)
		local rank = kit:text(plate, "", 22, 6, 34, 9, { align = "right" })
		local name = kit:text(plate, "", 66, 6, 330, 9)
		local value = kit:text(plate, "", 400, 6, 154, 9, { align = "right", color = C.gold })
		return function(entry: any)
			local top = MEDALS[entry.rank] :: Color3?
			medal.Visible = top ~= nil
			medal.ImageColor3 = if entry.rank == 1 then C.white else top or C.white
			rank.Text = entry.rank .. "."
			name.Text = Parts.playerName(entry.name)
			name.TextColor3 = if entry.userId == Players.LocalPlayer.UserId then C.good else top or C.white
			value.Text = if board == BOSS then Format.short(entry.value) else "WAVE " .. entry.value
		end
	end)

	-- Loading, nobody there yet, or no answer.
	local empty = kit:box(content, 0, 49, 570, 154)
	local emptyIcon = kit:image(empty, "hourglass", 269, 34, 32, 32)
	local emptyTitle = kit:text(empty, "", 0, 76, 570, 9, { align = "center", outline = true })
	local emptyText = kit:text(empty, "", 0, 92, 570, 9, { align = "center", color = C.muted })

	local mine = kit:image(content, "card", 0, 207, 570, 33)
	kit:image(mine, "trophy", 8, 6, 20, 20)
	local mineText = kit:text(mine, "", 36, 13, 350, 9, { outline = true })
	local mineValue = kit:text(mine, "", 390, 13, 168, 9, { align = "right", color = C.gold })

	function refresh()
		local isBoss = board == BOSS
		local world = if isBoss then nil else tonumber(string.sub(board, 5))
		drawTabs(world)
		bossRing.Visible = isBoss
		title.Text = if world then "BEST WAVE IN " .. string.upper(Worlds.get(world).name) else "MOST DAMAGE IN ONE WORLD BOSS FIGHT"

		local answer: Types.Leaderboard? = if state.leaderboard and state.leaderboard.board == board then state.leaderboard else nil
		local entries = if answer then answer.entries else {}
		grid.set(entries)
		empty.Visible = #entries == 0
		if #entries == 0 then
			local failed = if answer then answer.enabled == false else os.clock() - askedAt > GIVE_UP_AFTER
			kit:setSprite(emptyIcon, if answer and not failed then "crown" else "hourglass")
			emptyTitle.Text = if failed then "THE BOARD IS TAKING A NAP" elseif answer then "NOBODY IS HERE YET" else "LOADING..."
			emptyText.Text = if failed then "YOUR SCORE IS SAFE. TRY AGAIN IN A MINUTE." elseif answer then "THE FIRST PLACE IS WAITING FOR YOU!" else ""
		end

		local own = if answer then answer.mine else nil
		mine.Visible = own ~= nil
		if own then
			mineText.Text = if own.value <= 0 then "YOU HAVE NO SCORE HERE YET" elseif answer and answer.enabled == false then "YOUR BEST" elseif own.rank then "YOU ARE NUMBER " .. own.rank .. "!" else "YOU ARE NOT IN THE TOP 50 YET"
			mineValue.Text = if own.value <= 0 then "" elseif isBoss then Format.short(own.value) else "WAVE " .. own.value
		end
	end
	pick(board)
	ctx.onTick(function()
		if os.clock() - askedAt > ASK_AGAIN then
			pick(board)
		elseif empty.Visible then
			refresh() -- from "loading" to "no answer"
		end
	end)
	return function(changed: Context.Changed?)
		if not changed or changed.leaderboard then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "LEADERBOARDS", icon = "crown", build = build }
return screen
