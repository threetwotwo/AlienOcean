## Triangle census 0.1.0 (perf thread, 28 Nov 2026): what the test level draws, by node, at a station: source triangles (LOD 0,
## MultiMesh x instances), whether each casts shadows, its size, its distance from the eye and its visibility range. The renderer
## draws every shadow caster once per directional shadow split it touches, plus the depth pre-pass and the main pass, so the
## casters' total is the vertex work that "shadows" and "lagoon" cost on the Mac.
## The main view's frustum test is the box against Godot's frustum planes (outward normals), as the renderer culls.
## Run: godot --path . --script res://tools/perf_runner/tri_census.gd -- [--tp 1] [--out FILE.json]
extends SceneTree

var tp := 1
var out := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--tp" and i + 1 < a.size(): tp = int(a[i + 1])
		if a[i] == "--out" and i + 1 < a.size(): out = a[i + 1]
	var main = load("res://scenes/test_level.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main)

static func _mesh_tris(m: Mesh) -> int:
	if m == null: return 0
	var t := 0
	for s in m.get_surface_count():
		var arr := m.surface_get_arrays(s)
		var idx = arr[Mesh.ARRAY_INDEX]
		t += (idx.size() if idx != null and idx.size() > 0 else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t

func _run(main) -> void:
	var lvl = null
	while lvl == null or not lvl.ready_done:
		await process_frame
		if main.get_child_count() > 0: lvl = main.get_child(0)
	lvl.teleport(tp)
	for k in 30: await process_frame
	var eye: Vector3 = lvl.game.cam.global_position
	var planes: Array = lvl.game.cam.get_frustum()
	var rows := []
	var stack: Array = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(): stack.append(c)
		if not (n is GeometryInstance3D) or not (n as Node3D).is_visible_in_tree(): continue
		var g := n as GeometryInstance3D
		var tris := 0
		if g is MeshInstance3D: tris = _mesh_tris((g as MeshInstance3D).mesh)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			tris = _mesh_tris(mm.mesh) * (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count)
		if tris == 0: continue
		var bb := g.global_transform * g.get_aabb()
		var dist := maxf(0.0, (bb.get_center() - eye).length() - bb.size.length() * 0.5)
		var path := str(g.get_path()).replace("/root/", "")
		# in the main view's frustum (the box's corner nearest each plane's inside)
		var inview := true
		for pl in planes:
			var p := pl as Plane
			var c := bb.position + Vector3(bb.size.x if p.normal.x < 0.0 else 0.0, bb.size.y if p.normal.y < 0.0 else 0.0, bb.size.z if p.normal.z < 0.0 else 0.0)
			if p.distance_to(c) > 0.0: inview = false; break
		rows.append({"path": path, "tris": tris, "shadow": g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "in_view": inview,
			"size_m": snappedf(bb.size.length(), 0.1), "dist_m": snappedf(dist, 0.1), "vis_end": g.visibility_range_end,
			"lod_bias": g.lod_bias, "lods": (g as MeshInstance3D).mesh.get_meta("lods", -1) if g is MeshInstance3D and (g as MeshInstance3D).mesh else -1})
	rows.sort_custom(func(x, y): return x.tris > y.tris)
	var tot := 0; var sh := 0; var tv := 0
	var groups := {}
	for r in rows:
		tot += r.tris
		if r.in_view: tv += r.tris
		if r.shadow: sh += r.tris
		var parts: PackedStringArray = r.path.split("/")
		var key := "/".join(parts.slice(0, mini(parts.size() - 1, 5)))
		var gr: Dictionary = groups.get(key, {"tris": 0, "shadow_tris": 0, "n": 0})
		gr.tris += r.tris; gr.n += 1
		if r.shadow: gr.shadow_tris += r.tris
		groups[key] = gr
	print("CENSUS total %d tris in %d instances (%d tris in the main view's frustum); shadow casters %d tris" % [tot, rows.size(), tv, sh])
	var gk := groups.keys()
	gk.sort_custom(func(x, y): return groups[x].tris > groups[y].tris)
	for k in gk.slice(0, 25): print("GROUP %9d tris  shadow %9d  n %4d  %s" % [groups[k].tris, groups[k].shadow_tris, groups[k].n, k])
	for r in rows.slice(0, 30): print("NODE %9d tris  shadow %s  size %6.1f m  dist %6.1f m  vis_end %5.0f  %s" % [r.tris, "Y" if r.shadow else "n", r.size_m, r.dist_m, r.vis_end, r.path])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE); f.store_string(JSON.stringify({"eye": [eye.x, eye.y, eye.z], "rows": rows}, " ")); f.close()
	quit(0)
