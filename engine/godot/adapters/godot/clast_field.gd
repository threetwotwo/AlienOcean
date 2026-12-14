## Clast field 0.1.0 (level design thread, 11 Dec 2026, round 7): draws the rubble clasts World Maker's S3 heads stage grew round
## the Giant Heads forest (lib/rubble.js: Debris maker reef_rock pieces shed under the crowns, rolled downslope and downstream,
## settled without overlap; descriptor heads.clasts, format alien-ocean/clast-set/1). One MultiMesh per library piece in the
## seabed material (the piece's own colour per vertex), drawn within RANGE_M of the eye. Collision: one box per clast (diameter x
## diameter x its rest height) merged into one concave shape in one static body, so a diver's hand or foot meets the stones.
class_name ClastField
extends Node3D

const RANGE_M := 45.0
const FADE_M := 8.0

var count := 0
var tris := 0
var load_ms := 0

func build(w: WorldHeight, mat: Material = null) -> bool:
	var cd: Dictionary = w.heads.get("clasts", {}) if not w.heads.is_empty() else {}
	if cd.is_empty() or not cd.has("file"): return false
	var t0 := Time.get_ticks_msec()
	var b := FileAccess.get_file_as_bytes(w.source_dir.path_join(String(cd.file)))
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "AOCL":
		push_error("ClastField: not a clast-set/1 file"); return false
	if mat == null:
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/seabed_surface.gdshader"); mat = sm
	var xf := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(w.origin.x, w.surface_y, w.origin.y))
	var nl := b.decode_u32(4); var o := 8
	var meshes := []; var heights := []
	for p in nl:
		var nv := int(b.decode_u32(o)); var nt := int(b.decode_u32(o + 4)); o += 8
		var verts := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
		var nrm := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
		var idx := b.slice(o, o + nt * 12).to_int32_array(); o += nt * 12
		for t in nt:
			var k := 3 * t + 1; var s := idx[k]; idx[k] = idx[k + 1]; idx[k + 1] = s
		var col := PackedColorArray(); col.resize(nv)
		for v in nv: col[v] = Color8(b[o + 3 * v], b[o + 3 * v + 1], b[o + 3 * v + 2], 255).srgb_to_linear()
		o += nv * 3 + (4 - (nv * 3) % 4) % 4
		var h := 0.0
		for v in verts: h = maxf(h, v.z)
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		meshes.append(am); heights.append(h)
	count = int(b.decode_u32(o)); o += 4
	var per := []; per.resize(nl)
	for p in nl: per[p] = []
	var body := StaticBody3D.new(); body.name = "ClastBodies"; add_child(body)
	var faces := PackedVector3Array(); faces.resize(count * 36); var fi := 0
	var box := BoxMesh.new(); box.size = Vector3.ONE; var bf := box.get_faces()   # 12 triangles of a unit box, centred
	for c in count:
		var f := b.slice(o + 36 * c, o + 36 * c + 36).to_float32_array()
		var li := int(f[0]); var d: float = f[5]
		var up := Vector3(f[6], f[7], f[8]).normalized()
		var side := up.cross(Vector3(0, 1, 0)).normalized() if absf(up.y) < 0.99 else Vector3(1, 0, 0)
		var fwd := up.cross(side)
		var basis := Basis(side, fwd, up).orthonormalized() * Basis(Vector3(0, 0, 1), f[4])
		var t := Transform3D(basis.scaled(Vector3(d, d, d)), Vector3(f[1], f[2], f[3]))
		per[li].append(t)
		var hz: float = heights[li] * d
		var bt := xf * Transform3D((Basis(side, fwd, up).orthonormalized() * Basis(Vector3(0, 0, 1), f[4])).scaled(Vector3(d * 0.8, d * 0.8, maxf(hz, 0.05))), Vector3(f[1], f[2], f[3]) + up * hz * 0.5)
		for q in 36: faces[fi + q] = bt * bf[q]
		fi += 36
	var shp := ConcavePolygonShape3D.new(); shp.set_faces(faces); shp.backface_collision = true
	var cs := CollisionShape3D.new(); cs.shape = shp; body.add_child(cs)
	for p in nl:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = meshes[p]; mm.instance_count = per[p].size()
		for k in per[p].size(): mm.set_instance_transform(k, per[p][k])
		var mi := MultiMeshInstance3D.new(); mi.name = "Clasts_%d" % p; mi.multimesh = mm; mi.material_override = mat; mi.transform = xf
		mi.visibility_range_end = RANGE_M; mi.visibility_range_end_margin = FADE_M; mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		tris += (meshes[p] as ArrayMesh).surface_get_array_index_len(0) / 3 * per[p].size()
	load_ms = Time.get_ticks_msec() - t0
	return true
