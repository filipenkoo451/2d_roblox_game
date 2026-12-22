# Music and sound

The list is `src/shared/Config/Sounds.luau`, the player is `src/client/SoundPlayer.luau`. How to call it: `docs/production/handoffs/maps.md`. Check the list with `lune run docs/design/sound/sound-check`.

## Where the audio comes from

Everything is from the audio section of Roblox's Creator Store, uploaded by **APMOfficial** (music) and **ProSoundEffects** (effects). Roblox's [audio docs](https://create.roblox.com/docs/audio/assets) describe that audio as free to use. We use the ids and upload nothing. Uploads by other users are off limits, because many are ripped from games or anime.

**Checked in Studio on 2026-12-22:** all 56 files load. **Not checked yet:** nobody has listened to them in the game. They were picked by title, description and measurements (loudness, length, how the sound rises and falls), and each file loaded in the Creator Store. Ids that loaded in Studio go into `Sounds.Confirmed`.

## Music

| Where | Track |
|---|---|
| Greenvale Meadows | Irish Adventure |
| Frostfang Peaks | Enchantress |
| Emberforge Hell | Beast Rider (No Choir) |
| Tidecrown Depths | Mystic Corridor (No Choir), starts very quietly |
| Crystal Fae Woods | Mischievous Creature |
| Storm Spires | Mythic Mountain |
| Skyhaven Heaven | Triumphant Light |
| The Void Rift | Ghastly Unknown |
| Elite and tutorial bosses | The Fight |
| World bosses | Army of Darkness |
| Secret bosses | Fight the Death |
| Boss Rush | Battle Hero (chiptune, so it feels like its own mode) |

Tracks fade into each other. The world's track carries on where it stopped after a boss, so players don't hear the same opening every ten waves.

## Effects

- **Small jingles** (level-up, wave cleared, egg drop, squad fainted) are one bell played at different speeds. That keeps them in one key and one style.
- **Hatches** stack up. Common is a crack and one note. Every rarity adds something: more notes, a rise before the reveal, a bigger burst, thunder. Secret ends with a dragon's roar and a fanfare. The check fails if a rarer hatch is ever smaller than a more common one.
- **Ultimates** have one sound per element. Nature and Shadow are built from pitched whooshes and hits, because the library search had nothing better.
- **Big moments** turn the music down for a few seconds.

## Volume

Each file has a measured loudness, and each use has a level in dB, so swapping a file keeps the volume. Music sits at -28.5. Sounds that repeat all the time (hits, coins, taps) sit close to it at -28 or -29, and rare moments go up to -15. To change how loud something is, change its `level`.
