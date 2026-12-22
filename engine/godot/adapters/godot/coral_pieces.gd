## Coral pieces 0.1.1 (0.1.1: own-colour glow lever, off by default, level design R8; level design thread, 11 Dec 2026, round 5: Giant Heads): draws the coral-tree forest World Maker's S3 heads
## stage grew (tools/worldmaker, lib/rock_heads.js = the approved Unreal-era Giant Heads builder v56, grown on the drawn ground;
## descriptor block "heads", format alien-ocean/coral-mesh/1). The trunks sink under the drawn ground, so the ground needs no change.
## Two levels per tile: lod 0 = the builder's mesh as approved (near), lod 1 = QEM decimated (far, and the collision: one static
## concave shape per tile). Paint: the builder's own coral colour per vertex (the approved pink range by limb age), in the seabed
## material (look/seabed_surface.gdshader: vertex colour lit by the lagoon water physics), as the lagoon's dressed corals are.
class_name CoralPieces
extends Node3D

const NEAR_M := 90.0
const FADE_M := 15.0
const GLOW_K := 0.0   # own-colour glow lever (look thread port, seabed_surface 0.5.0; Unreal used 0.25). Off: in Godot it lifts the trees to a flat lilac-blue and does not bring the pink back (level design R8, plans/level_design/r8/glow_abc.jpg); Style choices pick pending

var tris := {0: 0, 1: 0}
var load_ms := 0

func build(w: WorldHeight, mat: Material = null) -> bool:
	if w.heads.is_empty() or not w.heads.has("file"): return false
	var t0 := Time.get_ticks_msec()
	var path := w.source_dir.path_join(String(w.heads.get("file", "")))
	var b := FileAccess.get_file_as_bytes(path)
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "AOCM":
		push_error("CoralPieces: %s is not a coral-mesh/1 file" % path); return false
	if mat == null:
		var sm := ShaderMaterial.new(); sm.shader = load("res://look/seabed_surface.gdshader"); mat = sm
		var gk := OS.get_environment("AO_CORAL_GLOW")   # A/B shots (Style choices): override the glow
		sm.set_shader_parameter("glow_k", float(gk) if gk != "" else GLOW_K)
	# island frame (x east, y north, z up) -> Godot (x, y up, z south), as a node transform: the arrays load straight from the bytes
	var xf := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(w.origin.x, w.surface_y, w.origin.y))
	var n := b.decode_u32(4)
	var o := 8
	for p in n:
		var lod := b.decode_s32(o); var tx := b.decode_s32(o + 4); var ty := b.decode_s32(o + 8)
		var nv := int(b.decode_u32(o + 12)); var nt := int(b.decode_u32(o + 16)); o += 20
		var verts := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
		var nrm := b.slice(o, o + nv * 12).to_vector3_array(); o += nv * 12
		var idx := b.slice(o, o + nt * 12).to_int32_array(); o += nt * 12
		for t in nt:   # the builder winds counter-clockwise seen from outside; Godot's front faces are clockwise
			var k := 3 * t + 1; var s := idx[k]; idx[k] = idx[k + 1]; idx[k + 1] = s
		var col := PackedColorArray(); col.resize(nv)
		for v in nv:   # sRGB bytes -> linear (the material's ALBEDO = COLOR); a = age (unused by the material yet)
			col[v] = Color8(b[o + 4 * v], b[o + 4 * v + 1], b[o + 4 * v + 2], 255).srgb_to_linear()
		o += nv * 4
		o += nv + (4 - nv % 4) % 4   # tip weight per vertex: kept in the file for a coral material, unread here
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new(); mi.name = "Coral_l%d_%d_%d" % [lod, tx, ty]; mi.mesh = am; mi.material_override = mat; mi.transform = xf
		if lod == 0: mi.visibility_range_end = NEAR_M; mi.visibility_range_end_margin = FADE_M
		else: mi.visibility_range_begin = NEAR_M; mi.visibility_range_begin_margin = FADE_M
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		tris[lod] += nt
		if lod == 1:   # collision before import: the far level as one static concave shape per tile
			var faces := PackedVector3Array(); faces.resize(nt * 3)
			for k in nt * 3: faces[k] = xf * verts[idx[k]]
			var shp := ConcavePolygonShape3D.new(); shp.set_faces(faces); shp.backface_collision = true
			var body := StaticBody3D.new(); body.name = "CoralBody_%d_%d" % [tx, ty]
			var cs := CollisionShape3D.new(); cs.shape = shp; body.add_child(cs); add_child(body)
	load_ms = Time.get_ticks_msec() - t0
	return true
