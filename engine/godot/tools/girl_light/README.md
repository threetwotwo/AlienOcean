# The girl, light enough to play (25 Dec 2026)
The finished film model (project files `plans/girl_body/redesign_dec22/src`, thread "Bring the girl to film quality") made into the body the game draws.
Result: `assets/girl/light` (girl.glb, girl_bind.json, four sheets). Drawn by `adapters/godot/girl_model.gd`; switch `AO_GIRL_BODY=girl`. Look at her: `tools/girl_film.gd` (plain sand, a minute to load), `tools/girl_garden_film.gd` (calm garden).

Order, inside a copy of the film model's `src` as /home/user/gd with these four files in `game/` (Blender's Python 5.3, xatlas, scipy, meshoptimizer; about 3 minutes in all after the film model is built):
1. Film model in the pose REST (the base body's own pose, arms out): poses.py, rehead.py REST warm, hairs.py REST wet, then the dressing of place.py -> `/tmp/worn_REST.pkl`.
2. `low.py`: every piece loses triangles, its points stay points of the full piece, so colour, face shapes and weights carry over. 9 million triangles to about 77,000.
3. `bake.py`: one sheet of paint and one of relief for the suit, the same for skin; her face gets the most room.
4. `rig.py OUT_DIR` (with `hairlow.py`): joints. The base body's weights, the neck in two, the forearm in four; the pack rides the back, the skirt hangs on 12 hinges at the belt, the curl on 3, the bob on 8. Three versions by distance (0, 4.5, 13 m).

A new face or suit from the film model needs steps 1 to 4 again and nothing in the game.

Measured here
- Hands are 1.24 of the base body's, so `BodyLengths` hands the rig longer fingers; the boots' soles lie 111 mm under the ankle (bare foot 58), so it hands it that plate too.
- A mesh with face shapes is culled by the box it was made in, not by its joints: the skeleton must stand where she is, not at the world's origin, or her face goes when she has swum a few metres.
- Materials on the M1 (tools/m1_weight, pixel program): suit and skin 6,520 instructions, hair 6,430, eye 6,350.

Open
- On land the thick boot's toe goes 14 to 26 mm into the ground as it swings: 36 cases of tests/test_body_stress.gd that begin on land fail with this body (of the cases run so far no swimming or riding one does). The rig was tuned for a bare foot.
