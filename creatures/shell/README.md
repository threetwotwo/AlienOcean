# Animals in a jointed shell

One kit, two makers, one record a species. From a record to a skinned body in three detail levels: 15 to 35 s.

| file | what it is |
|---|---|
| `kit.py` | what both share: closed surfaces from formulas, one picture for all pieces, clear bodies, shade, solids, the glb |
| `shrimp.py` | every shrimp: `shrimp.py lysmata_amboinensis OUT`, `shrimp.py hymenocera_picta OUT` |
| `crab.py` | every crab: `crab.py lybia_tessellata OUT` |
| `records/<id>.json` | a species: its outline read off one sharp photograph, sources, and what is only estimated |
| `coats.py` | one function a species: marks, layers, relief |
| `clay.py` | a grey look in seconds, and the outline drawn over the photograph (`--over`, `--from front`) |

In the game: `engine/godot/fish/shell_animal.gd` (feet that stand, legs that reach) and one small script a species: `cleaner_shrimp.gd`, `harlequin_shrimp.gd`, `boxer_crab.gd`.

## A new species, in this order
1. One sharp photograph from the side (a crab: from the front, and one from above). Read the outline in its pixels into a record.
2. `--shape`, then `clay.py --over`: lay the grey body over the photograph and move the record until the outlines meet. No coat before that.
3. The coat, read off the same photographs in layers.
4. `engine/godot/tools/shell_shot.gd` for pictures and films (a crab walks with `WALK=side`), `tools/shell_in_place.gd` in a real place's light (`--scan` finds where it can stand).
5. `engine/godot/tests/test_shell_animals.gd`: add a row.

## Sea star (star.py)
`python3 star.py fromia_monilis OUT` (15 s), then copy OUT/body*.glb to engine/godot/assets/creatures/sea_star/ and import. 12 cm, on its back, food for the harlequin pair: fish/sea_star.gd, arm(1..5) = where a shrimp eats. Measures are estimates, no photo traced.
