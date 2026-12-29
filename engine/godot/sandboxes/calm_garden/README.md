# The calm garden (sandbox `calm_garden`)
Gary's approved picture (garden_big_shapes.jpg, 23 Dec 2026) as the first place to really play: swim in over bare sand, meet the snapper, watch the clownfish family, leave by the
way out for the Canyons. Pass numbers and results: PASS.md. Play: `run_calm_garden.command`; as on a first visit, with every scan of Atlas again: `run_calm_garden_first_visit.command`. Test: `tests/run_calm_garden.sh`.

| What | Where | Whose |
|---|---|---|
| the arrangement: stones, corals, soft corals, shells | `scene.json`, written by `tools/blockout/calm_garden_level.py` from the garden lead's scene | garden lead; never by hand |
| the big rocks on the way out, their rubble, sand, both ways through them and the sun on them | `way_out.json`, written by `tools/rock_cast/way_part.py`, named by `beside` in profile.json | rock thread; never by hand |
| the ground: the picture's sand, then the map's | `tools/blockout/calm_garden_ground.py` | this level |
| the ways in and out, the door | `ways`, `doors` in profile.json (the map's path; the way out as swum, a low and a high one, stands in `way_out.json`) | map thread / this level |
| the clownfish family, the snapper's meeting | `family`, `meeting` in profile.json | story thread |
| how dark the bare stones are | `stones` in profile.json: paint, deep, floor (look/rock_surface.gdshader) | garden lead |
| the light | `world_dress/light/calm_garden.json`; turn, hour, depth and lee in profile.json | light thread |
| building it: batches, solids, soft life | `adapters/godot/scene_place.gd` (any picture's scene can be a place this way) | this level |

Frame: the picture's, x right, y away from the key camera, z metres over the sea (the sand under the camera is at -9). On the map: origin 238 E, 30 S; y points to compass 61.
After a new round of the garden: run the level tool again (its header has the command), then the test.
Since 25 Dec evening scene.json is more than that tool writes: on its result came the stones garden8 to garden10 (`tools/reef_rock/stone_seats.py`), the table coral `kf_tiers_a_rose_v242` in place of a soft one, and then
`tools/blockout/garden_step.py` with `garden_steps/far_reefs.json`. Written new from the lead's scene, all of these must run again, in this order.
