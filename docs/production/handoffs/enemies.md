# Hand-offs from enemies and bosses

## To Logic

New config: `src/shared/Config/Enemies.luau`, `Bosses.luau`, `Waves.luau`. Please switch combat over to it.

1. **`CombatConfig.Enemies` and the kinds in `CombatService.startWave`:** replace `Slime`, `Bat` and `SlimeKing` with ids from `Waves.mobsFor(world, wave, count, math.random)` and `Waves.bossFor(world, wave, tutorial)`.
2. **Stats:** `Enemies.statsOf(id)` and `Bosses.statsOf(id)` give `hp`, `damage` and `reward`. They multiply the per-wave curve exactly as `CombatConfig.Enemies[kind]` does today. `attackInterval` and `walkTime` are now per enemy, not global.
3. **The curve:** health keeps growing across worlds (design doc 17.2), so feed the curve `(world - 1) * 50 + wave`. `mobsFor` and `bossFor` take the wave inside the world.
4. **New behaviour, in this order:** `target` (casters hit the rear-most dragon), boss `skills` with a banner, `enrageBelow`, `timeLimit`, then `effect`. Everything still works if a field is ignored for now.
5. **Drops:** roll `EGG_CHANCE` and `GEAR_CHANCE` per kill, then `Waves.pickRarity(world, math.random())`. For bosses, roll `Waves.BossDrops[tier]` with its minimum rarity. The Codex must show `Waves.oddsFor`, so the odds on screen are the ones rolled.
6. **Sprites:** the `sprite` field is the file name. Mobs are 128 px, the same scale as the dragons. Elites are 192 px, world and secret bosses 256 px. All face left. Read `Enemies.FRAME_SIZE` and `Bosses.statsOf(id).frameSize`. `flying` ones need a hover offset.
7. **Balance check (rough simulation, not Studio):** with player levels only, the current 4 dragons beat the bosses at waves 10, 15, 20 and 30, slow down hard around wave 30 to 40, and can't beat the world 1 boss. With gear and Gold levels adding about 2x power every 12 waves, they reach and beat it without a single loss. So world 1 needs something in between, and the first 15 waves take only about 2 minutes, which is much faster than the plan's 20.

## To Dragon design

- Each secret boss is a lost ancient dragon, and its fragments hatch into the Secret dragon of the same name: Goldenroot, Borealyx, Vulkarra, Thalassor, Prismara, Voltharion, Lumenara, Oblivyx. Please use these 8 as the launch Secret dragons, or tell me your names and I'll rename the bosses.
- When the art is uploaded, the entries go in `src/shared/SpriteSheets.luau`, which you own.
