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
Rocks at the gate (27 Dec 2026; Gary: "Need rock work."; waits for his look): `rocks.json`, named by "beside" in `profile.json`: a stepped bed under each Sister, a long low spine from the gate toward the Grandmother, a tall mark of leaning layers off the way with 41 fallen stones, and
sand drifted against them (`assets/world/coral_trees_rocks_r4`). One rock cast, five burials of `v8_head_isle_s2` and `_p2` (`tools/rock_cast/README.md`, `isle_under.py`). Test: `tests/test_way_out.py --part sandboxes/coral_trees/rocks.json` (10 s). The light grid must be worked out again with them.
"stones" in `profile.json`: "sand" = the colour of the sand on these rocks (measured on the gate's sand in the sun), "paint" and "floor" = how light the bare rock stands in the crowns' shade.
To take them out again: remove "beside" and "stones" from `profile.json` and set the light grid back.
To go back to the old Grandmother: in `profile.json` tree 0 is again `grandmother`, `light_grid` again `res://assets/world/coral_trees/light.res` (both files stay in the store), or take `profile.json` and `world_dress/light/coral_trees.json` from before this change.
The Sisters show their age (27 Dec 2026; Gary: "The tree should show its age", "It's a home for many, including flora"; waits for his look): `giants_r6`. The same steps, with two more in between:
`sisters.py` (now also `settle.dies`: a strand that died, bare between two living lips; `settle.fallen`: the limb that tore off; `veins.py`: the net that climbs in the grooves; `grow.drape`: roots on the real rock of `rocks.json`),
`finish.py`, then `flora.py <looks.npz> <sisters.json> <raw folder> sisters` (turtleweed, coin algae, the lawn, an anemone, sun corals, feather stars; drawn by `adapters/godot/giant_flora.gd`, AO_FLORA=0 = off; `tests/test_giant_flora.gd`), bake, `giant_in_place.py`, light.
TO MEND HER WOOD without choosing her plants and corals anew (they are picked by chance off her skin: any change before that moves all of them): change it at the end of `sisters.py`, after the net (`grow.ease`: roots over rock without knees; `settle.lay_again`: the fallen limb, on its own and twice as fine), then `finish.py`,
then `along.py` (each plant and coral keeps its height over the wood; it writes the raw plants and the profile), then bake. The light grid stays while no big form moves. Places where somebody lives do not move: `T.place`, `PERCHES` in `sisters.py`.
Homes for animals stand in `sisters.json` under "place", in level metres in the project files' `plans/handover/giant_tree.md`. To go back to `giants_r3`: take `profile.json` and its five lines in `assets.lock.json` from before this change.
