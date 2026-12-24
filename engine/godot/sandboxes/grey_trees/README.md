# Grey coral trees (sandbox S4, 23 Dec 2026)
**Replaced 24 Dec 2026 by `sandboxes/coral_trees`** (Gary: yes to the new forest in place of the old pink trees). Kept, with the old trees' files (assets/world/island_r14), so that the change can be undone; its record is still the new forest's ground, way and cave.
The coral trees from the open world map, in plain grey: over bare sand past one small tree, then the crowns close over her. In the middle of the wood there is one hole in the roof, and the sun
falls through it on pale sand. Beside it stands an old stump, worn down to a table 2.7 m high: a place to sit and look at the light. Up through the hole, over the crowns, down the
face of the Long Wall behind a fallen block, into a low wide cave that nobody sees from the way in; the trees stand in its window. Out by its other door and home under trees that stand further and further apart.

Play: `run_grey_trees.command` (Mac) or the scene `grey_trees.tscn`. Buttons as in the grey garden.
What there is: soldierfish in the big tree's shade, chromis over one crown, fusiliers over the hole, sweepers and a grouper in the cave, one broken tip of coral to take. Plain stand-ins; who really lives here is
decided by the animal ecosystem work. The stump is kept free for its night cast (record key "perch": middle, radius, what it faces).
The trees are Gary's own pink coral trees in their own shapes (assets/world/island_r14, the far mesh), placed and sized for this level. Wall, cave, block and stump are only size and place.

Composition only: `profile.json` and the `.b64` files are written by `tools/blockout/trees_level.py` from the map's ground (plans/open_world_map, version 3.13) and `coral_heads.bin`; edit that script, not the files.
Test: `tests/run_grey_trees.sh` (slow and rushed visitor, PASS.md). Light: `adapters/godot/sky_share.gd`, as in the caves. Not built: the south cave door behind the trees.
