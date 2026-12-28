# Coral trees (sandbox S4, 23 Dec 2026)
This is the open world's Coral Trees since 24 Dec 2026: Gary agreed that it takes the place of the old pink trees. To go back: `sandboxes/grey_trees`.
The forest of giant coral trees as a finished place, first of the open world's places after the Coral Garden (Gary, 23 Dec: a few places first, polished). The ground, wall, low cave and stump are the grey
level's (`sandboxes/grey_trees`, the record's base); new are 85 trees in the game's own coral skin, real sand and rock, and a light of its own.

Four giants with a story each: the Grandmother (hollow, two doors and a chimney, one limb that lay down and rose again), the Sisters (two that lean on each other, a gate between them), the
Fallen One (a bridge with new limbs growing straight up), the One on Tiptoe (the current took its sand; a tent of roots). Who lives in them: plans/ecosystem/CORAL_TREES_LIFE.md in the project files.
By night the growing tips glow blue-green, with a few single specks on trunks and branches (Gary, 23 Dec). `CoralForest.mood(name, 0 to 1)` says how much a giant glows.
On the feet of the trees and in the sand between their roots stand about 4,800 small corals of the reef library, in families of one kind and colour: heads and bushes on ledges, only fans and plates on walls,
none within 1.2 m of her way or in a giant's doors (`feet()` in the layout script; drawn by `CoralForest._plant`, meshes in `assets/world/coral_trees/life.res`).
A young tree waits, unseen, in the lit sand by the stump: `CoralForest.sapling(metres)` lets it stand 0.15, 0.5 or 1.2 m tall after the night of the eggs.

Play: the scene `coral_trees.tscn`. Composition only: `profile.json` is written by `tools/blockout/coral_trees_level.py`; the trees are grown by `tools/reef/kit/coral_tree.py` and `coral_giants.py` (`tools/reef/kit/grow_forest.sh` does it all) and baked by
`tools/blockout/coral_trees_bake.gd`. Drawn by `adapters/godot/coral_forest.gd` and `look/coral_tree.gdshader`, light `world_dress/light/coral_trees.json`.
Test: `tests/run_coral_trees.sh` (slow and rushed visitor, PASS.md).

The young tree by the stump is there only for one who has seen the night of the eggs (`sandboxes/grey_bloom`); `blockout/blockout_young.gd` keeps it in `user://coral_family.json` and makes it taller at each visit. Delete that file to begin again.

Round 5 (24 Dec 2026), the key frame of the gate: 1,292 corals of the locked Blender picture `forest_gate.jpg` stand where the picture has them (`tools/blockout/forest_gate.py`), old wood wears long
ridges (`tools/blockout/tree_grain.gd` + `.py`, run once after every bake of the trees), and the forest has its own light (`assets/world/coral_trees/light.res`, worked out for 16 h):
`place_light_in.gd -- res://sandboxes/coral_trees/profile.json <work>`, `place_light.py sandboxes/coral_trees/profile.json <work> --rock=.42,.16,.20`, `place_light_out.gd -- <work> res://assets/world/coral_trees/light.res`.
Run these three again when a tree moves or "base", "fill" or "turn" in `world_dress/light/coral_trees.json` change. The picture: `tools/blockout/place_keyframe.gd -- --shot res://world_dress/keyframes/forest_gate.json`.

Round 6 (24 Dec 2026): the 36 cliffs of the ground are layered rock (`tools/blockout/forest_cliffs.py <work folder>`, after `forest_gate.py`, before the bake; run it once per layout, it moves the corals that stood there). The sun stands at "turn" 4, to the right of the gate: it lights the whole girl of the key frame and still leaves shadows on the sand.

The new Grandmother (27 Dec 2026; Gary, on the pictures and the film: "Much better", then yes to putting her in). She alone of the giants is grown by the tools in `tools/reef/kit/giants/`: about 31,000 living cords in one
skin, violet old wood with young gold and apricot strands climbing it, a crown in separate clouds of small heads, a hollow lined with small blue-green polyps. Two doors on the sand, and up her chimney into the crown: she is a crossing of ways.
1. `grandmother.py` grows the cords and lays the ways through her (`grow.py`, `settle.py`, `cords.py`), `finish.py` paints and thins them (1.3 million triangles in 16 blocks, each with its own coarser levels) and finds the polyps' places,
   `tools/blockout/coral_trees_bake.gd` bakes them to `assets/world/giants_r2`, `check.py` measures her (one closed body, free ways, clouds in the crown).
2. `tools/blockout/giant_in_place.py old.json new.json grandmother look.npz homes.json ../giants_r2/grandmother` writes the level with her in it and moves the small corals from her old feet to her new ones (none in the hollow).
3. The forest's light is worked out anew (the three commands of round 5, `--rock=.44,.22,.28`, out to `assets/world/giants_r2/light.res`).
Drawn by `CoralForest._drawn` (a tree that comes in blocks), `look/giant_coral.gdshaderinc` and `adapters/godot/giant_polyps.gd`. Pictures and films: `tools/blockout/giant_look.gd`. The water is clearer since she came ("silt" 1.5, before 2.4; "deep" .6, before .72).
Wider (27 Dec 2026; Gary: "grandma tree canopy and roots can spread wider. perhaps trunk a little higher too"): `giants_r2`. Trunk 1.8 m higher, nine clouds in tiers up to 18 m from her middle (15 before), great roots up to 12 m out (7 before) as ropes of strands that
leave one by one, with sand on their ends. The gap in her crown at local x 3, z -19.5 stays open: the level's way climbs through it (F1, F4 fail otherwise). To go back to the narrower one: take `profile.json` and her five lines in `assets.lock.json` from before this change (store: `giants_r1.tar`).
The Sisters grown anew (27 Dec 2026): `giants_r3`. The same three steps with `tools/reef/kit/giants/sisters.py`, and `--beside=grandmother:<her look.npz>` in step 2, so that the Grandmother keeps her small corals. The elder tall, indigo and gold, with stays behind her; the younger low, plum and coral
red, with braided roots and a thin veil. Free ways: gate 1.9 m round its middle, window .94 m, behind the veil 1.0 m, the level's way 1.1 m (.89 m in a rush). To go back to the old pair: in `profile.json` tree 1 is again `sisters`, `light_grid` again `res://assets/world/giants_r2/light.res`, or take `profile.json` from before this change.
To go back to the old Grandmother: in `profile.json` tree 0 is again `grandmother`, `light_grid` again `res://assets/world/coral_trees/light.res` (both files stay in the store), or take `profile.json` and `world_dress/light/coral_trees.json` from before this change.
Rocks beside the gate (27 Dec 2026; Gary: "Need rock work."; in the game on his yes, 27 Dec 22:37 Bangkok): `rocks.json`, named by "beside" in `profile.json`: a low shoulder of rock to the right of the way and a taller one behind it, with 33 fallen stones, at the toe of the hill; sand drifted against them, one soft swell in the gate
(`assets/world/coral_trees_rocks_r7`). One rock cast, `v8_head_isle_p2` and `_s2` (`tools/rock_cast/README.md`, `isle_under.py`). The trees are `giants_r3` as before and no rock comes nearer than a metre to a root: five rocks, two of them at the trees' feet, hid how the trees stand.
"stones" in `profile.json`: "sand" = the colour of the sand on these rocks, worked out from the ground's own paint (its two sands "sand" and "sand_d" of `adapters/godot/world_textures.gd` BIBLE, wet, x the light's "sand"; picked by eye in the sun it was a fifth too light, and at night, when only green and blue are left, it stood round the rock as a pale rim), "paint" and "floor" = how light the bare rock stands in the crowns' shade, "pits" = how dark its pits are close up, "shade" = how dark its foot is painted. The rocks' coat "umber" (`world_dress/dress_cell.gd` COATS): grey brown with a breath of the trees' violet.
Test: `tests/test_way_out.py --part sandboxes/coral_trees/rocks.json` (10 s). To take them out again: remove "beside" and "stones" from `profile.json` and point "light_grid" at `giants_r3/light.res`.
The rock bed (28 Dec 2026; Gary: "Can the ground beneath the corral trees be more layered, since corral only grows on rocks, the surface should reflect that. In the middle, grandmother sits on the largest rock. Unify its roots to the rock bed"; in the game on his yes, 28 Dec 19:46 Bangkok):
layered rock in long quiet beds under the Grandmother and the Sisters, the sand up to 3.6 m lower round it, her roots over its steps and down its walls. No tree moved, no home on the wood moved: the SAND went down. What lets such a tree grow here (his rule for every giant's place): hard ground to hold,
food brought by the current from the north (`water` "stream", "stream_from": the drifting specks show it, the sea fans stand across it), sand kept away below her.
In the game: `assets/world/giants_r7` (both trees), `assets/world/coral_trees_bed_r4` (31 blocks of stone with GcPQ's moss in the joints, `bank.glb` = the sand at its foot, `light.res`), `ground_bed.b64` (the ground at half a metre), `rocks_bed.json` (the two rocks by the gate, set down onto the lower sand).
How it was made, in this order (scripts with their numbers: project files plans/megaflora/rock_bed_dec28/tools):
1. the plan of the beds as heights (`plan.py`), the stone carved after it (`tools/rock_cast/bed_carve.py`, `bed_skin.py`);
2. `tools/blockout/tree_bed_compose.py plan.npz out.npz stone.npz`: the stone's own tops and the sand between, one smooth sheet that runs on under the stone, banked softly at its foot, higher in the lee;
3. the trees regrown on it: `grandmother.py`, `sisters.py` with GIANT_GROUND=<out.npz> GIANT_STONE=<stone.npz>. Roots and skin are measured off the stone's own mesh, for a line laid on heights alone hangs like a wax drip before a steep wall and ends in a torn paper edge;
4. `tools/blockout/tree_bed_level.py <profile before the bed> ...` puts ground, stone and trees into the level, `giant_in_place.py` seats the small corals, `shells_place.gd` and `home_place.gd` the crab, the cleaner and the shrimp pair;
5. light worked out anew, `--rock=.40,.31,.27`.
"water" "neutral" 23.5: the depth at which this place's water keeps its colours; without it the lower sand went lime green. Stone without moss: project files plans/megaflora/rock_bed_dec28/trial_level/coral_trees_bed_r3.tar, in place of the 31 blocks.
To go back: `profile.json`, `world_dress/coral_trees_shrimps.json` and `world_dress/coral_trees_shells.json` from before this change (their files stay in the store), and `knob_k`, `fine_k` in `look/giant_coral.gdshaderinc` at 1.
