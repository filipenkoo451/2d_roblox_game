--!strict
-- The tutorial guide on the HUD: a short hint, and an arrow at the button to tap. It reads
-- `state.tutorial` and never decides anything itself. (The Gear and Dragons
-- screens draw their own arrows at the buttons to tap.)

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Theme = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("UiTheme"))
local UI = script.Parent
local Context = require(UI:WaitForChild("Context"))

local COMING = "KEEP FIGHTING. A GIFT IS ON ITS WAY!"
local Guide = {}

-- Where an arrow can point: `x`, `y` is the hint's corner beside it, in art pixels.
export type Spot = { root: GuiObject, w: number, h: number, side: "right" | "top", x: number, y: number, rest: boolean? } -- rest: the hint stays at its resting place
export type Spots = {
	menu: (id: string) -> Spot?,
	readyCard: () -> Spot?, -- the first dragon whose ultimate is ready
	restX: number, -- the hint's place when there is nothing to tap
	restY: number,
	maxWidth: number,
	bannerBottom: number, -- a hint above this makes way for skill banners
}

-- How many lines a text takes when it wraps at whole words.
local function lineCount(text: string, perLine: number): number
	local lines, used = 1, 0
	for word in string.gmatch(text, "%S+") do
		if used > 0 and used + 1 + #word > perLine then
			lines += 1
			used = #word
		else
			used += (if used > 0 then 1 else 0) + #word
		end
	end
	return lines
end

-- Returns a function that redraws the guide (`menu` is the open window, if any), and one that
-- hides the hint for some seconds while a banner plays (`always`: wherever it is, and the arrow too).
function Guide.build(ctx: Context.Context, root: Frame, spots: Spots): ((menu: string?) -> (), (seconds: number, always: boolean?) -> ())
	local kit, state = ctx.kit, ctx.store.state
	local plate = kit:image(root, "plate", 0, 0, 100, 30, nil, { Name = "Guide", Visible = false, ZIndex = 6 })
	local label: TextLabel? = nil
	local shown = ""
	local pointer: GuiObject? = nil
	local pointedAt: GuiObject? = nil
	local frameOnly = false
	local altarSeen = false
	local wanted, inTheWay = false, false
	local quiet, quietToken, quietAlways = false, 0, false

	local function showPlate()
		plate.Visible = wanted and not (quiet and (inTheWay or quietAlways))
		if pointer then
			pointer.Visible = not (quiet and quietAlways)
		end
	end

	local function point(spot: Spot?, onlyFrame: boolean?)
		local target = if spot then spot.root else nil
		if target == pointedAt and frameOnly == (onlyFrame == true) then
			return
		end
		if pointer then
			pointer:Destroy()
		end
		pointedAt, frameOnly = target, onlyFrame == true
		pointer = if spot then kit:pointer(spot.root, spot.w, spot.h, if onlyFrame then "none" else spot.side) else nil
		showPlate()
	end

	local function say(text: string?, spot: Spot?)
		wanted = text ~= nil
		if not text then
			showPlate()
			return
		end
		local upper = string.upper(text)
		local inner = math.min(spots.maxWidth - 20, #upper * Theme.TEXT)
		local h = lineCount(upper, inner // Theme.TEXT) * 11 + 17
		plate.Size = kit:size(inner + 20, h)
		if upper ~= shown then
			if label then
				label:Destroy()
			end
			shown, label = upper, kit:text(plate, upper, 10, 10, inner + 2, h - 14, { wrap = true, top = true })
		end
		local x = if spot and not spot.rest then spot.x else spots.restX
		local y = if not spot or spot.rest then spots.restY elseif spot.side == "top" then spot.y - h else spot.y
		plate.Position = kit:at(0, x, 0, y)
		inTheWay = y < spots.bannerBottom
		showPlate()
	end

	-- An egg or a piece of gear that nobody used yet comes before anything a later step asks for.
	local function unfinished(): (string?, Spot?)
		local freeNest = false
		for _, nest in state.nests do
			freeNest = freeNest or nest.unlocked and not nest.egg
		end
		if freeNest and #state.eggs > 0 and not state.autoNest then
			return "PUT YOUR EGG IN A NEST!", spots.menu("Eggs")
		end
		for _, gear in state.gear do
			if gear.wornBy then
				return nil, nil
			end
		end
		for _, gear in state.gear do
			for i, def in Theme.GearSlots do
				for _, uid in state.team do
					local dragon = ctx.findDragon(uid)
					if def.id == gear.slot and dragon and i <= dragon.gearSlots then
						return "PUT GEAR ON A DRAGON TO MAKE IT STRONGER!", spots.menu("Gear")
					end
				end
			end
		end
		return nil, nil
	end

	-- What to do now: the hint, and what to tap for it.
	local function current(): (string?, Spot?)
		local step = state.tutorial
		if not step or step.done or state.needsStarter or step.id == "Starter" then
			return nil, nil
		elseif step.id == "Fight" then
			local card = spots.readyCard()
			return if card then "TAP THE GLOWING CARD TO FIRE AN ULTIMATE!" else "YOUR DRAGONS FIGHT BY THEMSELVES. AN ULTIMATE IS CHARGING!", card
		elseif step.id == "FirstEgg" then
			for _, nest in state.nests do
				if nest.egg then
					return "YOUR EGG IS IN THE NEST. TAP TO WATCH IT HATCH!", spots.menu("Eggs")
				end
			end
			if #state.eggs > 0 then
				return "PUT YOUR EGG IN A NEST!", spots.menu("Eggs")
			end
			return COMING, nil
		elseif step.id == "FirstGear" then
			if #state.gear > 0 then
				return "PUT GEAR ON A DRAGON TO MAKE IT STRONGER!", spots.menu("Gear")
			end
			return COMING, nil
		end
		local text, spot = unfinished()
		if text then
			return text, spot
		elseif step.id == "LevelUp" then
			if state.levelAll and state.levelAll.levels > 0 then
				return "LEVEL UP YOUR DRAGONS!", spots.menu("Dragons")
			end
			return "WIN WAVES TO EARN GOLD. YOU NEED IT TO LEVEL UP YOUR DRAGONS!", nil
		elseif step.altarOpen and state.summon.open and not altarSeen then
			return "THE SUMMON ALTAR IS OPEN. TAKE A LOOK!", spots.menu("Summon")
		end
		return step.hint, nil
	end

	local function refresh(menu: string?)
		altarSeen = altarSeen or menu == "Summon"
		local text, spot = current()
		-- A window covers the hint, and the arrow would cover its title. So only the blinking frame
		-- stays, and not at the tab that is open.
		if menu then
			point(if spot and spot.root.Name ~= menu then spot else nil, true)
			say(nil)
		else
			point(spot)
			say(text, spot)
		end
	end

	local function hush(seconds: number, always: boolean?)
		quietToken += 1
		local token = quietToken
		quiet, quietAlways = seconds > 0, always == true
		showPlate()
		if seconds == math.huge then
			return -- until the next call
		end
		task.delay(seconds, function()
			if token == quietToken and plate.Parent then
				quiet = false
				showPlate()
			end
		end)
	end
	return refresh, hush
end

return Guide
