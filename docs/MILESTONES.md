# Milestones (each one is a MINOR version; see VERSIONING.md)

A milestone is written here, with its pass checks as numbers, before work on it starts. When it passes, the owner
adds the CHANGELOG entry and bumps VERSION. Gary approves every milestone merge.

Ladder approved by Gary 4 Dec 2026 15:10Z ("Proceed, streaming before 1.0"), thread "Plan milestones to the vertical slice".
Page: https://claude.ai/artifact/MKMhM4uB58C5KJfnhTmNp2. Prior work kept: the old rows below, engine/godot/README P1-P9,
plans/test_level/PLAN.md, ceiling rubric v1 (plans/flow/ceiling_scores/, mean 36 on 21 Nov), tools/probes/gate.py
whole-creature rows, FUNDAMENTALS budget, plans/perf/PLAN.md presets, girl stress suite.
Percentages are estimates, not scores. MAC = needs a Mac run (paused; cloud stand-in checks run meanwhile).
Numbering is expected finish order; milestones run in parallel.

| Version | Milestone | Pass checks | Owners | State (4 Dec) |
|---|---|---|---|---|
| 0.6.0 | Godot foundation + test level (T1 + T1.1 gaps) | 3,600 ticks + 600 frames, 0 script errors, 0 missing assets; 7/7 teleports clear; 12/12 toggles round-trip, no frame > 33 ms; F8 report + planted fault | test level (done) | all pass in cloud; Gary opened it on the Mac 28 Nov; T1.1 gaps closed or not-a-gap. Ready to file (~95 %) |
| 0.7.0 | Hero trevally, whole creature (maker) | rubric v1: eyes, head/body, coat, fins each >= 45, mean >= 50; gate whole-creature joins (eye-socket, fin root, head-body, tail root, coat across borders) + whole-creature watertight; coat grown (0 placed marks, CT1-CT3, values inside photo ranges); PF1-PF9 on all 28 records with ray-fan paired fins (HP-FINBASE-1 closed); same checks on snapper, grouper, damsel, no board regression; 8-view turnaround beside photo + Fable critique "built like the real fish" | Paint (coat), Fins (paired fins), Creature maker (head, eyes); scorer: "Rescore fish against the ceiling" | ~45 % |
| 0.8.0 | Hero fish alive in the lagoon (P3) | export X1-X5, collision, 3 LODs, EXP-HEAD-1/INT-1/FIN-1/LOD-1 closed; rubric motion >= 45 (31 on 21 Nov); tail beat from record; no jitter at 30/60/120 Hz; 160-fish school <= 300 k tris at key frame (cloud), <= 1.6 ms (MAC); lagoon render beside photo, all LC look rows green | Export fish, Fish schools, Creature maker (swim clips) | ~40 % |
| 0.9.0 | Girl, camera, controls (P5, P6, P7) | stress 112/112 at 20/30/60/120 Hz; stride 1.05-1.55 leg lengths, foot roll 67-97 deg, arm lag <= 5 %; 20 scripted 3P->1P->3P blends, no cut/clip/frame jump; gamepad first, all input via InputMap, remapping | Girl mocap + key poses, Player UI/gamepad | ~60 % |
| 0.10.0 | Steady 60 fps on M1 Pro (P1, P2, P8) | MAC: Performance preset 1080p, worst lagoon view with school + girl: mean <= 16.7 ms, p99 < 20 ms over 10 min swim; Quality preset full screen: mean <= 14.0 ms, p99 < 16.7 ms over 10 min free swim, every bench station mean <= 14 (Gary 6 Dec 09:15Z, audit plans/perf/AUDIT_quality_60fps.md; was <= 33 ms; visible trades only by his picks); 0 GPU hangs; memory flat within 5 %, clear headroom on 16 GB. Cloud now: <= 1.5 M main tris, 0.75 M shadow, 600 draws, per-feature cost table | Reach 60 fps, Sea speed, Mac tests (when runs resume) | ~40 % (Quality 35.7 ms, Performance 17.5 ms: 10 min swims 6e84fa7, 6 Dec) |
| 0.11.0 | Look + water verdict (P4) | independent critique rates game frames >= key frame v7c; 0 water artifacts (smear, halo, double image) in the test views; day, dusk, moonlit night, storm each pass critique; Gary's picks on the Style choices page | Look gap, Style choices, Bubbles, Art bible | ~60 % |
| 0.12.0 | Open world streaming (P9; old T3), as its own level: the World Sketch atoll, sharing ground material, water, light and settings with the lagoon slice (Gary 5 Dec: two levels) | swim + fast sub across >= 4 x 4 km, no loading screen, no load-caused frame > 33 ms, memory flat within 5 % over 10 min, no pop inside fog, 1 mm precision at 2 km (MAC for the frame-time half) | Stream the 4 x 4 km open world (reef life: Grow reef life across the atoll) | cloud half done (S1-S7 pass, PR #281); MAC half pending; look iterated from all angles |
| 1.0.0 | Vertical slice | one build on main with two levels, the lagoon slice (0.6-0.11) and the streamed atoll (0.12), entered from one menu, both passing their checks (Gary 5 Dec: both levels in 1.0); 30 min cloud soak, 0 script errors; MAC 10 min run at 60 fps, then Gary's one gameplay playtest; fallback tag + CHANGELOG | coordinator; Audit the automated tests (soak) | 0 % |
| 1.1.0 | Three more finished species | snapper, grouper, damsel rubric mean >= 50, no species code | creature maker | outline |
| 1.2.0 | Field Bio-Log + documentary loop | port Thalassa observation camera; scan, film, log a species | gameplay | outline |
| 1.3.0 | Second habitat | same fps and look bar | | outline |
| later | New species from text | long goal | | |

## History (rows before 4 Dec 2026)

| Version | Milestone | Pass checks | Status |
|---|---|---|---|
| 0.1.0 - 0.5.0 | Unreal era (see CHANGELOG.md) | as recorded then | done |
| (0.6.0 old row) | First milestone of the new start | to be written by the coordinator once the engine decision, the fish restart plan and the gameplay module plan land (threads "Decide whether to move to Godot", "Restart fish modeling the professional way", "Build the core gameplay modules", 27 Nov) | not yet written |
| 0.6.0 | T1 Godot test level: first open on the Mac (plans/test_level/PLAN.md, page https://claude.ai/artifact/B23VKfa417ghw11jDKoCbm) | 3,600 ticks + 600 frames, 0 script errors, 0 missing assets; 7/7 teleports clear of hulls; 12/12 toggles round-trip, no flip frame > 33 ms; F8 report test + planted fault; panel within 1 % of Performance monitors; assets.lock md5 match on Mac | built 28 Nov (PR #84): cloud checks pass (15/15 switches); Gary's first Mac run 9-28 fps -> 15 gaps (PLAN.md T1.1); Mac bench key-frame 83 ms full Retina, 28 ms half-res FSR (now default); grass rebuilt; waiting on Mac re-bench + merge |
| 0.6.1 | T1.1 gaps from Gary's first Mac run (PLAN.md T1.1) | each of 15 gaps closed by its owner with its check, or marked not-a-gap with evidence | in progress 28 Nov: gaps 3-5 fixed (#103, #105), 6 grass + 1 render scale done here, 13 not a gap |
| 0.7.0 | T2 stress stations (sea, depth, body course, crowd) | feet slide <= 1.5 cm, sink <= 1 cm, 30/60/120 Hz identical; sea fold 0 % B0-B12; Snell's window radius within 2 %; fish cost curve 30-2,000 | proposed |
| 0.8.0 | T3 open world streaming (P9) | 4 x 4 km, no load frame > 33 ms, memory flat within 5 % over 10 min, no pop inside fog, 1 mm at 2 km | proposed |
| 0.9.0 | T4 slice verdict on the Mac (P1-P9; was "0.7.0" in engine/godot/README.md) | P1-P9 as written; stop rule P1/P4/P9 | proposed |
| 1.0.0 | Vertical slice: girl + camera + one hero creature in the calm lagoon, 60 fps on M1 Pro 16 GB | to be written | |
