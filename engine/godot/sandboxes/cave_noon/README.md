# The First Cave toward noon (sandbox S4, 25 Dec 2026)
The real First Cave of the Canyons by day. The sun comes down the chimney and its bright patch crawls over the sand where three tawny nurse sharks lie asleep in a heap. When it has lain on a face for a while, that shark stirs, yawns, swims a slow round and lies down again
in the shade. The last one is woken by nobody lying against it any more, and it is the curious one: if she hangs still, it comes to look at her before it joins the others.

Play: `run_cave_noon.command` (Mac) or the scene `cave_noon.tscn`. Go in slowly, stop beside the bed and wait: the old one rises within half a minute, the others within five minutes; then they live on for as long as you stay (the hour is held at 12:36). If you rush in, the bed is empty in seconds and stays so for a minute and a half.

Nobody plans it: each shark has the sun on its own face (a line through the rock to the sun), the touch of the others, and her (`core/m35_lives/heap.gd`, by day). Drawn by `blockout/blockout_heap.gd` and `blockout_shark.gd` (a living body: `tools/blockout/nurse_shark.py`, then
`nurse_shark_bake.gd`). The sharks' record alone is `sandboxes/canyons/heap.json`. Test: `tests/run_cave_noon.sh` (PASS.md), `GAME=1` adds the visits.
Films: `tests/test_cave_noon.gd --film DIR --near --lens door|bed|face --cut A B`; it leaves out what stands behind rock and jumps from cut to cut. In films she is the key picture's posed form until her own body is in the game.
Not in yet: the Canyons level itself (its sharks still lie still there), sound, her own body.
