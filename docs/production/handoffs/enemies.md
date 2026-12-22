# Hand-offs from enemies and bosses

## To Logic

New config: `src/shared/Config/Enemies.luau`, `Bosses.luau`, `Waves.luau`. Please switch combat over to it.

1. **`CombatConfig.Enemies` and the kinds in `CombatService.startWave`:** replace `Slime`, `Bat` and `SlimeKing` with ids from `Waves.mobsFor(world, wave, count, math.random)` and `Waves.bossFor(world, wave, tutorial)`.
2. **Stats:** `Enemies.statsOf(id)` and `Bosses.statsOf(id)` give `hp`, `damage` and `reward`. They multiply the per-wave curve exactly as `CombatConfig.Enemies[kind]` does today. `attackInterval` and `walkTime` are now per enemy, not global.
3. **The curve:** health keeps growing across worlds (design doc 17.2), so feed the curve `(world - 1) * 50 + wave`. `mobsFor` and `bossFor` take the wave inside the world.
4. **New behaviour, in this order:** `target` (casters hit the rear-most dragon), boss `skills` with a banner, `enrageBelow`, `timeLimit`, then `effect`. Everything still works if a field is ignored for now.
5. **Drops:** roll `Waves.eggChance(world)` and `Waves.gearChance(world)` per kill, then `Waves.pickRarity(world, math.random())`. For bosses, roll `Waves.BossDrops[tier]` with its minimum rarity. The Codex must show both chances for the player's world and `Waves.oddsFor`, so the odds on screen are the ones rolled.
6. **Sprites:** the `sprite` field is the file name. Mobs are 128 px, the same scale as the dragons. Every boss is 256 px. All face left. Read `Enemies.FRAME_SIZE` and `Bosses.statsOf(id).frameSize`. `flying` ones need a hover offset.
7. **Balance check (rough simulation, not Studio):** with player levels only, the current 4 dragons beat the bosses at waves 10, 15, 20 and 30, slow down hard around wave 30 to 40, and can't beat the world 1 boss. With gear and Gold levels adding about 2x power every 12 waves, they reach and beat it without a single loss. So world 1 needs something in between, and the first 15 waves take only about 2 minutes, which is much faster than the plan's 20.

## To Logic: attack effects

`src/client/EffectPlayer.luau` plays every projectile, hit burst, ultimate and boss special from `src/shared/Config/Effects.luau`. Please call it from `CombatView`. It works before the art is uploaded: missing pictures show as soft glowing shapes in the element's colour.

1. **Create one player** after `stage`, `flash` and `shake` exist:
   ```lua
   local effects = EffectPlayer.new({
   	parent = stage, groundY = GROUND_Y,
   	behindZ = 2, frontZ = 13, -- fighters sit at 5 to 9, damage text at 15
   	flash = function(color, strength) ... end, -- screenFlash, starting at transparency 1 - strength
   	shake = shake,
   	speed = function() return currentSpeed end, -- from the Controls event, 0 while paused
   })
   ```
2. **`Hit`:** replace `projectile(...)` with `effects:shot(element, from, to, data.crit, onHit)`. `element` is the dragon's, from `Dragons.List`. `from` and `to` are `{ x, y }`, the fighters' centres as shares of the screen. The burst plays by itself.
3. **`Ultimate`:** keep the banner and lunge where they are. Drop `screenFlash` and `shake`, because the recipe does both. Call `effects:ultimate(element, data.target, { caster, targets, squad }, onImpact)` and move the HP bars, numbers, heals and shields into `onImpact`.
4. **`BossSkill`:** the same with `effects:bossSkill(boss.element, boss.tier, data.target, { caster, targets, squad }, onImpact)`, where `targets` are the dragons hit.
5. **Deaths wait for the impact.** `EnemyDied` arrives in the same moment as the `Ultimate` that caused it, and today it waits a fixed 0.2 s. An ultimate lands after 0.15 to 0.9 s, so hold `EnemyDied` for those enemies until `onImpact` has run. `onImpact` always runs, also after `clear()`.
6. **`WaveRestart`:** call `effects:clear()`.
7. **Mob attacks (`DragonHit`):** `effects:burst(mobElement, dragonCentre)`. Casters look best with `effects:shot`.

The recipes scale with game speed. Only one full-screen ultimate plays every 4 seconds (`Effects.FULL_GAP`), and the ones in between get a short version, because a full squad fires about every 1.5 seconds.

## To Logic and GUI: world mechanics and line-ups

Everything here already plays through the existing fight code. What is left to add:

1. **GUI, optional:** `Waves.Mechanics[world]` has a `name` and a one-line `hint` for the world map and the first visit to a world.
2. **Logic, optional:** send `Waves.lineupName(world, wave)` in `WaveStart` so the wave banner can say "WAVE 27: Shield Wall". It is nil on boss waves and in a world's first ten waves.
3. **Logic:** keep reading mob numbers through `Enemies.statsOf(id)`. Some mobs now differ from their role row (`change` on the mob).
4. **Boss skills** now set `start` and `windUp`. Both need the enemy effects branch (PR 65). Without it, bosses use the plain cooldowns.

## To Logic: health bars that don't merge (BUG-044)

In `CombatView.client.luau`, `spawnEnemy`. Mobs stand `ENEMY_GAP` (0.065 of the screen) apart, but the bar is 0.9 of a frame that is much wider, so bars overlap. They also float, because every picture uses the same `IMAGE_TOP_PAD`. `Enemies.topOf(sprite)` now gives the real empty space for all 57 enemies.

1. `local topPad = if sheet then Enemies.topOf(info.sprite) else 0` (require `Config/Enemies`). Damage numbers follow by themselves, because `view.size` uses `topPad`.
2. The bar, narrower than the gap for mobs, with a dark edge, just above the head:
   ```lua
   local barBack = make("Frame", {
   	AnchorPoint = Vector2.new(0.5, 1),
   	Position = UDim2.new(0.5, 0, topPad, 0),
   	Size = if isBoss then UDim2.new(0.6, 0, 0, 7) else UDim2.fromOffset(math.floor(stage.AbsoluteSize.X * ENEMY_GAP * 0.8), 7),
   	BackgroundColor3 = Color3.fromRGB(24, 20, 37),
   	BorderSizePixel = 0,
   	ZIndex = 2,
   }, frame)
   local hpBar = make("Frame", { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 1, -2), BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 2 }, barBack)
   ```
   For `topPad` below 0.05 (some bosses fill their frame), use `math.max(topPad, 0.05)` so the frame doesn't clip the bar.
3. The three places that set `view.bar.Size` need the same edge: `UDim2.new(data.hp / data.maxHp, -2 * data.hp / data.maxHp, 1, -2)`.

## To Logic: secret bosses and Boss Rush (BUG-053, BUG-054)

In `CombatService`, `startWave`. The rules and numbers are in `Waves.luau`, so two lines change:

1. Boss Rush: `curve = Waves.rushCurve(bossId, special.index, #special.list, data.bestWave or 1)`
2. Secret boss: `curve = Waves.secretCurve(bossId)` (no longer the player's own wave)

Health, damage and rewards all follow `state.curve` already. Rush gold and XP therefore grow with the player's best wave. The Secret tier in `Bosses.luau` is already lowered to 18 x health and 2 x damage.

## To Testing

The 27 effect pictures are uploaded and their ids are in `Effects.luau`. Please check how the timing, 2x speed and phone size look in play.

## To Dragon design

- Each secret boss is a lost ancient dragon, and its fragments hatch into the Secret dragon of the same name: Goldenroot, Borealyx, Vulkarra, Thalassor, Prismara, Voltharion, Lumenara, Oblivyx. Please use these 8 as the launch Secret dragons, or tell me your names and I'll rename the bosses.
- When the art is uploaded, the entries go in `src/shared/SpriteSheets.luau`, which you own.
