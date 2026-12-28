class_name SandTiles
extends Node3D
## Sand tiles 0.1.0 (speed thread, 26 Dec 2026): a place's near sand is one mesh of 381,000 triangles, and an eye that stands inside its box was given all of it, wherever she looked and also through the glass.
## The same triangles, cut into some 64 pieces that Godot leaves out one by one when they lie beside the picture. No corner moves, so the pictures are the same. The mirror and the maps keep the whole mesh, with its far levels,
## and so does an eye farther than NEAR_M outside the box: from there Godot draws one of those. AO_SAND_TILES=0 = the whole mesh for all.
static var on := OS.get_environment("AO_SAND_TILES") != "0"      # may change while the game runs
const NEAR_M := 3.0            # an eye so far outside the box is still given the pieces: up to there Godot drew the finest level of the whole one, or nearly
const PIECE := 6000            # triangles in one, at most
const FROM := 100000            # triangles: a lighter floor stays whole
const EYE := 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)      # the eye's alone
const REST := 1 << (SeaMirror.MIRROR_LAYER - 1) | 1 << (SeaFloorMap.MAP_LAYER - 1)
var whole: MeshInstance3D; var _box: AABB; var _layers := 1; var _his := false

static func give(mi: MeshInstance3D) -> void:
	if mi.mesh.get_surface_count() != 1 or mi.mesh.surface_get_array_index_len(0) / 3 < FROM: return
	var t := SandTiles.new(); t.name = "Tiles"; t.whole = mi; t._layers = mi.layers; t._box = mi.mesh.get_aabb().grow(NEAR_M / mi.transform.basis.x.length()); t.visible = false; t._cut(mi.mesh); mi.add_child(t)

func _cut(m: ArrayMesh) -> void:
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var parts: Array[PackedInt32Array] = []
	var mid := PackedVector2Array(); mid.resize(ix.size() / 3); var ids := PackedInt32Array(range(mid.size()))
	for i in mid.size(): var p := v[ix[i * 3]] + v[ix[i * 3 + 1]] + v[ix[i * 3 + 2]]; mid[i] = Vector2(p.x, p.z) / 3.0
	_halve(ids, mid, parts)
	var at := PackedInt32Array(); at.resize(v.size()); at.fill(-1)
	for p in parts:
		var old := PackedInt32Array(); var new := PackedInt32Array(); new.resize(p.size() * 3)
		for i in new.size():
			var j := ix[p[i / 3] * 3 + i % 3]
			if at[j] < 0: at[j] = old.size(); old.append(j)
			new[i] = at[j]
		var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_INDEX] = new
		for s in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
			if a[s] == null: continue
			var from = a[s]; var to = from.duplicate(); to.resize(old.size())
			for i in old.size(): to[i] = from[old[i]]
			b[s] = to
		if a[Mesh.ARRAY_TANGENT] != null:
			var from: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var to := PackedFloat32Array()
			for j in old: to.append_array(from.slice(j * 4, j * 4 + 4))
			b[Mesh.ARRAY_TANGENT] = to
		for j in old: at[j] = -1
		b[Mesh.ARRAY_INDEX] = CornerOrder.of(new, b[Mesh.ARRAY_VERTEX]); var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)      # not packed: a packed piece rounds its corners to its own box, and the seams would open
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.layers = EYE; mi.material_override = whole.material_override; mi.cast_shadow = whole.cast_shadow; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; add_child(mi)

## Halved across its longer side, each half with as many triangles, until a piece has at most PIECE: the garden's sand has most of them in its middle, where even squares left one piece with a fifth of all
static func _halve(ids: PackedInt32Array, mid: PackedVector2Array, out: Array[PackedInt32Array]) -> void:
	if ids.size() <= PIECE: out.append(ids); return
	var lo := Vector2.INF; var hi := -lo
	for i in ids: lo = lo.min(mid[i]); hi = hi.max(mid[i])
	var ax := 0 if hi.x - lo.x > hi.y - lo.y else 1; var along := PackedFloat32Array(); along.resize(ids.size())
	for i in ids.size(): along[i] = mid[ids[i]][ax]
	var so := along.duplicate(); so.sort(); var cut := so[so.size() / 2]; var a := PackedInt32Array(); var b := PackedInt32Array()
	for i in ids.size(): (a if along[i] < cut else b).append(ids[i])
	if a.is_empty() or b.is_empty(): out.append(ids); return
	_halve(a, mid, out); _halve(b, mid, out)

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d(); var now := on and cam != null and _box.has_point(whole.global_transform.affine_inverse() * cam.global_position)
	var his := on and not now and AtlasLens.at.is_finite() and _box.has_point(whole.global_transform.affine_inverse() * AtlasLens.at)      # Atlas's camera stands in it, she does not: he has the pieces, she the whole one
	if now == visible and his == _his: return
	if his != _his: for q: MeshInstance3D in get_children(): q.layers = 1 << (AtlasLens.SUN_LAYER - 1) if his else EYE
	_his = his; visible = now or his; whole.layers = REST if now else REST | 1 << (SeaFloorMap.HERS_LAYER - 1) if his else _layers
	if whole.material_override != null: for q: MeshInstance3D in get_children(): q.material_override = whole.material_override      # (none: GroundSplit gives each piece its own)
