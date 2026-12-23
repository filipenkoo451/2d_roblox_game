# Game design plan: dragon idle RPG (working title "Dragon Hatchers")

Status: draft for Filip's review. No code yet.
Based on: `docs/reference-notes.md` and Filip's notes from 2026-12-21.

## 1. What the game is about

### 1.1 The idea in one paragraph

A 2D pixel-art, side-scrolling idle RPG on Roblox. You pick 1 of 3 cute starter dragons, and a team of up to 4 dragons auto-fights endless waves, bosses and secret bosses with flashy ultimates. Waves drop **eggs** (new dragons) and **equipment** (helms, saddles, tails and more). Eggs take time to hatch, and rarer eggs take longer. Better dragons have more equipment slots, and high-rarity gear on a high-rarity dragon unlocks new attacks. You travel through themed worlds (meadows, hell, heaven, ocean, crystal fae woods...), each with its own dragons, gear and bosses.

### 1.2 The story frame

The world's dragons vanished long ago, and only their eggs are left, scattered across eight realms and guarded by monsters. You are a young **Dragon Keeper**. You start with one hatchling and a nest. Every wave you clear pushes deeper into a realm and turns up more eggs and the old armor the dragons once wore. At the end sits the **Void Rift**, where whatever drove the dragons away is still waiting. The story is light (a few lines from a keeper mentor at each world boss), because players come for the hatching and the fights, not for reading.

### 1.3 What the player does, minute to minute

- **Watches** their 4 dragons fight on their own, with skill banners and screen-wide ultimates.
- **Opens drops:** an egg glows in its rarity colour, a gear piece pops out of a defeated mob.
- **Makes choices:** which egg goes in the nest, which dragon gets the Legendary helm, which 4 dragons fit this world's elements.
- **Hits walls and breaks them:** a world boss is too strong, so they farm gear, level up, hatch something better and come back.

### 1.4 What the player wants (the goals that keep them playing)

1. **Short term:** finish this hatch, beat the next boss, fill an empty gear slot.
2. **Medium term:** clear the next world, see a new realm and its new dragons, finish a gear set.
3. **Long term:** own a Mythic team in full Mythic gear, get a Secret dragon, collect every dragon in the Codex, climb the Endless Rift leaderboard.

### 1.5 Why it is different from the game it's inspired by

- **Dragons grow up on screen:** Hatchling ► Juvenile ► Adult ► Elder, each a bigger sprite.
- **Gear is a second collection:** slots depend on dragon rarity, and the best gear unlocks new attacks only on a dragon worthy of it.
- **Eggs and timers** turn every drop into a little wait-and-see moment, and give a reason to come back.
- **Many realms** with a strong look each, which gives regular content updates something obvious to add.

### 1.6 The three hooks

1. **Hatching:** every egg is a surprise, with a timer that builds anticipation.
2. **Gear builds:** mixing a Legendary helm with a Common saddle gives a half-finished build you want to complete (Filip's mech-parts idea, moved onto dragons).
3. **New worlds:** each world looks different and brings new eggs, gear and bosses.

## 2. Core loop

```
Fight waves (auto) ──► Gold, XP, eggs, gear drops
       ▲                         │
       │                         ▼
Stronger team ◄── Level dragons, equip gear, hatch eggs, hatch pets
       │
       ▼
World boss at wave 50 ──► unlock next world (new eggs, gear, look)
```

- **Session loop (minutes):** watch a few waves, open drops, start a hatch, swap in a new piece of gear.
- **Day loop (hours):** come back to offline gold and finished eggs, do daily quests, fight the world boss when it spawns.
- **Long loop (weeks):** clear new worlds, finish Mythic gear sets, chase Secret dragons from secret bosses.

## 3. Start of the game (first 10 minutes)

1. Short intro: a dragon egg nest is attacked. Pick 1 of 3 starter dragons (all Rare, so they have 2 gear slots from the start):
   - **Emberling** (Fire, damage dealer)
   - **Frostnip** (Frost, tank and slow)
   - **Sproutwing** (Nature, healer and buffer)
2. Waves 1 to 5 teach auto-fight and the ultimate button. First gear drop (Common saddle) at wave 3 with an "Equip" prompt.
3. Wave 5 drops the first egg (Common, **5 second** hatch). The player watches it hatch and puts the new dragon in slot 2.
4. Wave 10: first mini-boss. Drops a free Uncommon egg and opens the Summon Altar.
5. Wave 15 tutorial boss: **story reward, a guaranteed Mythic egg**, hatched free and instantly the first time. This is the honest "everyone gets a big pull early" moment. The Mythic starts at level 1, so it doesn't break balance, but it shows the player what the top tier looks like and gives them a reason to keep going.

## 4. Dragons

### 4.1 Rarities and equipment slots

| Rarity | Colour | Gear slots | Base stat multiplier | Hatch time |
|---|---|---|---|---|
| Common | grey | 1 | 1.0x | 5 s |
| Uncommon | green | 1 | 1.3x | 30 s |
| Rare | blue | 2 | 1.7x | 5 min |
| Epic | purple | 3 | 2.3x | 30 min |
| Legendary | gold | 5 | 3.2x | 2 h |
| Mythic | red | 6 | 4.5x | 6 h |
| Secret | rainbow | 7 (all) | 6.0x | 12 h |

The jump from Epic (3) to Legendary (5) is on purpose: a Legendary should feel like a real upgrade.

### 4.2 Elements

Six elements on a simple wheel. A strong matchup deals +25% damage, a weak one -15%.

- Fire beats Nature, Nature beats Storm, Storm beats Frost, Frost beats Fire.
- Light and Shadow beat each other.

Each world leans on one or two elements, so players swap their team between worlds.

### 4.3 Roles

Every dragon has one role: **Striker** (single-target damage), **Breath** (area damage), **Guardian** (tank, taunt), **Mystic** (heal, shield, buff). A good team mixes roles.

### 4.4 Growth

- **Level** (costs Gold). Caps rise with stars.
- **Evolution stages**, purely visual plus a stat bump: Hatchling (lv 1) ► Juvenile (lv 20) ► Adult (lv 50) ► Elder (lv 100). Each stage is a bigger sprite, so players see their dragon grow.
- **Stars** (duplicates). A duplicate of a dragon adds a star, up to 5. Each star gives +20% base stats and raises the level cap. Extra duplicates turn into Dragon Essence.

### 4.5 Skills

Each dragon has:
- a **basic attack**,
- a **special** that fires on cooldown and shows the full-width skill banner (skill name, dragon name, AOE or single target, colour by element),
- an **ultimate** that fills from an energy bar. Auto mode fires it; manual players can time it.

Gear can add more skills (see 5.4).

## 5. Equipment

Equipment is its own collection, separate from dragons, with its own rarities and drop tables.

### 5.1 Slot types

Slots unlock in this order as a dragon's rarity goes up, so a Common dragon only has a Saddle, and a Secret dragon has all seven.

| Order | Slot | Main stat |
|---|---|---|
| 1 | Saddle | Health |
| 2 | Armor (clothing) | Health and defense |
| 3 | Helm / crown | Power |
| 4 | Claw blades | Power and crit chance |
| 5 | Tail ornament | Attack speed |
| 6 | Wing guards | Energy gain (faster ultimates) |
| 7 | Charm | Any stat, rolled |

### 5.2 Equipment rarities

Same seven tiers as dragons: Common, Uncommon, Rare, Epic, Legendary, Mythic, Secret.

| Gear rarity | Main stat (multiplier of slot base) | Bonus stats | Gear ability |
|---|---|---|---|
| Common | 1.0x | 0 | none |
| Uncommon | 1.4x | 1 | none |
| Rare | 2.0x | 1 | none |
| Epic | 2.8x | 2 | passive (e.g. "+10% damage vs bosses") |
| Legendary | 4.0x | 3 | **new active attack** |
| Mythic | 5.5x | 3 | stronger active attack + passive |
| Secret | 7.5x | 4 | unique signature attack with its own cutscene |

Bonus stats roll from: power %, health %, attack speed %, crit chance, crit damage, energy gain, gold find, gear find.

### 5.3 Attunement: why the best gear wants the best dragon

Any dragon can wear any gear, but gear is only at full strength on a dragon of the **same rarity or higher**.

- Gear rarity at or below the dragon's rarity: full stats, and its ability is active.
- Gear rarity above the dragon's rarity: stats work at 60%, and the ability stays locked.
- **Matched bonus:** when the gear rarity equals the dragon rarity, +10% to that piece's stats.

So a Legendary dragon in Legendary gear gets full power, health and attack speed plus a new attack, which is exactly Filip's example. A Common dragon in a Legendary helm is still stronger, but it won't get the new attack. That gives players a reason to keep both collections growing.

### 5.4 Gear abilities (examples)

| Gear | Rarity | Ability |
|---|---|---|
| Magma Claws | Legendary | **Lava Rend:** every 12 s, three fire slashes on the front enemy |
| Tempest Wing Guards | Legendary | **Gale Burst:** knocks back all enemies, 20% energy to the team |
| Halo Crown | Mythic | **Judgement Ray:** screen-wide light beam; passive +15% healing received |
| Abyss Tail | Mythic | **Undertow:** pulls enemies together, next AOE deals +50% |
| Worldflame Saddle | Secret | **Sky Burner:** the dragon flies up and carpets the screen with fire (cutscene) |

Set bonus: wearing 3 or more pieces from the same world's set gives a world bonus (e.g. "Hellforged 3/5: +20% fire damage").

### 5.5 Where gear comes from

- **Mob drops:** each kill has a small chance to drop gear. Rarity odds per world are shown in the Codex (table in section 8.3).
- **Bosses:** every boss drops at least one piece, with better odds.
- **Forge (bad-luck protection for gear):** salvage unwanted gear into Essence. Fuse 3 pieces of the same rarity and slot into 1 random piece of the next rarity. Players always make progress, even on unlucky days.
- **Upgrade:** spend Gold and Essence to level a piece up to +15. Main stat grows each level; bonus stats improve at +5, +10, +15.

## 6. Eggs and hatching

### 6.1 Egg sources

| Source | What you get |
|---|---|
| Wave drops | That world's egg; rarity rolled at drop, odds shown |
| Bosses | A guaranteed egg, Rare or better |
| Summon Altar | Gems (earned or bought), odds shown (section 8.1) |
| Quests and events | Fixed-rarity eggs |
| Secret boss | Secret Dragon fragments (section 8.2) |

The egg's rarity is visible as soon as it drops (colour and glow), so the surprise is *which* dragon is inside. Inside a rarity, each dragon of that world's pool has an equal chance, and the Codex lists the pool.

### 6.2 Hatchery

- Starts with **1 nest**. More nests unlock with progress (wave 30 and world 3) and with a game pass (4 nests max).
- Hatch times are in table 4.1. They grow with rarity, from 5 seconds up to 12 hours.
- Skip a timer with Gems (earnable) or a Robux "instant hatch" product. Price scales with time left.
- An idle player still benefits: eggs keep hatching while offline.

## 7. Pets

Dragons are the heroes, so pets are small companions that sit by the team and give buffs: fairies, baby wyverns, fire sprites, crystal beetles, cloud puffs.

- Hatch from pet eggs bought with Gold (cheap, repeatable) at the Pet Nest. Short hatch with the sunburst reveal from the reference.
- 1 pet slot at start, up to 3.
- Each pet gives a team buff (power %, attack speed %, gold %, egg find %). Rarity sets the size of the buff.
- Merge 5 of the same pet into a golden version with a bigger buff.

## 8. Summons, odds and pity (honest by design)

All odds shown in the game are the real odds used by the server. There are no hidden or adjusted rates. Roblox requires shown odds for paid random items, and getting this wrong can get the game taken down.

### 8.1 Summon Altar (standard banner)

1 summon = 100 Gems, 10 summons = 900 Gems (10% off). A 10-summon guarantees at least one Rare or better.

| Rarity | Chance |
|---|---|
| Common | 50.00% |
| Uncommon | 28.00% |
| Rare | 15.00% |
| Epic | 5.50% |
| Legendary | 1.30% |
| Mythic | 0.18% |
| Secret | 0.02% |
| **Total** | **100%** |

### 8.2 Pity and how everyone can reach the top

- **Legendary pity:** at most 80 summons without a Legendary or better; the 80th is a guaranteed Legendary. The counter resets when you get one.
- **Mythic pity:** at most 300 summons without a Mythic or better; the 300th is a guaranteed Mythic.
- **Star Dust:** every summon gives 1 Star Dust. 600 Star Dust buys any Mythic of your choice from the current banner.
- **Secret dragons** are 0.02% on the altar, but the main way to get one is **fragments**: each Secret Boss win drops fragments, and 100 fragments hatch that Secret dragon. That takes about 25 wins against the same boss. A dedicated player who finishes every daily and weekly quest and uses all their Secret Keys on one boss gets there in about 3 to 4 weeks. A player who switches bosses with each new world usually finishes the last world before hatching one. So the number on the altar says "very rare", and players really do get them through play, honestly.
- Pity counters are shown on the Summon screen ("Legendary in 23 or fewer").

### 8.3 Wave drop odds (example: world 1)

| Drop | Chance per kill |
|---|---|
| Egg | 1.5% |
| Gear | 3% |

Rarity of a dropped egg or gear piece in world 1:

| Common | Uncommon | Rare | Epic | Legendary | Mythic |
|---|---|---|---|---|---|
| 65% | 25% | 8% | 1.8% | 0.19% | 0.01% |

Each later world shifts the table up (more Rare and above). All tables live in config and appear in the Codex.

### 8.4 Events

- **Boosted-rate events:** e.g. "Legendary 1.30% ► 2.60% this weekend". The banner shows both numbers, and the real rate is doubled.
- **Limited banners:** a featured dragon gets 50% of its rarity's share; if you get a different dragon of that rarity, your next one of that rarity is the featured one.
- **Free daily summon** and login rewards with Gems.

### 8.5 Roblox rules we follow

- Odds are shown before every paid random roll (altar, paid pet eggs).
- `PolicyService:GetPolicyInfoForPlayerAsync` → `ArePaidRandomItemsRestricted`: for these players, Gems bought with Robux can't be spent on summons. They can still summon with Gems earned in play. The server tracks earned and bought Gems separately.
- Timer skips and boosts are direct purchases, not random, so they're fine everywhere.

## 9. Worlds

Each world: 50 main waves, a world boss at wave 50 that opens the next world, then endless waves for farming (best wave is shown). Each world has its own background, mobs, 6 to 10 dragons in its egg pool, and a 5-piece gear set.

| # | World | Look | Element lean | Gear set |
|---|---|---|---|---|
| 1 | Greenvale Meadows | sunny fields, windmills | Nature, Fire | Wildgrowth |
| 2 | Frostfang Peaks | snowy cliffs, aurora | Frost | Glacier |
| 3 | Emberforge Hell | lava rivers, chains, red sky | Fire, Shadow | Hellforged |
| 4 | Tidecrown Depths | underwater ruins, glowing coral | Frost, Storm | Abyssal |
| 5 | Crystal Fae Woods | giant mushrooms, crystals, fairies | Nature, Light | Faebloom |
| 6 | Storm Spires | floating rocks, lightning | Storm | Tempest |
| 7 | Skyhaven Heaven | clouds, golden gates | Light | Seraphic |
| 8 | The Void Rift | stars, broken space | Shadow | Voidborn |

New worlds are the main content update, roughly one every 2 to 3 weeks after launch.

## 10. Bosses and modes

- **World boss (main progress):** at wave 50 of each world.
- **Server world boss:** spawns every 2 hours for 45 minutes on a timer everyone sees ("World boss is here, 42:31 left"). Damage ranks give Gems, gear and egg rewards.
- **Boss Rush:** fight past bosses back to back, ticket per day.
- **Secret Boss:** a hidden giant (e.g. a golden statue dragon) that has a small chance to appear after any wave 40+, or with a Secret Key from daily quests. Drops Secret fragments and Mythic gear.

## 11. Combat

- Side view: 4 dragons on the left, enemies walk in from the right.
- Fully automatic; speed 1x/2x/3x (3x is a game pass or unlocked at world 3).
- Damage = Power × skill multiplier × element bonus × crit, minus a share by enemy defense.
- Wave HP grows by about 12% per wave inside a world, and each new world starts at a higher base. The economy-balancer agent tunes the exact curves.
- Juice: damage numbers, hit flash, screen shake on ultimates, full-width skill banners, "WAVE CLEARED!".
- The server runs the fight result (who wins, what drops). The client only plays the animation.

## 12. Economy

| Currency | Earned from | Spent on |
|---|---|---|
| Gold | waves, offline earnings | dragon levels, gear upgrades, pet eggs |
| Gems | quests, bosses, achievements, Robux | summons, timer skips, extra nests |
| Dragon Essence | duplicate dragons, salvaged gear | star upgrades, forge, gear upgrades |
| Star Dust | 1 per summon | choose-a-Mythic exchange |
| Secret Fragments | Secret Boss | Secret dragons |
| Dragon Soul | Rebirth (endgame) | permanent account-wide bonuses |

**Offline earnings:** up to 8 hours of Gold and XP at the current wave's rate (12 hours with VIP).

## 13. Monetization (fair and Roblox-safe)

**Game passes:** VIP (more offline time, chat tag, +10% gold), Extra Nest, 3x Speed, Auto-Hatch (eggs start hatching on their own).

**Developer products:** Gem packs, Instant Hatch, starter pack (one-time, Epic egg + Gems).

No pay-to-skip on pity, no rate boosts sold for Robux that aren't shown, no hidden rate changes.

## 14. Retention

- Daily login calendar (day 7: Epic egg), daily and weekly quests.
- Codex: collect every dragon and gear piece per world; completion rewards.
- Friends boost: +10% damage per friend in the server (max +30%).
- Leaderboards: best wave per world, world boss damage.
- Later: guilds with guild bosses.

## 15. HUD (from the reference layout)

- **Top bar:** player level and XP, world and wave (best wave under it), Gold and Gems.
- **Under it:** Pause, speed, Auto.
- **Skill banner** slides in on each special and ultimate.
- **Left sidebar:** Play, Dragons, Gear, Hatchery, Pets, Worlds, Shop (red dots for new things).
- **Right side:** world boss timer, players online, stats panel.
- **Bottom:** 4 dragon cards (portrait, HP bar, energy bar), Summon button bottom right, friends boost bottom left.
- Hatchery screen: nests with timers and Skip buttons. Gear screen: dragon in the middle, slots around it, locked slots shown greyed with "needs Epic dragon".

## 16. Tech notes (for the Luau engineer)

- 2D rendering in ScreenGui with sprite-sheet ImageLabels; pool damage numbers and effects for phones.
- Server-authoritative: drops, hatches, summons, pity counters and currency only change on the server. Remotes are validated and rate-limited.
- Data-driven configs in ModuleScripts: `Dragons`, `Equipment`, `Worlds`, `DropTables`, `SummonBanners`, `Pets`. The odds shown in UI are read from the same config the server rolls with, so they can't drift apart.
- Saves with session locking; separate counters for earned and bought Gems.
- Analytics: funnel for the tutorial, economy events for every currency source and sink.

## 17. Progression timeline and endgame

Goal: **long and hard, but fair.** Most committed players reach the endgame, but almost nobody owns every dragon or the perfect team. Even at the last wave there is always something to grind.

### 17.1 What counts as "endgame"

A player is in the endgame once they beat the **Void Rift boss** (world 8, wave 50). That unlocks the endgame modes in 17.4.

### 17.2 How long it takes to get there

Three kinds of player. "Active" means time with the game open; offline earnings and hatching run on top.

| Milestone | Casual (30 min/day) | Regular (1.5 h/day) | Hardcore (4 h+/day) |
|---|---|---|---|
| Tutorial done, Mythic egg hatched | day 1 | day 1 (first 20 min) | day 1 |
| World 1 cleared (Greenvale) | day 2 | day 1 | day 1 |
| World 2 cleared (Frostfang) | day 5 | day 2 | day 1 |
| World 3 cleared (Emberforge Hell) | week 2 | day 5 | day 3 |
| World 4 cleared (Tidecrown Depths) | week 4 | week 2 | week 1 |
| World 5 cleared (Crystal Fae Woods) | week 7 | week 4 | week 2 |
| World 6 cleared (Storm Spires) | week 10 | week 6 | week 3 |
| World 7 cleared (Skyhaven Heaven) | week 14 | week 8 | week 4 |
| **World 8 cleared: endgame** | **about 4 to 5 months** | **about 10 to 12 weeks** | **about 5 to 6 weeks** |

How the curve is shaped:
- **Fast start:** the first three worlds go quickly so new players feel strong and see lots of eggs and gear. Most players quit in the first day, so the first day must be generous.
- **Walls from world 4:** each world boss needs more than levels. It needs the right elements, filled gear slots and at least a few Epic or Legendary pieces. A wall should take 2 to 5 days of farming for a regular player, never weeks.
- **Each world takes about 1.5x as long as the one before.** Enemy health grows by about 12% per wave and never resets between worlds, so numbers get big fast (idle players like big numbers). Player power must grow faster through new rarities and gear, not just levels.
- **Robux speeds up hatching and summons but cannot buy wave progress directly.** Gear still has to drop from mobs and bosses, so a big spender reaches the endgame faster (maybe 30 to 40% faster), not instantly.

New worlds arrive about every 2 to 3 weeks after launch, so the hardcore players who reach the end first always get a new world to push before casual players catch up.

### 17.3 Where players stand at the endgame

When a regular player first clears world 8, a typical account looks like this:
- A team of 2 Legendary and 2 Epic dragons, maybe 1 Mythic (the tutorial one, levelled).
- Legendary gear in some slots, Epic and Rare in the rest.
- About half the Codex collected, no Secret dragon yet, or 1 with only a few stars.

So they've "finished" the map but their team is far from maxed, which is exactly the point.

### 17.4 Endgame modes (what you grind at the last wave)

| Mode | What it is | Why you keep grinding |
|---|---|---|
| **Endless Rift** | Waves past world 8 that never end; enemy health keeps growing 12% per wave | Leaderboard by best wave; every 25 waves a milestone reward. There is always a next wall |
| **Rebirth** | Reset waves back to world 1 and keep your dragons, gear and pets | Each rebirth gives permanent **Dragon Soul** (+% to all stats and gold) and unlocks harder "Rebirth tier" mobs with better drops. Clearing the worlds again is faster each time |
| **Secret Bosses** | Rare giant bosses after wave 40 of any world, or with a Secret Key | Secret dragon fragments (100 for one dragon), Mythic gear |
| **Server world boss** | Every 2 hours, everyone fights together | Gems, Legendary and Mythic gear, egg rewards by damage rank |
| **Boss Rush** | Back-to-back bosses, daily ticket | Essence and gear for upgrades |
| **Weekly events** | Event world or event boss with its own egg and gear set | Limited dragons and cosmetics that come back only rarely |

### 17.5 The long tail: how long it takes to max out

These are the targets for the economy-balancer to tune toward, for a regular player after reaching the endgame:

| Goal | Rough time |
|---|---|
| First Secret dragon (100 fragments from one Secret Boss, with every Secret Key used on it) | 3 to 4 weeks |
| One dragon at Mythic rarity, 5 stars, level 100 Elder | 1 to 2 months |
| A full Mythic team (4 Mythic dragons, each 6 slots of Mythic gear at +15) | 6 to 9 months |
| All 8 launch Secret dragons | 8 to 12 months |
| Every dragon in the Codex at 5 stars | over a year, and new worlds keep adding more |

Design targets for 6 months after launch:
- About **40%** of players who play past the first week reach the endgame.
- Under **10%** of endgame players have a full Mythic team.
- Under **1%** have every dragon. Owning a Secret dragon at 5 stars should feel like a flex.

Everyone can get there with time; the numbers are long, not rigged. The odds shown in game stay the real odds (section 8).

## 18. Build order

1. **Prototype:** one world, combat with 4 dragons, waves, gold, levels. Check that it feels fun.
2. **Collection:** eggs, hatchery with timers, 3 starters, tutorial with Mythic reward.
3. **Gear:** drops, slots by rarity, attunement, 3 gear abilities.
4. **Summon Altar:** odds UI, pity, Star Dust, PolicyService check.
5. **Pets, offline earnings, daily quests.**
6. **Worlds 2 and 3, world boss timer, Secret Boss.**
7. **Monetization, analytics, publish checklist, soft launch.**

## 19. Open questions for Filip

1. Name: "Dragon Hatchers" is a placeholder. Any ideas?
2. Are the slot counts right (Common 1, Uncommon 1, Rare 2, Epic 3, Legendary 5, Mythic 6, Secret 7)?
3. Should the 3 starters be Rare (2 slots), or Common so the first upgrade feels bigger?
4. Attunement: is 60% stats for gear above the dragon's rarity a good penalty, or should high gear be unusable on low dragons?
5. Team size 4, or start at 2 and unlock up to 4?
