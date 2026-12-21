# Reference notes: the 3 gameplay videos

Source: 3 short promo clips of a 2D pixel anime idle RPG, plus Gemini's breakdown of them. Checked against 1 still per second from each clip. These are notes on the genre loop only; our game uses its own theme, names and art.

## What the clips show
1. **Combat, ultimates, boss rush.** Team of 4 heroes on the left, enemies or a giant boss on the right. Every special move shows a top banner: skill name, hero name, AOE or single target. A banner's colour changes with the hero (orange, blue, purple). An ultimate (a black hole) covers the whole screen and deals one huge hit, then "WAVE CLEARED!".
2. **Team building and collection.** Wave 72 fight with constant skill banners, then the Summon menu: tabs for a limited banner, standard banner and all fighters; a grid of heroes by rarity; shown odds 3★ 79.98%, 4★ 15%, 5★ 5%, 6★ 0.02%; an "auto skip" toggle that skips common animations but always plays top-rarity cutscenes.
3. **Summons, pets, secret boss.** Summon reveal (glowing orb, then hero card with stars and special skill, "7 / 10 tap for next" for a 10-pull). Pet hatch screen with sunburst ("new pet, equipped", team bonus ATK + ATK speed). A secret boss fight, a giant golden statue boss firing beams.

## HUD layout
- **Top bar:** player level and XP bar, wave or mode name (Wave 72, Boss Rush, Secret Boss) with best wave under it, currencies (gems, coins).
- **Under it:** Pause, speed (1x/2x/3x), Auto.
- **Skill banner:** full-width strip that slides in on each special move.
- **Left sidebar:** Play, Heroes, Bag, Pets, Guild, More, Shop (red dots for new items).
- **Right side:** players online, collapsible stats, world boss timer ("world boss is here, 42:31 left" sits top-left in the clips).
- **Bottom:** 4 hero cards (portrait, name, HP bar, energy bar), big Summon button bottom right, a "friends +10%" style boost bottom left.

## Gemini's theme ideas (summary)
1. **Superheroes:** archetypes like tank, speedster, laser; comic-style skill banners; sidekicks or gadget drones instead of pets; mech and alien bosses.
2. **Mechs:** pixel mechs that transform into a vehicle on their ultimate; summon from supply crates instead of orbs.
3. **Animals:** broad appeal, no IP risk, evolution tiers (Wolf Pup, Alpha Wolf, Cyber Direwolf); biome synergy bonuses for pairing animals of the same biome.

## Notes for our build
- Odds must be shown in-game and paid random items must respect PolicyService (see `roblox-monetization`).
- The 0.02% top rarity is very harsh for Roblox players; plan a pity counter.
- 2D in Roblox = ScreenGui with sprite-sheet ImageLabels; keep damage numbers and effects pooled for phones.
