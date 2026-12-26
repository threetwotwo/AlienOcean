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

## Her face (26 Dec 2026, Gary: "See if there is a ready made model", then "Be careful of adjusting the human made work too much")
Her head is a sculpture by Ida Faber (CC BY 4.0, see assets/girl/light/CREDITS.md; the artist must be named). A sculpture cannot blink or laugh, so MakeHuman's child (CC0), which has loops of quads round eyes and mouth and real expressions, was wrapped over it to 0.05 mm; the artist's surface (a height over the smooth head) and the artist's paint were laid back on it. The calm face therefore IS the sculpture. We keep it so: only skin and eye colour, brow height and a small lift at the corners of the mouth are ours.
- `child_head.npz` = that head: control points, faces, expressions, height, paint, brows and lash line of the artist. How it was made: project files plans/girl_body/hair_dec25/src/sculpt_face_dec26.tar (wrap2.py, export.py, detail.py; look at it in 50 s: seec.py).
- `childface.py` = the library: `load().make({"laugh-open": .5})` gives all pieces; SHAPES = what each of the game's face shapes is made of; `light()` = her light head: the child's own quads, cut in four where they lie worst, never a simplifier's triangles (they tore the lids open when she blinked). `roll()` turns the lash line over the ball with the lid. `eye_half_*` keeps a half closed lid on the ball (body_model.gd sets it, 4 w (1 - w)).
- Build: `newface.py child WORN.pkl /tmp/worn_REST.pkl` (20 s; WORN = the finished girl with any head), then `ONLY=head low.py` (10 s, the suit of the run before stays) and steps 3 to 6. Paint is matched to her hands (`SKIN`). `facefront.py /tmp/worn_REST.pkl` tells the fringe where her new skin stands, then locks.py.
- Mistakes made once: features pushed "to make it ours" looked worse to Gary than the untouched sculpture; widened, lighter lips looked "stung by bee"; teeth as single blocks looked broken (one curved band with shallow lines is right); the inside of the mouth must be painted dark, no shadow falls in there in the game.

A head of the film model (before 26 Dec; FACE=film for low.py): `newface.py WORN.pkl OUT.pkl OLD_EXPR NEW_EXPR [OLD_RIG.pkl]` takes the head pieces out of a finished girl and puts the new ones in, at rest and in a key picture's pose alike; the chin band's soft rim follows the new cheek. Then steps 2 to 5.
See her face from every side: `tools/girl_face_film.gd` (SIDES, SHAPES), in the game's own water, about 8 s a picture. Look from all sides and close up before anyone else does: 26 Dec her eyes stood too far apart with the outer corners up, the bridge of her nose was flat and her tongue stood high, and front pictures alone had not shown it.

5. `clip.py parts /tmp/rigged.pkl /tmp/girl_hair.raw PARTS.npz`, then `room.py PARTS.npz girl_bind.json OUT_DIR`: how thick she is, for `core/m04_body/suit_room.gd` (girl_room.bin, "room" in girl_bind.json). Without it her arms go through the jacket.
6. `hands.py LIGHT_DIR` (6 s), always last and again after every new girl.glb: takes the hands out of her skin and puts good ones in, as parts of their own (`girl_hands_LOD0..2`, one sheet of colour and one of relief). It writes her finger joints and how thick the skin is at each of them into girl_bind.json (`hand`), which `core/m04_body/hand_grip.gd` closes on things.

## Her hands (26 Dec, Gary: "Girl hands need an upgrade, look good and must function well too with other controls/handles/grips")
- Shape: MakeHuman's child hand (`hand_child.py` makes `hand_source.npz`; AGE = share of the baby) laid over her own joints; tables at the top of hands.py (RAD = how thick, FAT, NAIL). Palm lines, folds and nails are painted by hands.py. The bones, their lengths and the cuffs did not change.
- Holding: anything is one record, `girl_model.hold("L", record, part)` and `let_go("L")`. Record: at, axis (little finger to index), palm, r, length, kind bar, stick, pull or button; see the project files, plans/companions/GRIPS.md. The fingers close until their own skin touches, how the hand opens on the way is recorded from 22 people (tools/mocap/people_hands.py).
- Look: `tools/girl_hold_film.gd` (THING=bar, stick, pull, button or a .glb with its GRIPS file). Quick, without the game: `tools/grip_lab.gd` and `grip_view.py`. Guarded by `tests/test_girl_hands.gd`.

## Does anything go through anything? (Gary, 25 Dec: "Lots of clipping happening")
`tools/girl_clip_dump.gd` records her on a scripted course without drawing (COURSE=swim, turns or land; 10 s), `clip.py DUMP.bin PARTS.npz` bends the near mesh the same way and lists every pair of parts that cut each other where one can see it: in how many poses, how deep, how long. 20 s for 60 poses. `tests/test_suit_room.gd` guards the pose.
What it found and where it was cured: arms, hands and legs in the padding = the rig moves a slim bare body (suit_room.gd); thigh through the jacket's band, torso through belt, collar and pack = each piece moved by joints of its own (`under()` and `jacket()` in rig.py: cloth under something fastened to her moves with that thing); a hole beside each ear cup = the crown folded back at the dent of the cups (`cap()` in locks.py).
Looked at close: torn end of the knitted cuffs, crumbs in the armpit, the old skirt's shadow on the trousers = the film model's cloth is crumpled there and the simplifier tears it. `sew.py` (called by low.py) lays a smooth web in the armpit and between the trouser legs, makes new closed cuffs that lie on her wrist, and gives the trousers plain cloth.
Not faults: the crease in the armpit, at the elbow and behind the knee; hair that touches cups, collar or straps; hair roots.

## Her hair (apart from all that, one minute)
`python locks.py OUT.npz /tmp/girl_hair.raw`, then `godot --headless --path . -s res://tools/girl_hair_build.gd -- /tmp/girl_hair.raw`.
- Built from behind first, because that is what the player sees: 71 closed locks combed from a whorl on her crown to the base of her neck, each of two to five strands with points of their own, over one combed cap. No cards, no loose hairs, no alpha. Every hank is one line of the tables in `grow()`: angle, how low, width, sweep, turn at the end.
- The big shape is measured, not guessed: EX, EB, EF in `locks.py` are the outline of the film model's hair, the shape Gary picked on 23 December. The first set of 25 December was a tight cap: seen from the front only a third of the picked hair stood out beyond her head and headphones (0.016 of 0.046 square metres), and beside the key picture she looked shorn. Compare the outlines before changing them, never from behind alone.
- Each lock is also a chain of four joints. `girl_hair.gd` moves them in the water: they creep back into shape (no spring), the water behind her head travels with her, and they may not go through head, ear cups, neck, collar, shoulders or pack. 0.5 to 0.7 ms a tick in GDScript on the cloud machine. Guarded by `tests/test_girl_hair.gd`.
- Out of the water (`air`, from actor_rig.gd) it falls and swings; in the water it floats and trails.
- See it: `tools/girl_hair_lab.gd` (plain light, 20 seconds, for movement and shape), `tools/girl_player_view.gd` (the game's own water through the player's camera, for colour; CAM=back close behind her head).
- Points narrower than about 9 mm turn into dots at the Mac's picture size: keep the ends broad.

## The same hair, neck, collar, pack and jacket on the film model (a key picture's pose)
`regear.py WORN_REST WORN_POSE OUT.pkl` carries what `neck.py` made over to a finished film pose (12 s; pose, face, hands and gaze stay), `hairplace.py PLACE.json` says where her head and shoulders stand there, and
`godot --headless --path . -s res://tools/girl_hair_pose.gd -- PLACE.json OUT.res` lets the game's own locks settle on that head and saves them as one unmoving mesh for `look/girl_hair.gdshader`. One hair for both girls. In the garden's key picture the camera stands close before her and looks up, so there the same locks get a bigger shape: `key_hair.py` (curl half as thick again and a little higher, rounder bob, finer fringe); on the piece "locks" shine 1.9, through .42, water_rim_k .03.

Measured here
- Hands are 1.24 of the base body's, so `BodyLengths` hands the rig longer fingers; the boots' soles lie 111 mm under the ankle (bare foot 58), so it hands it that plate too.
- A mesh with face shapes is culled by the box it was made in, not by its joints: the skeleton must stand where she is, not at the world's origin, or her face goes when she has swum a few metres.
- Materials on the M1 (tools/m1_weight, pixel program): suit and skin 6,608 instructions, hair 6,538, eye 6,350.

Open
- On land the thick boot's toe goes 14 to 26 mm into the ground as it swings: 36 cases of tests/test_body_stress.gd that begin on land fail with this body (of the cases run so far no swimming or riding one does). The rig was tuned for a bare foot.
