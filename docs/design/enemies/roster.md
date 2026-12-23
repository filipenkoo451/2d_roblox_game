# Enemies and bosses: the roster

The numbers live in `src/shared/Config/Enemies.luau`, `Bosses.luau` and `Waves.luau`. This page is the design: who lives where and what they look like. All names and designs are our own.

## How it works

- Every world has 4 mobs, one per role, plus an elite, a world boss and a secret boss.
- **Grunt:** the plain one. **Swift:** weak but fast. **Brute:** slow, tough, hits hard, from wave 6. **Caster:** fragile, hits the rear-most dragon, from wave 11, and from world 2 on it adds a debuff.
- **Line-ups:** normal waves are fixed, not random. Waves 1 to 9 of each block of ten are nine named line-ups per world (`Waves.Lineups`), so a wave number always means the same fight.
- **Elite** at waves 10, 20, 30 and 40. **World boss** at wave 50. **Secret boss** has a 0.1% chance to appear after any wave past 40.
- **Secret bosses** always fight at the strength of their own world's wave 41, tuned so a squad that has just reached wave 50 wins about half the time. In a **Boss Rush** the last boss stands 10 waves below your best wave, each earlier one a wave lower, and none is weaker than in its own world.
- Bosses get faster at low health. If a fight runs past the time limit, their damage doubles every 10 seconds, so a stuck fight always ends.
- The wave 15 tutorial boss of world 1 is **Magpilfer, the Nest Thief**: it stole the egg from the intro, and beating it gives back the Mythic egg.
- The story thread: the void ate the unhatched eggs. World 8's elite is one of those eggs, and its boss, Nihilarch the Egg-Eater, is what drove the dragons away. Each secret boss is a lost ancient dragon, and its fragments hatch into that Secret dragon.

## What makes each world different

| World | Mechanic | What the enemies do | World boss pattern |
|---|---|---|---|
| 1 | Thorn Charge | Thistlehogs charge in ahead of the others | two fists on the front dragon, then the sails hit everyone |
| 2 | Deep Chill | Snowmites and Rime Hexers slow attack speed | mostly quiet, then one big avalanche |
| 3 | Wildfire | hits are smaller, but keep burning | a steady hammer beat on the front dragon, then slag for everyone |
| 4 | Undertow | attacks strike random dragons, and Anchorclaws hit the rear one | small tentacles grab dragons at random, then the whirlpool |
| 5 | Spore Haze | Sporelings and Hexpetals weaken damage | snares the rear dragon, then spores, over and over |
| 6 | Quickstorm | fast, small hits, and Rodcallers stun | quick lightning on random dragons, then the sky falls |
| 7 | Judgement | few blows, each one huge | one huge verdict on the front dragon |
| 8 | Spreading Void | every attack hits the whole squad | eats the squad from the back, then ends the nest |

**Balance rule:** each world's nine line-ups together hold the same share of each role as the old random mix (within one mob), so health and rewards per hour stay the same. Difficulty was checked by playing the real server code: the level a squad needs in each world stayed within about half a level of the old random waves. A squad that is stuck at an elite farms the ninth line-up, so that row sets the pace of the whole world.

## World 1: Greenvale Meadows

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Dewblob | Grunt | Nature | Dew Bounce | leaf-green dew slime with a seedling on its head |
| Gustmoth | Swift, flying | Nature | Wing Dust | fat cream moth with green and gold eye-marked wings |
| Thistlehog | Brute | Nature | Thorn Roll | stocky hedgehog with thistle-flower spines |
| Strawjack | Caster | Fire | Pitchfork Toss | possessed scarecrow with a stitched grin and ember eyes |
| **Magpilfer**, The Nest Thief | Tutorial boss | Nature | Shiny Grab | giant magpie in a stolen-jewel collar, egg clutched in one claw |
| **Old Millhorn**, Terror of the Hayfields | Elite | Nature | Haystack Charge | giant ram with a fleece of hay bales and curled wooden horns |
| **Grumblemill**, The Walking Windmill | World boss | Nature | Boulder Fist, Reaping Sails | mossy windmill golem, door for a mouth, torn sails on its back |
| **Goldenroot**, The Gilded Wyrm | Secret boss | Nature | Gilded Breath, Statue Slam | golden statue dragon overgrown with roots |

## World 2: Frostfang Peaks

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Snowmite | Grunt | Frost | Icicle Jab | packed-snow critter with icicle claws |
| Sleetwing | Swift, flying | Frost | Hail Dive | small owl with feathers of blue ice |
| Tuskling | Brute | Frost | Tusk Shove | shaggy mammoth calf with ice tusks |
| Rime Hexer | Caster | Frost | Cold Lantern (slow) | hooded frost gremlin carrying a blue lantern |
| **Hoarfang**, The White Hunger | Elite | Frost | Frozen Fangs | huge sabre-toothed wolf with a frozen mane |
| **Peakback**, The Mountain That Woke | World boss | Frost | Icefall, Avalanche | colossal yak-bear carrying a snowy summit on its back |
| **Borealyx**, The Aurora Wyrm | Secret boss | Frost | Aurora Veil, Polar Lance | ghostly ice dragon with aurora ribbons for wings |

## World 3: Emberforge Hell

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Cinder Imp | Grunt | Fire | Coal Punch | small charcoal imp with glowing cracks |
| Chainwisp | Swift, flying | Shadow | Chain Lash | burning iron lantern spirit trailing broken chains |
| Slaghound | Brute | Fire | Molten Bite | hound of black iron plates over molten slag |
| Bellowsmith | Caster | Fire | Bellows Blast (burn) | stout smith in a furnace helmet, aiming a bellows |
| **Anvilgore**, The Living Anvil | Elite | Fire | Hammerfall | bull with an anvil for a head and red-hot hooves |
| **Forgemaster Kragmaul**, Smith of the Pit | World boss | Fire | Tempering Blow, Rain of Slag | four-armed demon smith with a furnace in its belly |
| **Vulkarra**, The Molten Wyrm | Secret boss | Fire | Magma Tide, Obsidian Claw | obsidian dragon with lava pouring between its scales |

## World 4: Tidecrown Depths

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Bubblurk | Grunt | Frost | Bubble Bash | grumpy pufferfish waddling on its fins |
| Shockjelly | Swift, flying | Storm | Static Sting | neon jellyfish crackling with sparks |
| Anchorclaw | Brute | Frost | Anchor Swing | barnacled crab swinging a rusty anchor |
| Pearl Hexer | Caster, flying | Storm | Pearl Beam (weaken) | robed cuttlefish with a glowing pearl staff |
| **Drowned Admiral**, Lord of Lost Ships | Elite | Storm | Broadside | nautilus in a ruined captain's coat, cannon in its shell |
| **Krakthrone**, King Under the Tide | World boss | Storm | Tentacle Crush, Maelstrom | giant octopus fused to a coral throne, wearing a sunken crown |
| **Thalassor**, The Abyss Wyrm | Secret boss | Storm | Pressure Wave, Lure and Snap | deep-sea dragon with lantern lures and torn fins |

## World 5: Crystal Fae Woods

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Sporeling | Grunt | Nature | Cap Bonk | stubby walking mushroom with a glowing cap |
| Glimmerfly | Swift, flying | Light | Prism Dart | dragonfly with stained-glass wings |
| Geode Beetle | Brute | Nature | Crystal Ram | beetle whose cracked shell is an amethyst geode |
| Hexpetal | Caster | Light | Pollen Curse (weaken) | flower-headed trickster with a thorn wand |
| **Antlerveil**, The Glass Stag | Elite | Light | Shatterlight | tall stag with branching crystal antlers and a veil of moss |
| **Mycelith**, Mother of the Glowing Wood | World boss | Nature | Root Snare, Spore Bloom | enormous mushroom matriarch with a crystal-studded cap and root arms |
| **Prismara**, The Crystal Wyrm | Secret boss | Light | Prism Storm, Facet Cut | dragon of clear crystal splitting light into colours |

## World 6: Storm Spires

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Static Puff | Grunt, flying | Storm | Zap | scowling little thundercloud with stubby arms |
| Boltbeak | Swift, flying | Storm | Bolt Dive | hawk with zigzag lightning feathers |
| Ruin Sentinel | Brute, flying | Storm | Pillar Slam | floating carved stone totem with loose stone fists |
| Rodcaller | Caster | Storm | Call Lightning (stun) | lizard monk holding a copper lightning rod |
| **Cyclomane**, The Roaring Wind | Elite | Storm | Thunder Roar | lion whose mane is a spinning tornado |
| **Tempestarch**, The Storm's Own Tower | World boss | Storm | Rod Strike, Sky Collapse | broken spire golem of floating rocks around a lightning core |
| **Voltharion**, The Thunder Wyrm | Secret boss | Storm | Chain Thunder, Skysplitter | long storm dragon with a lightning spine |

## World 7: Skyhaven Heaven

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Chimeling | Grunt | Light | Bell Toll | living golden bell on two little legs |
| Plumedart | Swift, flying | Light | Feather Pierce | arrow-shaped bird of white and gold plumes |
| Marblemane | Brute | Light | Statue Pounce | cracked white marble lion with a gilded mane |
| Choir Mask | Caster, flying | Light | Piercing Hymn (slow) | floating porcelain mask ringed by small wings |
| **Gatewarden**, Keeper of the Golden Gate | Elite | Light | Gate Crash | empty winged golden armour with a gate for a shield |
| **Solthrone**, The Thousand-Winged | World boss | Light | Verdict, Blinding Dawn | golden sun-mask with rings of white wings around it |
| **Lumenara**, The Dawn Wyrm | Secret boss | Light | First Light, Halo Ram | white and gold dragon with a sunrise halo |

## World 8: The Void Rift

| Enemy | Type | Element | Attack | Look |
|---|---|---|---|---|
| Null Whelp | Grunt | Shadow | Void Nip | ink-black hatchling shape with no face, only stars |
| Rift Skitter | Swift | Shadow | Phase Slash | many-legged shard creature slipping out of a crack |
| Starhusk | Brute | Shadow | Hollow Fist | empty bronze armour filled with night sky |
| Nowhere Eye | Caster, flying | Shadow | Unmaking Gaze (weaken) | huge violet eye held in a ring of broken stone |
| **Echo of the Nest**, What Never Hatched | Elite | Shadow | Empty Cry | towering cracked dragon egg with shadow limbs reaching out |
| **Nihilarch**, The Egg-Eater | World boss | Shadow | Devour, End of the Nest | vast starry serpent-maw wearing a crown of broken eggshells |
| **Oblivyx**, The Void Wyrm | Secret boss | Shadow | Erase, Swallow Stars | dragon-shaped hole in space edged with violet fire |

## Art

| Kind | Frame | Faces |
|---|---|---|
| Mob | 128 x 128 px | left |
| Every boss | 256 x 256 px | left |

Mobs use the same frame and the same pixel size as the dragons, so everything on screen has equally big pixels. (The first art guide said 64 px, but at that size the faces and thorns got lost.) One still sprite each, transparent background, feet on the bottom row, at most 32 colours for mobs and 64 for bosses. The game animates them in code. Files are named after the `sprite` field.
