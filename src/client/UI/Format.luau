--!strict
local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "QA", "QI", "SX", "SP" }

-- 950, 12.4K, 3.05M. Rounds down so the UI never shows more than you have.
function Format.short(n: number): string
	if n < 1000 then
		return tostring(math.floor(n))
	end
	local tier = math.min(math.floor(math.log10(n) / 3), #SUFFIXES - 1)
	if n >= 1000 ^ (tier + 1) and tier < #SUFFIXES - 1 then
		tier += 1 -- log10 can land just under a whole number
	end
	local value = n / 1000 ^ tier
	local digits = if value < 10 then 2 elseif value < 100 then 1 else 0
	local scale = 10 ^ digits
	return string.format("%." .. digits .. "f", math.floor(value * scale + 1e-6) / scale) .. SUFFIXES[tier + 1]
end

function Format.time(seconds: number): string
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
