## The crust with which corals run out over their rock (look/crust.gdshaderinc, tools/rock_cast/crust_map.py): is its picture that of the trees that stand there now? Who grows a tree anew and forgets the picture gets a crust lying beside the root.
## About 20 s. godot --headless --path . --script res://tests/test_crust.gd [-- <level's record>, ...]
extends SceneTree

const TALL := 0.10      # m: how far the line runs above and below the height that the picture gives (look/crust.gdshaderinc CRUST_TALL)
const NEAR := 0.15      # m: a place on the line and the nearest skin
var bad := 0

func check(what: String, ok: bool, say: String) -> void: print("PASS " if ok else "FAIL ", what, ": ", say); bad += int(not ok)

func _initialize() -> void:
	var all := OS.get_cmdline_user_args(); if all.is_empty(): all = PackedStringArray(["res://sandboxes/coral_trees/profile.json"])
	for f in all:
		var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(f)); var q: Dictionary = rec.get("ledges", {}).get("crust", {}); if q.is_empty(): check("C1 " + f, false, "no crust in its ledges"); continue
		var c := Image.load_from_file(q.map + "_c.png"); var y := Image.load_from_file(q.map + "_y.png")
		check("C1 its two pictures fit each other and the record", c != null and y != null and c.get_size() == y.get_size() and absf(q.size[0] / c.get_width() - q.size[1] / c.get_height()) < 1e-3, "%s, a texel is %.3f m" % [c.get_size(), q.size[0] / c.get_width()])
		var skin := {}      # cell of NEAR -> the skin's points in it, level metres
		for t: Array in rec.forest.trees:
			var parts := String(rec.forest.dir).path_join(t[0]) + "_parts.res"; if not ResourceLoader.exists(parts): continue
			var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t[3]))).scaled(Vector3.ONE * float(t[2])), Vector3(t[1][0], t[1][2], -t[1][1]))
			for m: Mesh in load(parts).get_meta("parts"):
				for v: Vector3 in m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					var p := xf * v; if p.y > q.y[1] + 0.3: continue
					var k := Vector2i(floori(p.x / NEAR), floori(p.z / NEAR)); if not skin.has(k): skin[k] = []
					skin[k].append(p)
		check("C2 the crust begins at the roots", _beside(q, c, y, skin, 0.0) < 0.03, "%.1f %% of the line lies more than %d cm from any skin (limit 3)" % [100.0 * _beside(q, c, y, skin, 0.0), NEAR * 100])
		check("C3 half a metre beside, it is noticed", _beside(q, c, y, skin, 0.5) > 0.2, "%.0f %% (planted fault, at least 20)" % [100.0 * _beside(q, c, y, skin, 0.5)])
		var stone := {}; var lies := Transform3D(Basis(Vector3.UP, deg_to_rad(float(rec.ledges.get("from", [0, 0, 0])[2]))), Vector3(float(rec.ledges.get("from", [0, 0, 0])[0]), 0.0, -float(rec.ledges.get("from", [0, 0, 0])[1]))); var box := AABB(Vector3(q.at[0], q.y[0], -q.at[1]), Vector3(q.size[0], q.y[1] - q.y[0], q.size[1])).grow(0.3)      # cell of NEAR -> the stone's points in it and how flat each lies
		for part: String in rec.ledges.parts:
			var file := String(rec.ledges.dir).path_join(part) + ".res"; if not ResourceLoader.exists(file): continue
			var m: Mesh = load(file); if not (lies * m.get_aabb()).intersects(box): continue
			for k in m.get_surface_count():
				var ar := m.surface_get_arrays(k); var V: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
				for j in V.size():
					var p := lies * V[j]; if not box.has_point(p): continue
					var at := Vector2i(floori(p.x / NEAR), floori(p.z / NEAR)); if not stone.has(at): stone[at] = []
					stone[at].append(Vector4(p.x, p.y, p.z, N[j].y))
		var wall := _on_walls(q, c, y, stone); check("C4 no crust on a wall", wall.x < 0.02, "%.1f %% of the picture's crust lies where the stone as a whole is steeper than 65 degrees (limit 2; a picture made with the walls left in, whose loose flakes hung there on 28 Dec, has 6.8), %d places asked" % [100.0 * wall.x, int(wall.y)])
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func _beside(q: Dictionary, c: Image, y: Image, skin: Dictionary, off: float) -> float:
	var n := 0; var far := 0; var r := RandomNumberGenerator.new(); r.seed = 5
	while n < 3000:
		var i := r.randi_range(0, c.get_width() - 1); var j := r.randi_range(0, c.get_height() - 1); if absf(q.reach - c.get_pixel(i, j).a * (q.reach + 0.10)) > 0.03: continue      # (0.10: crust_map.py IN)
		n += 1; var p := Vector2(q.at[0] + (i + 0.5) * q.size[0] / c.get_width() + off, -q.at[1] + (j + 0.5) * q.size[1] / c.get_height()); var h := y.get_pixel(i, j); var lo := lerpf(q.y[0], q.y[1], h.r) - TALL - NEAR; var hi := lo + 2.0 * (TALL + NEAR); var ok := false
		for a in range(-1, 2):
			for b in range(-1, 2):
				for s: Vector3 in skin.get(Vector2i(floori(p.x / NEAR) + a, floori(p.y / NEAR) + b), []):
					if s.y > lo and s.y < hi and p.distance_to(Vector2(s.x, s.z)) < NEAR: ok = true; break
		far += int(not ok)
	return far / float(n)

func _on_walls(q: Dictionary, c: Image, y: Image, stone: Dictionary) -> Vector2:
	var n := 0; var steep := 0; var r := RandomNumberGenerator.new(); r.seed = 7
	for _k in 60000:
		var i := r.randi_range(0, c.get_width() - 1); var j := r.randi_range(0, c.get_height() - 1); var e: float = q.reach - c.get_pixel(i, j).a * (q.reach + 0.10); if e < 0.0 or e > 0.05: continue
		var p := Vector2(q.at[0] + (i + 0.5) * q.size[0] / c.get_width(), -q.at[1] + (j + 0.5) * q.size[1] / c.get_height()); var h := y.get_pixel(i, j); var lo := lerpf(q.y[0], q.y[1], h.r) - NEAR; var hi := lo + 2.0 * NEAR; var w := 0.0; var up := 0.0
		for a in range(-1, 2):
			for b in range(-1, 2):
				for s: Vector4 in stone.get(Vector2i(floori(p.x / NEAR) + a, floori(p.y / NEAR) + b), []):
					if s.y > lo and s.y < hi: var g := exp(-p.distance_squared_to(Vector2(s.x, s.z)) / 0.0225); w += g; up += g * s.w
		if w > 0.0: n += 1; steep += int(up / w < 0.42)
	return Vector2(steep / maxf(n, 1.0), n)
