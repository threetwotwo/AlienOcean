# Reef rock, grown (0.10.0, 22 Dec 2026)

Every standing rock of the lagoon (heads, pinnacles, the arch) comes from one grower and one record per rock. Form and coat are made together.

    . venv/bin/activate          # numpy, numba, scipy, trimesh, xatlas, fast_simplification, pillow
    python3 site.py ../../world_dress/lagoon_v8.json ../../assets/world/lagoon_keyframe 24 5 --name bommie --out record.json   # what the layout asks of this rock
    python3 compose.py site.json 1 --rot <the item's turn, rad> --out record.json   # masses for a head nobody authored; the seed is its character
    python3 grow_head.py  <record.json> grown.npz --cell 0.0125 --seed 21     # the rock as a distance field
    python3 finish_head.py grown.npz <record.json> <piece name> <out dir>     # <name>.glb + T_<name>_{BC,N,ORM}.png
    python3 check_head.py  <name>.glb <record.json>                            # the pass numbers; every line must say PASS

A whole lagoon, from `engine/godot` (heads_lagoon.json = one row per place: item, piece name, form, seed, tris, map size, cell):

    L="tools/reef_rock/heads_lagoon.json world_dress/lagoon_v8.json assets/world/lagoon_keyframe"
    python3 tools/reef_rock/choose.py $L <work> --only 25,34 --seeds 1,2,3 --forms steps,dome    # 15 s a try: pass numbers and clay pictures side by side
    python3 tools/reef_rock/batch.py  $L <work> --only 25,34                                      # the finished pieces of the chosen rows
    #   --stage grow keeps the fields, --stage finish meshes, coats and checks them again: a new colour needs no new growth
    python3 tools/reef_rock/batch.py  tools/reef_rock/heads_lagoon.json world_dress/lagoon_v8.json - - --swap new.json   # the layout with the new heads (a new version, never over the old)

A row may say `rec` (its record is written by hand, path from this folder) or `drop` (the place has no rock of its own any more, and why). A record is
the truth of a piece, not the seed: compose.py may change, so the record a piece was grown from is stored with it.

- **site.py**: outline, height and coral seats of a rock's place, read from the layout and today's piece (two item numbers = one rock takes both places).
  It leaves `masses` empty: author them for a rock people look at, or let compose.py lay them out.
- **compose.py**: the layout rule all heads share, so twenty heads read as one reef: one thick bed at the sand, a thinner one on it, one long shelf
  that reaches half the head's width past its neck over a deep hollow, and an off-centre crown with a few lower summits. All open toward one side of
  the lagoon (`--open`). Nine forms (`--form table, ledge, steps, dome, twins, tower, spire, low, lowdome`): give
  neighbours different ones, or the outlines repeat. These nine are for LEAD rocks, three or four in a view. Supporting rocks use the quiet forms
  `boulder, slab, ridge, stump`: one broad mass, beds clearly tilted, hollowed on one side only. Asked for three high points, every rock grew a knob;
  hollowed all round on level beds, every rock became a pot with a lid. Line the whole cast up in clay before it is painted: `slab` seed 2 gave three places the same beak. Left alone, proportion and seed pick. A head under 1 m mean radius is grown at bommie size and set down small.
- **grow_head.py**: masses found and meet (coral growth, smooth unions), coral seats rise as broad low domes, the undercut is worn where the
  record says, joint blocks break off and leave plain faces, wear rounds only what sticks out; near the sand scour rounds everything, so the foot swells
  out of it. Record keys worth knowing: `lip` (thinnest skin that lasts, m), `snap` (a wing thinner than this breaks off; ordinary edges keep their shape), `sand` (height of the sand in the piece's frame), `uneven` (relief of the
  tops, half a metre and up), `knoll` (the same at hand size), `joints.plane` and `joints.swell` (broad worn planes on the tops), `whole` (m: a hole narrower than this is not left in the middle of a wall, and no cup the width of a hand anywhere; one round hole in a rock is an eye, two are a face), `fills` (balls [x, y, z, r] that close a shaded alcove flush with its wall, when it still looks back at you in the game), `mend` (balls [x, y, z, r, reach]: every hollow in them narrower than twice `reach` grows shut and the wall keeps its line; `grow_head.py <rec> <out> --mend <kept field>` does only that, in 20 s), `late` on a mass (added without shifting the random draws of the others), `undercut` / `notches`, `dip` (tilt of the beds), `gates` (a hole
  right through: place, bearing, width, sill and roof, `lop` = how lopsided, `fused` boulders in its foot; see `records/arch_a20.json`, the lagoon's; `arch_a16.json` stays all under water, `arch_a11.json` is cut through its gate by the surface), `cracks` (joints open under
  ledges only, along the beds and in runs; upright joints stay shut, on every joint they frame panels and read as masonry), `bay` (a narrow bay of the
  outline stays at the foot and the wall closes over it above, or it runs up the rock as a slot), `pits` (scoops along bare edges and walls, `sizes` in metres; tops and deep hollows stay quiet). `--cell 0.02` is the quick try (40 s).
- **finish_head.py**: 30,000 triangles, watertight (where two skins touch, the rock is healed a hand of cells wide and drawn again), normals from the field, then three maps with skin.py on them (PALETTE: the stone is the calm middle tone, the
  corals are the bright ones, plans/look/STYLE.md); `_TRI` collision skin of about 3,000 triangles inside the piece.
- **skin.py**: the surface from 5 mm to half a metre. Settlers (`settle`) take the rock in territories: rose and violet crusts that grow until they meet, turf, a little rust sponge under ledges, young corals on bare lit stone. `relief` gives
  each of them its thickness, raised pale edge and thin shadow, and the bare stone its cups and pores; `coat` paints from the same settlers. So colour and relief always stop at the same line: paint without relief is a stained ball up close
  (Gary, 23 Dec: "rocks look unfinished"). `SHARE` = how much of a rock each growth may hold, `SIZES` = the plates. A texel under 5 mm shows all of it; from 6 mm on the pores and the fine grain are left out.
  Record keys `broad` (territories and plates that many times as wide) and `cover` (share of the usual cover): a hill seen from 20 m wears few, wide patches (`stones_garden2.json`: 4 and 0.7); the usual sizes read as speckle there.
- **old_reef.py**: the frame of old coral a stone is made of (record key `old`: `soft` = share of a last soft pass, .8; 0 keeps a freshly broken edge, `deep` = its height in m as it stands, `size` = the stone's own metres to one metre as it stands, `steps` = 1 to 2: above 1 a low dome gets ledges too). Record key `shades`: this stone's own crown, body and seam for a family of colour. Look at it first in clay.
- Record key `foot` [height, base: under the sand of every place it stands in]: a stone whose belly hangs over open sand gets a foot (`cover.py footed`); then run stone_seats.py with the level's folder as its last argument.
- **stone_own.py**: a stone of its own for one place. A hill sunk into the sand to serve as a low ledge has most of its maps buried, so what shows is blurred: this cuts the shape as it stands there 0.55 m under the sand and gives the field for `finish_head.py` at true size. List: `stones_garden8.json`; usage at its top. Then `batch.py ... --stage finish` and stone_seats.py. Row key `source` = the record of the piece it comes from: the same carved form at this size (`stones_garden12.json`). Row key `sink` (m): a part that stands apart and shows less than this over the sand goes 0.3 m under it. Record key `one` = the whole stone in one family's colour.
- **stone_seats.py**: after a stone's shape changed: `stone_seats.py <scene.json> <swap.json> <old .glb folder> <out.json> [new .glb folder]` names the new stones and moves what lives on them with the face; then run `../blockout/garden_coats.py`.
- **cover.py**: the living cover of a stone no sun may see bare (list key `living` = the scene.json it stands in; `stones_garden4.json`). `near` reads the corals that stand on it,
  each seeds its own family's colour round itself, one running into the next over a hand's length; `lie` lays soft cushions 20 cm wide that carry the light, and on them colonies of
  packed round bodies, one size in a colony, or of turf; `mounds` swells the stone's own field by 5 cm out or in, so the outline is grown too (corals keep their seat). Its maps end in 4 and lie beside the bare ones in 3; the game
  takes the living skin where there is one (`dress_cell.gd skin_of`). When the corals on a stone change family: `--stage skin` again. What did not work: one seam round every body (a lizard's
  skin), everything soft into everything (mud), one colour over a whole stone (raw meat), body colours as dark as the hollows (melted clay), a colour for every colony with a dark line round it (cracked tiles).
  A stone that stands in several places: record key `coats` (families) writes one more colour map each, the shape's maps are shared; `tools/blockout/garden_coats.py` gives each place the coat of
  the corals on it (scene.json `coat`). `reach` (how far from its foot a coral colours the stone), `quiet` (olive or mauve: who fills the free faces),
  `rim` (m: a thick round edge where the stone runs out flat on the sand). `store_res` stores the maps smaller than they are grown.
- **stone_in.py**: a stone made elsewhere (a closed `.glb` from Blender) -> a field, so it gets the same finish: same shape, same place, new mesh, maps, collision. The locked garden's seven stones came in this way.
- **stone_grow.py**: the garden stones of the key frame grown from their numbers (`records/garden2.json`), so a stone can be changed at its source and not only finished. `rest` (0 to 1) = the share of the bed lines left plain rock, `lines` = which ones. At 0 every
  line runs level and equally deep all round, as in the picture: a tall stone reads as stacked pancakes, a low one as a pair of lips. One line left alone round a whole stone is a mouth too: look at it all round. A row with `grow` in the list (stones_garden2.json) uses it. `shelf` = [height of a shelf, undercut, joint width, how far joint blocks stand out, dip] in metres, with a share (0 to 1) in each mass row: the slope is worn into a stair of broad shelves (`records/garden3.json`, `stones_garden3.json`); keep the share low on narrow tops, else they stack like pancakes.
- **stone_ride.py**: moves the picture's corals out with the hollows that `rest` filled, each as deep in the rock as before.
- **check_head.py**: high points (three for a lead, one for a quiet form), longest straight top edge, undercut, seats, footprint, mesh, collision.
- **install.py**: puts a list's finished pieces into the store, the checkout and the lock file, and with `--layout` and `--version` into a layout (0.2.0; without them the game's picture does not change). It stops before writing anything when a name is taken by other bytes.
- **skin_tile.py**: the two arm's-length tiles (calm for sunlit tops, soft hollows for walls, creases and under lips); the game's rock shader picks
  by facing and by the baked light (`grain_shade_k`).
- **clay.py**: a clay picture straight from the grown field, two seconds, for judging form before any mesh or map. `clay.py <grown.npz> <out.jpg> [sea height]` walks round the piece at eye height, and again above the water: do it before every final growth (an island was judged from four cameras and had a sleeping face on its back).
- **grid.py**: the numba kernels.
- Records: project files `plans/rock/records/`. The numbers they must meet and why: `plans/rock/PLAN.md`.
- The game reads the maps `T_<name>_{BC,N,ORM}3.png` beside the piece (world_dress/dress_cell.gd `SKIN` = the 3); a piece without them keeps its vertex colour. BC holds the final colour: nothing is laid on it in the game.
- **A new skin for finished rocks** (shape, charts, collision and the corals on them stay as they are): count `SKIN` up in finish_head.py and in dress_cell.gd,
  put the finished `.glb` and the grown `.npz` of each piece in one folder, `batch.py heads_lagoon.json <layout> - <folder> --stage skin` (40 s a head, 3 min for a 4096 map),
  then `install.py heads_lagoon.json <folder> --skin`. No store file is overwritten and no layout changes. finish_head.py needs the same field the piece was finished from; `res` in the list may grow, the charts stay.
- Names start with `v8_head_`, `v8_bommie_` or `v8_pinnacle_`, the arch too (`v8_head_arch_g9`): the level tells rock from coral by the name
  (dress_cell.gd `_kind`), and a piece called anything else is painted as a coral, without its coat.
- Tall pieces: keep every top 15 to 25 cm under the lagoon's 2.4 m, at uneven heights. What stands above the surface is cut into a straight dark line and the piece reads as a wall.
- A rock that breaks the surface on purpose is an island: at least 1.5 m clear, steep, solid where the water cuts it, built of a few stacks of different height whose tops are cut flat (`stand` well below `z` + `ku` x `r`; a colony that never reaches its `stand` ends in a round head and reads as a potato), with a notch at the waterline (`notches` at the sea's height, `back` 0.85), never a cap on a thin neck. Record key `sea` = height of the still surface: finish_head paints the wet band, dry pale stone and green above it. See `records/arch_a19.json`.
- An undercut at a coral seat's own height takes the seat away: put the seat's `z` on the ledge under the hollow (the arch's fan) or move the undercut.
- `pits.sizes` over 0.2 m read as eye sockets on a rounded boss.
- A store piece is never overwritten: a new growth is a new name (`v8_bommie_T3_g4`), the layout manifest picks it.
