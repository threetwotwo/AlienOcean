# Coral trees: pass numbers (23 Dec 2026)
Question: do the giant coral trees inspire awe, and does walking in under them still feel like a wood that closes, one hole of light, a seat, then up and over? Only Gary can judge that
(23 Dec 11:45Z: "megaflora that supposed to inspire and awe. Can we add a bit more character"; 11:46Z: "They can have story and habitats to several species too"; 12:06Z: "a forest canopy
consisting of way more coral trees"). These numbers find what would be in her way. * = our own guess.

| # | Number | Why |
|---|---|---|
| F1 | both visitors reach every place on their way without help | no tree stands in it |
| F2 | never stuck over 2 s; nothing before the camera over 0.5 s in both runs | easy to swim |
| F3 | without stops: start to stump 20 to 50 s, stump to cave 25 to 70 s, cave to the end 25 to 65 s* | no part drags |
| F4 | calm: 4 kinds filmed or more, 1 thing taken | the life of the grey level still works |
| F5 | 60 trees or more, all four giants standing | a forest |
| F6 | the new parts cost under 1 ms a tick (cloud machine, quiet) | |
| F7 | the underwater view is told this level's own depth, within 0.1 m | |
| F8 | 2,000 to 6,000 small corals on the feet of the trees, every mesh there, at most 4 trees bare | life at the roots, and something small beside the giants |

## Results
Round 1 (23 Dec 2026): low branches caught both visitors on the way out at (-11, -7), and each leg after it was late. The layout now keeps her way free of every branch from the sand to 5 m up
(tools/blockout/coral_trees_level.py, clear_of_her): trees turn, move a step, or are not planted. Then 7 of 7.
Round 2 (23 Dec 2026): all trees grown again (slimmer branch ends that leave the branch one after another, not all from one point), small corals at the feet, F8. 8 of 8.
Round 3 (23 Dec 2026, after an outside critic): finer tips, colour patches, truer shade, blue night. 8 of 8; the grey level still 13 of 13.
Not checked: frame rate on the Mac (no Mac runs for now); far versions of the trees are still thinned meshes, not volumes.
Round 4 (24 Dec 2026): far groups of fish (tests/test_far_place.gd). Three films corrected the check: at 30 m this water has taken them, silver trevallies on blue are specks, and a school that swims straight
away from her is dots. It now counts only fish nearer than 22 m that turn 8 pixels or more of their side to her. 160 snappers circle by the gate of the Sisters, 12 to 16 m from her way in; two bands of 150 and
120 cross before her over the crowns on the way to the Long Wall (135 or more seen at once from three different starts). None of 34,400 places in ground, rock or tree; nearest fish 13 m outside the hole of light. Still 8 of 8.
Round 5 (24 Dec 2026, key frame round): the forest has its own light grid; the four giants have ridges grown into their skin (tools/blockout/tree_grain.py) and a carpet of closed polyps (look/coral_tree.gdshader);
8 of 8, P1 to P3 too. The picture against its Blender key frame: plans/open_world_map/pictures/keyframes/coral_trees_dec24_r5.jpg. Not judged blind yet; not finished.
Round 6 (24 Dec 2026): rock on all 36 cliffs, sun from the gate's right, bark with open and closed families. 11 of 11. Key frame, blind judges (Blender to game): 7.7 to 5.4, 7.3 to 6.1, 7.6 to 6.6, 7.5 to 6.3 (sun behind the camera: flat), 7.7 to 6.9. Not finished: it must match the Blender picture. Left: sun on the sand is grey and soft, near corals too bright, bark speckle too even. Pair: plans/open_world_map/pictures/keyframes/coral_trees_dec24_r6.jpg.
The new Grandmother (27 Dec 2026): 11 of 11; who lives in the giants 6 of 6 (their places in the hollow stayed free, nothing moved); the night of the eggs 17 of 17. Her own checks (`tools/reef/kit/giants/check.py`): one closed body, doors .82 and .84 m free on each side of
her way, chimney 1.32 m. Blind judges, two in both orders, a version before the last: 6.8, the old Grandmother 5.8. Triangles in a picture about as before (6.0 to 7.6 million, before 6.5 to 12.9; both with shadows). Not checked: speed on a real GPU.

The wider Grandmother (27 Dec 2026): 11 of 11; who lives in the giants 6 of 6; the night of the eggs 17 of 17 (the soldierfish feed within 13.5 m of home now, so that all 26 are back when she rushes in: her wider roots had stretched their way home). Her own checks: one closed body, doors .81 and .82 m free
on each side, chimney 1.38 m, crown 2.3 m under the surface, 1.5 m or more to every neighbour, the level's way 1.2 m free at its tightest. Blind judges, new against the one before: new stronger in three views of four (7 to 6, 7.5 to 6.5, 8 to 6; close view 6.5 to 7), then one more pass on their notes, not scored again.
Triangles in a picture 5.9 to 13.1 million (before 7.2 to 12.5, both with shadows). Not checked: speed on a real GPU.

The new Sisters (27 Dec 2026): 11 of 11; who lives in the giants 8 of 8 with the visits through the real game (the batfish round goes through the new gate, all seven within 4.8 s; no animal had to move); the night of the eggs all passed. Their own checks: one closed body, every way free; G1 (four clouds or
more from six of eight sides) is not met: 3 to 5 clouds from most sides, 2 from two; the number was set for one single crown. One blind judge on the version before the last pass: new 6.8, the old pair 6.6; then one full pass on the ten notes, not scored again. Not checked: speed on a real GPU.

Two rocks beside the Sisters (27 Dec 2026, coral_trees_rocks_r7; Gary's yes 27 Dec 22:37 Bangkok): the way past them (tests/test_way_out.py --part) W1, W2, W3, W5, W6 passed; no rock nearer than a metre to a root; run_coral_trees no fails (F1 to F8), run_grey_giants G1 to G6, run_calm_garden G1 to G11 passed, shader slots, rock pieces, shader numbers green.
Two blind judges: five rocks at the feet lost to today's picture (85, 90, 65 % for today), two rocks beside the way won from the front (65 %) and lost from the side; then one more pass on the notes (lower, further back, quieter stone), not scored again. Not checked: speed on a real GPU.

The rock bed (28 Dec 2026, giants_r7, coral_trees_bed_r4; in the game on his yes, 28 Dec 19:46 Bangkok): run_coral_trees all passed (P1 to P3, F1 to F8), run_tree_shrimps, test_shells_place, test_young_tree, test_way_out, test_level_light, test_marine_snow passed; run_grey_giants G1 to G6, run_grey_bloom with the young tree, run_calm_garden passed (G10, the garden's own work, 1.02 ms a tick on this slow machine, main 1.00: not from here), run_grey_dwell all but the known D10 calm digger. The way past the rocks by the gate (test_way_out.py --part sandboxes/coral_trees/rocks_bed.json): W1, W2, W5, W6 passed, W3 not: 3.7 % of the drift (3 m2) stands at 37 to 41 degrees, limit 1 %; left, it does not show. test_place_speed: red in the same five points as the place before.
Her own checks: the Grandmother all (one closed body, two doors, room and chimney free), the Sisters all but G1 (clouds along the top), as before. Picture: 622 to 693 draw calls and 7.5 to 9.0 million triangles on arriving, at the Sisters 8.4 to 9.0. One outside critique, then one full pass on its notes. Not checked: speed on a real GPU.

Her main roots and their finer web (2 Jan 2027, giants_r9, coral_trees_bed_r5, coral_trees_crust_r3; Gary's card "Mix the two", 2 Jan 02:55Z; in the game on his yes, 2 Jan 2027 10:58 Bangkok): test_crust, run_coral_trees (P1 to P3, F1 to F8), run_grey_giants (G1 to G6), test_young_tree (Y1 to Y6), run_tree_shrimps, run_shells passed; the way past the rocks (test_way_out.py --part sandboxes/coral_trees/rocks_bed.json) as before: W1, W2, W5, W6 passed, W3 not (3.7 % of the drift stands too steep; left, it does not show).
Her own checks (check.py on look.npz): G1 to G6 passed, one closed body, doors .79 and .82 m, chimney 1.36 m. Of the roots' edge, 795 m long, 0.0 % lies flat on the rock. 91 small corals stay, 100 moved with their wood, none is gone. The Sisters and the trunk, limbs and crown are as they were.
Ten blind judges over five versions, always beside the game of the day with the same swimmer: the thick roots alone in the rising rock 65 from afar against 71 and 42 close up against 48; the mix 69 against 72 and 46 against 46; then one full pass on the notes, not scored again. Rough: close up, root and rock change colour in one line. Not checked: speed on a real GPU.

The small corals close to her (2 Jan 2027, "glow_close"; numbers set before the last pictures): beside a tree no dot of a small coral is burned out (all three colours over 200 of 255), and there is more form in them than before; arriving and at the Grandmother's door the picture stays: fewer than 2 dots in 100 move by more than 8 of 255. Measured (1280 x 720, 4 pm, the eye's meter on): at the tree "w4" 36.6 dots in
100 burned before, 0.0 now, form (mean step from dot to dot) 1.81 and 3.42; at "w8" 4.1 and 0.0; at the Grandmother's door 0.9 dots in 100 move, on arriving 1.25. Tests: run_coral_trees, test_program_fit, test_shader_slots, test_no_nought_power, test_place_light. Not checked: speed on a real GPU (one more light lookup a dot of a coral, no more pictures read).
