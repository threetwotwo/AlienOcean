## World height 0.1.6 (0.1.6: keeps the descriptor's caves block for the rock pieces, level design R19; 0.1.5: keeps the descriptor's landform views for the shot tools; 0.1.4: keeps the descriptor's heads block for the coral pieces; 0.1.3: keeps the descriptor's rock block for the rock pieces; 0.1.2: refuses files that do not match the World Maker stamp; 0.1.1: island-to-flank hand-over inside the island square, no terrace) (core/world; open world streaming thread, 4 Dec 2026): the ONE height record of the 4 x 4 km open world.
## The eroded atoll from the World Sketch / erosion work (project files world/erosion/handover/godot: island.json, format
## alien-ocean/height-grid/1; island 600 m at 1 m inside its square, the sunken volcano's flank 3.2 km at 8 m round it), and past
## the flank's edge (about -420 m) the sea floor keeps falling to the abyss, so the world reaches its full 4.1 x 4.1 km extent.
## Read by the streamed terrain (every tier samples this same function, so tiers agree where they meet) and by IslandTerrain
## (the whole-atoll stress view). Engine-agnostic (no Node). Read-only after load_dir(): worker threads may sample it at once.
## Frames: the island frame (its square is -300..300, row = +z) and the Godot frame (metres, y up); godot = island + origin.
## Heights: m above sea level in the island frame; y_at() gives Godot y with the still surface at surface_y.
class_name WorldHeight
extends RefCounted

const BLEND_M := 80.0            # the island grid hands over to the flank over this band inside its square's edge
const DIP := 0.4                 # under the drawn lagoon tiles the ground dips this far (as ReefTerrain): tiles stay on top
const ABYSS_M := -1200.0         # where the fall past the flank's edge levels out (stand-in: no survey of the deep yet)
const FALL_M := 700.0            # over this distance past the flank's edge (eased, so the flank's last slope carries on)
const EXTENT := 2048.0           # the streamed world spans -EXTENT..EXTENT in Godot x and z (64 cells of 64 m a side)

var surface_y := 4.0                         # the still water level in Godot y (the lagoon's: sand at 0, surface at 4 m)
var origin := Vector2(-75.0, -100.0)         # the island frame's 0, 0 in Godot x z (puts the lagoon tiles on its 4 m platform)
var keep_under := Rect2(-51.0, -51.0, 102.0, 102.0)   # Godot x z of the drawn lagoon tiles (dip under them); empty = none
var grids := []                              # [island, flank], each {nx, nz, cell, x0, z0, h: PackedFloat32Array}
var _isl_lo := Vector2.ZERO
var _isl_hi := Vector2.ZERO
var _fl_lo := Vector2.ZERO
var _fl_hi := Vector2.ZERO
## The World Sketch substrate record over the island square (assets/world/island/substrate_1m.rgba, tools/world/export_substrate.js):
## 4 bytes a 1 m cell, rows = +z like the island grid: R zone (ZONES), G loose cover (x 2/255 m), B hard (x 1/255), A shelter
## (x 1/255). Empty = no record (the paint falls back to its slope rule).
const ZONES := ["lagoon", "back reef", "reef flat", "fore reef", "wall and talus", "deep", "pass", "land", "pinned"]
var substrate := PackedByteArray()

func load_dir(dir: String) -> bool:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("island.json")))
	if meta == null: push_error("WorldHeight: no island.json in " + dir); return false
	if not stamp_ok(dir, meta): return false
	places = meta.get("places", [])
	rock = meta.get("rock", {}); caves = meta.get("caves", {}); heads = meta.get("heads", {}); views = meta.get("views", []); source_dir = dir
	grids.clear()
	for g in meta.grids:
		var buf := FileAccess.get_file_as_bytes(dir.path_join(g.file))
		var n := int(g.nx) * int(g.nz)
		if buf.size() != n * 2: push_error("WorldHeight: %s is %d bytes, want %d" % [g.file, buf.size(), n * 2]); return false
		var h := PackedFloat32Array(); h.resize(n)
		for k in n: h[k] = buf.decode_s16(k * 2) * float(g.scale)
		grids.append({"nx": int(g.nx), "nz": int(g.nz), "cell": float(g.cell), "x0": float(g.x0), "z0": float(g.z0), "h": h})
	if grids.size() != 2: push_error("WorldHeight: want 2 grids (island, flank), got %d" % grids.size()); return false
	_bounds()
	var sp := dir.path_join("substrate_1m.rgba")
	if FileAccess.file_exists(sp):
		var b := FileAccess.get_file_as_bytes(sp)
		var isl: Dictionary = grids[0]
		if b.size() == int(isl.nx) * int(isl.nz) * 4: substrate = b
		else: push_error("WorldHeight: %s is %d bytes, want %d" % [sp, b.size(), int(isl.nx) * int(isl.nz) * 4])
	return true

## World Maker stamp (0.1.2, level design thread 11 Dec 2026; tools/worldmaker): a descriptor written by World Maker lists the md5
## and size of every file it exported; a file that does not match is from another build (a stale grid beside a new record, the
## World Sketch v81 fault), so the world refuses to load rather than draw mismatched ground. Descriptors without a stamp (hand-made
## test worlds) load as before.
var stamp := {}                  # the descriptor's worldmaker block ({} = none); world id in stamp.world
var views := []                  # World Maker landform cameras (island frame: eye, look; x east, y north, z up): tools/stream_shots.gd frames them
var caves := {}                  # World Maker S3 caves block (rock-mesh/2, the Caves thread's locked rock set; {} = none): RockPieces draws it
var heads := {}                  # World Maker 0.3 S3 heads block (format coral-mesh/1; {} = none): adapters/godot/coral_pieces.gd draws it
var rock := {}                   # World Maker 0.2 S3 rock block (format rock-mesh/2; {} = none): adapters/godot/rock_pieces.gd draws it
var source_dir := ""             # the directory load_dir() read (the rock file sits beside the grids)
var places := []                 # the record's named places from the descriptor: [{name, x, y, r}] island frame (x east, y north)

func stamp_ok(dir: String, meta: Dictionary) -> bool:
	stamp = meta.get("worldmaker", {})
	if stamp.is_empty(): return true
	for f in stamp.get("files", {}):
		var p := dir.path_join(f)
		var want: Dictionary = stamp.files[f]
		if not FileAccess.file_exists(p): push_error("WorldHeight: stamped file %s missing (world %s)" % [f, stamp.get("world", "?")]); return false
		var got := FileAccess.get_md5(p)
		if got != String(want.md5): push_error("WorldHeight: STALE %s md5 %s, world %s stamps %s" % [f, got, stamp.get("world", "?"), want.md5]); return false
	return true

## The substrate at Godot (gx, gz): {zone: int (-1 outside the record), loose: m, hard: 0..1, shelter: 0..1}; the nearest 1 m
## cell for the zone, the cover bilinear (smooth across cells, so the paint has no 1 m raster).
func substrate_at(gx: float, gz: float) -> Dictionary:
	if substrate.is_empty(): return {"zone": -1, "loose": 0.0, "hard": 0.0, "shelter": 0.0}
	var isl: Dictionary = grids[0]
	var nx: int = isl.nx; var nz: int = isl.nz
	var cl: float = isl.cell; var ox: float = isl.x0; var oz: float = isl.z0
	var fx: float = (gx - origin.x - ox) / cl; var fz: float = (gz - origin.y - oz) / cl
	if fx < 0.0 or fz < 0.0 or fx > nx - 1 or fz > nz - 1: return {"zone": -1, "loose": 0.0, "hard": 0.0, "shelter": 0.0}
	var zi := (clampi(roundi(fz), 0, nz - 1) * nx + clampi(roundi(fx), 0, nx - 1)) * 4
	var i := mini(int(fx), nx - 2); var j := mini(int(fz), nz - 2); var tx: float = fx - i; var tz: float = fz - j
	var v := PackedFloat64Array([0.0, 0.0, 0.0])
	for ch in 3:
		var a := lerpf(substrate[(j * nx + i) * 4 + 1 + ch], substrate[(j * nx + i + 1) * 4 + 1 + ch], tx)
		var b := lerpf(substrate[((j + 1) * nx + i) * 4 + 1 + ch], substrate[((j + 1) * nx + i + 1) * 4 + 1 + ch], tx)
		v[ch] = lerpf(a, b, tz) / 255.0
	return {"zone": substrate[zi], "loose": v[0] * 2.0, "hard": v[1], "shelter": v[2]}

## A record made from arrays (tests; a world that has no files yet).
func set_grids(island: Dictionary, flank: Dictionary) -> void:
	grids = [island, flank]; _bounds()

## Pre-filtered copies of the two grids for the coarser mesh steps (2, 4, 8, 16, 32 m): each level halves the last by a 2 x 2
## box mean (cell centres move to the box centre). ROOT (all-angles look r3, 5 Dec): the LIVE tier drew the 1 m island grid at a
## 2 m step by point samples, so Coral Canyons' 1-2 m grooves aliased into jagged teeth along every groove wall; a mesh can only
## carry what its step can, so every tier samples the level of its own step (CDLOD's height-map mips, Strugar 2009). Both sides of
## a tier edge use the same level for the same step, so seams still meet exactly.
var _lod := {}                   # step (int) -> [island, flank] grids

func _bounds() -> void:
	_lod.clear()
	var lv := [grids[0], grids[1]]
	var st := 1
	while st < 32:
		st *= 2
		lv = [_halve(lv[0]) if lv[0].cell < st else lv[0], _halve(lv[1]) if lv[1].cell < st else lv[1]]
		_lod[st] = lv
	var isl: Dictionary = grids[0]; var fl: Dictionary = grids[1]
	_isl_lo = Vector2(isl.x0, isl.z0); _isl_hi = _isl_lo + Vector2(isl.nx - 1, isl.nz - 1) * isl.cell
	_fl_lo = Vector2(fl.x0, fl.z0); _fl_hi = _fl_lo + Vector2(fl.nx - 1, fl.nz - 1) * fl.cell

static func _halve(g: Dictionary) -> Dictionary:
	var nx: int = g.nx / 2; var nz: int = g.nz / 2; var ox: int = g.nx
	var h: PackedFloat32Array = g.h
	var o := PackedFloat32Array(); o.resize(nx * nz)
	for j in nz:
		var r0 := 2 * j * ox; var r1 := r0 + ox
		for i in nx:
			o[j * nx + i] = 0.25 * (h[r0 + 2 * i] + h[r0 + 2 * i + 1] + h[r1 + 2 * i] + h[r1 + 2 * i + 1])
	var c: float = g.cell
	return {"nx": nx, "nz": nz, "cell": c * 2.0, "x0": float(g.x0) + c * 0.5, "z0": float(g.z0) + c * 0.5, "h": o}

func island_rect() -> Rect2: return Rect2(_isl_lo, _isl_hi - _isl_lo)
func flank_rect() -> Rect2: return Rect2(_fl_lo, _fl_hi - _fl_lo)

static func sample(g: Dictionary, x: float, z: float) -> float:
	## bilinear height (m, sea level 0) in the island frame, clamped at the grid's edge
	var x0: float = g.x0; var z0: float = g.z0; var cell: float = g.cell; var nx: int = g.nx; var nz: int = g.nz
	var fx := clampf((x - x0) / cell, 0.0, nx - 1.001); var fz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var i := int(fx); var j := int(fz); var tx: float = fx - i; var tz: float = fz - j
	var h: PackedFloat32Array = g.h
	var a := lerpf(h[j * nx + i], h[j * nx + i + 1], tx)
	var b := lerpf(h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], tx)
	return lerpf(a, b, tz)

func height(x: float, z: float, lv: Array = []) -> float:
	## m above sea level at island-frame (x, z): the island inside its square, the flank eased onto it outside, and past the
	## flank's edge a fall to ABYSS_M (eased out of the flank's edge height, so there is no step at the edge)
	## ROOT (all-angles look, 5 Dec): the island's erosion bake ends on its own floor near the edge of its square (it stays at
	## -48..-79 m over the last ~60 m while the flank, the same seabed measured coarser, carries on down to -83..-105), which
	## drew a terrace and a square outline round the atoll. The two grids agree to ~1 m from the lagoon out to 80 m inside the
	## square's edge, so the island is used there and hands over to the flank across that last 80 m (the flank is the seabed
	## of record outside the island's domain). At the square's edge the height is the flank's, so outside there is no seam.
	var g: Array = grids if lv.is_empty() else lv
	var din := minf(minf(x - _isl_lo.x, _isl_hi.x - x), minf(z - _isl_lo.y, _isl_hi.y - z))
	if din <= 0.0: return _flank(x, z, g[1])
	var w := smoothstep(0.0, BLEND_M, din)
	if w >= 1.0: return sample(g[0], x, z)
	return lerpf(sample(g[1], x, z), sample(g[0], x, z), w)

func _flank(x: float, z: float, fl: Dictionary) -> float:
	var fx := clampf(x, _fl_lo.x, _fl_hi.x); var fz := clampf(z, _fl_lo.y, _fl_hi.y)
	var e := sample(fl, fx, fz)
	var d := Vector2(x - fx, z - fz).length()
	if d <= 0.0: return e
	var t := clampf(d / FALL_M, 0.0, 1.0)
	return lerpf(e, minf(ABYSS_M, e), t * (2.0 - t))     # ease-out: steepest at the edge, level at FALL_M

func y_at(gx: float, gz: float, step := 1.0) -> float:
	## Godot y of the ground at Godot (gx, gz); step: the mesh step it is drawn at (>= 2 m: the pre-filtered level of that step)
	var lv: Array = _lod.get(int(step), []) if step >= 2.0 else []
	var y := surface_y + height(gx - origin.x, gz - origin.y, lv)
	if keep_under.has_area():
		var dx := maxf(maxf(keep_under.position.x - gx, gx - keep_under.end.x), 0.0)
		var dz := maxf(maxf(keep_under.position.y - gz, gz - keep_under.end.y), 0.0)
		y -= DIP * (1.0 - clampf(maxf(dx, dz) / 4.0, 0.0, 1.0))
	return y

func normal_at(gx: float, gz: float, step: float) -> Vector3:
	## the ground's normal from central differences at this step (the same rule every tier uses at its own step)
	var hx := y_at(gx + step, gz) - y_at(gx - step, gz)
	var hz := y_at(gx, gz + step) - y_at(gx, gz - step)
	return Vector3(-hx, 2.0 * step, -hz).normalized()
