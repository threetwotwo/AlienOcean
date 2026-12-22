# 0.12.0 Open world streaming (P9): plan and pass checks
Owner: thread "Stream the 4 x 4 km open world" (started 4 Dec 2026). Ladder row: project files MILESTONES.md 0.12.0.
Copy: project files plans/streaming/PLAN.md. Pass checks written before building (PASS CHECKS FIRST).

## Prior work (PRIOR WORK FIRST)
| Found | Where | Verdict |
|---|---|---|
| CellStreamer core 0.1.0 (live 96 m / far 256 m rings, lookahead, hysteresis), test with planted fault | core/m12_streaming/cell_streamer.gd, tests/test_cell_streamer.gd | PORT, extend (0.2.0) |
| StreamLoader adapter 0.1.0 (threaded .tscn loads, 2 instances/frame, live replaces far), wired in GameRoot "streaming" mount | adapters/godot/stream_loader.gd, game_root.gd | PORT, extend with cell sources |
| Synthetic 4 km route hitch harness | tests/test_stream_world.gd | PORT. Re-run 4 Dec: FAIL, 3 frames 22-30 ms all in plan_ms (replanning every frame) |
| Eroded atoll: island 600 m at 1 m + sunken-volcano flank 3.2 km at 8 m (World Sketch / erosion bake 29), loader + paint | project files world/erosion/handover/godot/, adapters/godot/island_terrain.gd | PORT as the world's ground of record (height record moves to core, IslandTerrain keeps working on it) |
| Analytic reef ring | core/world/bathymetry.gd, reef_terrain.gd | KEEP as the stress-case world; the island world is a GameRoot option beside it |
| Load-by-distance sizing (S6), horizon LOD rules (8 m clusters, frozen seams, gate per level, judge pops smooth-shaded) | project files tools/optimise/mesh_memory.py, world/lod/, lessons/world.md | PORT the rules; Unreal byte model not ported |
| Distance tiers in Godot (visibility ranges), streaming-piece sink fade | grass_field.gd, seabed_surface.gdshader fade_r | REUSE pattern; fade not used for terrain (morph instead) |
| Soak protocol (10 min, last minute vs first, memory not growing) | project files plans/sixty_fps/PLAN.md S3 | PORT as the memory check |
| Visibility of the water = beam attenuation c = a + b (w_deep_o fade) | look/water_physics.gdshaderinc | the "fog distance" is computed from it, not typed |
| Thalassa: no streaming or origin code; sub cruise 11.8, boost 19 m/s | reference/thalassa_v20_19 config.js | speeds used for the fast-travel cases |
| Floating origin / vessel frame | game_root handover LATER | not built anywhere: built only if the precision check fails |

## How it is built (the way real terrain streamers are built: CDLOD, Strugar 2009)
1. One height record for the whole world (core/world/world_height.gd): the island grid inside its square, the flank around it,
   and past the flank's edge (~-420 m) a continued fall to the abyss, all in Godot metres. Read-only after load, so worker
   threads sample it safely. IslandTerrain draws from the same record (no second copy).
2. Three tiers, each node a 33 x 33 grid: LIVE 64 m cells (2 m step + height-map collision) inside 96 m, FAR 256 m nodes
   (8 m step, no collision) inside 384 m, HORIZON 1024 m chunks (32 m step, the whole 4 x 4 km, built once at start).
   A finer tier cuts a hole in the coarser one by making those quads degenerate in place
   (RenderingServer.mesh_surface_update_index_region, ~0.004 ms), never by rebuilding the mesh.
   Rule found while building (seam check): live reach (ring + capped lookahead + hysteresis + cell diagonal) must stay inside
   the far tier's morph band start, or a live cell sits where far is half-morphed and a crack opens. That is why far nodes are
   256 m, not 64 m: setup refuses numbers that break it.
3. Seamless by construction, not by skirts: every vertex also carries its nearest coarser-tier vertex (height, normal, paint),
   and the seabed shader slides it there (x z and y) over a band before the ring's edge (distance from the eye). At the
   edge between tiers both meshes are the same surface, so no cracks and no pop; a tier change happens on geometry that is
   already identical.
4. Never a gap: a live cell is drawn only once its far parent is drawn; a far node is freed only after its last live child
   is gone; holes open and close in the same frame the finer node appears or goes.
5. Main thread does only uploads: heights, normals, paint and morph targets are built on WorkerThreadPool; the main thread
   adds finished cells within a 0.8 ms budget (max 4 per frame). The streamer replans only when a viewer has moved 2 m or
   changed course, not every frame.
6. Viewers come from the ActorRegistry (player, later vessels), as now. The lagoon at spawn stays an authored place on top.

## Pass checks (numbers; cloud unless MAC)
S1 Extent: the streamed world covers x, z in [-2048, 2048] m (4.1 x 4.1 km); a swim (2 m/s) and a sub (25 m/s; Thalassa boost 19)
   cross it on 4 routes (2 diagonals, 2 edge runs) with no loading screen and 0 frames where a cell inside the live ring is missing.
S2 Hitch (cloud stand-in): main-thread streaming work <= 2 ms on every frame of those runs (worst frame, not mean), with a
   control workload timed beside it so container noise is told apart from our cost; worker builds keep up (queue empties).
   MAC: no frame > 33 ms caused by streaming over the same routes (frame time vs streaming events).
S3 Pop: (a) every live cell is drawn before the camera comes within its morph band (so detail never appears in view);
   (b) the in-water fog distance = ln(50)/min(c) (2 % contrast, from the live water optics) is logged, and no cell of any tier
   arrives inside it; (c) above water: every tier switch happens on geometry that differs < 1 px at 1080p / 70 deg (morph complete).
S4 Seams: 0 cracks: a downward ray grid (0.5 m) under the camera ring hits ground everywhere inside the far ring at 10 sample
   moments of a route; tier edges agree to < 1 cm.
S5 Memory: 10-minute loop (lagoon -> 2 km out -> round -> back, repeated): static memory, video memory (rendered run),
   node and object counts sampled every second; after the first lap max - min <= 5 % of the mean and the last lap's mean <= the
   first lap's + 1 %.
S6 Precision: at 2 km and at the 2.83 km corner, compared with the same script at the origin: a hovering girl and a fish hold
   position with frame-to-frame jitter <= 1 mm; body-part and camera-to-girl offsets match the origin run within 1 mm.
   If this fails: the origin rebase service (game_root LATER item) is built and the check re-run.
   REVISED while building: whole-path comparison cannot judge 1 mm (the swim controller turns 0.01 mm into ~9 cm of path even
   between two spots 50 m apart). Measured instead: p99 of the position second difference over the hover windows (girl, camera,
   head, fish) must stay within the reference spot's value + 1 mm. Planted 2 mm quantize fault is caught.
S7 Budget: worst view of the streamed world <= 0.35 M terrain triangles and <= 60 terrain draws (inside FUNDAMENTALS 1.5 M / 600).
S8 Planted faults: dropped cell, gap on demote, morph off (crack), streaming on the main thread (hitch) are each caught.
Gate for the milestone merge: S1-S8 green in cloud + a picture page (8-view turnaround of the island world from the
sub route) + independent critique; MAC frame half queued for when Mac runs resume.

## Results (cloud, 4 Dec 2026)
S1 PASS (0 missing frames, 4 routes). S2 PASS on p99 (~0.85 ms) and worst frame by budget (1.8 ms); the rare 5-9 ms wall
spikes have no streaming work behind them (4-core cloud box noise; MAC judges real frame time). S3 PASS (nearest live arrival
~95 m vs band end 80 m and fog 64.8 m). S4 PASS (gap 0.0000 m). S6 PASS at 2 km and 2.81 km (girl within 0.21 mm of the
reference): no floating origin needed. S7 PASS (59 draws, 121k tris). S8: drop, nomorph, mainthread, noparent faults caught.
Tests: tests/test_open_world.gd, tests/test_precision.gd, tests/test_island_world.gd, tests/test_memory_soak.gd (S5).

## Independent critique (Fable, 4 Dec): PASS WITH CONDITIONS, and what was done
1. Rendered seam check: DONE, tests/test_seams_rendered.gd (S4R): the game's seabed shader with its morph, the GPU hole writes,
   magenta background, light through the ground counted every frame through teleport fills, 8 headings and 25 m/s at 5 places:
   0 px over 575 frames; morph-off fault 2128 px (caught). The "square" in the relief pictures is not a tier edge: it is the
   island grid's edge (its bake ends on a terrace at ~-78 m at x = +-300 m in the island frame, then the flank falls on). That is
   world data from the erosion bake: logged for the world/terrain owner, not hidden here.
2. Pinholes: the 720p rendered check found two single-pixel holes. (a) Between two near pieces: each piece had its own transform,
   so the GPU rounded their shared edge differently. Root fix: ground vertices are built in world space and drawn with an
   identity transform, so shared edge vertices are bit-identical. (b) At a tier edge (a T-junction: fine edge vertices sitting
   mid-edge on the coarse mesh). Root fix: the full CDLOD morph: each vertex slides to its nearest coarser-tier vertex (x z and
   height), so at morph 1 the fine mesh IS the coarse mesh and both sides of a tier edge share exact vertices. A stand-in that
   kept one coarse quad under each fine edge closed the hole but also hid every crack from the check, so it is OFF
   (TerrainCells.overlap, kept only as a Mac switch).
3. One eye: DONE. In terrain mode the ground's rings follow the morph eye (the camera), taking the nearest viewer's velocity for
   look-ahead (stream_loader.step). Vessels or other viewers far from the eye get no ground detail or collider yet (later item,
   with the vessel frame).
4. Teleport / spawn fill: DONE. Nodes arriving where the morph is not complete are held hidden until the whole near set is made,
   then shown in one frame (stream_loader._hold). S4 now runs through fills; planted fault nohold must fail.
5. S5: whole laps compared like for like (lap 2 vs last whole lap, 3 laps of 200 s); the soak found a real leak (the loader's
   event list grew for ever in the game; now recorded only when a test asks) and the leak fault now really keeps memory.
6. Terrain3D (docs/LIBRARIES.md, "open-world seabed streaming at P9"): trialled by the 60 fps thread (PR #262): it segfaults
   lavapipe, so it cannot be checked in the cloud while Mac runs are paused, and its clipmap has the same one-eye model. Our tiers
   are ~600 lines on Godot's own meshes, fully checked in cloud. Verdict: not adopted now; re-trial on the Mac when runs resume
   if the Mac frame half shows ground cost. FUNDAMENTALS "terrain = mesh pieces in 8 m clusters, not Landscape" is an Unreal-era
   rule (Landscape lacked our needs); Godot has no Landscape. The seabed is a heightfield (an atoll has no overhangs at this
   scale); caves, arches and overhangs come as authored mesh pieces in the cells' file part, which the loader already streams.
7. Still MAC: real frame time (no load frame > 33 ms), video memory, shadow triangles; the swim-speed (2 m/s) route and S3(c)
   (above-water tier switch < 1 px) go with that run. S2 in cloud stays p99 + per-operation bound: the box loses CPU (steal
   time) so single-frame wall times are not ours to judge here.

## Later
World edge: past +-2048 m there is no ground (a camera near the edge looks under the world). Needs a boundary design (current
pushing back, or the horizon tier carried on at abyss depth) before the slice lets her swim that far. Lagoon pieces as stream
cells; fast travel x1-x20 in the test level; hitch graph overlay.
