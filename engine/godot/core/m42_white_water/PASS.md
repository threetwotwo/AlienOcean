# White water: a storm whose waves break by rule

Waves, breaking, foam and spray at the surface as one chain of cause and effect: the waves gather the water, where they gather too much a crest breaks, what breaks leaves foam, what the wind tears off is spray.
Gary, 29 Dec 2026: "Maybe just look at sea of thieves for a fresh perspective." "Focus on the physics / math first. Color grading/mood later." "Looking better so far." "Grown or not, whichever looks best. Maybe hybrid"

Prior work: the foam and spray of PR 899 and 945 (look/sea_foam_lace, sea_spray.gd: patterns pinned to the sheet, white painted where a number said so; both stay for the everyday sea), the computed breakers of 29 Dec morning
(tools/white_water/flip.cpp; kept for splashes and bows, not for the storm), GodotOceanWaves and Crest (MIT; foam as one blurred mask with a texture, the same idea as Sea of Thieves; nothing taken over).
Sources and numbers: project files plans/whitewater/NOTES.md, first chapter.

| part | what | where |
|---|---|---|
| waves | the sea's own sum, short and steep; SeaSpectrum.breaking_storm. A net four times as fine (WhiteWater.finer, AO_STORM_NET=1 = as before). The push sideways of the long waves is held under a limit, that of the short ones is a fixed part (SEA_PUSH) | core/world/sea_spectrum.gd, look/sea_waves (SEA_SHORT_WAVES) |
| breaking | on the foam map, once a picture: where the squeeze of the water passes its bar a roller is born, runs with the crest, leaves foam that fades with 4.2 s | look/sea_white.glsl |
| foam | the map says how much, a tile says where: it is cut where just that share lies higher, and is whiter the higher it lies above the cut. The tile: folds grown by stirring, traced with a brush | look/sea_foam_shade (WHITE_VEIL), tools/white_water/foam_mix.py; AO_FOAM_TILE, AO_FOAM_VEIL=0 |
| spray | 65,536 parcels of mist and drops, thrown where the roller runs, carried by the wind's own profile, dying at the water | look/spray_parcels.*, adapters/godot/spray_parcels.gd |

On only for a sea with "breakers": true. No place turns it on yet.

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
| storm sea's program from above / below | to be agreed with the speed thread | 7,756 / 12,185 (90:55 spills) |
| tests: sea_programs, fft_sea, foam_life, shader_numbers, sea_cull, far_sea, horizon_row, mood_under | pass | pass |
| time on the Mac | to be agreed | NOT MEASURED |

## What Gary would notice first
A carpet of white with hard rims; foam that slides or flickers; grey slits; black specks; spray as cotton balls or rows of dots; all patches of one size; a crest that is a line of teeth. Each was seen, and has its cause written at its place in the code.

## Open
Steeper than a real sea on average, on purpose. Colour, light and mood come next. Splashes, wakes, ships' bows and foam round floating things still go their old way (core/m40_splash).
The calm sea's mirror has the same slip that made the storm's black specks: straight down it ends in nought instead of 2 % (look/sea_top, the line of R). To be mended with a before and after.
