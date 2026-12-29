extends SceneTree
## The First Cave's chimney is open: nothing of the rock's shadow or solid pieces lies across it. Reads the baked files a level names in "ledges" and sends 61 lines up the shaft ("chimney": foot, up; level metres,
## z up), inside 0.9 m of its middle. C10: from her start, open water leads to every door. On 24 Dec a coarse shadow piece lay over it like a lid: no sun on the sharks, and she could not have swum up. Run: godot --headless --path . --script res://tests/test_chimney.gd
func _initialize() -> void:
	var P: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/canyons/profile.json")); var L: Dictionary = P.ledges; var bad := 0
	var g := func(a: Array) -> Vector3: return Vector3(a[0], a[2], -a[1])
	var up: Vector3 = g.call(L.chimney.up).normalized(); var foot: Vector3 = g.call(L.chimney.foot); var e1 := up.cross(Vector3.RIGHT).normalized(); var e2 := up.cross(e1)
	var from := []; for i in 61: var r := 0.9 * sqrt(i / 60.0); var a := i * 2.39996; from.append(foot + up * 1.0 + e1 * r * cos(a) + e2 * r * sin(a))
	var rocks := _rocks(P)      # the reusable rocks of a level's parts ("beside") stand in the way of both, her and the sun
	for k: String in ["_col", "_shade"]:
		var shut := {}; var names := {}
		for n: String in L.parts:
			var o: Resource = load(String(L.dir).path_join(n + k + ".res")); var F: PackedVector3Array = o.get_faces()
			for i in range(0, F.size(), 3):
				for j in from.size():
					if Geometry3D.segment_intersects_triangle(from[j], from[j] + up * 24.0, F[i], F[i + 1], F[i + 2]) != null: shut[j] = true; names[n] = true
		for q: Array in rocks:
			for j in from.size():
				if not (q[1] as AABB).intersects_segment(from[j], from[j] + up * 24.0): continue
				var F: PackedVector3Array = q[2]
				for i in range(0, F.size(), 3): if Geometry3D.segment_intersects_triangle(from[j], from[j] + up * 24.0, F[i], F[i + 1], F[i + 2]) != null: shut[j] = true; names[q[0]] = true; break
		var ok := shut.size() <= 2; bad += int(not ok); print("C9 %s the chimney's %s: %d of %d lines blocked %s" % ["PASS" if ok else "FAIL", "way for her" if k == "_col" else "way for the sun", shut.size(), from.size(), names.keys()])
	# C10: from where she starts, open water leads to every door (a corridor 1.2 m wide)
	for d: Dictionary in P.get("doors", []):
		var a: Vector3 = g.call(P.spawn.at if P.has("spawn") else (JSON.parse_string(FileAccess.get_file_as_string(P.base)) as Dictionary).spawn.at); var b: Vector3 = g.call(d.at); var w := (b - a).normalized(); var s1 := w.cross(Vector3.UP).normalized(); var hit := {}
		for n: String in L.parts:
			var F: PackedVector3Array = (load(String(L.dir).path_join(n + "_col.res")) as Resource).get_faces()
			for i in range(0, F.size(), 3):
				for q: Vector3 in [Vector3.ZERO, s1 * 0.6, s1 * -0.6, Vector3.UP * 0.6, Vector3.UP * -0.6]:
					if Geometry3D.segment_intersects_triangle(a + q, b + q, F[i], F[i + 1], F[i + 2]) != null: hit[n] = true
		for q: Array in rocks:
			if not (q[1] as AABB).grow(0.6).intersects_segment(a, b): continue
			var F: PackedVector3Array = q[2]
			for i in range(0, F.size(), 3): for o: Vector3 in [Vector3.ZERO, s1 * 0.6, s1 * -0.6, Vector3.UP * 0.6, Vector3.UP * -0.6]: if Geometry3D.segment_intersects_triangle(a + o, b + o, F[i], F[i + 1], F[i + 2]) != null: hit[q[0]] = true
		bad += int(not hit.is_empty()); print("C10 %s the way from the start to the door at %s: %s" % ["PASS" if hit.is_empty() else "FAIL", d.at, "open water" if hit.is_empty() else str(hit.keys())])
	quit(bad)

## [[name, box, faces], ...] of the big and small stones of "beside", in level metres
func _rocks(P: Dictionary) -> Array:
	var out := []; var kept := {}; var X := preload("res://adapters/godot/scene_place.gd")
	for file: String in P.get("beside", []):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/canyons".path_join(file).simplify_path()))
		var all := []; for s: Dictionary in d.stones: all.append([s.piece, s.at])
		for r: Dictionary in d.get("rubble", []): for at: Array in r.at: all.append([r.piece, at])
		for s: Array in all:
			if not kept.has(s[0]):
				var F := PackedVector3Array(); var n: Node = (load("res://assets/world/lagoon_keyframe/style_nemo/%s.glb" % s[0]) as PackedScene).instantiate()
				for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): F.append_array(m.transform * m.mesh.get_faces())
				n.free(); kept[s[0]] = F
			var T: Transform3D = X._xf(s[1], 0.0); var G: PackedVector3Array = T * (kept[s[0]] as PackedVector3Array); var box := AABB(G[0], Vector3.ZERO); for v in G: box = box.expand(v)
			out.append([s[0], box, G])
	return out
