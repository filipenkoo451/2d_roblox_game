-- Checks the economy numbers in docs/game-design.md. Run from the repo root:
--   lune run docs/design/monetization/economy-sim.luau
-- Summon numbers come from the live config and the real roll code. The progression part
-- is a model: it assumes Gold spent on levels is the main source of power.

local load = require("./tests/load")
local Curve = require("./progression-curve")
local Products = require("../../../src/shared/Config/Products")
local Summons = require("../../../src/shared/Config/Summons")
local Wallet = load("Wallet")
local Summon = load("Summon")

math.randomseed(1)
local function f(x, digits) return string.format("%." .. (digits or 2) .. "f", x) end

print("== 1. Summon Altar, pity included (10-summons, 2,000,000 rolls) ==")
local pool = {}
for _, rarity in Summons.RARITIES do pool[rarity] = { rarity } end
local banner = Summons.Banners.Standard
local data, counts, rolls = Wallet.of({}), {}, 2000000
local sinceMythic, gaps = 0, {}
for _ = 1, rolls / 10 do
	for _, r in Summon.roll(Summons, "Standard", banner, pool, data, 10, math.random) do
		counts[r.rarity] = (counts[r.rarity] or 0) + 1
		sinceMythic += 1
		if r.rarity == "Mythic" or r.rarity == "Secret" then
			table.insert(gaps, sinceMythic)
			sinceMythic = 0
		end
	end
end
for _, rarity in Summons.RARITIES do
	print(string.format("  %-10s shown %6s%%   long-run %6s%%", rarity, f(banner.weights[rarity] / 100), f(counts[rarity] * 100 / rolls)))
end
table.sort(gaps)
local sum = 0
for _, g in gaps do sum += g end
local meanGap = sum / #gaps
local best = 0
for _, p in Products.DeveloperProducts do if p.gems then best = math.max(best, p.gems / p.robux) end end
local perSummon = Summons.COST_TEN / 10
print(`  Mythic or better: average {f(meanGap, 0)} summons, half of players by {gaps[#gaps // 2]}, worst case 300`)
print(`  In Robux at the best pack value: average {f(meanGap * perSummon / best, 0)}, worst case {f(300 * perSummon / best, 0)}`)
local mythicRate = (counts.Mythic + counts.Secret) / rolls + 1 / Summons.DUST_EXCHANGE_COST

print("\n== 2. Free path: Mythics from the altar (pity + Star Dust) ==")
for _, p in { { "casual", 110 }, { "regular", 200 }, { "hardcore", 350 } } do
	local perDay = p[2] / perSummon + Summons.FREE_PER_DAY
	print(string.format("  %-9s %3d Gems/day = %s summons/day -> a Mythic every %s days, %s in 300 days",
		p[1], p[2], f(perDay, 1), f(1 / (perDay * mythicRate), 0), f(300 * perDay * mythicRate, 1)))
end

-- Active play is at 2x speed, which is free from the start. Offline pays a share of the 1x
-- rate, for one full absence a day. Everything is counted in hours at 1x.
local types = { { "casual", 0.5 }, { "regular", 1.5 }, { "hardcore", 4 } }
local function daily(active, speed, cap, rate) return active * speed + cap * rate end

print("\n== 3. Player types: how much does offline Gold flatten them? ==")
print("  Days to endgame relative to the regular player (design doc: casual about 1.75x, hardcore 0.50x)")
for _, rate in { 1, 0.5, 0.25, 0.1 } do
	local regular = daily(1.5, 2, 8, rate)
	print(string.format("  offline pays %3d%%: casual %sx, hardcore %sx", rate * 100,
		f(regular / daily(0.5, 2, 8, rate)), f(regular / daily(4, 2, 8, rate))))
end

print("\n== 4. Passes: how much more Gold does a player get per day? ==")
local vip = Products.PassEffects.VIP
for _, rate in { 1, Curve.OFFLINE_RATE } do
	for _, t in types do
		local base = daily(t[2], 2, 8, rate)
		local withVip = daily(t[2], 2, vip.offlineCapHours, rate) * vip.goldMultiplier
		local old = daily(t[2], 2, 12, rate) * 1.1
		local fast = daily(t[2], 3, 8, rate)
		print(string.format("  offline %3d%% %-9s VIP +%s%% (with 12 h: +%s%%), 3x speed +%s%% until world 3", rate * 100, t[1],
			f((withVip / base - 1) * 100, 0), f((old / base - 1) * 100, 0), f((fast / base - 1) * 100, 0)))
	end
end

print("\n== 5. The game today: can power keep up with 12% more enemy HP per wave for 400 waves? ==")
local capped = 1.12 ^ 99 * 100
print(string.format("  HP grows %.1e times. 100 levels at +12%% give %.1e, or %.1e with 100x from rarity, stars, gear and pets",
	1.12 ^ 399, 1.12 ^ 99, capped))
print(string.format("  So with a level cap of 100 the wall is around wave %d", math.floor(math.log(capped) / math.log(1.12)) + 1))
print(string.format("  XP needed grows 30%% per level: 10x more play time adds only about %s levels", f(math.log(10) / math.log(1.3), 0)))

print("\n== 6. Recommended curve: day each world is cleared ==")
for _, t in types do
	local perDay, hours, out = daily(t[2], 2, 8, Curve.OFFLINE_RATE), 0, {}
	for world, h in Curve.WORLD_HOURS do
		hours += h
		out[world] = f(hours / perDay, 1)
	end
	print(string.format("  %-9s %s", t[1], table.concat(out, "  ")))
end
print("  Level cost at level 1, 10, 50, 100, 200, 399 (normal mob on wave 1 pays 10):")
local costs = {}
for i, level in { 1, 10, 50, 100, 200, 399 } do costs[i] = string.format("%.3g", Curve.levelCost(10, level)) end
print("  " .. table.concat(costs, "  "))

print("\n== 7. World 1 drops per active hour ==")
local drop = { Common = 65, Uncommon = 25, Rare = 8, Epic = 1.8, Legendary = 0.19, Mythic = 0.01 }
local hatch = { Common = 5, Uncommon = 30, Rare = 300, Epic = 1800, Legendary = 7200, Mythic = 21600 }
local perEgg, dropSum = 0, 0
for k, v in drop do perEgg += v / 100 * hatch[k]; dropSum += v end
print(`  drop table adds up to {f(dropSum)}%`)
for _, kills in { 1300, 2600 } do
	local eggs = kills * 0.015
	print(string.format("  %d kills/h: %s eggs (%s Epic, %s Legendary, %s Mythic), %s gear pieces, %s nest-hours of hatching",
		kills, f(eggs, 0), f(eggs * 0.018), f(eggs * 0.0019, 3), f(eggs * 0.0001, 4), f(kills * 0.03, 0), f(eggs * perEgg / 3600)))
end
