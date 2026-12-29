# Coral knobs as a picture (normal map from our own fine shape)

Why: a coral's knobs are triangles, and triangles are what corals cost (Gary's Mac, 29 Dec: 6 ms a million at the pink ledge). A smooth body of about 6,000 triangles wears a picture of the slope, paint and openness of its fine shape (56,000).
Gary, 29 Dec: "For the coarse pink coral. Can't you use normals".

1. `python3 hull.py <fine.glb> <out.npz> <voxel mm> <close mm> <soft voxels> [sink mm]` : the body without its knobs (on a grid, gaps up to 2 x close filled, softened; the pink table: voxels of about 12 mm, a texel of 5 mm), watertight; also writes `<out.npz>.bin`.
2. `godot --headless --path . --script res://tools/coral_knobs/knob_map.gd -- <fine.glb> <out.npz.bin>:<triangles> <out base> <texel mm>` : simplifies the body, unwraps it, asks the fine shape for each texel; writes `<out base>.res` (body) and `.png` (picture). `xvfb-run ... view.gd` draws it beside the fine one.
3. In the game: `ReefCell.knobs["<file>.glb"] = [body, picture, from how many m]` (`look/seabed_surface.gdshader` CORAL_KNOBS, its own program, so no other coral pays; no new varyings: the Mac takes 31).
4. `garden.gd` (extends the speed test's place) draws it in the real garden, fine and new from the same spot: env `KNOB_DIR`, `KNOBS=<file>=<out base's name>`; arguments as `tools/perf_runner/place_time.gd`; spots as lines `metres:heading:up:today,coarse,new` in `<out>/next.txt`, read while it runs (loading takes 9 minutes in the cloud).

Limit: a picture cannot change an outline, and seen from the side deep knobs do not stand up. Tried 29 Dec on the pink table coral (`kf_tiers_a_rose`, 56,000 to 5,700 triangles): flat from 3, 5 and 9 m, its spikes, holes and jagged rim gone. It keeps its real knobs. Meant for shallow bumps, beyond a few metres (not tried yet). Pictures: project files `plans/perf/coral_detail_dec29/pink_table_normal_map_new_on_top.jpg`.

Which corals, in this order (the coral thread's advice, 29 Dec): `kf_star_b_peach_v277` as a test piece (cups 2 cm wide, from about 3 m); the round domes `kf_dome_a, b, c` (large swells stay in the body, only the grain is baked); plates with their rim kept real, only the top side baked, first the mint `kf_plate_b` (`kf_plate_a1..3` may be replaced by new leaf corals); `kf_brain` only beyond 6 m, ridges kept at the outline, shown in the sun. Not: tiers, fans, staghorns, thickets, pillars; they are all outline.

The skin caps paint at .64 in its brightest channel: openness baked into a brighter paint disappears in the sun.
