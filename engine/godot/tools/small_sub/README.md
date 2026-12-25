# The small sub's model (thread "Design and build the ships", 25 Dec 2026)
Unit 03, the clear ball between two floats: equipment of the corporation's mission (look: project files `plans/companions/MISSION_LOOK.md`, section Vessels; design picture `plans/ships/small_sub_mission_designs.jpg`).
- `kit.py`: rounded machine parts from a few numbers (loft, lathe, tube, ring, ball); `ERR` = how far a lighter model may leave the fine form, in metres.
- `mission_kit.py`: the shared parts of the whole mission (thruster, lamp, eye, handle), a copy of `plans/companions/src/mission_kit.py`. Change a part there first, then copy it here, so that robots and vessels keep one set.
- `sub_b.py`: this sub. `skin()` cuts a hull plate from the hull's own body; the way in is one round trunk, and everything in its path is cut by the same cylinder. Change the sub here.
- `build.py OUT_DIR [0|1|2]`: the three game weights as .glb, about 15 seconds each. Copy them to `assets/vessel/`, then renew their lines in `assets.lock.json`.
- `look/painted_shell.gdshader` paints it; the rig is `adapters/godot/vessel_rig.gd`; sizes, seats, door and solid balls are in `core/m09_vessel/small_sub.json`. `tests/test_sub_model.gd` checks that the model agrees with them.
- Look at it: `tools/sub_film.gd` with `CAM=turn` (eight views), `side`, `under`, `cabin`, `game`. It needs a real Vulkan driver (cloud: `apt-get install mesa-vulkan-drivers`); line 2 of the log must say Vulkan. With "OpenGL" in the log everything is far too bright.
