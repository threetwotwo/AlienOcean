# core/: engine-free game logic

Plain GDScript (RefCounted only: no Nodes, no scenes, no physics server calls), one folder per module, numbered by the
gameplay study (M01-M28) and from M29 on in the order they were started (M29 water physics, M30 world clock, new
modules from M31). Each core gets everything it needs from the world through the service contracts below, so it can
run headless in tests and the engine side stays in adapters/godot/.

Gameplay modules M01-M04 are ports of Gary's Thalassa v20.19 prototype; tests/golden/ checks each against a recording
of the JavaScript.

## Shared service contracts

| Service | Shape | Real implementation | Test implementation |
|---|---|---|---|
| WaterQuery | `level: float` (-1000 = no water), `water_y(x, z, t) -> float`, `current(p: Vector3, t) -> Vector3` | core/world/lagoon_water.gd (LagoonWaterField) | tests/harness/test_env.gd |
| WorldQuery | `floor_height(x, z) -> float` (-INF = none), `floor_normal(x, z) -> Vector3`, `nearest_surface(p, r, filter = null) -> {dist, normal, point}` or `{}`, `point_solid(p) -> bool`, `ray(from, to) -> {position, normal}` or `{}` | adapters/godot/world_query.gd (Jolt) | the same adapter on tests/harness/test_worlds.gd geometry |
| SimClock | `.t` (sim s = tick x dt), `.tick`, `.dt`, `.hours` (world hour), `.paused`, `step()`, `set_hours(h)`: the only game time | core/world/sim_clock.gd (stepped first in every GameRoot tick) | same |
| Sky (was "Clock") | `SkyClock`: sun and moon directions, light and tide inputs at a given hour (reads SimClock.hours) | core/world/sky_clock.gd (SkyClock, M30) | same |
| ActorRegistry | `begin()`, `move(id, pos, vel[, axis, half_len])`, `commit(tick)`; readers `near(c, r, kinds)`, `perceived(c, r)` -> `[{id, kind, pos, vel, radius[, axis, half_len]}]` (snapshots, player first), `pois(c, r)` (Thalassa POI records), `player()` | core/m32_game/actor_registry.gd (M32) | same, tests/test_game_root.gd crowd |
| FeatureMounts | `is_mounted(key)`, `set_mount(key, on)` (Thalassa FeatureMountManager) | core/m32_game/feature_mounts.gd | same |
| InputSource | one `InputPacket` per tick (core/m01_input/input_packet.gd) | adapters/godot/input_reader.gd | scripted packets in tests |

In the running game adapters/godot/world_root.gd (WorldRoot) owns the shared instances: `.clock` (SkyClock),
`.state` (its last sky_state), `.water` (LagoonWaterField), `.optics` (WaterOptics), `.exposure` (buffer units per nit),
`.streamer`. GameRoot (adapters/godot/game_root.gd, M32) adds it, calls `attach_camera(cam)`, moves the tide each tick and
calls `apply(cam_y)` when the clock moves. GameRoot hands every plug one GameServices object (adapters/godot/game_services.gd:
clock, water, world, actors, mounts, world_root, streamer) instead of globals; no autoloads.

Cores take these as a Dictionary of Callables (`env`) or as the object itself. A new service gets a row here before
any module uses it.

## Modules

| Folder | Module | Thalassa source |
|---|---|---|
| m01_input | input map, stick shaping, look filter | core/input.js |
| m02_motor | swim / wade / walk locomotion, layered moves | core/swimmer-physics.js, core/mover.js |
| m03_camera | no-cut camera | core/cinematic-camera.js |
| m04_body | body rig: springs, IK, foot placement, swim and walk poses; character brain (gaze, glances, sound turns, hand touch, breath) and its sense context (POIs, line of sight; adapter: adapters/godot/brain_senses.gd) | core/ik-rig.js, ik-solvers.js, procedural-locomotion.js, ik-poses-world.js, physics-control.js, character-brain.js, style/runtime-senses.js (in progress) |
| m12_streaming | open-world cell streamer 0.2.0 (live/far rings, replan on move), terrain mesher (CDLOD tiers, holes); plan + checks PLAN.md | |
| m29_water_physics | buoyancy | |
| m09_vessel | small sub: steering (submersible.gd), getting in from below, sitting, driving, getting out (aboard.gd, an act of the motor like resting and riding), its sizes and numbers (small_sub.json); Godot side adapters/godot/vessel_rig.gd | core/submersible-physics.js |
| m31_school | fish schools: the Nov 1 schooling paper's rules (numpy school.py port, golden-checked) + M08 perceived actors (school thread) | research/schooling/school.py (not Thalassa) |
| m32_game | game root: actor registry, feature mounts (adapter: adapters/godot/game_root.gd, actor_rig.gd, game_services.gd; scene scenes/game.tscn) | style/runtime.js updateSimulation tick order, runtime-senses.js POI records, core/feature-mounts.js |
| m35_lives | free animals that live with each other: wants, senses and memory (M31 fish_senses), scent in the current, and a stage manager near the camera that leans on timing, never on outcomes; the ray's table (table.gd); fish that change shifts at dusk by the light on their own eyes (shift.gd); the night: an eel that smells for sleepers and fish that sleep in bubbles (night.gd); flashlight fish that see only each other's lights (lamps.gd); an old turtle that sleeps until it needs air (sleeper.gd); sharks that sleep in a heap, wake each other and search holes by smell (heap.gd); coral trees that let go of their eggs after full moon, and a whale shark that follows the smell (bloom.gd) | behaviour/v18 brain.js (idea: percepts only), research/relationships; not Thalassa |
| m37_days | four animals that live all the time, also while she is away (grouper, moray, old turtle, nurse shark): a day by hunger, itch, tiredness and light, a memory of every hole, of each other and of her, one chronicle line an event, save and load; near her m35_lives plays it out and reports back (day.gd, blockout_days.gd) |
| m38_mechanism | hinges, slides and pistons that move by a record, driven softly to open and closed, with a check of the whole stroke; for ships, robots and Haven | core/mechanism-rig.js |
| m39_companion | how a companion flies beside her: shoulder place on the open side, before her in a narrow way, behind her while she films | core/companion-ai.js |
| world | shared world state: sky clock (M30), lagoon water, water optics (engine thread) | |
