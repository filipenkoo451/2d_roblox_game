--!strict
-- Runs every test: `lune run tests/run` from the repo root. Exits 1 if any fail.

local process = require("@lune/process")
local Suite = require("./lib/Suite")

for _, spec in { "config", "drops", "combat", "saving", "roster", "pets", "travel", "bosses", "daily", "purchases", "social", "worldboss", "codex", "formation", "format", "longrun", "anim", "vip", "nests", "retrytravel", "season", "funnel", "cheats", "security", "fightend", "capretry", "names", "summonpool", "bestsquad", "fullbags" } do
	print(`\n{spec}`)
	;(require)(`./specs/{spec}`)()
end

print(`\n{Suite.passed} passed, {Suite.failed} failed, {Suite.open} known bugs still open, {Suite.fixed} known bugs fixed`)
process.exit(if Suite.failed > 0 then 1 else 0)
