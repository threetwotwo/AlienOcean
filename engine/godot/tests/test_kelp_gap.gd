## Kelp gap test (thread "Grow a forest of kelp", 2 Jan 2027): she swims through the maze's wall at the good short cut. Her way stays open behind her for a moment, then closes, by the leaves' own drag.
## G1 2 s after she is out under 40 % of the leaf that hung there is back   G2 8 s after, over 60 %   G3 no tip jumps meanwhile (under 14 cm a picture at 30 a second, as P4 of test_kelp_leaf.gd)
## xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_kelp_gap.gd
extends SceneTree
const Rope := preload("res://adapters/godot/kelp_rope.gd")
const Leaf := preload("res://adapters/godot/kelp_leaf.gd")
const Forest := preload("res://adapters/godot/kelp_forest.gd")
const SURF := 4.0
func _say(s: String, good: bool) -> bool: print("PASS " if good else "FAIL ", s); return good
func _initialize() -> void:
	var x := _swim(); var ok := true; print("PASS (told) leaf on her way, share of what hung there before, 0, 2, 4 .. 8 s after: ", x.full)
	ok = _say("G1 2 s after: %.2f" % x.full[1], x.full[1] < 0.4) and ok
	ok = _say("G2 8 s after: %.2f" % x.full[4], x.full[4] > 0.6) and ok
	ok = _say("G3 biggest step of a tip a picture %.3f m" % x.jump, x.jump > 0.001 and x.jump < 0.14) and ok
	print("KELP GAP ", "ALL PASS" if ok else "FAIL"); quit(0 if ok else 1)
func _swim() -> Dictionary:
	var rd := RenderingServer.create_local_rendering_device(); var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/kelp_maze/kelp.json")); var st := PackedFloat32Array(); var mid := Vector3(1.3, -14.0 + SURF, 3.5)
	for p in file.plants: if Vector2(p.at[0] - 1.3, p.at[1] + 3.5).length() < 3.2: for s in p.stems: st.append_array([p.at[0] + s[0], p.at[2] + SURF, -(p.at[1] + s[1]), s[2], s[6], s[3], 1.0, 0.03, s[0] * 0.5, -s[1] * 0.5, s[4] * Forest.leaf_of(file).x, s[5]])
	var r := Rope.new(); r.build(rd, st); var flow := LagoonCurrent.new(); flow.depth = 17.6; var w := {"waves": flow.comps, "surf": SURF, "depth": 17.6, "current": Vector2(file.current[0], -file.current[1]), "bed": file.bed, "eddy": file.eddy}; var none := PackedVector4Array(); var no := Vector4(0, -1e6, 0, 0)
	r.step(0.1, 26.0, w, none, no, 260); var lv := Leaf.new(); r.leaves = lv; lv.build(r); r.eye = Vector4(mid.x, mid.y, mid.z, 5.0); var t := 26.0; var dt := 1.0 / 30.0; var before := 0.0
	for i in 120: t += dt; r.step(dt, t, w); if i >= 30 and i % 15 == 0: before += _on_way(lv.read(), mid) / 6.0
	var q0 := mid + Vector3(0, 0, 2.4); var full := []; var jump := 0.0; var prev := {}; var n := int(4.8 / 0.5 / dt)
	for f in n + int(8.1 / dt):
		t += dt; var q := mid + Vector3(0, 0, 2.4 - 0.5 * f * dt); var rows := PackedVector4Array(); if f < n: rows = PackedVector4Array([Vector4(q.x, q.y, q.z - 0.3, 0.16), Vector4(q.x, q.y, q.z + 0.4, 0.14), Vector4(q0.x, q0.y, q0.z - 0.3, 0), Vector4(q0.x, q0.y, q0.z + 0.4, 0)]); q0 = q
		r.step(dt, t, w, rows, Vector4(q.x, q.y, q.z, 0.8) if f < n else no)
		if f >= n:
			var a := lv.read()
			for z in a:
				if z[4] <= 0.05: continue
				var k := [z[0], z[1]]; var tip: Vector3 = z[2][5]
				if prev.has(k): jump = maxf(jump, tip.distance_to(prev[k]))
				prev[k] = tip
			if (f - n) % int(2.0 / dt + 0.5) == 0: full.append(snappedf(_on_way(a, mid) / before, 0.01))
	r.leaves = null; return {"full": full, "jump": jump}
## metres of leaf within 0.35 m of her way
static func _on_way(a: Array, mid: Vector3) -> float:
	var m := 0.0
	for z in a:
		if z[4] <= 0.05: continue
		for i in 5:
			var p: Vector3 = (z[2][i] + z[2][i + 1]) * 0.5; if absf(p.z - mid.z) < 1.4 and Vector2(p.x - mid.x, p.y - mid.y).length() < 0.35: m += z[2][i].distance_to(z[2][i + 1])
	return m
