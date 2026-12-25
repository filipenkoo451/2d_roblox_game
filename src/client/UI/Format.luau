--!strict
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "QA", "QI", "SX", "SP", "OC", "NO", "DC" }

-- 950, 12.4K, 3.05M, 1.2E45. Never longer than 6 characters (7 below zero), however big the number
-- is. Rounds down so the UI never shows more than you have.
function Format.short(n: number): string
	if n ~= n then
		return "0" -- not a number, for example 0 / 0
	elseif n < 0 then
		return "-" .. Format.short(-n)
	elseif n == math.huge then
		return "INF"
	elseif n < 1000 then
		return tostring(math.floor(n))
	end
	local exponent = math.floor(math.log10(n))
	if exponent < 300 and n >= 10 ^ (exponent + 1) then
		exponent += 1 -- log10 can land just under a whole number
	end
	local tier = exponent // 3
	if tier >= #SUFFIXES then
		if exponent >= 100 then
			return "1E" .. exponent
		end
		return string.format("%.1fE%d", math.clamp(math.floor(n / 10 ^ exponent * 10 * (1 + 1e-12)) / 10, 1, 9.9), exponent)
	end
	local value = n / 1000 ^ tier * (1 + 1e-12) -- 12.4 can be stored as 12.39999999999999
	local digits = if value < 10 then 2 elseif value < 100 then 1 else 0
	local scale = 10 ^ digits
	return string.format("%." .. digits .. "f", math.min(999, math.floor(value * scale) / scale)) .. SUFFIXES[tier + 1]
end

-- Shortens every number of at least `digits` digits inside a text: "+1234567 GOLD", "+1.5e+20 GOLD".
function Format.shorten(text: string, digits: number): string
	local function short(number: string): string
		return Format.short(tonumber(number) or 0)
	end
	local out = string.gsub(text, "%d[%d%.]*[eE]%+%d+", short)
	return (string.gsub(out, string.rep("%d", digits) .. "+", short))
end

-- In the first seconds after joining, Roblox's shared clock can still say 1970. A countdown then
-- comes out decades long, so it shows "..." until the clock is right.
local NO_CLOCK = 1e9 -- over 30 years

function Format.time(seconds: number): string
	if seconds >= NO_CLOCK then
		return "..."
	end
	local s = math.max(0, math.ceil(seconds))
	if s >= 172800 then
		return string.format("%dD %dH", s // 86400, s % 86400 // 3600)
	elseif s >= 3600 then
		return string.format("%dH %02dM", s // 3600, s % 3600 // 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

-- 0.0002 becomes "0.02%", never rounded to zero.
function Format.chance(chance: number): string
	local percent = chance * 100
	if percent > 0 and percent < 0.1 then
		return (string.gsub(string.format("%.4f", percent), "0?0$", "")) .. "%"
	end
	return string.format("%.2f%%", percent)
end

function Format.robux(price: number): string
	return utf8.char(0xE002) .. tostring(price) -- Roblox's own Robux symbol
end

return Format
