# Hand-offs from GUI

## To Logic

1. **Connect your systems** through `Hud.patch` and `Hud.actions`. The table in `docs/design/ui/data-interface.md` says which part is yours. `Hud.init`, `updateCard`, `setControls`, `showWaveText`, `showSkillBanner` and `showToast` work as before.
2. **Egg skips are connected already.** They send `nests[i].egg.uid` to `MonetizationRequest`, so use the same id in `getEgg` and `skipHatch`. After a skip, patch `nests` (and `showHatch` if it hatches by itself).
3. **Open the altar** by giving `MonetizationService.start` a `getPool` with a dragon of every rarity. The screen switches over by itself.

4. **Starter pick:** add `needsStarter = state.canChooseStarter` to the `Hud.patch` in `Collection.client.luau`. The screen pauses the fight while it is open, calls `Hud.actions.chooseStarter(id)`, and shows the dragon when `needsStarter` turns false. Please start the wave again after `ChooseStarter`, so the chosen dragon fights at once.
5. **Welcome back:** `Hud` now shows a popup for `OfflineEarnings` by itself. Please drop the toast in the battle view.
6. `Hud.showSkill({ name, by, target, color })` exists. `showHatch(dragon)` takes one argument, and shows the full scene only for new dragons and Legendary or better.
7. Squad cards follow `WaveStart.team`, so `Hud.updateCard(i)` always means the i-th dragon in the running fight.
8. **Placing eggs:** the free game asks for a tap. Set `Hud.actions.placeEgg(eggUid)` to a request that puts that egg in the next free nest, then push `State`. Only owners of the Auto-Hatch pass (attribute `Pass_AutoHatch`) get it done for them.
9. **Travel:** the world map calls `Hud.actions.travel(worldId)` for any opened world. It needs a request that moves the squad there. It reads the attributes `World`, `WorldsOpened` and `BestWave`.
10. **Gear:** set `Hud.actions.fuseGear(uids)` to `FuseGear { gearUids = uids }` (the screen picks three unworn pieces), and add `upgradeEssence = item.upgradeEssence` in `toGear` so the Upgrade button shows both costs. Ability text goes in `ability` (name) and `abilityText`: together at most 72 letters, two lines.
11. **Pets:** the screen reads names, buffs, odds, slot waves and the merge count from `Config/Pets` itself, so patch only:
    - `pets = { { uid = petId, count, golden, equipped } }`
    - `petSlots = Pets.slots(bestWave)`; 0 locks buying and says "AT WAVE 20"
    - `petEgg = { cost }`; the screen shows "still asleep" while it is 0
    - Actions: `buyPetEgg()`, `togglePet(petId)`, `mergePet(petId)`. The UI plays the hatch scene itself on the `PetHatched` push, so the "New pet" toast can go.
12. **Boss Rush and secret bosses:** the Bosses screen is ready and its HUD button stays hidden until you patch one of these:
    - `rush = { tickets, nextTicketAt?, lineup, best, stage? }`. `lineup` is how many bosses of `Bosses.RushOrder` the player has beaten, `best` the most beaten in one run, `stage` the boss being fought while a run is on (the wave plate then says "RUSH 3").
    - `secret = { keys, fragments = { [bossId] = count }, needed = 100 }`
    - Actions: `startRush()`, `useSecretKey(bossId)`, `hatchFragments(bossId)`. After a run call `Hud.app().showRush(beaten, total, { { icon, text } })`; icons are atlas names such as `coin`, `essence`, `helmet`, `gem`.
    - The boss warning needs nothing new. It plays on `WaveStart` when `bossTier` is `World` or `Secret`.
13. **Quests and login gifts:** the Quests screen reads `daily` and calls `claimLogin`, `claimQuest` and `claimDailyBonus` exactly as `logic.md` describes them. Two optional extras:
    - Call `Hud.app().showRewards("Day 7 gift!", r.reward.given)` in place of the toast after a login gift. It takes the server's `given` table as it is.
    - Quest progress only moves on the next `State` push, so push one every 10 seconds or so while a quest counts up.
14. **Tutorial and gifts (PR 61):** the HUD reads `tutorial` as it is and unwraps every `Gift` push by itself, with the picture taken from the `EggDropped` / `GearDropped` (`gift = true`) just before it. So please remove the `Gift` and `Tutorial` toasts from `Collection.client.luau`, or both show.
    - A player who put gear on before the FirstGear step opens is asked to do it again, because only a new equip closes the step. Closing it at once if a dragon already wears something would fix that.
    - Until `altarOpen`, the altar screen says "Beat the first boss to wake the altar". The server still accepts summons then.
15. **Offline XP (PR 60):** `OfflineEarnings.xp` and `.levels` show in the welcome popup.
16. **Effects and boss warnings (area/logic-skills):** the HUD listens to `Effect` and `BossWarn` itself: icons on the squad cards, and a red band with a countdown. So `handlers.BossWarn` in `CombatView` doesn't need its `showWaveText`. The band leaves early on `BossSkill`, `WaveStart`, `WaveRestart` or the boss's `EnemyDied`.
17. **Volumes (PR 71):** the settings window calls `setVolumes(music, effects)` 0.8 seconds after the last change. **Refused requests:** please call `SoundPlayer.play("Deny")` beside the toast that says why. The UI already plays "Equip", "Upgrade", "Merge" and "Buy" on the tap, so don't play those on the answer.
18. **Evolution (PR 70):** the Dragons screen shows `stage` and the next one from `CombatConfig.Evolution`. Both stay hidden without `stage`.
19. **Leveling dragons with Gold:** patch `levelCost` (Gold for the next level, 0 keeps today's "LEVELS UP WITH YOU") and `maxLevel` (the cap from stars) on each dragon. The screen takes the player's level from `player.level`. For the "level up all" button, patch `levelAll = { levels, gold }`: what one tap would do for the **squad** with the Gold there is now (cheapest level first). Send `{ levels = 0, gold = 0 }` when nothing can be bought: the button turns gray. Team gets a red dot while `levels > 0`. The tutorial step for this is `LevelUp`: the arrow points at Team, then at "Level up all". Taps call `levelDragon(uid)` and `levelAll()`. Suggested refusal text for a dragon at the player's level: "This dragon is at your level. Win waves to level up yourself".
20. **World effects (PR 79):** the settings switch calls `Background.setAmbient(on)` itself, then `Hud.actions.setAmbient(on)`, which only has to save the boolean `ambient`. When the first state arrives, call `Background.setAmbient(state.ambient)` once, only if the save has a value (`~= nil`), like the volumes.
21. **World boss (PR 87):** the HUD plate shows the visit's countdown and opens the World Boss screen: ranks from `Config/WorldBoss`, the live top 5 and the fight button. `showWorldBoss` shows the result as you send it. During the fight the plate counts down `WaveStart.fightSeconds`.
22. **World mechanics and line-ups:** the map and the first visit read `Waves.Mechanics` by themselves (world 1 at wave 11, others at wave 1, once). For the line-up name, `CombatView` writes the wave banner, so please use `Hud.showWaveText("WAVE 27: DEWBLOB PARADE", WHITE)` there; up to 40 letters fit on a phone.
23. **World boss rewards per day (logic).** `worldBoss.rewardsLeft` (full rewards left today) and `worldBoss.rewardsPerDay` (2). The screen shows "2 FULL REWARDS A DAY: 1 LEFT", and at 0 that a fight pays 1 Uncommon gear piece and the damage still counts. Without the fields the line is hidden.
24. **Codex (PR 93) and leaderboards (PR 95)** use the fields and actions of your handoff as they are. The leaderboard screen asks again every 60 seconds while it is open, and shows a friendly text when nothing comes within 6 seconds or `enabled` is false.
25. **Weekly quests (PR 96)** read `daily.weekly` as you send it. Please also patch `eggsFull` (boolean, `not Roster.hasEggRoom(player)`): a finished quest or bonus with an egg then says "EGG BAG FULL! HATCH ONE TO CLAIM THIS." and its button opens the Eggs screen. Without it, the tap still shows your `EggsFull` toast.
26. **Squad swap:** with a full squad, "Join squad" asks "Replace which dragon?" and calls `Hud.actions.swapTeam(outUid, inUid)`. The new dragon takes the old one's place, and the squad changes from the next wave as with `toggleTeam`.
27. **Boss health:** the wave plate shows a big health bar while a boss (an enemy with a `tier`) is fighting. The HUD reads it from `CombatEvent` by itself: `WaveStart.enemies` and every hit with `id`, `hp` and `maxHp`. So `CombatView` can leave out the small bar for bosses, which hides behind the control buttons on a phone.
28. **Copies from eggs:** summons now say what a copy gave (BUG-045). For eggs, please pass two more fields to `showHatch` on `EggHatched`: `stars = if data.outcome == "star" then data.stars else nil` and `essence = if data.outcome == "essence" then 1 else nil`. Without them the scene only says "IT HATCHED!".
29. **Retry after a loss:** patch `retry = { wave, level, boss }` while the squad repeats an easier wave (`farmUntilLevel`): the wave it tries again, the player level it waits for, and whether that wave is a boss. The wave plate then says "BOSS 20 AGAIN AT LV7" and a "FIGHT BOSS 20" button calls `Hud.actions.retryWave()`. Send `retry = false` when it is over. At the level cap leave `level` out and send `after`, the cleared waves until the next try: the plate then says "BOSS 50 IN 7 WAVES" (BUG-067).
30. **World boss beaten:** the HUD plays a victory scene on `WaveCleared` with `worldCleared`, with `gold` and, if you add them, `rewards = { gems, egg }`. The "WORLD CLEARED!" line in `CombatView` can go.
31. **Mythic gift:** its squad card stays hidden until the hatch scene ends. The dragon in the battle is drawn by `CombatView`, so please let it join there only after the scene, for example at the first `WaveStart` after `Hud.app().isSurprise(dragonId)` turns false.

## To Testing

The atlas is uploaded as `rbxassetid://117765800187882`. Any change to `assets/ui/ui_atlas.png` needs a new upload and a new id in `UiTheme.luau`.

## To Monetization

`src/client/UI/Purchases.luau` sends every request in your `integration.md`. Not shown yet, because no banner uses them: `normalWeights`, `featured` and `endsAt`. Tell GUI before the first boosted or timed banner.

## GUI's own to-do

## From Logic: the victory scene after the last world

Beating a world boss sends `WaveCleared { worldCleared = true, rewards = { gems?, egg? }, finalWorld?, world, nextWave }` and `CombatEvent` `WorldCleared { cleared, nextWorld?, finalWorld?, bossId, rewards, pauseSeconds }` (the battle view calls `Hud.app().showWorldCleared(data)`). After World 1 to 7, `nextWorld` is the world opened and `finalWorld` is nil. After World 8, the last one, `finalWorld = true` and `nextWorld` is nil: there is no next world, the squad stays in World 8, and the scene should say the last world is beaten instead of "on to world 9". It comes once, on the first win, with 300 Gems. `rewards` is empty on later wins of other worlds, which send no scene anyway.
