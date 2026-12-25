# The small sub's model (thread "Design and build the ships", 25 Dec 2026)
**`sub_a.py` is a dropped design** (Gary, 25 Dec: ships belong to the corporation's mission and must not follow the girl's design). It stays only as the worked example for the kit until the picked design replaces it; its model is not in the store and the game draws the grey stand-in.
- `kit.py`: rounded machine parts from a few numbers (loft, lathe, tube, ring, ball); `ERR` = how far a lighter model may leave the fine form, in metres.
- `sub_a.py`: design A, the round window that wears the girl's headphones. Change the sub here.
- `build.py OUT_DIR [0|1|2]`: the three game weights as .glb, 10 seconds each. Copy them to `assets/vessel/`, then renew their lines in `assets.lock.json`.
- `look/painted_shell.gdshader` paints it; the rig is `adapters/godot/vessel_rig.gd`; sizes, seats and door are in `core/m09_vessel/small_sub.json` and must agree with `sub_a.py`.
- Look at it: `tools/sub_film.gd` with `CAM=turn` (eight views), `side`, `under`, `cabin`, `game`. It needs a real Vulkan driver (cloud: `apt-get install mesa-vulkan-drivers`); line 2 of the log must say Vulkan. With "OpenGL" in the log everything is far too bright.
