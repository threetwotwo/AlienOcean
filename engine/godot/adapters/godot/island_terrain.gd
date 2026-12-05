## Island terrain 0.1.0 (adapters/godot; water surface thread, 28 Nov 2026): the eroded atoll from the World Sketch /
## erosion work (world/erosion/handover: rec500's island grown by erosion/1, bake 29; 600 m at 1 m, and the sunken
## volcano's flank round it, 3.2 km at 8 m) as drawn seabed, the "real ground" case of the reef drop-off stress test
## (Gary: "refer to earlier work regarding erosion/world sketch stuff ... a simple world is sufficient, but with
## rigourous cases for stress testing"). The analytic sectors (core/world/bathymetry.gd) are the clean cases; this is
## the messy one: chutes cut through the wall, scree fans, old shorelines at Maldives depths, a blue hole.
## The height record lives in core/world/world_height.gd (since 4 Dec, shared with the streamed open world).
## Reads <dir>/island.json (format alien-ocean/height-grid/1: int16 grids, row = +z, made from the bake by
## plans/water_surface/reef_nov28/island_to_godot.py) and draws the island at 2 m and the flank at 16 m. The flank was
## eroded deeper than the island's edge (30-80 m at the square's border), so within 150 m of the square it is eased onto
## the island's edge. Placed with `origin` (where the island frame's 0, 0 goes, Godot x z) so the drawn floor tiles sit
## on its 4 m platform; under them it dips DIP m as ReefTerrain does. Paint and material as ReefTerrain.
class_name IslandTerrain
extends Node3D

const DIP := 0.4
const ISLAND_STEP := 2          # draw every 2nd island cell (2 m)
const FLANK_STEP := 2           # and every 2nd flank cell (16 m)

var surface_y := 4.0
var origin := Vector2(-75.0, -100.0)     # the island frame's 0, 0 in Godot x z (puts the drawn tiles on its 4 m platform)
var keep_under := Rect2(-51.0, -51.0, 102.0, 102.0)
var grids := []                          # [{nx, nz, cell, x0, z0, h: PackedFloat32Array}] (the world height record's)
var world := WorldHeight.new()           # the one height record (core/world/world_height.gd), shared with the streamed world

func load_grids(dir: String) -> bool:
	world.origin = origin; world.keep_under = Rect2()     # this view dips under the tiles itself (_under)
	if not world.load_dir(dir): return false
	grids = world.grids
	return true

static func _sample(g: Dictionary, x: float, z: float) -> float:
	return WorldHeight.sample(g, x, z)

func height(x: float, z: float) -> float:
	## m above sea level at island-frame (x, z): the island inside its square, the flank eased onto it outside
	return WorldHeight.lagoon_depth(world.height(x, z))   # the decided lagoon depth, as y_at

func build(water_y: float) -> void:
	surface_y = water_y
	var isl: Dictionary = grids[0]; var fl: Dictionary = grids[1]
	var lo := Vector2(isl.x0, isl.z0); var hi: Vector2 = lo + Vector2(isl.nx - 1, isl.nz - 1) * isl.cell
	_mesh("IslandSeabed", lo, hi, isl.cell * ISLAND_STEP, Rect2())
	var flo := Vector2(fl.x0, fl.z0); var fhi: Vector2 = flo + Vector2(fl.nx - 1, fl.nz - 1) * fl.cell
	_mesh("IslandFlank", flo, fhi, fl.cell * FLANK_STEP, Rect2(lo, hi - lo).grow(-fl.cell * FLANK_STEP))   # the flank under the island cut out
	print("ISLAND grids %dx%d at %.0f m + %dx%d at %.0f m, origin %s" % [isl.nx, isl.nz, isl.cell, fl.nx, fl.nz, fl.cell, origin])

func _under(x: float, z: float) -> float:
	var dx := maxf(maxf(keep_under.position.x - x, x - keep_under.end.x), 0.0)
	var dz := maxf(maxf(keep_under.position.y - z, z - keep_under.end.y), 0.0)
	return 1.0 - clampf(maxf(dx, dz) / 4.0, 0.0, 1.0)

func _mesh(nm: String, lo: Vector2, hi: Vector2, step: float, hole: Rect2) -> void:
	var nx := int(floorf((hi.x - lo.x) / step)) + 1; var nz := int(floorf((hi.y - lo.y) / step)) + 1
	var pos := PackedVector3Array(); pos.resize(nx * nz)
	for j in nz:
		for i in nx:
			var x := lo.x + i * step; var z := lo.y + j * step
			var gx := x + origin.x; var gz := z + origin.y
			var y := surface_y + height(x, z)
			if hole.has_area() and hole.grow(step).has_point(Vector2(x, z)): y -= 3.0     # the flank's skirt under the island
			pos[j * nx + i] = Vector3(gx, y - DIP * _under(gx, gz), gz)
	var nrm := PackedVector3Array(); nrm.resize(pos.size())
	var col := PackedColorArray(); col.resize(pos.size())
	for j in nz:
		for i in nx:
			var a := pos[j * nx + mini(i + 1, nx - 1)] - pos[j * nx + maxi(i - 1, 0)]
			var b := pos[mini(j + 1, nz - 1) * nx + i] - pos[maxi(j - 1, 0) * nx + i]
			var n := b.cross(a).normalized()
			if n.y < 0.0: n = -n
			nrm[j * nx + i] = n
			col[j * nx + i] = _paint(pos[j * nx + i], n)
	var idx := PackedInt32Array()
	for j in nz - 1:
		for i in nx - 1:
			if hole.has_area() and hole.has_point(Vector2(lo.x + (i + 0.5) * step, lo.y + (j + 0.5) * step)): continue
			var a0 := j * nx + i; var a1 := a0 + 1; var b0 := a0 + nx; var b1 := b0 + 1
			idx.append_array([a0, a1, b0, a1, b1, b0])
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new(); mi.name = nm; mi.mesh = m
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/seabed_surface.gdshader")
	mi.material_override = mat
	add_child(mi)
	var shape := ConcavePolygonShape3D.new(); shape.set_faces(m.get_faces())
	var sb := StaticBody3D.new(); sb.name = nm + "Collision"
	var cs := CollisionShape3D.new(); cs.shape = shape; sb.add_child(cs); add_child(sb)

func _paint(p: Vector3, n: Vector3) -> Color:
	## the reef paint (adapters/godot/terrain_paint.gd, one rule with the streamed world)
	_painter.surface_y = surface_y
	return _painter.paint(p, n)

var _painter := TerrainPaint.new()
