# Cave life: the cave's own animals for the game (0.1.0)
`python3 creatures/cave/cave_life.py engine/godot/assets/creatures [coelacanth]` (numpy, scipy, Pillow) writes three detail levels a species.

| | near | from | middle | from | far | moving hulls |
|---|---|---|---|---|---|---|
| Coelacanth, 1.9 m | 13,672 triangles | 7 m | 3,064 | 18 m | 682 | 12 |

- Built as the giants are (creatures/giants): one formula per part gives every level, the colour and the fine relief. Scales overlap like roof tiles and are laid out by true
  length round the body, so none is stretched over the back.
- Every fin is one closed surface with its own joint. The joints, and which way each fin points and trails, are written into the finest file; skin, hulls and test read the same ones.
- In the game: `Coelacanth` (engine/godot/fish/coelacanth.gd) and `fish/parted.gdshader`. It holds its place, strokes its fins in turn, follows `watch` with its eyes, turns its side
  to it, and stands on its head when `headstand` is set. One material, one draw call.
- The stroke is measured on living ones: 1.9 to 5.8 s a stroke, left and right opposite, chest fin together with the belly fin across, back and anal fin a quarter beat later
  (Fricke and Hissmann 1992, doi 10.1007/bf00004739). How far each fin swings (0.34 to 0.40 rad) is our choice: no number was found.
- Check: `godot --headless --path engine/godot --script res://tests/test_coelacanth.gd` (planted faults: `-- --fault hull`, `-- --fault gait`). Picture: `tools/cave_shot.gd`.
- Not in it: a mouth that opens (it has a hinge inside its skull that no other living animal has), feeding, a path from place to place. When it stands on its head and where it lives
  is for the level and the ecosystem to say (project files plans/cave_life/CAVE_LIFE.md).
