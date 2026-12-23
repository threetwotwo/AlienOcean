# Cave life: the cave's own animals for the game (0.3.0)
`python3 creatures/cave/cave_life.py engine/godot/assets/creatures [coelacanth|lantern_sponge|comb_jelly|nautilus]` (numpy, scipy, Pillow) writes three detail levels a species.

| | near | from | middle | from | far | moving hulls |
|---|---|---|---|---|---|---|
| Coelacanth, 1.9 m | 13,672 triangles | 7 m | 3,064 | 18 m | 682 | 12 |
| Lantern sponge, 60 cm, three shapes | 9,956 | 2.6 m | 1,456 | 9 m | 264 | 2 (still) |
| Comb jelly, 18 cm | 4,794 | 1.3 m | 1,206 | 4 m | 304 | 1 |
| Nautilus, 20 cm across the shell | 15,952 | 1.6 m | 2,944 | 5 m | 736 | 18 |

## Coelacanth
- Built as the giants are (creatures/giants): one formula per part gives every level, the colour and the fine relief. Scales overlap like roof tiles and are laid out by true
  length round the body, so none is stretched over the back.
- Every fin is one closed surface with its own joint. The joints, and which way each fin points and trails, are written into the finest file; skin, hulls and test read the same ones.
- What it shares with the nautilus (detail levels, joints, hulls that follow the skin) is `fish/parted_animal.gd`.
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

## Comb jelly
- After Beroe and Bolinopsis: a clear body with eight ribs, a pale gut, eight rows of beating combs. Prior study: project files papers/fauna/comb_jelly_look (8 Nov).
- The rainbow is worked out, not painted (`fish/comb_jelly.gdshader`): a comb is a stack of regular layers of cilia that mirrors one narrow colour, red when the light strikes it straight and
  bluer the more it slants (Welch and others 2006, Phys Rev E 73 041916). It mirrors the water's light all round and every lamp and sun in reach. No light, no rainbow.
- Combs beat 5 times a second, about 23 to a wave, measured on Pleurobrachia (J Exp Biol 183:149). The tilt of a stroke (43 and 54 degrees) and which angle gives red are our choice.
- In the game: `CombJelly` (engine/godot/fish/comb_jelly.gd): home, roam, size, `touch_fn` (as SoftLife's). It drifts one to two centimetres a second with its mouth first. A hand lights it up blue-green
  for a few seconds and it moves off.
- See-through things are drawn after the water's own pass (render_priority 2) and carry the water in front of them themselves, as bubbles do.
- Check: `res://tests/test_comb_jelly.gd` (planted fault: `-- --fault deaf`). Picture: `tools/cave_shot.gd` with SP=lantern CAMS=jelly,touch.

## Nautilus
- nautilus.py: the shell is one outline of the opening carried round a spiral that grows 3.2 times a turn, so each whorl hides the one before. The lip has a bay for the eye and one for the
  funnel; growth lines and stripes follow that lip. Stripes on the old shell, none on the newest, which is the under side. Hood, pinhole eye without a lens, 54 arms in ten bundles, a funnel.
- In the game: `Nautilus` (engine/godot/fish/nautilus.gd). It swims by jets, shell first, 0.45 shell widths a second gliding and up to 1.6 when bumped (Neil and Askew 2018,
  doi 10.1098/rsos.170467: 0.35 to 1.60, 77 of 100 swims shell first, the jet is half of each beat). It cannot see where it goes: it bumps into walls, shuts its arms and floats off.
- Our choice, no number found in the text: 1.6 s from jet to jet, the rocking, how wide the arms spread.
- Raise `home.y` at dusk and lower it at dawn: it follows slowly, as the real one climbs at night.
- Check: `res://tests/test_nautilus.gd` (planted fault: `-- --fault ghost`). Picture: `tools/cave_shot.gd` with SP=nautilus.
