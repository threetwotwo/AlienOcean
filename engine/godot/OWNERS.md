# Who edits what in the Godot slice (agreed 27 Nov 2026; edit only your own rows, ask the owner for the rest)

| Path | Owner thread |
|---|---|
| project.godot [application] [display] [rendering] sections, VERSION look/render notes | Engine (Decide whether to move to Godot) |
| scenes/probe*, look/ (water, fog, caustics, GI stack, grade) | Engine |
| tools/turnaround.gd, tools/cloud_render.sh | Engine |
| core/m12_streaming/, core/world/world_height.gd, adapters/godot/stream_loader.gd, terrain_cells.gd, terrain_paint.gd, tests/test_cell_streamer.gd, test_stream_world.gd, test_open_world.gd, test_precision.gd, test_island_world.gd, test_memory_soak.gd, run_streaming.sh, tools/stream_shots.gd | Engine |
| core/world/ (sky clock, water optics, lagoon water), adapters/godot/world_root.gd, adapters/godot/world_textures.gd, tools/lagoon_shots.gd, tools/ws_to_godot.py, tests/test_world_clock.gd | Engine |
| docs/ engine and look evidence | Engine |
| project.godot [input] [physics] [layer_names] [autoload] sections | Gameplay (Build the core gameplay modules) |
| core/<every other module>/, adapters/godot/<its modules>, tests/test_<its modules>.gd, harness | Gameplay |
| core/m31_school/, adapters/godot/school_node.gd, fish/, tests/test_school.gd, tests/test_golden_school.gd, tests/golden/school_*, tests/run_school.sh, tools/school_film.gd | Fish schools (Build the fish school system) |
| VERSION bumps and CHANGELOG release headings (game code owner) | Gameplay |
| core/m32_game/, core/world/sim_clock.gd, adapters/godot/game_root.gd, game_services.gd, actor_rig.gd, scenes/game*, tests/test_game_root.gd, tests/run_game_root.sh, tools/game_film.gd | Game root (Build the shared game root) |
| blockout/, tests/test_blockout.gd, tests/run_blockout.sh, tools/blockout_shots.gd, run_blockout.command; tests/harness/test_worlds.gd is now its shim | Blockout kit (Build the blockout test kit) |
| core/m09_vessel/, adapters/godot/vessel_rig.gd, tests/test_golden_sub.gd, tests/golden/sub_*, tests/test_sub_play.gd, tools/sub_film.gd | Ships (Design and build the ships); hooks in body_act.gd, body_rig.gd `_aboard_step`, pose_rest.gd `hands` |
| core/m33_interact/, core/m01_input/haptics.gd, adapters/godot/ui/, tests/test_player_ui.gd, tests/run_player_ui.sh, tools/player_ui_shots.gd | Player UI (Port player UI and gamepad controls) |
| adapters/godot/sand_marks.gd, sand_touch.gd, sand_plug.gd, sand_back.gd, sand_fall.gd, look/sand_marks*, look/sand_load*, look/sand_fall.gdshader, the `#ifdef SAND_MARKS` parts of look/ground_surface.gdshader, blockout/blockout_ray.*, tests/test_sand_marks.gd, tools/sand_lab.gd, sand_in_place.gd, sand_film.gd, sand_in_game.gd | Sand simulation (Bring back the sand simulation) |
| core/m34_bubbles/, adapters/godot/bubbles.gd, adapters/godot/roof_air.gd, adapters/godot/craft_air.gd, adapters/godot/held_air.gd, tests/test_held_air.gd, look/bubble.gdshader, look/roof_air.gdshader, tests/test_bubbles.gd, tests/run_bubbles.sh, tools/bubble_shots.gd | Bubbles (Port Thalassa's bubbles) |
| core/m40_splash/, adapters/godot/sea_touch.gd, adapters/godot/touch_pool.gd, look/sea_touch*, look/splash_*, tests/test_splash.gd, tests/test_touch_pool.gd, tests/run_splash.sh, tools/splash_lab.gd | Splash and wake (Perfect all the game's bubbles): a new swimmer, ship or animal only calls SeaTouch.now.move(...) |
| core/m41_sound/, adapters/godot/game_sound.gd, adapters/godot/sound_ear.gd, tools/sound/, tests/test_sound.gd, tests/test_mix_check.py, tests/run_sound.sh, assets/sound | Sound (Give the game its sound): what a new thing sounds like is a recipe in recipes.json; tell the sound thread what happens and which number says how strongly |
| world_dress/reef_cell.gd, tools/reef/ (reef_skin.gd, grow_cells.js, presets.json, bake_kinds.js, build_cells.gd, reef_shots.gd), tests/test_reef_cell.gd; the reef_tier path in look/seabed_surface.gdshader; TerrainCells.add_morph_material | Reef life (Grow reef life across the atoll) |
| sandboxes/, adapters/godot/water_volume.gd, glass_pane.gd, look/water_volume.gdshader, look/glass_pane.gdshader, tests/test_aquarium.gd, tests/run_aquarium.sh, run_aquarium.command | Sandboxes (Plan sandbox modules and reusable tools) |
| README.md, CHANGELOG.md entries | shared: each owner edits only its own section / appends its own entries |

Rules: re-read a shared file just before editing it (this is a network folder; last write wins). A change that touches the
other owner's path goes to that thread first as a message.
