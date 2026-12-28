## GLB loader 0.1.0 (test level thread): loads a GLB at runtime (GLTFDocument, works for folders outside the project too) and
## gives every drawn mesh Godot's automatic LODs (meshoptimizer, as the editor import does) so far rocks,
## coral and grass draw a fraction of their triangles, and lays their triangles in the graphics chip's order (corner_order.gd). Collision meshes (_COL_ hulls, _TRI concave) are left alone.
## Not through the editor importer on purpose: its name suffixes turn our _COL_ hulls into drawn trimesh bodies.
class_name GlbLoader
extends RefCounted

static var lods := OS.get_environment("AO_GLB_LODS") != "0"    # AO_GLB_LODS=0: the old full-detail path (A/B tests)
static var stats := {"meshes": 0, "lod_meshes": 0, "ms": 0.0}

const GENERATE_TANGENTS := 8   # EditorSceneFormatImporter.IMPORT_GENERATE_TANGENT_ARRAYS (the constant lives in the editor only)

## tangents: the piece is drawn with a normal map. A file without tangents then gets real ones (MikkTSpace, as the bake used); without the
## flag Godot makes up a frame per vertex and the relief is read in a random direction (every v8 rock, 19-22 Dec 2026).
static func load_scene(path: String, tangents := false) -> Node3D:
	if not FileAccess.file_exists(path): return null
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(path, st, GENERATE_TANGENTS if tangents else 0) != OK: return null
	var t0 := Time.get_ticks_usec()
	for gm in st.get_meshes():
		var im: ImporterMesh = gm.mesh
		if lods: stats.meshes += 1
		if im == null or "_COL_" in String(im.get_name()) or String(im.get_name()).ends_with("_TRI"): continue
		if lods and _faces(im) >= 600: im.generate_lods(25.0, 60.0, []); stats.lod_meshes += 1      # (tiny meshes: nothing to gain)
		CornerOrder.tidy(im)      # after the levels: what they keep hangs on the order they are made from
	stats.ms += (Time.get_ticks_usec() - t0) / 1000.0
	return doc.generate_scene(st) as Node3D

static func _faces(im: ImporterMesh) -> int:
	var n := 0
	for s in im.get_surface_count():
		var a: Array = im.get_surface_arrays(s)
		var idx = a[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null else a[Mesh.ARRAY_VERTEX].size()) / 3
	return n
