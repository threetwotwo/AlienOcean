# The Canyons, finished (23 Dec 2026)
From the canyon's floor along layered walls, through the gate and the crack into the First Cave, over the sunny hollow and up the Chimney: the grey low way (`sandboxes/grey_low_way`) with real
rock, sand, light and corals. Aim: the locked giant ray picture (plans/look/dream_dec22/keyframes/giant_ray.jpg in the project files).

- Rock: `tools/blockout/ledge_rock.py` lays beds of stone over any wall whose distance field is known: worn round, broken along joints, some pushed out as ledges, some worn back. The canyon's
  walls stand where the open world map has them; the cave, gate, narrows, dark door and Chimney are the grey level's own rooms in the same beds (a room only gets wider, a thin roof keeps its heart).
- The picture's own pieces (24 Dec, Gary: "putting assets from blender frames", "best of both worlds"): from x 106 to 187 stand the five walls of the giant ray picture, grown again from the same
  forms and seeds (`tools/blockout/picture_walls.py`), and its corals where its scene has them (`picture_corals.py`, from the pack plans/look/dream_dec22/canyons_pack; fans, tables and staghorns
  are the hero corals' game pieces, which are the picture's with their far levels). This level's own rock closes the canyon behind them and its own small corals fill the sides no picture shows.
- Key frame: `tools/blockout/place_keyframe.gd` shoots the picture in the game (`world_dress/keyframes/canyons.json`); `--tries` compares several lights in one run. Let 60 frames pass: the bounced light needs them.
- Skin: one 5 m tile of thin beds, joints, cracks and crusts (`tools/blockout/ledge_stone.py <abs path>/assets/world/canyons`, once), laid on the sides of every bed by `look/rock_surface.gdshader` "wide".
- The First Cave (24 Dec, round 8) is its own key frame's room (plans/look/dream_dec22/first_cave_pack): `tools/blockout/first_cave.py <raw> <pack>` sets the picture's rock and corals in for the grey
  room's, then `first_cave_light.py <raw> <pack>` cuts a chimney through the roof along the midday sun, so that real light falls on the sleeping sharks from half past twelve to one (she can swim up it), and
  gives the level's three nurse sharks the picture's body. Order: canyons_level.py, first_cave.py, first_cave_light.py, coral_trees_bake.gd, the light bake (place_light_in.gd, place_light.py, place_light_out.gd).
  Its own light comes in as she swims through the door: `world_dress/light/canyons.json` "rooms". Key frame: `world_dress/keyframes/first_cave.json`, 12:45.
- Corals: one kind and one colour to a stretch of ledge, bushes and tables in the sun, plates on the lips, sea fans and soft trees where the wall leans over, only shade life in the cave
  (`plant()` in the layout script). Meshes from the garden's library (`assets/world/reef/lib_garden8`), packed in `life.res`, drawn by `CoralForest._plant`.
- Light: `world_dress/light/canyons.json`; the beams are the sun itself, no beam is laid by hand.

Everything in `profile.json` is written by `tools/blockout/canyons_level.py <world.npz> <raw folder> <folder with low.json> <canyons_pack with its mesh.tar unpacked>` (world.npz and low.json: plans/open_world_map/src in the project files; needs numba), then
`godot --headless --path . --script res://tools/blockout/coral_trees_bake.gd -- <raw folder> <abs path>/assets/world/canyons canyons`. A new round goes into a new folder of the store.

Play: the scene `canyons.tscn`. Test: `tests/run_canyons.sh` (slow and rushed visitor, PASS.md).

The First Cave comes after those: `first_cave.py`, then `first_cave_light.py <raw folder> <corals folder>` (cuts the hole in the roof out of rock, shade and solid pieces alike, lays the sharks, says which stone each part wears), then the bake again. The raw folder as it stands: plans/open_world_map/tools_keyframes/canyons_raw_r10.tar.gz in the project files.
Stone: `tools/blockout/ledge_pores.py <folder> pores|fine` makes the two tiles; "fine" is for rooms she swims close to ("ledges": "other" in the record). Light: `world_dress/light/canyons.json`, the cave is its first room; "deep" there says how far the eye opens in the dark.

Round 6 of the First Cave (25 Dec): `coral_parts.py` builds soft corals, cup corals, leather corals and anemones from what they are made of (balls and limbs) at every level of detail; folding them down broke each ball into a crumb. `first_cave.py` `aged()` darkens hollows
and gives the far walls their beds; `first_cave_light.py` `turf()` lets algae take the stone the midday sun reaches (it burnt out white), `sheet()` lays the floor in 6 cm cells with the picture's ripples ("ground": "sheets"). In the rock's shader the tops of ledges wear the tile's
paint and relief too (`wide_top_own`). After any of it: bake, then the light bake.

**First Cave, rounds 7 to 10 (25 Dec, canyons_r12).** The cave's room in `world_dress/light/canyons.json` says `scatter`: how much more its silty water throws out of the sun's beam than clear water. `place_light.py` bakes that into the light grid, so the beam lights walls and sand from its own side. `beam` is the share of the sun that still comes straight. `glow_beams` may now be more than `glow` (it was cut off there without a word). Stone: tops wear a film (`FILM` in `first_cave.py`), the tile `fine` is matte grain with few pits. The key frame opens the level at its own hour, stands the player where the picture's girl is (else the sharks, over 60 m off, are not drawn) and names the sea's moment (`clock`), because the waves move the beams. Tried and dropped by blind judges: shade lifted evenly (milky), one hard beam (a stage spotlight).

**The corals' own shade (25 Dec, canyons_r14).** `tools/blockout/coral_depth.gd` traces, once, how much of the sky each corner of a coral still sees past the coral's own balls, ribs and arms, and lays it into the paint; the bake does it for every coral of a picture ("pic_"). A gap deepens in the coral's own hue (`DARK`, `RICH`): with one factor for all colours gold went brown and rose black, and blind judges called it dirt. The most open parts grow paler in their own hue; one pale rose for all bleached the golds. "forest": "skin" 1 = these corals wear the garden's living skin as well, its guessed dark heart turned down, since the real one is traced.

**Two openings and the stone (25 Dec, canyons_r14).** `first_cave_light.py` `HOLES`: the first lights the sharks, the second, small one the teal corals. One long opening looked as good but its sun reached all three sharks at once, which breaks their story (`tests/run_cave_noon.sh` N1, N3, N4, N12): run that test after any change of the roof. Where the sun falls decides where the shady beds in `heap.json` may lie. "glide" there is how far behind its place, in body lengths, a shark starts to come in: at .75 the curious one arrived at a right angle and lay down bent by 90 degrees, at 1.7 none is bent more than 41. Stone: tile "carved" with `"bump"` 1.1; at 1.6 blind judges found the grain too loud. The tool begins from the ground without furrows (`ground_bare.b64` in the raw folder).
