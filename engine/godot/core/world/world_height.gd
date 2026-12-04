## World height 0.1.1 (0.1.1: island-to-flank hand-over inside the island square, no terrace) (core/world; open world streaming thread, 4 Dec 2026): the ONE height record of the 4 x 4 km open world.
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

func load_dir(dir: String) -> bool:
	var meta = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("island.json")))
	if meta == null: push_error("WorldHeight: no island.json in " + dir); return false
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
	return true

## A record made from arrays (tests; a world that has no files yet).
func set_grids(island: Dictionary, flank: Dictionary) -> void:
	grids = [island, flank]; _bounds()

func _bounds() -> void:
	var isl: Dictionary = grids[0]; var fl: Dictionary = grids[1]
	_isl_lo = Vector2(isl.x0, isl.z0); _isl_hi = _isl_lo + Vector2(isl.nx - 1, isl.nz - 1) * isl.cell
	_fl_lo = Vector2(fl.x0, fl.z0); _fl_hi = _fl_lo + Vector2(fl.nx - 1, fl.nz - 1) * fl.cell

func island_rect() -> Rect2: return Rect2(_isl_lo, _isl_hi - _isl_lo)
func flank_rect() -> Rect2: return Rect2(_fl_lo, _fl_hi - _fl_lo)

static func sample(g: Dictionary, x: float, z: float) -> float:
	## bilinear height (m, sea level 0) in the island frame, clamped at the grid's edge
	var fx := clampf((x - g.x0) / g.cell, 0.0, g.nx - 1.001); var fz := clampf((z - g.z0) / g.cell, 0.0, g.nz - 1.001)
	var i := int(fx); var j := int(fz); var tx := fx - i; var tz := fz - j
	var h: PackedFloat32Array = g.h
	var nx: int = g.nx
	var a := lerpf(h[j * nx + i], h[j * nx + i + 1], tx)
	var b := lerpf(h[(j + 1) * nx + i], h[(j + 1) * nx + i + 1], tx)
	return lerpf(a, b, tz)

func height(x: float, z: float) -> float:
	## m above sea level at island-frame (x, z): the island inside its square, the flank eased onto it outside, and past the
	## flank's edge a fall to ABYSS_M (eased out of the flank's edge height, so there is no step at the edge)
	## ROOT (all-angles look, 5 Dec): the island's erosion bake ends on its own floor near the edge of its square (it stays at
	## -48..-79 m over the last ~60 m while the flank, the same seabed measured coarser, carries on down to -83..-105), which
	## drew a terrace and a square outline round the atoll. The two grids agree to ~1 m from the lagoon out to 80 m inside the
	## square's edge, so the island is used there and hands over to the flank across that last 80 m (the flank is the seabed
	## of record outside the island's domain). At the square's edge the height is the flank's, so outside there is no seam.
	var din := minf(minf(x - _isl_lo.x, _isl_hi.x - x), minf(z - _isl_lo.y, _isl_hi.y - z))
	if din <= 0.0: return _flank(x, z)
	var w := smoothstep(0.0, BLEND_M, din)
	if w >= 1.0: return sample(grids[0], x, z)
	return lerpf(sample(grids[1], x, z), sample(grids[0], x, z), w)

func _flank(x: float, z: float) -> float:
	var fx := clampf(x, _fl_lo.x, _fl_hi.x); var fz := clampf(z, _fl_lo.y, _fl_hi.y)
	var e := sample(grids[1], fx, fz)
	var d := Vector2(x - fx, z - fz).length()
	if d <= 0.0: return e
	var t := clampf(d / FALL_M, 0.0, 1.0)
	return lerpf(e, minf(ABYSS_M, e), t * (2.0 - t))     # ease-out: steepest at the edge, level at FALL_M

func y_at(gx: float, gz: float) -> float:
	## Godot y of the ground at Godot (gx, gz)
	var y := surface_y + height(gx - origin.x, gz - origin.y)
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
