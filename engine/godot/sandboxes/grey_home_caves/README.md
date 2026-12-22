# Grey home caves (sandbox S4, 22 Dec 2026)
The way home through Gary's locked cave rock, in plain grey: over the rim of a pit in the seabed and down through a low door into the Entrance
Hall (a great slab lies on its broken pieces, a nurse shark sleeps under it), among the ten columns of the Column Gallery, round the fallen roof
of the Skylight Garden and up into its beam, down past the slope of sand and its garden eels, through 25 m of black, into the Glow Grotto (keep
still and the roof lights up), through a squeeze 2.4 m wide, and out on a ledge with the great hall and its beam in front of her.

Play: `run_grey_home_caves.command` (Mac) or the scene `grey_home_caves.tscn`. Buttons as in the grey garden.
What is tested: what stands in each room, the round it asks for, and the light of each room. The rock itself is not: its shape was locked on
12 November and is only thinned here. All animals are plain stand-ins; who really lives here is decided by the animal ecosystem work
(plans/cave_life/CAVE_LIFE.md).

Composition only: `profile.json` and the `.b64` files are written by `tools/blockout/home_caves_level.py` from the map's ground
(plans/open_world_map, version 3.11) and the locked rock (world/caves/rift); edit that script, not the files. Test: `tests/run_grey_home_caves.sh`
(slow and rushed visitor, PASS.md). Light: `adapters/godot/sky_share.gd`, the same stand-in as in the grey cathedral, here with five pools, each lighting its own room (`fill`: how much, `fill_m`: how far it carries).
