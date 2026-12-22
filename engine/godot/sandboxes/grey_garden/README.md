# Grey garden (sandbox S4, 22 Dec 2026)
The open world map's Coral Garden in plain grey, to find out if it is worth staying in before anything pretty is made.
Gary 15:30Z: "Yes, test it in grey" (plain shapes, a separate test level, the real world untouched).

Play: `run_grey_garden.command` (Mac) or the scene `grey_garden.tscn`.
- Circle (right mouse): raise and lower the camera. R2 zooms. Film runs by itself while an animal is framed and calm.
- Square (E): take the flake the turtle leaves, hold on to the turtle once it knows you, let go.
- Slow and still brings animals out and lets you nearer; fast sends them into cover.
What there is: garden eels on the open sand (15 m), a reef wall with one low door, a lane between two reefs with clownfish in their anemone (9 m; the
ground of the locked garden picture: its real look and everything that stands on it belong to the garden key frame, here are only markers), a turtle that comes to be cleaned at the middle rock (7.5 m), damselfish on the
bright top (2.5 m), a ray feeding in loops at the canyon's mouth, a gap through the rock with sweepers in its shade, small fish
on the far corals.

Composition only (sandboxes/README.md rule 2): `profile.json` + `ground.b64` are written by `tools/blockout/garden_level.py`
from the map's ground (plans/open_world_map/src/world.py); edit that script, not the profile. The parts are the game's:
core/m06_observe (film, log), core/m08_wary (how animals take her), adapters/godot/field_kit.gd (buttons to actions),
adapters/godot/ui/viewfinder.gd, blockout/blockout_level.gd + _colony, _visitor, _flake (grey stand-ins).
Test: `tests/run_grey_garden.sh` plays it twice by script, slowly and in a rush, and measures PASS.md.
