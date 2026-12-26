# Atlas, the Lop (companions thread, 26 Dec 2026)
The scouting companion: equipment of the corporation's mission (look: project files `plans/companions/MISSION_LOOK.md`; what he does: `ATLAS.md` there; everything a hand holds: `GRIPS.md` there). Picked by Gary on 26 Dec.
- `field.py`: smooth fields melted together and turned into a mesh. `lop.py OUT_DIR`: the fine body with its joints (about 3 minutes). Shared parts come from `tools/small_sub/mission_kit.py`.
- `lop_pose.py`: every pose of blades and arms. `adapters/godot/atlas_rig.gd` holds the same numbers for the game; change both together.
- `lop_fold.py atlas.blend`: 26 steps of the arms coming out and going to work; no two parts may cut through each other.
- The arms (v3, Gary: "tucks in neatly and folds out"): each lies in a slot of its own; the outside of the upper arm is his skin, as an aircraft's wheel leg carries its door. `QUICK=1 lop.py` makes a rough body in a minute to try a mechanism.
- `atlas_game.py atlas.blend OUT_DIR`: the three game weights. `lop_shot.py`: pictures in any pose, black or lit.
- `parts.py`: eye, jets, tail light, shoulder ball. `skin.py`: his painted skin, two pictures made from the fine body (direction and openness; rubbed edges, silt, ochre, letters), for the two nearer weights. Shade and silt are measured on the fine skin and laid evenly along it, else every edge shows the light body's triangles as teeth.
- Moods (`MOODS` in `lop_pose.py`, the same in `atlas_rig.gd`): eyelids, wings with their second joint, and where the eye looks. `lop_moods.py atlas.blend`: no two parts may cut through each other in any of them. A wing that hangs may not turn its tip in: it meets his cheek; from 12 degrees up it may.
- `LODS=0 atlas_game.py`: only the near weight, for trying things. `tools/atlas_held_film.gd`: does she hold him well.
- See him in the garden: `tools/companion_look.gd` with the words `blades=` and `arms=` at the end of a line.
- Tucked in on a ship (`TUCK` in `lop_pose.py` and `atlas_rig.gd`; change both together): `tests/test_atlas_perch.gd` writes how the game folds and frees his wings, `lop_tuck.py atlas.blend perch_wings_standing.json` checks every step with the fine body (nothing may touch) and prints the room he needs in the dish.
- `lop_golden.py atlas.blend tests/golden/atlas_lop_poses.json`: the joints in ten poses and all moods; `tests/test_atlas_rig.gd` holds the game's rig against them. Run it again after any change to `lop_pose.py`.
- Through a round door: with the blades hanging he needs 0.76 m, swept back (25, 62) 0.69 m, straight up (150, 0) 0.49 m going top first. The small sub's door is 0.78 m, so he sweeps his blades back to board.
- In the game: `core/m39_companion/companion_flight.gd` (where he is), `atlas_mind.gd` (what he looks at, when his arms come out), `adapters/godot/atlas.gd` (his drawn body). He swims in the calm garden: `"companion": "atlas"` in its profile.json. A ship tells him it is there (group "vessels"): he goes round its hull, and flies before it while she drives.
- `tools/atlas_film.gd`: him beside her in the calm garden, measured (headless, about 2 minutes) or filmed.
