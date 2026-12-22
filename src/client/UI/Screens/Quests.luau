--!strict
-- Quests: today's tasks with a bonus for finishing all of them, and the login gifts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent.Parent
local Context = require(UI:WaitForChild("Context"))
local Format = require(UI:WaitForChild("Format"))
local Parts = require(UI:WaitForChild("Parts"))
local Types = require(UI:WaitForChild("Types"))

local C = Theme.Colors
local ROW_H = 38
local DAY_W, DAY_GAP = 78, 4

type Row = { root: ImageLabel, set: (title: string, have: number, need: number, rewards: { Types.Reward }, claimed: boolean) -> () }

local function build(ctx: Context.Context, content: Frame)
	local kit, state = ctx.kit, ctx.store.state
	local tab = ctx.arg or if state.daily and state.daily.login.canClaim then "Gifts" else "Daily"
	local refresh: () -> ()

	local tabs: { [string]: ImageButton } = {}
	for _, def in { { "Daily", "DAILY QUESTS", 0, 118 }, { "Gifts", "LOGIN GIFTS", 121, 112 } } :: { any } do
		local id = def[1]
		local root = kit:tap(content, "tile", def[3], 0, def[4], 28, nil, function()
			tab = id
			refresh()
		end)
		kit:text(root, def[2], 0, 9, def[4], 9, { align = "center", outline = true })
		tabs[id] = root
	end
	local timer = kit:text(content, "", 296, 10, 272, 9, { align = "right", color = C.muted })

	-- One task: what to do, how far it is, what it gives.
	local function makeRow(parent: Instance, x: number, y: number, w: number, h: number, sprite: string, onClaim: () -> ()): Row
		local root = kit:image(parent, sprite, x, y, w, h)
		local top = (h - 32) / 2
		local text = kit:text(root, "", 10, top + 3, 306, 9, { outline = true })
		local bar = kit:bar(root, 10, top + 16, 306, 13, C.energy, true)
		local prizes = {}
		for i = 1, 2 do
			prizes[i] = {
				icon = kit:image(root, "gem", 326, top + (i - 1) * 16, 15, 15),
				text = kit:text(root, "", 344, top + 3 + (i - 1) * 16, 118, 9),
			}
		end
		local claim = kit:button(root, w - 102, top + 1, 94, 30, { color = C.green, onTap = onClaim })
		local check = kit:image(root, "check", w - 65, top + 8, 20, 16, C.good)
		return {
			root = root,
			set = function(title, have, need, rewards, claimed)
				text.Text = string.upper(title)
				text.TextColor3 = if claimed then C.muted else C.white
				bar.set(math.clamp(have / math.max(need, 1), 0, 1));
				(bar.label :: TextLabel).Text = Format.short(math.min(have, need)) .. "/" .. Format.short(need)
				for i, prize in prizes do
					local reward = rewards[i]
					local alone = #rewards == 1
					prize.icon.Visible = reward ~= nil
					prize.text.Text = if reward then string.upper(reward.text) else ""
					if reward then
						kit:setReward(prize.icon, reward)
						local shift = if alone then 8 else (i - 1) * 16
						prize.icon.Position = kit:at(0, 326, 0, top + shift)
						prize.text.Position = kit:at(0, 344, 0, top + 3 + shift)
					end
				end
				local ready = have >= need
				claim.root.Visible = not claimed
				claim.setText(if ready then "CLAIM" else "NOT YET")
				claim.setEnabled(ready)
				check.Visible = claimed
			end,
		}
	end

	-- Tasks -----------------------------------------------------------------------------------
	local tasks = kit:box(content, 0, 32, 570, 208)
	local grid = kit:grid(tasks, 0, 0, 570, 161, 562, ROW_H, function(cell)
		local id = ""
		local row = makeRow(cell, 0, 0, 562, ROW_H, "card", function()
			ctx.act("claimQuest", id)
		end)
		return function(quest)
			id = quest.id
			row.set(quest.text, quest.progress, quest.goal, Parts.rewards(quest.reward), quest.claimed)
		end
	end)
	local bonus = makeRow(tasks, 0, 165, 570, 43, "plate", function()
		ctx.act("claimDailyBonus")
	end)

	-- Login gifts -------------------------------------------------------------------------------
	local gifts = kit:box(content, 0, 32, 570, 208)
	type Day = { root: ImageLabel, title: TextLabel, icon: ImageLabel, text: TextLabel, dim: Frame, check: ImageLabel, ring: ImageLabel }
	local days: { Day } = {}
	for i = 1, 7 do
		local root = kit:image(gifts, "slot", (i - 1) * (DAY_W + DAY_GAP), 4, DAY_W, 144)
		days[i] = {
			root = root,
			title = kit:text(root, "DAY " .. i, 0, 9, DAY_W, 9, { align = "center", outline = true }),
			icon = kit:image(root, "gem", (DAY_W - 56) / 2, 27, 56, 56),
			text = kit:text(root, "", 3, 92, DAY_W - 6, 44, { align = "center", wrap = true }),
			dim = kit:box(root, 4, 4, DAY_W - 8, 136, { BackgroundTransparency = 0.45, BackgroundColor3 = C.ink }),
			check = kit:image(root, "check", (DAY_W - 40) / 2, 42, 40, 32, C.good),
			ring = kit:image(root, "select", -1, -1, DAY_W + 2, 146),
		}
	end
	kit:text(gifts, "COME BACK EVERY DAY. MISS A DAY AND YOU KEEP YOUR PLACE.", 4, 164, 340, 32, { color = C.muted, wrap = true })
	local take = kit:button(gifts, 366, 160, 200, 40, {
		color = C.green,
		onTap = function()
			ctx.act("claimLogin")
		end,
	})

	local function refreshTimer()
		local daily = state.daily
		local left = if daily then daily.resetsAt - ctx.now() else 0
		if left <= 0 or daily and tab == "Gifts" and daily.login.canClaim then
			timer.Text = ""
		else
			timer.Text = (if tab == "Gifts" then "NEXT GIFT IN " else "NEW QUESTS IN ") .. Format.time(left)
		end
	end

	function refresh()
		local daily = state.daily
		for id, root in tabs do
			kit:setSprite(root, "tile", if id == tab then C.amber else C.purple)
		end
		tasks.Visible, gifts.Visible = tab == "Daily", tab == "Gifts"
		refreshTimer()
		if not daily then
			return
		end

		-- Ready ones on top, claimed ones at the bottom, otherwise as the server sent them.
		local list, claimed = {}, 0
		for _, want in { "ready", "open", "claimed" } do
			for _, quest in daily.quests do
				local is = if quest.claimed then "claimed" elseif quest.done then "ready" else "open"
				if is == want then
					table.insert(list, quest)
				end
			end
		end
		for _, quest in daily.quests do
			claimed += if quest.claimed then 1 else 0
		end
		grid.set(list)
		bonus.set("Claim all " .. #daily.quests .. " quests", claimed, #daily.quests, Parts.rewards(daily.allDone.reward), daily.allDone.claimed)

		local login = daily.login
		for i, day in days do
			local rewards = if login.calendar[i] then Parts.rewards(login.calendar[i]) else {}
			local taken = i < login.day or i == login.day and login.claimedToday
			local today = i == login.day
			kit:setSprite(day.root, "slot", if i == #days then C.gold elseif today then C.green else C.purple)
			local texts = {}
			for n, reward in rewards do
				if n == 1 then
					kit:setReward(day.icon, reward)
				end
				texts[n] = string.upper(reward.text)
			end
			day.text.Text = table.concat(texts, " + ")
			day.title.TextColor3 = if today then C.gold else C.white
			day.dim.Visible, day.check.Visible = taken, taken
			day.ring.Visible = today and login.canClaim
		end
		take.setText(if login.canClaim then "TAKE TODAY'S GIFT" else "COME BACK TOMORROW")
		take.setEnabled(login.canClaim)
	end
	refresh()
	ctx.onTick(refreshTimer)
	return function(changed: Context.Changed?)
		if not changed or changed.daily then
			refresh()
		end
	end
end

local screen: Context.Screen = { title = "QUESTS", icon = "scroll", build = build }
return screen
