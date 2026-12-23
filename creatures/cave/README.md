# Cave life: the cave's own animals for the game (0.2.0)
`python3 creatures/cave/cave_life.py engine/godot/assets/creatures [coelacanth|lantern_sponge]` (numpy, scipy, Pillow) writes three detail levels a species.

| | near | from | middle | from | far | moving hulls |
|---|---|---|---|---|---|---|
| Coelacanth, 1.9 m | 13,672 triangles | 7 m | 3,064 | 18 m | 682 | 12 |
| Lantern sponge, 60 cm, three shapes | 9,956 | 2.6 m | 1,456 | 9 m | 264 | 2 (still) |

## Coelacanth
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

## Lantern sponge
- Our own species (project files papers/sessile/lantern_sponge): a vase of glass threads that carries the day's light down to the algae inside it, and glows gold.
- Near, the threads are real geometry round a soft body of light. Further off it is one skin, and `look/lantern_sponge.gdshader` draws the same threads on it by the same rule.
- In the game: `LanternSponges` (engine/godot/adapters/godot/lantern_sponges.gd): `add()` each one, `grove()` once per group for its one lamp, `tick(dt)`. Set `daylight`: it fills in the
  morning, glows on after dusk (0.6 of its light ten minutes later) and keeps a fifth through the night.
- The glow is in exposed units (0.18 = middle grey), as a fish's light organ is, and the lamp follows the same exposure: it gives what the body you see
  would give (LUMENS, worked out from its brightness and its size).
- Check: `res://tests/test_lantern_sponges.gd` (planted fault: `-- --fault winding`). Picture: `tools/cave_shot.gd` with SP=lantern.
- Not in it: the pair of shrimp that lives sealed inside, dimming when silt rises.
