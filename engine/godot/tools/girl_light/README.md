# The girl, light enough to play (25 Dec 2026)
The finished film model (project files `plans/girl_body/redesign_dec22/src`, thread "Bring the girl to film quality") made into the body the game draws.
Result: `assets/girl/light` (girl.glb, girl_bind.json, four sheets) and `assets/girl/hair` (three sizes of her hair, girl_hair.json). Drawn by `adapters/godot/girl_model.gd`, her hair by `adapters/godot/girl_hair.gd`; switch `AO_GIRL_BODY=girl`. Look at her: `tools/girl_film.gd` (plain sand, a minute to load), `tools/girl_garden_film.gd` (calm garden).

Order, inside a copy of the film model's `src` as /home/user/gd with these files in `game/` (Blender's Python 5.3, xatlas, scipy, meshoptimizer; about 3 minutes in all after the film model is built):
1. Film model in the pose REST (the base body's own pose, arms out): poses.py, rehead.py REST warm, hairs.py REST wet, then the dressing of place.py -> `/tmp/worn_FILM.pkl`. Then `neck.py /tmp/worn_FILM.pkl /tmp/worn_REST.pkl`: a slim neck with a nape, a folded collar that stands off it, a pack of 240 x 250 x 95 mm (the film's 319 x 332 x 175 hid her head from behind).
`face_front.npz` = the front of her face as heights, so that no fringe lock runs inside her forehead.
2. `low.py`: every piece loses triangles, its points stay points of the full piece, so colour, face shapes and weights carry over. 9 million triangles to about 77,000. `bold()` keeps every ninth hair of the brows and every fourth lash and makes it a stroke three times as thick: a few hundred single hairs turn into dots at the game's picture size.
3. `bake.py`: one sheet of paint and one of relief for the suit, the same for skin; her face gets the most room.
4. `rig.py OUT_DIR`: joints. The base body's weights, the neck in two, the forearm in four; the pack rides the back, the open skirt became a padded jacket with a knitted band (no hinges). `NECK` in rig.py = her own three neck joints (metres over and behind the base body's); they go into girl_bind.json as `neck` and `BodyLengths` hands them to the rig, so her nape stays smooth when she lifts her head to swim. Three versions by distance (0, 4.5, 13 m).

A new face or suit from the film model needs steps 1 to 4 again and nothing in the game.

## Her hair (apart from all that, one minute)
`python locks.py OUT.npz /tmp/girl_hair.raw`, then `godot --headless --path . -s res://tools/girl_hair_build.gd -- /tmp/girl_hair.raw`.
- Built from behind first, because that is what the player sees: 71 closed locks combed from a whorl on her crown to the base of her neck, each of two to five strands with points of their own, over one combed cap. No cards, no loose hairs, no alpha. Every hank is one line of the tables in `grow()`: angle, how low, width, sweep, turn at the end.
- The big shape is measured, not guessed: EX, EB, EF in `locks.py` are the outline of the film model's hair, the shape Gary picked on 23 December. The first set of 25 December was a tight cap: seen from the front only a third of the picked hair stood out beyond her head and headphones (0.016 of 0.046 square metres), and beside the key picture she looked shorn. Compare the outlines before changing them, never from behind alone.
- Each lock is also a chain of four joints. `girl_hair.gd` moves them in the water: they creep back into shape (no spring), the water behind her head travels with her, and they may not go through head, ear cups, neck, collar, shoulders or pack. 0.5 to 0.7 ms a tick in GDScript on the cloud machine. Guarded by `tests/test_girl_hair.gd`.
- See it: `tools/girl_hair_lab.gd` (plain light, 20 seconds, for movement and shape), `tools/girl_player_view.gd` (the game's own water through the player's camera, for colour; CAM=back close behind her head).
- Points narrower than about 9 mm turn into dots at the Mac's picture size: keep the ends broad.

## The same hair, neck, collar, pack and jacket on the film model (a key picture's pose)
`regear.py WORN_REST WORN_POSE OUT.pkl` carries what `neck.py` made over to a finished film pose (12 s; pose, face, hands and gaze stay), `hairplace.py PLACE.json` says where her head and shoulders stand there, and
`godot --headless --path . -s res://tools/girl_hair_pose.gd -- PLACE.json OUT.res` lets the game's own locks settle on that head and saves them as one unmoving mesh for `look/girl_hair.gdshader`. One hair for both girls.

Measured here
- Hands are 1.24 of the base body's, so `BodyLengths` hands the rig longer fingers; the boots' soles lie 111 mm under the ankle (bare foot 58), so it hands it that plate too.
- A mesh with face shapes is culled by the box it was made in, not by its joints: the skeleton must stand where she is, not at the world's origin, or her face goes when she has swum a few metres.
- Materials on the M1 (tools/m1_weight, pixel program): suit and skin 6,608 instructions, hair 6,538, eye 6,350.

Open
- On land the thick boot's toe goes 14 to 26 mm into the ground as it swings: 36 cases of tests/test_body_stress.gd that begin on land fail with this body (of the cases run so far no swimming or riding one does). The rig was tuned for a bare foot.
