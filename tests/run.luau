--!strict
-- Runs every test: `lune run tests/run` from the repo root. Exits 1 if any fail.

local fs = require("@lune/fs")
local process = require("@lune/process")
local Suite = require("./lib/Suite")

local specs = { "config", "drops", "combat" }
if fs.isDir("src/server/Data") then
	table.insert(specs, "saving")
end

for _, spec in specs do
	print(`\n{spec}`)
	;(require)(`./specs/{spec}`)()
end

print(`\n{Suite.passed} passed, {Suite.failed} failed, {Suite.open} known bugs still open, {Suite.fixed} known bugs fixed`)
process.exit(if Suite.failed > 0 then 1 else 0)
