## Corner order 0.1.0 (28 Dec 2026, speed thread): the triangles of a mesh in the order the graphics chip likes best. Same triangles, same corners, same picture.
## A corner is shared by about six triangles. The chip remembers the last few it has worked out (their place, their light), so where neighbours come one after the other it works out .65 corners a triangle.
## The corals' finest forms came as their maker had left them, the list jumbled: 2.6 a triangle, four times the work, twice a picture (the depth first, then the colours), and again for each shadow. Most corals and
## every rock of the calm garden lay between 1.4 and 2.8 (counted 28 Dec with a memory of 16 corners).
##   CornerOrder.tidy(importer_mesh)     a file's drawn mesh as it is read, its far levels too (GlbLoader: every GLB)
##   CornerOrder.mesh(array_mesh)        a mesh that comes ready from disk (.res): its lists alone are laid anew, every other byte stays
##   CornerOrder.of(index, corners)      for a mesh a script builds itself
##   CornerOrder.runs(index, corners)    how many corners are worked out a triangle: tests/test_place_speed.gd PS13 asks it of every place
## AO_CORNER_ORDER=0 = as they come.
class_name CornerOrder
extends RefCounted

static var on := OS.get_environment("AO_CORNER_ORDER") != "0"
static var laid := 0; static var ms := 0.0      # triangles laid anew, and what it took
const LEAST := 384      # corners in the list: below that there is nothing to win

static func of(ix: PackedInt32Array, at: PackedVector3Array) -> PackedInt32Array:
	if not on or ix.size() < LEAST: return ix
	var t0 := Time.get_ticks_usec(); var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = at; a[Mesh.ARRAY_INDEX] = ix
	var st := SurfaceTool.new(); st.create_from_arrays(a); st.optimize_indices_for_cache(); var out: PackedInt32Array = st.commit_to_arrays()[Mesh.ARRAY_INDEX]
	laid += ix.size() / 3; ms += (Time.get_ticks_usec() - t0) / 1000.0; return out

static func tidy(im: ImporterMesh) -> void:
	if not on or im == null or im.get_blend_shape_count() > 0: return
	var all := []; var better := false
	for s in im.get_surface_count():
		var a := im.get_surface_arrays(s); var far := {}
		for l in im.get_surface_lod_count(s): far[im.get_surface_lod_size(s, l)] = im.get_surface_lod_indices(s, l)
		if im.get_surface_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES and a[Mesh.ARRAY_INDEX] != null:
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if ix.size() >= LEAST: a[Mesh.ARRAY_INDEX] = of(ix, at); better = true
			for e: float in far: far[e] = of(far[e], at)
		all.append([im.get_surface_primitive_type(s), a, far, im.get_surface_material(s), im.get_surface_name(s), im.get_surface_format(s)])
	if not better: return
	im.clear()
	for q: Array in all: im.add_surface(q[0], q[1], [], q[2], q[3], q[4], q[5])

static func mesh(m: Mesh) -> Mesh:
	if not on or not m is ArrayMesh or m.get_blend_shape_count() > 0 or m.has_meta("corner_order"): return m
	var from := ImporterMesh.from_mesh(m); var side := ArrayMesh.new(); var which := PackedInt32Array()
	for s in from.get_surface_count():
		var had := from.get_surface_arrays(s); if from.get_surface_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or had[Mesh.ARRAY_INDEX] == null or had[Mesh.ARRAY_INDEX].size() < LEAST: continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = had[Mesh.ARRAY_VERTEX]; a[Mesh.ARRAY_INDEX] = of(had[Mesh.ARRAY_INDEX], had[Mesh.ARRAY_VERTEX]); var far := {}
		for l in from.get_surface_lod_count(s): far[from.get_surface_lod_size(s, l)] = of(from.get_surface_lod_indices(s, l), had[Mesh.ARRAY_VERTEX])
		side.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], far); which.append(s)
	if which.is_empty(): return m
	var all: Array = m.get("_surfaces"); var new: Array = side.get("_surfaces")      # (Godot writes the lists in the width the corners ask for: as many corners, so the same width)
	for i in which.size():
		var q: Dictionary = all[which[i]]; if q.index_data.size() != new[i].index_data.size() or q.get("lods", []).size() != new[i].get("lods", []).size(): continue
		q.index_data = new[i].index_data
		for l in range(1, q.get("lods", []).size(), 2): q.lods[l] = new[i].lods[l]
	m.set("_surfaces", all); m.set_meta("corner_order", 1); return m

static func runs(ix: PackedInt32Array, corners: int, remembers := 16) -> float:
	var when := PackedInt32Array(); when.resize(corners); when.fill(-1); var n := 0
	for i in ix: if when[i] < 0 or n - when[i] > remembers: when[i] = n; n += 1
	return n * 3.0 / maxi(ix.size(), 1)
