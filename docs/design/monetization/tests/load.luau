-- Loads the pure modules in src/server/Monetization outside Roblox.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local ROOT = "src/server/Monetization/"
local loaded = {}
local folder = { WaitForChild = function(_, name) return name end }

local function load(name, environment)
	if environment == nil and loaded[name] then
		return loaded[name]
	end
	local env = environment or { require = load }
	env.script = { Parent = folder }
	local result = luau.load(fs.readFile(ROOT .. name .. ".luau"), { debugName = name, environment = env })()
	if environment == nil then
		loaded[name] = result
	end
	return result
end

return load
