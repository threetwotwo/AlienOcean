# The Canyons, finished (23 Dec 2026)
From the canyon's floor along layered walls, through the gate and the crack into the First Cave, over the sunny hollow and up the Chimney: the grey low way (`sandboxes/grey_low_way`) with real
rock, sand, light and corals. Aim: the locked giant ray picture (plans/look/dream_dec22/keyframes/giant_ray.jpg in the project files).

- Rock: `tools/blockout/ledge_rock.py` lays beds of stone over any wall whose distance field is known: worn round, broken along joints, some pushed out as ledges, some worn back. The canyon's
  walls stand where the open world map has them; the cave, gate, narrows, dark door and Chimney are the grey level's own rooms in the same beds (a room only gets wider, a thin roof keeps its heart).
- The picture's own pieces (24 Dec, Gary: "putting assets from blender frames", "best of both worlds"): from x 106 to 187 stand the five walls of the giant ray picture, grown again from the same
  forms and seeds (`tools/blockout/picture_walls.py`), and its corals where its scene has them (`picture_corals.py`, from the pack plans/look/dream_dec22/canyons_pack; fans, tables and staghorns
  are the hero corals' game pieces, which are the picture's with their far levels). This level's own rock closes the canyon behind them and its own small corals fill the sides no picture shows.
- Key frame: `tools/blockout/place_keyframe.gd` shoots the picture in the game (`world_dress/keyframes/canyons.json`); `--tries` compares several lights in one run. Let 60 frames pass: the bounced light needs them.
- Skin: one 5 m tile of thin beds, joints, cracks and crusts (`tools/blockout/ledge_stone.py <abs path>/assets/world/canyons`, once), laid on the sides of every bed by `look/rock_surface.gdshader` "wide".
- The First Cave: `hang()` lets stalactites and columns grow from its roof, away from her way and the seat.
- Corals: one kind and one colour to a stretch of ledge, bushes and tables in the sun, plates on the lips, sea fans and soft trees where the wall leans over, only shade life in the cave
  (`plant()` in the layout script). Meshes from the garden's library (`assets/world/reef/lib_garden8`), packed in `life.res`, drawn by `CoralForest._plant`.
- Light: `world_dress/light/canyons.json`; beams through the cave's roof crack: "cave" > "shafts" in the record.

Everything in `profile.json` is written by `tools/blockout/canyons_level.py <world.npz> <raw folder> <folder with low.json> <canyons_pack with its mesh.tar unpacked>` (world.npz and low.json: plans/open_world_map/src in the project files; needs numba), then
`godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <abs path>/assets/world/canyons canyons`. A new round goes into a new folder of the store.

Play: the scene `canyons.tscn`. Test: `tests/run_canyons.sh` (slow and rushed visitor, PASS.md).
