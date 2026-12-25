# Dragon sprites

One static sprite per dragon. Animation is done in-engine with tweens (idle bob, squash and stretch on attack, white flash and knockback on hit), not with frame sheets.

| Rule | Value |
|---|---|
| Frame | 128 x 128 px PNG, transparent background |
| Pose | Side view, facing right, feet on the bottom row |
| Colours | At most 32 |
| Display | Draw at a whole-number scale with `ResampleMode = Pixelated` |

Source: Gemini-model images (1024 px), read back at one colour per art-grid cell, magenta removed, palette cut to 32. Each sprite has a white `_flash` silhouette for the hit flash. Roster and looks: `docs/design/dragons/world1-roster.md`.

| File | Dragon | Size of dragon |
|---|---|---|
| `dragon_ember.png` | Emberling (Fire starter) | 98 x 99 px |
| `dragon_frostnip.png` | Frostnip (Frost starter) | 84 x 85 px |
| `dragon_sproutwing.png` | Sproutwing (Nature starter) | 82 x 80 px |
| `dragon_mossling.png` | Mossling (Common, Nature) | 91 x 69 px |
| `dragon_cinderpup.png` | Cinderpup (Common, Fire) | 84 x 81 px |
| `dragon_clovertail.png` | Clovertail (Uncommon, Nature) | 86 x 82 px |
| `dragon_hearthscale.png` | Hearthscale (Uncommon, Fire) | 93 x 79 px |
| `dragon_bramblefang.png` | Bramblefang (Rare, Nature) | 94 x 82 px |
| `dragon_sunpetal.png` | Sunpetal (Epic, Nature) | 121 x 107 px |
| `dragon_blazehorn.png` | Blazehorn (Legendary, Fire), 192 frame | 192 x 188 px |
| `dragon_pyrecrest.png` | Pyrecrest (Mythic, Fire), 192 frame | 178 x 185 px |
| `dragon_goldenroot.png` | Goldenroot (Secret, Nature), 192 frame | 181 x 174 px |
| `dragon_snowpuff.png` | Snowpuff (Common, Frost) | 92 x 89 px |
| `dragon_shardling.png` | Shardling (Common, Frost) | 96 x 83 px |
| `dragon_glimmerfrost.png` | Glimmerfrost (Uncommon, Frost) | 87 x 84 px |
| `dragon_pinebrace.png` | Pinebrace (Uncommon, Nature) | 88 x 75 px |
| `dragon_rimeclaw.png` | Rimeclaw (Rare, Frost) | 92 x 82 px |
| `dragon_crystalmane.png` | Crystalmane (Epic, Frost) | 111 x 106 px |
| `dragon_glaciarch.png` | Glaciarch (Legendary, Frost), 192 frame | 129 x 167 px |
| `dragon_tempestfang.png` | Tempestfang (Mythic, Storm), 192 frame | 179 x 158 px |
| `dragon_borealyx.png` | Borealyx (Secret, Frost), 192 frame | 163 x 158 px |
| `dragon_sootling.png` | Sootling (Common, Fire) | 77 x 77 px |
| `dragon_rivetpup.png` | Rivetpup (Common, Fire) | 81 x 89 px |
| `dragon_gloomwick.png` | Gloomwick (Uncommon, Shadow) | 72 x 72 px |
| `dragon_hexhorn.png` | Hexhorn (Uncommon, Shadow) | 88 x 74 px |
| `dragon_forgeling.png` | Forgeling (Rare, Fire) | 91 x 91 px |
| `dragon_obsidrake.png` | Obsidrake (Epic, Shadow) | 123 x 99 px |
| `dragon_crucibrax.png` | Crucibrax (Legendary, Fire), 192 frame | 185 x 156 px |
| `dragon_umbravex.png` | Umbravex (Mythic, Shadow), 192 frame | 182 x 174 px |
| `dragon_vulkarra.png` | Vulkarra (Secret, Fire), 192 frame | 170 x 182 px |
| `dragon_foamfin.png` | Foamfin (Common, Frost) | 71 x 74 px |
| `dragon_clamcub.png` | Clamcub (Common, Frost) | 85 x 80 px |
| `dragon_sparkeel.png` | Sparkeel (Uncommon, Storm) | 96 x 60 px |
| `dragon_coralhorn.png` | Coralhorn (Uncommon, Frost) | 103 x 80 px |
| `dragon_pearlwhisk.png` | Pearlwhisk (Rare, Frost) | 86 x 99 px |
| `dragon_tidelash.png` | Tidelash (Epic, Storm) | 119 x 107 px |
| `dragon_reefwarden.png` | Reefwarden (Legendary, Frost), 192 frame | 187 x 139 px |
| `dragon_maelstryx.png` | Maelstryx (Mythic, Storm), 192 frame | 172 x 182 px |
| `dragon_thalassor.png` | Thalassor (Secret, Storm), 192 frame | 182 x 110 px |
| `dragon_mosspip.png` | Mosspip (Common, Nature) | 85 x 101 px |
| `dragon_glintkit.png` | Glintkit (Common, Light) | 97 x 80 px |
| `dragon_dewwing.png` | Dewwing (Uncommon, Nature) | 97 x 85 px |
| `dragon_bloomhorn.png` | Bloomhorn (Uncommon, Nature) | 99 x 87 px |
| `dragon_lumiwing.png` | Lumiwing (Rare, Light) | 90 x 89 px |
| `dragon_prismoth.png` | Prismoth (Epic, Light) | 116 x 97 px |
| `dragon_elderbark.png` | Elderbark (Legendary, Nature), 192 frame | 191 x 187 px |
| `dragon_aurelith.png` | Aurelith (Mythic, Light), 192 frame | 182 x 174 px |
| `dragon_prismara.png` | Prismara (Secret, Light), 192 frame | 183 x 175 px |
| `dragon_zapling.png` | Zapling (Common, Storm) | 88 x 82 px |
| `dragon_puffcloud.png` | Puffcloud (Common, Storm) | 103 x 103 px |
| `dragon_gustlet.png` | Gustlet (Uncommon, Storm) | 79 x 103 px |
| `dragon_rockvolt.png` | Rockvolt (Uncommon, Storm) | 87 x 78 px |
| `dragon_stormpaw.png` | Stormpaw (Rare, Storm) | 85 x 83 px |
| `dragon_galeharrow.png` | Galeharrow (Epic, Storm) | 119 x 111 px |
| `dragon_spirecrag.png` | Spirecrag (Legendary, Storm), 192 frame | 187 x 184 px |
| `dragon_cyclorax.png` | Cyclorax (Mythic, Storm), 192 frame | 155 x 174 px |
| `dragon_voltharion.png` | Voltharion (Secret, Storm), 192 frame | 184 x 165 px |
| `dragon_halopup.png` | Halopup (Common, Light) | 77 x 89 px |
| `dragon_featherkin.png` | Featherkin (Common, Light) | 62 x 82 px |
| `dragon_chimeling.png` | Chimeling (Uncommon, Light) | 80 x 77 px |
| `dragon_sunspark.png` | Sunspark (Uncommon, Light) | 91 x 89 px |
| `dragon_dawnfeather.png` | Dawnfeather (Rare, Light) | 94 x 92 px |
| `dragon_pegasyr.png` | Pegasyr (Epic, Light) | 115 x 104 px |
| `dragon_solmane.png` | Solmane (Legendary, Light), 192 frame | 182 x 171 px |
| `dragon_empyrix.png` | Empyrix (Mythic, Light), 192 frame | 166 x 180 px |
| `dragon_lumenara.png` | Lumenara (Secret, Light), 192 frame | 181 x 154 px |
| `dragon_gloomlet.png` | Gloomlet (Common, Shadow) | 97 x 93 px |
| `dragon_shellbit.png` | Shellbit (Common, Shadow) | 84 x 101 px |
| `dragon_wispling.png` | Wispling (Uncommon, Shadow) | 85 x 85 px |
| `dragon_riftpup.png` | Riftpup (Uncommon, Shadow) | 104 x 79 px |
| `dragon_starveil.png` | Starveil (Rare, Shadow) | 104 x 97 px |
| `dragon_nullhound.png` | Nullhound (Epic, Shadow) | 126 x 75 px |
| `dragon_eclipsarch.png` | Eclipsarch (Legendary, Shadow), 192 frame | 181 x 166 px |
| `dragon_constellith.png` | Constellith (Mythic, Shadow), 192 frame | 185 x 162 px |
| `dragon_oblivyx.png` | Oblivyx (Secret, Shadow), 192 frame | 182 x 153 px |
| `dragon_sugarmaw_baby.png` | Sugarmaw baby (winter event, Mythic, Frost) | 102 x 93 px |
| `dragon_sugarmaw_young.png` | Sugarmaw young, 192 frame | 121 x 104 px |
| `dragon_sugarmaw.png` | Sugarmaw adult (winter event, Mythic, Frost), 192 frame | 162 x 132 px |
| `dragon_sugarmawmint.png` | Mint Sugarmaw (Mythic, Frost), 192 frame | 162 x 132 px |
| `dragon_sugarmawcinnamon.png` | Cinnamon Sugarmaw (Mythic, Fire), 192 frame | 162 x 132 px |
| `dragon_sugarmawlicorice.png` | Licorice Sugarmaw (Mythic, Shadow), 192 frame | 162 x 132 px |
| `dragon_gingerscale.png` | Gingerscale (winter event, Epic, Fire) | 122 x 95 px |
| `dragon_hollyhorn.png` | Hollyhorn (winter event, Legendary, Nature), 192 frame | 171 x 176 px |

Epic and up also have `dragon_<id>_aura.png`, a glow ring in the rarity colour, same frame size (see `docs/design/dragons/rarity-visuals.md`).
