# Coral knobs as a picture (normal map from our own fine shape)

Why: a coral's knobs are triangles, and triangles are what corals cost (Gary's Mac, 29 Dec: 6 ms a million at the pink ledge). A smooth body of about 6,000 triangles wears a picture of the slope, paint and openness of its fine shape (56,000).
Gary, 29 Dec: "For the coarse pink coral. Can't you use normals".

## The way that is used (29 Dec, afternoon)
The coral's own coarser level is the body (its outline stays the real one), and wears a picture of its finest shape.
1. `FROM_M=<m> TO_LEVEL=<n> godot --headless --path . --script res://tools/coral_knobs/knob_map.gd -- <coral>_fine.glb <body .glb> <folder>/<coral>_knobs <texel mm>` : about a minute. FROM_M = from how far it is worn (for 1 m of size), TO_LEVEL = the coarsest of the file's own levels it takes the place of. Used so far: domes and brain `_l1`, 1, 1.0 m, 2 mm; plates `_l2`, 2, 1.5 m, 3 mm; branches (thickets, staghorns, fingers) level 0, 0, 1.0 m, 3 mm.
2. `<coral>_knobs.res` and `.png` beside the coral's file are all the game needs: `ReefCell.knobs_of` finds them. AO_KNOBS=0 = without.
3. `stage.gd` draws the corals alone under a plain sun in a minute (with and without, side by side), `garden.gd` the whole garden (5 minutes, 18 GB), `census.gd` counts the coral triangles of each view without drawing.
The coral's own level is worn by its body, not by its number: a level without a place in the picture comes out black (29 Dec, the pink branches).

## Real spikes without their triangles (CORAL_MARCH)
For what a picture can't do: deep spikes, holes, a jagged rim (the pink table). A thin shell of 3,000 triangles; each pixel searches along its line of sight in a small volume (how far the fine shape is, and its paint), and is left out where there is nothing. Crimson Desert's walls are read as the same idea (parallax with silhouettes); a volume instead of a height picture, for a coral has too many seams.
`python3 sdf.py <fine.glb> <coral>_knobs.sdf <voxel mm>`, then `shell.gd` for `<coral>_knobs_shell.res`; AO_MARCH=1 wears it. What it costs on the Mac is not known: it writes its own depth and works in the depth pass too.

## The first try, a body made anew
1. `python3 hull.py <fine.glb> <out.npz> <voxel mm> <close mm> <soft voxels> [sink mm]` : the body without its knobs (on a grid, gaps up to 2 x close filled, softened; the pink table: voxels of about 12 mm, a texel of 5 mm), watertight; also writes `<out.npz>.bin`.
2. `godot --headless --path . --script res://tools/coral_knobs/knob_map.gd -- <fine.glb> <out.npz.bin>:<triangles> <out base> <texel mm>` : simplifies the body, unwraps it, asks the fine shape for each texel; writes `<out base>.res` (body) and `.png` (picture). `xvfb-run ... view.gd` draws it beside the fine one.
3. In the game: `ReefCell.knobs["<file>.glb"] = [body, picture, from how many m]` (`look/seabed_surface.gdshader` CORAL_KNOBS, its own program, so no other coral pays; no new varyings: the Mac takes 31).
4. (Until 29 Dec noon) `garden.gd` (extends the speed test's place) draws it in the real garden, fine and new from the same spot: env `KNOB_DIR`, `KNOBS=<file>=<out base's name>`; arguments as `tools/perf_runner/place_time.gd`; spots as lines `metres:heading:up:today,coarse,new` in `<out>/next.txt`, read while it runs (loading takes 9 minutes in the cloud).

Limit: a picture cannot change an outline, and seen from the side deep knobs do not stand up. Tried 29 Dec on the pink table coral (`kf_tiers_a_rose`, 56,000 to 5,700 triangles): flat from 3, 5 and 9 m, its spikes, holes and jagged rim gone. It keeps its real knobs. Meant for shallow bumps, beyond a few metres (not tried yet). Pictures: project files `plans/perf/coral_detail_dec29/pink_table_normal_map_new_on_top.jpg`.

Which corals, in this order (the coral thread's advice, 29 Dec): `kf_star_b_peach_v277` as a test piece (cups 2 cm wide, from about 3 m); the round domes `kf_dome_a, b, c` (large swells stay in the body, only the grain is baked); plates with their rim kept real, only the top side baked, first the mint `kf_plate_b` (`kf_plate_a1..3` may be replaced by new leaf corals); `kf_brain` only beyond 6 m, ridges kept at the outline, shown in the sun. Not: tiers, fans, staghorns, thickets, pillars; they are all outline.

The skin caps paint at .64 in its brightest channel: openness baked into a brighter paint disappears in the sun.
