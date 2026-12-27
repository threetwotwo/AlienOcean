# rock_cast: a small cast of rocks that grounds a place and leads her through it

Gary, 26 Dec 2026: "We need some rock assets too. Helps to ground the scene as well as guide the player from point to point." and "Elden ring and maybe Skyrim uses the same rock over and over again but players do not notice it because it gets rotated and scaled in different ways. Evaluate how we can utilize this. Experiment."

Not a rock for every place but a few excellent ones, made to be seen from every side, and rules for laying them. `../reef_rock` keeps the big named stones (the arch, a garden's own hill); this folder fills what lies between them.

## What the experiment said (27 Dec; pictures and answers: project files `plans/rock/rock_cast_dec27/test/`)
Two judges who knew nothing of the question looked for matching pairs among 12 stones, really 4 rocks three times each (guessing finds 2.2 of 12):

| laid as | pairs found |
|---|---|
| straight copies | 12 and 12 |
| turned on the spot, upright | 8 and 12 |
| turned upright and scaled | 6 and 12 |
| any side up | 4 and 3 |
| any side up, scaled, sunk in the sand | 3 and 3 |

- Turning a rock about its upright axis, as our garden did, hides nothing: its top line and its beds stay level and known. **Any side up is the whole trick**, scale adds little.
- In a scene one rock goes unseen up to about 12 times in one view; at 24 people begin to sense it. After that a second rock buys more than more turning.
- LANDMARKS. A tall marker cannot lie on any side, so one stone set up five times is found again at once (a fresh judge, first pictures in the game: "the same leaning spire recurs"; outlines .92 to .94 alike). One block set beside each did not help: "the same recipe repeats", "the rocks look dropped onto the sand". So a landmark is built as the sea makes one: two ledges come out of the sand, what was hard is left standing on them (two or three pieces run into each other, five kinds: blades, a worn hump, a row of teeth, a blade in a heap, a heap with a crest), and broken pieces lie round about. Outlines .5 to .78 alike, as strangers are. `rock_way.py` outcrop() and KINDS build them, its pass numbers measure it.
- A rock that may lie on any side needs three things a normal one does not: worth looking at from below too, no colour and no light painted into its maps (what grows must be on top whichever side that is), and no beds that would have to lie level.

## The island rock (27 Dec)
Gary: "The rock I'm talking about is also almost like an island. Big. Reliefs. Buried." and, on its clay pictures, "Keep experimenting with the shapes, to find ideal ones to use as building blocks for world building."
A boulder shows itself whole, so its copies are found. A rock 30 to 45 m long with deep relief on every side never does: it lies mostly in the sand, and every turn, tilt and depth uncovers another part. The boulders below are its small companions.
- `isle_grow.py <record> <out.npz>`: grows one (beds, joints, what the sea takes, clefts, faults, wear). Other records grow other kinds of rock: plates, passages, a bowl, towers, a spur, old coral heads.
  - `cleave` (0.3.0): what sticks out breaks off along the rock's own joints and beds. Before it, wear and shells left round knobs, and three blind critics in a row read them as a face, a trunk, a finger, a seated figure; now the same knobs are broad flat faces and ledges that all run one way. The skin of old coral heads (`finish_head.py` key `old`), made for garden stones an arm wide, rounded every break of a big rock again: `deep` .05 there, not .16.
  - Look at a trial at `--cell 0.16` (a minute), then grow at 0.08 (7 minutes). A strand that carries a tenth of the rock or more stays (an arch on its leg).
- `isle_jobs.py <field.npz> ...`: what a world can be built from it. Buries it many ways and counts seven jobs (wall, gate, peak, shelf, roof, lane, bay), and how soon its outlines are known again.
- `rock_field.py <piece.glb>`: the piece as a small block of distances (`<piece>.sdf`, about 2 MB), read by the builder, by the mesh blend and by the search.
- `isle_build.py <level> <pieces> <out.json> --pieces a,b --words "peak:24:right fork:45:left+ gate:69 wall:91:left"`: say what should stand where along a way; it finds which rock, which side up and how deep does it. Refuses heads on necks, stones on their belly, balls and loaves (`outline()`), and rock that closes the way or a place that must stay open (`--free`). `--start earlier.json --keep "gate:69"` keeps what is good and tries the rest again. `--new a,b` = only these may be chosen for a new stone; every piece that is kept from an older plan must still stand in `--pieces`.
  - WHAT LEADS HER: she sees a part of the next goal, loses it, finds it again closer. A `veil` or a `fork` hides it, and the program counts from her eye along the way how much shows where. The first limit for "she sees it" was 15 % of its points; at 10 % the arch is still plain to see in the picture from that stop, so 10 it is; "gone" went from 10 to 8 %.
  - THE WATER COUNTS (`FAR` = 42 m): measured in the calm garden, a rock stands out by .28 at 20 m, .11 at 40 m, and is a guess beyond. The first plan promised the arch from 65 m, because the clay's water was clearer than the game's; the game showed nothing there. `way_clay.py` now draws with the same water.
  - A `+` pushes a rock of another kind into the first. One rock alone never did all that a fork must (hide the arch, leave both ways open, be no ball); two joined did it in every search.
  - Once the rocks stand, the low way is laid anew: by the low ground, close round the foot (`settle`). Swung out by a fixed distance it had climbed a sand bank.
- `rock_fall.py <place.json> <level> <big rocks> <pieces> <out.json>`: the rubble. Every heap has the face it broke off, straight above it; one block, some halves, many crumbs; each stone comes down on what lies there already and leans on it; most of the ground stays clean. About every third fall is young: sharp pale stones and a pale scar above; the old ones are worn, deeper in the sand, a third as bare (`WORN`: a stone that rolled is never as overgrown as the rock it left). Bare rock has the sand's own colour, a little darker: reef sand is this rock ground down. Its rules and pass numbers stand at its top.
- Then `way_clay.py --walk low:4,high:44,fall:2` (a map and what she sees; works before a piece is finished).
- Walls that belong to the level (0.4.0, 27 Dec): `level_walls.gd -- <profile.json> <walls.f32>` writes its "ledges", also those borrowed from another level, and `rock_fall.py --walls walls.f32` lets no stone lie in them (12 of the first way's 260 did once the Canyons' first walls stood behind it). `--ask x,y,size,coat` lays one more heap where a wall is torn or ends in the open: its block lies at that very spot, broad and high, half in the wall, the rest strewn round it as in any fall; the coat is the wall's colour (a brown block under a violet wall fell from nowhere). Try eight seeds and look from every side she comes from: some blocks stand on a point like a tooth.
- ORDER: rocks, then sand, then stones. `sand_bank.py --only <piece>` first, then `rock_fall.py --drift <bank.sand>`: stones laid on the bare ground lay under the drift that came later, 215 of 303 of the first way (27 Dec). `tests/test_way_out.py` counts them.
- Drifted sand stands no steeper than 33 degrees (`slide`): from 37 on the ground's surface takes a place for bare hard ground and paints it grey.
- `way_part.py <plan.json> <level> <pieces> <out.json> <sand.glb> --pools <pools.json>`: the plan as a part of the level in a file of its own (`sandboxes/calm_garden/way_out.json`), which the level's profile names in one line: `"beside": ["way_out.json"]`. The level's own scene.json is written whole from its lead's scene, so nothing of ours may stand in it. It eases hard turns of the low way, writes both ways (they win over the level's way of that name), the pools of sun and the sand. The garden's own stones and sand keep their look: a part beside them is a place of its own (`scene_place.gd at_side_of`).
- Rock for something that stands already (27 Dec, Gary on the giant coral trees: "Need rock work."): `isle_under.py <level> <pieces> <ask.json> <out.json>` turns the island rocks some 1,000 ways under it in a minute and keeps the burials that put rock under its feet, leave her way open and show no knob. `--beside plan.json` refuses a turn within 50 degrees of a rock of the same kind that lies there already: without it three of the first five burials were one and the same side. Look at the best in clay from her ways: a brow, a nose and a hole for an eye passed every number, and went when the rock was turned about its upright axis. For a low back that is looked down upon ask for `"relief"` too (0.2.0): the backs that fit the feet of the garden's front corals best were smooth sheets, and under corals a smooth sheet reads as poured clay.
- A level without a picture's place (the Coral Trees: a grid for ground, a forest) takes its rocks the same way since 27 Dec: `"beside"` in its profile (paths from the base's folder), `sand_bank.py` on its grid, `rock_fall.py --walls <the trees' triangles>`, `way_part.py --way none`. In the plan, `"clear": [[x, y, r]]` keeps drift and stones off a root's foot or a den, `"dunes": [[x, y, r, high]]` lays sand over the end of a bed that would lie there like a finger.
- The sand that lies ON a rock (its band at the line, its fresh breaks) has one colour for each place: `"stones": {"sand": "e5cf99"}` in the level's profile, none = the calm garden's. Rock and ground take their light by different laws; measure it on a still, sand on the rock against the sand beside it, both in the sun (`level_stills.gd` look `"rock": {"dust_c": "..."}`).
- `crest_grow.py <record.json> <level> <field.npz>`: the other way round, for corals that already stand on bare sand and may not move: one buried rock grown for their feet. It comes out of the sand only where they stand, broken along joints into blocks whose tops all dip one way: a step on one side, on the other it runs on under the sand. It prints how many feet touch rock. Heights drawn freely by smoothing between the feet looked like dough, a joint open at every block like paving. Finish with `finish_head.py`, record `old` shallow (.035), or the skin moves away from the feet. Count afterwards with the rock that can be SEEN: at first two in five of these corals sat 20 to 40 cm deep in the sand and met their rock down there; `"show": 0.07` brings the rock up to them.

## Mesh blend (27 Dec)
Close up (27 Dec): a rock over 16 m wears a second stone on top of its own skin, the canyon walls' `pores` tile, 3 m wide (`scene_place.gd` ISLAND_NEAR, shader `wide_k`). One baked skin of 4096 texels gives an island a texel every 1.8 cm, and from 8 m on that smears.

Our own, without a pass over the whole picture: a rock knows how high the drawn sand lies (`bank.sand` from sand_bank.py) and how far the rock it touches is (`.sdf`). `scene_place.gd` hands both to `look/rock_surface.gdshader`, which lets sand run up over the foot (`blend_h`), pit by pit, never half sand and half rock (that looks like a ghost of the rock): on what slopes, nothing on a wall, where a clean line is right (patches that climbed walls too made every edge look torn) and brings the two rocks' light and colour together where they meet (`mate_h`). Two more keys for big rocks, set by `scene_place.gd`: `under_k` darkens the underside where it comes down to the sand (without it a foot looks set on a table), `calm_k` lets the fine relief go back in calm places a few metres wide (pits everywhere, evenly, look hammered). A low rock names its own band in the scene, `"veil": 0.035` (m), or the sand runs over its whole top.

## The cast (`cast.json`)
| piece | use |
|---|---|
| `v8_head_cast_one` | the loose rock, 3.2 x 2.5 x 2.0 m, any side up, .3 to 1.3 of its size, up to 12 in one view |
| `v8_head_cast_two` | the second loose rock, blockier and stepped: together they hold about 24 in one view (reckoned from the first one's limit, not judged) |
| `v8_head_cast_slab` | rubble: a thin bed that broke off, 1.8 x 1.6 x .4 m, any side up, .1 to 1 of its size |
| `v8_head_cast_shard`, `_flake` | rubble of a young fall: a sharp block 1.3 m, a thin sharp plate 1.5 m, no growth on them |
| `v8_head_cast_fin2` | the mark: a tall leaning blade with one low shoulder, 4.0 m, 1.3 to 1.9 of its size. It leans to its own -y: turn it so that it leans the way she should go, and mirror every other one (the first growth, `cast_fin`, had a round knob on top: beside the girl it read as a head on shoulders) |
| `v8_head_ledge_a2`, `_b2` | rock in place: broken beds that crop out of the sand (.4 m out). They carry a group of corals, so that none has to grow on bare sand |
| `v8_head_ridge_a2` | a long low back for afar |

Rock in place lies along the ground, as beds do, only what has fallen lies on any side. Laid flatter than the hillside (12 degrees at most, the first rule) a quarter of every landmark hung over the sand; `hangs()` measures it and is a pass number now (at most 3 % of a landmark, seen from above).

## Tools
- `cast_grow.py`: the loose rock. A block is cut out by joints, then loses its corners in broken steps (never one smooth cut: that reads as a machined face), then wears. No side is its top.
- `ledge_grow.py`: rock in place. Two or three beds, each with its own broken outline, the upper ones smaller; gaps where a joint opened, a slab that slid off, crumbs, a foot that runs out flat and uneven.
- `cast.py <piece> <out>`: record -> finished piece. `../reef_rock/install.py cast.json <out>`: into the store and the lock file.
- `rock_way.py <place.json> <level> <pieces> <out.json>`: lays the cast along a way so that it leads. Its words (mark = landmark, bank, ridge, gate, rest) and pass numbers stand at its top; it looks for the places itself and says which number is missed.
- `sand_bank.py <laid.json> <level> <pieces> <bank.glb>`: the sand that has drifted against the rocks, one bank for all that stand together, higher on the upper side of a slope. Put it last in the level's ground `drawn`. A rock without it looks set down on the sand, however deep it sits. `--corals` where the laid file is a garden's scene: the sand stays low at the corals' feet, or they look as if they grew out of it. Rock less than 6 cm over the ground goes under.
- `way_clay.py <laid.json> <level> <pieces> <sheet.jpg>`: every landmark in clay on its real ground, in three seconds. Look here before the game.
- `way_film.gd`: she swims a level's way through the game's own input and camera; with `--hide` the same swim without the rocks. `ways/`: what was asked of `rock_way.py` in each place.
- `yard.py`: clay pictures of any arrangement, seconds each. `alike.py`: a machine's eye for copies, to sort arrangements before a person or a judge looks.

## How the game draws them (`look/rock_surface.gdshader` `use_rc`)
- `T_<piece>_RC4.png` holds no colour: red = how high on the living skin (seam to crown), green = tone, blue = the share of the quiet kind. The place gives the six shades (`world_dress/dress_cell.gd` COATS; a scene row's `"coat"`: gold, earth, green, rose, violet). One map serves every coat: 3 maps a rock, not 7.
- Light and growth follow the world's up, not the rock's.
- A thin line of the sand's own colour lies at the foot, where the level's own ground meets the stone (`sand_map`, the ground's grid, from `scene_place.gd`), deeper in the hollows, lit by the slope of the sand there. A plane, then a slope and curve fitted to each stone, missed by up to 24 cm under a large bed: a white rim, later a grey plinth.
- `earth` is the coat of the calm garden's ledges (brown, olive in the hollows). Full green and rose in the sun read as a toy and as meat there.
- A mirrored rock (one axis times -1) counts as another one for the eye.
