--!strict
-- Checks the number texts of the screens: always short, however big or broken the number is.

local Format = require("../../src/client/UI/Format")
local Suite = require("../lib/Suite")
local test, equal = Suite.test, Suite.equal

return function()
	test("numbers keep three digits and a short name", function()
		for text, n in { ["0"] = 0, ["950"] = 950.9, ["1.00K"] = 1000, ["12.4K"] = 12499, ["999K"] = 999999, ["3.05M"] = 3.0599e6, ["15.2QA"] = 15.29e15, ["1.00SP"] = 1e24, ["1.00OC"] = 1e27, ["45.6NO"] = 45.6e30, ["999DC"] = 9.999e35 } do
			equal(Format.short(n), text)
		end
	end)

	test("very big numbers use the short form", function()
		equal(Format.short(1e36), "1.0E36")
		equal(Format.short(1.29e45), "1.2E45")
		equal(Format.short(9.99e99), "9.9E99")
		equal(Format.short(1e100), "1E100")
		equal(Format.short(1.7e308), "1E308")
	end)

	test("broken numbers stay readable", function()
		equal(Format.short(math.huge), "INF")
		equal(Format.short(-math.huge), "-INF")
		equal(Format.short(0 / 0), "0")
		equal(Format.short(-1500), "-1.50K")
	end)

	test("no number is ever longer than 6 letters", function()
		for exponent = 0, 307 do
			for _, start in { 1, 1.005, 4.56789, 9.9949, 9.99999999999 } do
				local text = Format.short(start * 10 ^ exponent)
				assert(#text <= 6, `{start}e{exponent} is written as {text}`)
			end
		end
	end)

	test("long numbers inside a text get shorter too", function()
		equal(Format.shorten("+1234567 GOLD", 4), "+1.23M GOLD")
		equal(Format.shorten("+" .. tostring(1.5e45) .. " GOLD", 4), "+1.5E45 GOLD")
		equal(Format.shorten("WORLD 7 CLEARED! +300 GEMS", 4), "WORLD 7 CLEARED! +300 GEMS")
	end)
end
