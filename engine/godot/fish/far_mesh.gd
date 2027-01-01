## A school fish for small pictures 0.1.0 (60 fps thread, 23 Dec 2026): about 100 triangles from the export's last level (about 690), for what sees the
## schools a few pixels long: the water's mirror (SeaMirror) and the map of the soft shadows (MoverShade, 3 cm a pixel). In the key view those two drew
## as many fish triangles as the eye's own camera.
## Corners that lie in the same small box become one of them, the outermost, so the outline stays. It keeps its own place in the coat, its sway and its
## normal: the shader and the swim are the same. A corner is never joined across a seam of the coat, nor the fish's left side to its right.
extends RefCounted

const BOX := Vector2(0.13, 0.1)   # of a body length, along the fish and up
const FIN := 0.6                  # a fin's boxes are this much smaller: it is thin where it leaves the body

const TALL := 0.9                 # body lengths: a fish taller than this (a Moorish idol with its banner, 1.3) has boxes as much taller, or it keeps twice the corners of any other

static func of(m: ArrayMesh, box := BOX) -> ArrayMesh:
	box.y *= maxf(1.0, m.get_aabb().size.y / TALL)
	var out := ArrayMesh.new(); var body := 0
	for s in m.get_surface_count(): if m.surface_get_array_index_len(s) > m.surface_get_array_index_len(body): body = s
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s); var ix := _joined(a, box if s == body else box * FIN)
		if ix.is_empty(): continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _only(a, ix), [], {}, m.surface_get_format(s) & ~(Mesh.ARRAY_FORMAT_INDEX | (Mesh.ARRAY_FORMAT_INDEX - 1)))
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	return out

static func _joined(a: Array, box: Vector2) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var patch := PackedInt32Array(); patch.resize(v.size())       # the piece of the coat a corner belongs to (a seam's corners are double)
	for j in v.size(): patch[j] = j
	var top := func(j: int) -> int:
		while patch[j] != j: j = patch[j]
		return j
	for t in range(0, ix.size(), 3):
		for c in 2: patch[top.call(ix[t + c])] = top.call(ix[t + c + 1])
	var keep := {}; var at := []
	for j in v.size():
		var k := [top.call(j), roundi(v[j].x / box.x), roundi(v[j].y / box.y), signf(v[j].z)]; at.append(k)
		if not keep.has(k) or _out(v[j]) > _out(v[keep[k]]): keep[k] = j
	for side in [-1.0, 1.0]:      # the widest corner of each side stays too: the outermost of its box may be one higher up, and a slim fish came out a sixth too thin (a foxface, 27 Dec)
		var w := -1
		for j in v.size(): if signf(v[j].z) == side and (w < 0 or absf(v[j].z) > absf(v[w].z)): w = j
		if w >= 0: keep[at[w]] = w
	var out := PackedInt32Array(); var had := {}
	for t in range(0, ix.size(), 3):
		var q := [keep[at[ix[t]]], keep[at[ix[t + 1]]], keep[at[ix[t + 2]]]]
		if q[0] == q[1] or q[1] == q[2] or q[0] == q[2]: continue
		var s := q.duplicate(); s.sort()
		if not had.has(s): had[s] = true; out.append_array(PackedInt32Array(q))
	return out

static func _out(p: Vector3) -> float: return Vector2(p.y, p.z).length() + 0.5 * absf(p.x)

## the corners the triangles still name, in every array the surface has
static func _only(a: Array, ix: PackedInt32Array) -> Array:
	var new := {}; var was := PackedInt32Array(); var b := []; b.resize(Mesh.ARRAY_MAX); var count: int = a[Mesh.ARRAY_VERTEX].size()
	var idx := PackedInt32Array()
	for j in ix:
		if not new.has(j): new[j] = was.size(); was.append(j)
		idx.append(new[j])
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX: continue
		var w: int = a[k].size() / count; var o = a[k].duplicate(); o.resize(was.size() * w)
		for i in was.size(): for c in w: o[i * w + c] = a[k][was[i] * w + c]
		b[k] = o
	b[Mesh.ARRAY_INDEX] = idx
	return b
