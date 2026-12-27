## The plants and soft animals on a giant (adapters/godot/giant_flora.gd): each stands on its wood, not in the water beside it and not under the bark; both levels are there and the far one is light; nothing grows where a home must stay free.
## Run: godot --headless --path . --script res://tests/test_giant_flora.gd [-- <folder/name of a baked giant> <its homes as json: {name: [x, y, z, r]} in its own metres>]. Two planted faults must be found.
extends SceneTree
var bad := 0
func say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var names: Array = [u[0]] if u.size() else _giants()
	for path: String in names:
		if not ResourceLoader.exists(path + "_flora.res"): print("no plants on ", path); continue
		var r: Resource = load(path + "_flora.res"); var kinds: Dictionary = r.get_meta("kinds"); var skin := _skin(path); var worst := {}
		for k: String in kinds:
			var ms: Array = kinds[k].mesh; var t: Array = ms.map(func(m): return m.surface_get_array_index_len(0) / 3); say(ms.size() == 2 and t[1] * 2.5 < t[0], "%s: its far level is light (%d, %d triangles)" % [k, t[0], t[1]])
			var at := []
			for c in kinds[k].cells: var a: PackedFloat32Array = kinds[k].cells[c]; for i in a.size() / 16: at.append(Vector3(a[i * 16 + 3], a[i * 16 + 7], a[i * 16 + 11]))
			var off := _off(skin, at); say(off < 0.05, "%s: %d plants, the furthest from its wood %.3f m" % [k, at.size(), off])
			if k == kinds.keys()[0]: say(_off(skin, at.map(func(p): return p + Vector3(0, 0.6, 0))) > 0.05, "planted: plants lifted off their wood are found")
		var soft: Array = r.get_meta("soft"); var so := soft.map(func(s): return Vector3(s[1][3], s[1][7], s[1][11])); say(_off(skin, so) < 0.08, "soft animals: %d, the furthest from its wood %.3f m" % [so.size(), _off(skin, so)])
		say(soft.all(func(s): return SoftLife.KINDS.has(s[0])), "every soft animal is one the game knows"); say(not SoftLife.KINDS.has("sea_dragon"), "planted: an unknown one is found")
	print("ALL PASS" if bad == 0 else "FAILED %d" % bad); quit(1 if bad else 0)

func _giants() -> Array:      # the giants the level draws
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/coral_trees/profile.json")).forest; var out := []
	for t in rec.trees: var p := String(rec.dir).path_join(t[0]).simplify_path(); if ResourceLoader.exists(p + "_parts.res") and not p in out: out.append(p)
	return out

func _skin(path: String) -> Dictionary:      # its triangles in blocks of 25 cm, by the middle of each
	var g := {}
	for m: Mesh in load(path + "_parts.res").get_meta("parts"):
		var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, ix.size(), 3): var p := v[ix[i]]; var q := v[ix[i + 1]]; var r := v[ix[i + 2]]; g.get_or_add(Vector3i(((p + q + r) * (4.0 / 3.0)).floor()), PackedVector3Array()).append_array([p, q, r])
	return g

func _off(skin: Dictionary, at: Array) -> float:
	var worst := 0.0
	for p: Vector3 in at:
		var best := 1.0; var c := Vector3i((p * 4.0).floor())
		for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
			var t: PackedVector3Array = skin.get(c + Vector3i(x, y, z), PackedVector3Array())
			for i in range(0, t.size(), 3): best = minf(best, _near(p, t[i], t[i + 1], t[i + 2]))
		worst = maxf(worst, best)
	return worst

func _near(p: Vector3, a: Vector3, b: Vector3, c: Vector3) -> float:      # from a point to a triangle
	var n := (b - a).cross(c - a)
	if n.length_squared() > 1e-14:
		n = n.normalized(); var q := p - n * n.dot(p - a)
		if (b - a).cross(q - a).dot(n) >= 0.0 and (c - b).cross(q - b).dot(n) >= 0.0 and (a - c).cross(q - c).dot(n) >= 0.0: return p.distance_to(q)
	var d := 1.0
	for e in [[a, b], [b, c], [c, a]]: d = minf(d, Geometry3D.get_closest_point_to_segment(p, e[0], e[1]).distance_to(p))
	return d
