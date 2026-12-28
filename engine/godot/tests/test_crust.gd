## The crust with which corals run out over their rock (look/crust.gdshaderinc, tools/rock_cast/crust_map.py): is its picture that of the trees that stand there now? Who grows a tree anew and forgets the picture gets a crust lying beside the root.
## About 20 s. godot --headless --path . --script res://tests/test_crust.gd [-- <level's record>, ...]
extends SceneTree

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
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(int(bad > 0))

func _beside(q: Dictionary, c: Image, y: Image, skin: Dictionary, off: float) -> float:
	var n := 0; var far := 0; var r := RandomNumberGenerator.new(); r.seed = 5
	while n < 3000:
		var i := r.randi_range(0, c.get_width() - 1); var j := r.randi_range(0, c.get_height() - 1); if absf(q.reach - c.get_pixel(i, j).a * (q.reach + 0.10)) > 0.03: continue      # (0.10: crust_map.py IN)
		n += 1; var p := Vector2(q.at[0] + (i + 0.5) * q.size[0] / c.get_width() + off, -q.at[1] + (j + 0.5) * q.size[1] / c.get_height()); var h := y.get_pixel(i, j); var lo := lerpf(q.y[0], q.y[1], h.r) - NEAR; var hi := lerpf(q.y[0], q.y[1], h.g) + NEAR; var ok := false
		for a in range(-1, 2):
			for b in range(-1, 2):
				for s: Vector3 in skin.get(Vector2i(floori(p.x / NEAR) + a, floori(p.y / NEAR) + b), []):
					if s.y > lo and s.y < hi and p.distance_to(Vector2(s.x, s.z)) < NEAR: ok = true; break
		far += int(not ok)
	return far / float(n)
