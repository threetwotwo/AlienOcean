# Grey low way (sandbox S4, 22 Dec 2026)
The new way through the open world's reef, in plain grey: from the floor of the great canyon up a tongue of pale sand and through a gate of two
standing stones, across a sunny crossing, into narrows 3 m wide with rocks jammed overhead, into the First Cave (one crack of light, low doors,
a shelf from which both doors are seen), over a ledge in the sun, and up inside the Chimney. Wide, tight, wide, tight, up: each part makes the next.

Play: `run_grey_low_way.command` (Mac) or the scene `grey_low_way.tscn`. Buttons as in the grey garden.
What there is: the giant ray that comes in from the deep; blue-green chromis at each door and in two pockets of the narrows; nurse sharks asleep in a heap in the dark end of
the cave, with a lost tooth near them; glassy sweepers in the beam; damselfish on the sunny ledge. All of them are plain stand-ins; who really
lives here is decided by the animal ecosystem work.

Composition only: `profile.json`, `ground.b64`, `rock.b64` and `way_on.b64` (the way from the cave to the Chimney) are written by `tools/blockout/low_way_level.py` from the map's ground
(plans/open_world_map, version 3.10); edit that script, not the files. Test: `tests/run_grey_low_way.sh` (slow and rushed visitor, PASS.md).
Light: `adapters/godot/sky_share.gd`, the same stand-in as in the grey cathedral.
