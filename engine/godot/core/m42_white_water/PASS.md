# White water: a storm whose waves break by rule

Waves, breaking, foam and spray at the surface as one chain of cause and effect: the waves gather the water, where they gather too much a crest breaks, what breaks leaves foam, what the wind tears off is spray.
Gary, 29 Dec 2026: "Maybe just look at sea of thieves for a fresh perspective." "Focus on the physics / math first. Color grading/mood later." "Looking better so far." "Grown or not, whichever looks best. Maybe hybrid"

Prior work: the foam and spray of PR 899 and 945 (look/sea_foam_lace, sea_spray.gd: patterns pinned to the sheet, white painted where a number said so; both stay for the everyday sea), the computed breakers of 29 Dec morning
(tools/white_water/flip.cpp; kept for splashes and bows, not for the storm), GodotOceanWaves and Crest (MIT; foam as one blurred mask with a texture, the same idea as Sea of Thieves; nothing taken over).
Sources and numbers: project files plans/whitewater/NOTES.md, first chapter.

| part | what | where |
|---|---|---|
| waves | since 29 Dec 20:00 Bangkok the Unreal tank's own storm (SeaSpectrum.tank_storm; Gary: "Does not look like water. I preferred unreal era storm water. At least its shape. FFT waves."): every length from 400 m to a hand in its measured share, 9.0 m high at force 10 as the WMO table says, crests a third sharper. A net four times as fine (WhiteWater.finer, AO_STORM_NET=1 = as before). The push sideways of the long waves is held under a limit, that of the short ones is a fixed part (SEA_PUSH) | core/world/sea_spectrum.gd, look/sea_waves |
| breaking | on the foam map, once a picture: where the squeeze of the water passes its bar a roller is born, runs with the crest, leaves foam that fades with 4.2 s | look/sea_white.glsl |
| foam | the map says how much, a tile says where. Since 29 Dec 17:30 Bangkok the tile is cloud (Gary: "Soft cloudy wisps. Can you use cloud work?"): the sky's own cloud laws baked flat; it gathers where the water draws together, on every sharp ridge, and is cream in the sun | look/foam_cloud, look/sea_foam_shade (WHITE_VEIL), tools/white_water/foam_cloud.py; AO_FOAM_TILE=foam_mix or foam_paint (the older ones), AO_FOAM_VEIL=0 |
| spray | 65,536 parcels of mist, drops and lumps, thrown where the roller runs and by whatever breaks the surface (SeaTouch's rows; three kinds: a ship's, an animal's, a swimmer's), carried by the wind's own profile, torn by the air, dying at the water or after mist_s | look/spray_parcels.*, adapters/godot/spray_parcels.gd |
| a hull | what a ship shoves aside leaves it as ONE joined sheet along its waterline (Gary, 29 Dec 16:54Z: "the sprays especially the ones in direct contact is still rough. Like ai coded. More natural. Use real life or film refs?"; photographs: plans/whitewater/refs/real_ships). Its form is read off any mesh; how hard it pushes into the water there and then says how high it goes; the sheet tears to strings, drops and mist, whitens the sea where it falls; water that stood over the deck pours off again | adapters/godot/hull_wave.gd, look/hull_wave.glsl, look/hull_wave.gdshader, tests/test_hull_wave.gd |
| the sun on it | a soft shine on the wave, small sparks on its ripples | look/sea_top (WHITE_VEIL) |
| the seas before it | breaking_storm and fair_gale put 60 to 64 % of their height into one octave of lengths and nothing over 100 m: folds in a cloth, not a sea (tests/test_storm_waves.gd measures it). Kept for comparison in tools/storm_lab.gd, worn by no place | core/world/sea_spectrum.gd |

On only for a sea with "breakers": true: SeaSurface.take(sea) puts the storm's programs, net and spray on with such a sea and takes them off with any other (tests/test_storm_dress.gd). WorldRoot.sea_params gives it to a mood with "open_sea" (storm, storm_break) over more than 60 m of water.

## Pass numbers
| check | limit | 29 Dec, 17:00 Bangkok |
|---|---|---|
| white share of the sea at 26 m/s (Monahan: 26 %) | 20 to 32 % | 23.6 % |
| breaking at any moment | 1 to 6 % | 4.1 % |
| speed of the breaking water, mean | 4 to 8 m/s | 5.2 |
| share of water under foam where the map says .20 / .50 / .85 (lab/cover_of_tile.py) | within .05 | .23 / .52 / .86 |
| the sheet folded over | under .1 % | .04 % (8 places) |
| film, 168 pictures: biggest step between neighbours' change | under 2 | .66 |
| calm sea's program | 5,604, unchanged | 5,604 |
| storm sea's program from above / below (calm: 5,604 / 7,448) | to be agreed with the speed thread | 29 Dec, 22:45: 7,471 (no spills) / 8,603 (11:6 spills); the spray 418 |
| the net in a storm | to be agreed | 665,000 corners (calm sea 50,000): the part to watch on the Mac |
| white share by wind (Monahan 1980: 9, 27, 44 % at force 8, 10, 11) | within a half | force 10: 20 %, force 11: 36 % |
| the dress goes on and off (tests/test_storm_dress.gd) | pass | pass: programs, net and spray as before a storm, a second storm builds nothing |
| under a closed sky | water steel, foam and mist white (sf_clear) | seen beside today's storm, 22:45 |
| tests: sea_programs, fft_sea, foam_life, shader_numbers, sea_cull, far_sea, horizon_row, mood_under | pass | pass |
| storm waves: height within 20 % of the WMO table, no octave over .60 of it, long, middle and short waves all there (tests/test_storm_waves.gd) | pass | pass, 29 Dec 20:55: 5.6, 7.1, 9.0, 11.6 m at force 8 to 11 |
| a hull (tests/test_hull_wave.gd): lying still it throws nothing; let down at 4 and 8 m/s the water goes higher each time; neighbours in the sheet under 1 m apart (the middle one); under 2 % of it inside the hull | pass | 30 Dec, 03:52: pass (01:48: 0.00 m3; 4.6 and 10.3 m; .86 m; .04 %) |
| a hull's program on the Mac's compiler | to be agreed | 869 a pixel (up to five skins deep), 793 a corner, 147,000 corners, only while a ship is there |
| a ship's wake (tests/test_wake_water.gd): white from side to side behind her; as wide as a frigate's in a photograph from above (1.65 times her width right behind her, 2 to 2.1 one to two lengths back: plans/whitewater/refs/real_ships/20); then it opens to a net with clear holes; lying still she leaves nothing; gone with her | pass | 30 Dec, 08:56: pass (white over her whole width behind her; 73, 65, 49, 1 % of the trail white and 1.7, 2.0, 1.9, 2.0 times her width at 3, 40, 90, 140 m) |
| the storm sea's program from above while a ship is there | to be agreed | 8,848 (without a ship 7,471 as before; the calm sea 5,604 as before: the wake is only in the storm's program) |
| time on the Mac | to be agreed | NOT MEASURED |

## What Gary would notice first
A carpet of white with hard rims; foam that slides or flickers; grey slits; black specks; spray as cotton balls or rows of dots; all patches of one size; a crest that is a line of teeth. Each was seen, and has its cause written at its place in the code.

## Open
The test of the splash (tests/test_splash.gd SP10, her dive under 400 us in its dearest tick) sits on its limit on this machine: 385 to 440 with this work, 385 to 396 with the game's own file (30 Dec).
A ship's bow wave is made this way (HullWave, so far on the grey test ship only: the game has no ship at the surface yet); its stern wash is not. The girl's, the animals' and Atlas's splashes can be (AO_SPLASH_CLOUD=1), but stay as approved (PR 893) until Gary has seen both side by side.
The calm sea's mirror has the same slip that made the storm's black specks: straight down it ends in nought instead of 2 % (look/sea_top, the line of R). To be mended with a before and after.
