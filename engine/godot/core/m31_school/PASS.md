# M31 fish schools: pass checks (written before the build, judged by tests)

Owner: fish school thread ("Build the fish school system"). Source of the rules: the Nov 1 2026 paper "Fish Schools at
Sixty" (project files papers/systems/schooling/), its numpy prototype (research/schooling/school.py) and the Unreal
school lab schoollab v1-v87 (schools/). Run: `tests/run_school.sh` (all) or the single tests below.

| ID | Check | Measure | Bar | Test |
|---|---|---|---|---|
| S1 | Port | GDScript step vs numpy school.py ao step (shared random stream), 60 fish, startle wave through the school | steps 1-40 worst < 0.001 BL; after: <= 10 % of fish on another branch (32-bit vs 64-bit floats), < 0.1 BL | test_golden_school.gd |
| S2 | Same school as the paper | P, mean nearest neighbour, speed, 3 seeds, 300 fish, after 20 s | within 10 % or two seed spreads of the reference (open: numpy school.py in the same setup, P 0.988, NND 0.833, 1.93 BL/s; lagoon: schoollab REF P 0.59, NND 1.02, 0.39 BL/s). Changed 27 Nov: schoollab's open REF (NND 0.80) is a different implementation, 4 % under school.py | test_school.gd S2 |
| S3 | No fish through rock | fish inside any rock box, every step, trevally through a 9-rock reef and under an overhang, 60 s | 0 | S3 |
| S4 | No explosion | NaN, speed, spread from the centre | no NaN, speed <= burst + 2 BL/s, spread < 60 BL | S3 run, S9, monkeys |
| S5 | No clumping | min nearest neighbour; share of fish closer than 0.3 BL | min >= 0.2 BL; share <= 3 % | S3 run, S9, monkeys |
| S6 | Cohesion | largest group linked by gaps < 3 BL | >= 85 % after the reef | S6 |
| S7 | Frame-rate free | positions after 300 sim steps at 30 / 60 / 120 fps, threaded and main thread | worst < 0.0001 BL | S7 |
| S8 | Calm girl (no-harm tone) | she swims through at 0.6 m/s: startled fish, gap to her body, cohesion 10 s later | <= 5 % startled; gap >= 0.9 x keep-out; >= 85 % one group | S8 |
| S9 | Rush | she darts in at 2.5 m/s, 5 seeds: wave reach (fish bursting or agitated); cohesion 15 s later | median >= 30 % reached by the wave, every seed >= 85 % regrouped | S9 |
| S10 | Cost (cloud CPU) | worker step, main-thread ms a frame, 120 fish | step <= 6 ms (a 30 Hz step has 33 ms on its worker); main mean <= 0.8 ms, p95 <= 1.5 ms | S10 |
| S11 | Calm-diver circling (Thalassa) | girl hovering 6 m from a trevally school, 25 s: mill about her, share in the 2.6-12.5 m band, startles, closest fish | mill >= 0.5; >= 70 % in band; <= 5 % startled; closest >= 0.6 m | S11 |
| S12 | Silent observation ring (Thalassa) | observer kind, ring 4.8 m, 30 s: share of fish within 0.6-1.4 x ring | >= 70 %, S4-S5 hold | S12 |
| S13 | Ride escort (Thalassa) | ridden manta (kind ride, 1.2 m/s) past a trevally school, 20 s: share within 14.5 m, heading along with it, startles, closest | >= 70 % near; heading >= 0.7; <= 5 % startled; closest >= 1.2 m | S13 |
| S14 | Maker export in the school | when assets/creatures/<asset>/ is present: 3 LOD meshes, body length = extras body_length_m, body spans s 0..1 in the school frame, beat at each envelopes_by_speed U = its beat_Hz and at steady.U_rec = record f; below U_min a slow fish (U_min/2) beats then glides (glide 25-60 % of the time), a cruising fish never glides | all hold (SKIP when the gitignored glbs are absent) | S14 |
| S15 | Drawn upright | FishSchool.fish_basis for 24 headings x pitch -50..50 deg: back up (up . world up = cos pitch), heading kept, right-handed, positive bank rolls the back toward the fish's left | all hold (added 28 Nov: schools were drawn upside down) | S15 |
| S16 | No twitching (drawn) | 120 trevally (export when present), 10 s at 60 fps, drawn raw and zero-twitch: per fish per frame turn jerk, bend step, swim-speed rate; steady/phrase mode flips; drawn heading vs sim heading | zero-twitch: turn jerk p95 <= 40 rad/s^2, bend step p95 <= 0.06, <= 6 flips per fish-minute, heading within 20 deg (p95). Raw measured 28 Nov: jerk 510, bend step 2.47, 7.4 flips (fails) | S16 |
| S17 | No clones (drawn) | 120 trevally (export when present), 6 s then 30 frames: drawn size CV, tail-beat phase resultant, body-bend spread, share of phrase-swimming fish gliding at once; per-fish variation on vs off | size CV >= 0.10, phase resultant <= 0.3, bend SD >= 0.2, drawn heading SD >= 12 deg (28 Nov: 8.1 alike, 13.7 own), never >= 90 % gliding at once. Measured 28 Nov: off 0.053 / 0.10 / 0.154, on 0.086 / 0.078 / 0.293 | S17 |
| S18 | Graded alarm (schoollab v31) | the S9 rushes: share of the school bursting vs share the wave reaches | median burst <= half the reach and <= 30 % (28 Nov: burst 22 %, reach 68 %; before D9 every hop burst, 40 %) | S18 |
| S19 | Shallow water | 160 trevally at 52 cm in 4 m of water (floor y -20, surface -16), 40 s | nobody within 0.75 m of the surface or 0.4 m of the floor, NND >= 0.9 BL (28 Nov: 1.74 m from both, NND 0.98) | S19 |
| F1-F11 | Fish senses (D11) | see SENSES_PASS.md | all pass | test_fish_senses.gd |
| S27 | Fixed school clock (perf_runner --school-t, 14 Dec) | 60 trevally (threaded) stepped 3 s, restart(2 s); stepped 77 more frames at 1/45 s; restart(2 s) again; a fresh school stepped 2 s at 1/60 s | every fish's sim position and drawn heading identical restart vs restart (0.0) and restart vs fresh (< 1e-6 m); planted: stepping on without restart moves them (> 1 mm) | S27 |
| S21 | Lead path (D10, v8 life 13 Dec 2026) | 120 juvenile trevally (0.18 m) on a closed 30 m loop round a rock, 60 s: largest group, share within 3 m of the path, plan long/short axis, school centre to the travelling point (median), fish in rock | >= 85 % one group; >= 80 % near the path; aspect >= 1.5 (strung out, not a ball); centre <= 5 m behind; 0 in rock (13 Dec: 0.91, 100 %, 3.7, 3.9 m, 0; --fault: 2941 inside) | S21 |
| S22 | Hero fish (count 1, v8 life) | one wrasse, home tether 0.6 m beside a rock, 60 s: farthest from home, distance swum, in rock | <= 1.5 m (V8 brief rule 14: small fish within 1.5 m of their host); > 3 m swum; 0 in rock (13 Dec: 1.28 m, 12 m, 0) | S22 |
| S23 | No white fish (fish lever b, 13 Dec 2026) | every shipped school asset (each record's asset and its _nemo/_abzu candidates), all LODs | every non-cornea surface samples a coat texture; planted untextured far surface caught (13 Dec: 3 assets, 31 surfaces, 0 untextured; before the fix caranx_melampygus_nemo and thalassoma_lunare LOD1/LOD2 had none) | S23 |
| S24 | Second species group (v8, 13 Dec 2026) | 20 sergeant majors (record damsel, stand-in sim, home 0.8 m) over a 1.2 m rock, 60 s after 10 s settle | centre <= 1.2 m from home, <= 10 % beyond 2 m, 0 in rock, NND >= 0.3 BL (13 Dec: 1.13 m, 0 %, 0, 0.04 m) | S24 |
| S25 | Floor under an overhang (13 Dec 2026) | 40 juvenile trevally (0.2 m) round a home under a 2.4 m table-like plate (underside 1.2 m over the sand), 30 s | <= 5 % of fish-steps under the plate within 0.15 m of its underside, 0 in rock (13 Dec: 0.0 %; before the fix 90.3 %) | S25 |
| S26 | Drawn pitch in a lagoon school (13 Dec 2026, A24 critic "near-vertical fish") | 160 trevally tethered in 2.4 m of water, smooth drawing, 40 s | drawn pitch max <= sim cap + 6 deg offset (13 Dec: drawn max 15.9, p99 8.0; sim max 15.1). Same at the coherence shot: life_probe 0.3.0 pitch/roll per school, all schools <= 11 deg pitch, <= 13 deg roll | S26 |
| S30 | Spacing structure (A9, 18 Dec 2026) | 160 trevally (52 cm) in 2.4 m of water, 40 s | NND CV >= 0.22 (no lattice), inner-half NND <= 0.85 x outer half (packed core); planted even spacing fails (18 Dec: 0.254, 0.67; even 0.095, 0.92) | S30 |
| Planted fault | swept guard and rock push off | S3 must FAIL | caught | --fault |
| Monkeys | random reefs, species, sizes, actor paths, 30/60/120 fps, threaded or not | S3-S5 every step | all pass | --monkey N |

## Budget on Gary's Mac (M1 Pro, 60 fps = 16.7 ms)
- Main thread: <= 0.3 ms a frame per 120-fish school on the Mac (world queries staggered 1 in 4 fish a step + one swept ray
  per fish near rock + MultiMesh upload); all schools together <= 1.0 ms (FUNDAMENTALS: 16.7 ms frame).
- Worker: the step runs off the main thread; <= 4 ms per 120 fish per 30 Hz step (cloud ~4.5 ms; the M1 P-core is faster).
- GPU: stand-in mesh LOD0 ~700 triangles within 12 m, LOD1 ~250 to 30 m, LOD2 ~60 beyond: 120 fish all at LOD0 = 84 k
  triangles, 3 draw calls a school (FUNDAMENTALS: 1.5 M triangles, 600 draws, 20 k instances).
- Stage 2 (when schools pass a few hundred fish or more than ~4 schools think at once): the GPU step (schoollab's GPU
  school, a compute shader), far schools think at a lower rate.
