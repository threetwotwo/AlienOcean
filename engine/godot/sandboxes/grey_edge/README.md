# Grey edge (sandbox S4, 22 Dec 2026)
The edge of the world from the open world map, in plain grey: a slide of pale sand past five standing stones, each taller than the last, down to the Arch.
Under the gate the last ground is a tongue of rock 7 m wide; past its end there is only blue. Sand pours over it. Whoever follows the sand down finds the
hollow, 48 m deep, right under the spot where she stood, and a leaning shaft that brings her up through the hole she passed on her way in.
Another way up from the gate: through the window in the Arch's shoulder and over its top.

Play: `run_grey_edge.command` (Mac) or the scene `grey_edge.tscn`. Buttons as in the grey garden.
What there is: small fish at the foot of every stone; soldierfish in the Arch's shade; fusiliers in the current over its top; a whale that passes when she comes to the
edge; butterflyfish along the wall; whitetip reef sharks asleep in the hollow, with a lost tooth; sweepers in the shaft's light. All of them are plain
stand-ins; who really lives here is decided by the animal ecosystem work. The Arch here is only its size and place: the real one is grown by the rock work.

Composition only: `profile.json` and the `.b64` files are written by `tools/blockout/edge_level.py` from the map's ground (plans/open_world_map, version 3.11; sizes
of gate, tongue and piers: KEYFRAME_SITES.md); edit that script, not the files. Test: `tests/run_grey_edge.sh` (slow and rushed visitor, PASS.md).
Light: `adapters/godot/sky_share.gd`, the same stand-in as in the other caves. Falling sand: kit kind `fall` (blockout/blockout_kit.gd), a stand-in too.
