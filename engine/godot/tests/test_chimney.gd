extends SceneTree
## The First Cave's chimney is open: nothing of the rock's shadow or solid pieces lies across it. Reads the baked files a level names in "ledges" and sends 61 lines up the shaft ("chimney": foot, up; level metres,
## z up), inside 0.9 m of its middle. C10: from her start, open water leads to every door. On 24 Dec a coarse shadow piece lay over it like a lid: no sun on the sharks, and she could not have swum up. Run: godot --headless --path . --script res://tests/test_chimney.gd
func _initialize() -> void:
	var P: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/canyons/profile.json")); var L: Dictionary = P.ledges; var bad := 0
	var g := func(a: Array) -> Vector3: return Vector3(a[0], a[2], -a[1])
	var up: Vector3 = g.call(L.chimney.up).normalized(); var foot: Vector3 = g.call(L.chimney.foot); var e1 := up.cross(Vector3.RIGHT).normalized(); var e2 := up.cross(e1)
	var from := []; for i in 61: var r := 0.9 * sqrt(i / 60.0); var a := i * 2.39996; from.append(foot + up * 1.0 + e1 * r * cos(a) + e2 * r * sin(a))
	for k: String in ["_col", "_shade"]:
		var shut := {}; var names := {}
		for n: String in L.parts:
			var o: Resource = load(String(L.dir).path_join(n + k + ".res")); var F: PackedVector3Array = o.get_faces()
			for i in range(0, F.size(), 3):
				for j in from.size():
					if Geometry3D.segment_intersects_triangle(from[j], from[j] + up * 24.0, F[i], F[i + 1], F[i + 2]) != null: shut[j] = true; names[n] = true
		var ok := shut.size() <= 2; bad += int(not ok); print("C9 %s the chimney's %s: %d of %d lines blocked %s" % ["PASS" if ok else "FAIL", "way for her" if k == "_col" else "way for the sun", shut.size(), from.size(), names.keys()])
	# C10: from where she starts, open water leads to every door (a corridor 1.2 m wide)
	for d: Dictionary in P.get("doors", []):
		var a: Vector3 = g.call(P.spawn.at if P.has("spawn") else (JSON.parse_string(FileAccess.get_file_as_string(P.base)) as Dictionary).spawn.at); var b: Vector3 = g.call(d.at); var w := (b - a).normalized(); var s1 := w.cross(Vector3.UP).normalized(); var hit := {}
		for n: String in L.parts:
			var F: PackedVector3Array = (load(String(L.dir).path_join(n + "_col.res")) as Resource).get_faces()
			for i in range(0, F.size(), 3):
				for q: Vector3 in [Vector3.ZERO, s1 * 0.6, s1 * -0.6, Vector3.UP * 0.6, Vector3.UP * -0.6]:
					if Geometry3D.segment_intersects_triangle(a + q, b + q, F[i], F[i + 1], F[i + 2]) != null: hit[n] = true
		bad += int(not hit.is_empty()); print("C10 %s the way from the start to the door at %s: %s" % ["PASS" if hit.is_empty() else "FAIL", d.at, "open water" if hit.is_empty() else str(hit.keys())])
	quit(bad)
