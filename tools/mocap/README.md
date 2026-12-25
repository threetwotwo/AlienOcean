# tools/mocap: measure gait the same way on mocap and on a procedural rig

Portable (numpy only, no project names). Used by the girl's body work to calibrate procedural motion against real people.

- `bvh.py`: BVH reader + forward kinematics.
- `gait.py`: gait metrics on a stick figure (18 landmarks, y up). Contact = heel or toe low and slow (hysteresis). Lengths in
  leg lengths, speed and cadence also Froude-scaled (`speed_fr` = v / sqrt(g L), `cadence_fr` = steps/s * sqrt(L / g)) so a girl
  and an adult compare. Curves over the left gait cycle: knee, hip, foot pitch, shoulder swing, elbow, pelvis bob/list/yaw,
  chest twist, trunk lean, foot clearance. `arm_lag` = first-harmonic phase of the left arm behind the right thigh (share of a cycle).
- `compare.py`: table of rig dumps vs reference clips. Rig dumps come from `tests/test_body_stress.gd` with `BS_STICK_DUMP=<dir>`.
  `python3 compare.py --rig dir/B81_60.json:2:6:walk --ref ~/.cache/mocap/cmu/16_15.bvh:walk16`
- `swim.py`: swim metrics on the same stick figure, measured the way the swimming papers measure the underwater kick (heave of
  each landmark about its own path, kick phase from the toes, first-harmonic lag down the body, knee / hip / ankle ranges,
  centre of mass heave and speed swing within a kick, wrists in the body's frame, glide factor). Lengths in body heights.
  `python3 swim.py --rig dir/B101_60.json:9:17` / `--ref 126_06.bvh` (prone clips on a support: shapes only, no water timing).
  The rig's gate is `engine/godot/tests/check_swim_calib.py` (J71).
- `fetch_cmu.py`: downloads the clip set (walks, runs, moves, prone swim strokes).
- `people_walk.py`: recorded walks, runs, turns and stops of real people laid on the finished girl, written as tables to `engine/godot/assets/girl/walk/`;
  `core/m04_body/people_walk.gd` plays them. Films: `engine/godot/tools/girl_walk_film.gd`. AO_GIRL_WALK=own shows her old walk made of rules,
  calm or springy one mood only; without it she is calm, and springy now and then (`body_rig.gd` `_pw_mood`).
- `selftest.py <walk.bvh>`: a real walk measures as a walk; planted faults (frozen arms, arms a third of a cycle late) are caught.

Licences: CMU Graphics Lab Motion Capture Database, free for research and commercial use. Credit: "The data used in this
project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217." BVH conversion by
Bruce Hahne (cgspeed), no added restrictions. 100STYLE (CC BY 4.0) is in the girl's walk, credit: `engine/godot/assets/girl/walk/CREDITS.md`. Refused: LAFAN1 (CC BY-NC-ND),
Bandai Namco dataset (CC BY-NC 4.0): non-commercial.
