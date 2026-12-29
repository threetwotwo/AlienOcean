## Cave tufts 0.1.0 (small sea life thread, 28 Dec 2026): soft red growth that stands in the gaps round a heap of rocks. tools/reef/kit/cave_tufts.py grows it and writes the file;
## every plume is an arm of look/soft_life.gdshader (its PLUME program), so it sways with the water and lets light through. Two meshes: near all plumes, from afar a third of them, wider. It throws no shadow and stops nobody.
## In a place's file: "tufts": ["cave_slab.tufts"], beside it. AO_CAVE_TUFTS=0 leaves them out.
class_name CaveTufts
extends Node3D

static var ON := OS.get_environment("AO_CAVE_TUFTS") != "0"
const SHARE := 0.34; const THICK := 1.75      # as in cave_tufts.py
const THIN := Vector2(3.5, 8.0)               # m: between these the threads that the far mesh lacks draw in
const FAR := 45.0

static var _plumes: Shader
static func _program() -> Shader:
	var plain: Shader = preload("res://look/soft_life.gdshader")
	if _plumes == null: _plumes = Shader.new(); _plumes.code = plain.code.replace("shader_type spatial;", "shader_type spatial;\n#define PLUME").replace("cull_back", "cull_disabled"); _plumes.set_meta("made_from", plain.resource_path)
	return _plumes

static func stand(file: String) -> CaveTufts:
	var a := FileAccess.get_file_as_bytes(file).to_float32_array()
	if a.size() < 4: push_error("CaveTufts: no file %s" % file); return null
	var n := int(a[0]); var per := int(a[1]); var wide := int(a[2]); var tri := int(a[3]); var top := 4 + tri * 3; var out := CaveTufts.new(); out.name = "CaveTufts"
	for level in 2:
		var many := n if level == 0 else int(n * SHARE); var V := many * per; var k := 1.0 if level == 0 else THICK
		var p := PackedVector3Array(); p.resize(V); var no := PackedVector3Array(); no.resize(V); var c := PackedColorArray(); c.resize(V); var uv := PackedVector2Array(); uv.resize(V); var uv2 := PackedVector2Array(); uv2.resize(V)
		var c0 := PackedFloat32Array(); var c1 := PackedFloat32Array(); var c2 := PackedFloat32Array(); for q in [c0, c1, c2]: q.resize(V * 4)
		var ix := PackedInt32Array(); ix.resize(many * tri * 3)
		for v in V:
			var o := top + v * wide; p[v] = Vector3(a[o], a[o + 1], a[o + 2]); c[v] = Color(a[o + 4], a[o + 5], a[o + 6], a[o + 3]); uv[v] = Vector2(a[o + 20], a[o + 21]); uv2[v] = Vector2(a[o + 22], a[o + 23]); no[v] = Vector3(a[o + 24], a[o + 25], a[o + 26])
			for j in 4: c0[v * 4 + j] = a[o + 8 + j]; c1[v * 4 + j] = a[o + 12 + j]; c2[v * 4 + j] = a[o + 16 + j] * (k if j > 1 else 1.0)
		for i in many: for j in tri * 3: ix[i * tri * 3 + j] = i * per + int(a[4 + j])
		var A := []; A.resize(Mesh.ARRAY_MAX); A[Mesh.ARRAY_VERTEX] = p; A[Mesh.ARRAY_NORMAL] = no; A[Mesh.ARRAY_COLOR] = c; A[Mesh.ARRAY_TEX_UV] = uv; A[Mesh.ARRAY_TEX_UV2] = uv2; A[Mesh.ARRAY_CUSTOM0] = c0; A[Mesh.ARRAY_CUSTOM1] = c1; A[Mesh.ARRAY_CUSTOM2] = c2; A[Mesh.ARRAY_INDEX] = ix
		var F := Mesh.ARRAY_CUSTOM_RGBA_FLOAT; var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, A, [], {}, F << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | F << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | F << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		var m := ShaderMaterial.new(); m.shader = _program(); m.set_shader_parameter("wet", 0.04); m.set_shader_parameter("through_k", 0.5); WaterSway.join(m, 0.45)
		if level == 0: m.set_shader_parameter("lod_a", THIN.x); m.set_shader_parameter("lod_b", THIN.y); m.set_shader_parameter("lod_share", SHARE); m.set_shader_parameter("lod_size", THICK)
		var mi := MeshInstance3D.new(); mi.mesh = mesh; mi.material_override = m; mi.extra_cull_margin = 0.2; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var swap := THIN.y + mesh.get_aabb().size.length() * 0.5      # every thread is past the thinning by then, wherever in the heap it stands
		if level == 0: mi.visibility_range_end = swap
		else: mi.visibility_range_begin = swap; mi.visibility_range_end = FAR
		out.add_child(mi)
	return out
