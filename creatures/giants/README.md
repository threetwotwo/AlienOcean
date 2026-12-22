# Giants: light big swimmers for the game (0.1.0)
`python3 creatures/giants/giants.py engine/godot/assets/creatures [humpback|manta]` (numpy, scipy, Pillow) writes three detail levels a species.

| | near | from | middle | from | far | moving hulls |
|---|---|---|---|---|---|---|
| Humpback, 14 m | 18,672 triangles | 30 m | 4,228 | 75 m | 920 | 13 |
| Manta, 6.6 m wide | 12,920 triangles | 18 m | 3,330 | 45 m | 918 | 9 |

- One formula per animal gives every level, the colour and the fine relief, so nothing is thinned out and nothing pops.
- In the game: `GiantSwimmer` (engine/godot/fish/giant_swimmer.gd) sits on the blockout rider. Path, speed, swim law and grab slots are the stand-in's; the skin
  (fish/giant.gdshader) and the hulls follow the same law. One material, one draw call an animal.
- Check: `godot --headless --path engine/godot --script res://tests/test_giant.gd`. Picture: `tools/giant_shot.gd`.
- Made to be seen from about 8 m and further. Not in it: an eye that moves, a mouth that opens, barnacles as shapes, a rider's contact with the true skin
  (`surface()` still reads the stand-in's plates).
- A new giant is a new set of formulas here and a swim profile in blockout/blockout_species.gd. Bony fish belong to creatures/maker, never here.
- Joins (0.1.1): the whale's tail stock ends flat and thin inside the flukes and the flukes start with a fillet, so there is no stub; the manta's horns start inside the head and its
  tail rises out of the back. Move a root outward and the step comes back.
