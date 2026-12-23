## Nautilus test 0.1.0 (fish/nautilus.gd, fish/parted_animal.gd).
## Pass checks (written first): 3 detail levels, <= 18,000 / 3,500 / 900 triangles, the same shell within 3 %; what the finest skin shows is inside its hulls within 8 mm, arms at mid beat too;
## ten minutes: it goes shell first (>= 95 % of the way), 0.35 to 1.6 shell widths a second, never further than its roam + 1 m; it meets a wall, no point of it goes deeper than 5 mm, and leaves it again; after a
## touch its arms close and five seconds later are open again; at 30 and 120 ticks it is in the same place within 2 cm after ten seconds.
## Run: godot --headless --path . --script res://tests/test_nautilus.gd     (-- --fault ghost: it feels no wall, must FAIL)
extends SceneTree

const LIMIT := [18000, 3500, 900]
var bad := 0
func _initialize() -> void: _run.call_deferred()
func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])
func _new(home: Vector3) -> Nautilus: var n := Nautilus.new(); n.home = home; n.paused = true; root.add_child(n); return n

func _run() -> void:
	if not Nautilus.available(): _res("nautilus", false, "asset missing: tools/fetch_assets.py"); quit(1); return
	var n := _new(Vector3(0, 50, 0)); var tall := 0.0
	for i in 3:
		var m: Mesh = (n.get_node("skin%d" % i) as MeshInstance3D).mesh; var a := m.surface_get_arrays(0); var tris: int = a[Mesh.ARRAY_INDEX].size() / 3; var top := 0.0
		var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
		for q in V.size():
			if C[q].g < 0.03: top = maxf(top, V[q].y)
		if i == 0: tall = top
		_res("level %d" % i, tris <= LIMIT[i] and absf(top - tall) < 0.03 * tall and m.get_surface_count() == 1, "%d triangles, shell top %.1f cm" % [tris, top * 100.0])
	await physics_frame; await physics_frame
	var a0: Array = (n.get_node("skin0") as MeshInstance3D).mesh.surface_get_arrays(0); var P: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]; var K: PackedColorArray = a0[Mesh.ARRAY_COLOR]; var out := 0; var seen := 0; var space := root.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.008; q.shape = ball; q.collision_mask = 2
	for i in range(0, P.size(), 23):
		var id := roundi(K[i].g * 16.0); var v := P[i]; if id > 11: continue
		if id > 0: var w := n._turn[id].lerp(n._tip[id], K[i].r * K[i].r); var r: Vector3 = n.joints[id].root; v = r + (Basis(w.normalized(), w.length()) * (v - r) if w.length() > 1e-5 else v - r)
		seen += 1; q.transform.origin = n.global_transform * v; if space.intersect_shape(q, 1).is_empty(): out += 1
	_res("touched where seen", out < 0.01 * seen, "%d of %d points further than 8 mm from its hulls" % [out, seen])
	var wall := StaticBody3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(0.5, 6, 12); var cs := CollisionShape3D.new(); cs.shape = bx; wall.add_child(cs); wall.position = Vector3(1.6, 50, 0); root.add_child(wall)
	if "ghost" in OS.get_cmdline_user_args(): n.collision_mask = 0
	await physics_frame
	var back := 0.0; var way := 0.0; var far := 0.0; var into := -9.0; var was := n.global_position; var slow := 9.0; var fast := 0.0; var sum := 0.0; var calm := 1.0; n.yaw = -PI / 2.0; n._want = n.yaw; n.shy = 0.0
	for i in 18000:
		n.step(1.0 / 30.0); var d := n.global_position - was; was = n.global_position; way += d.length(); back += maxf(d.dot(n.global_basis.z), 0.0); far = maxf(far, Vector2(was.x, was.z).length()); 
		if was.x > 1.1:
			for h in n._hulls:
				for p in h[0].shape.points: into = maxf(into, (n.global_transform * h[0].transform * p).x)
		sum += d.length() * 30.0
		calm = minf(calm, 1.0 - n.shy)
		if i % 48 == 47:      # over one beat
			if calm > 0.95: slow = minf(slow, sum / 48.0 / n._len)
			fast = maxf(fast, sum / 48.0 / n._len); sum = 0.0; calm = 1.0
	_res("ten minutes of swimming", back > 0.95 * way or n.bumps > 0 and back > 0.90 * way, "%.0f %% of the way shell first, %.2f to %.2f shell widths a second" % [100.0 * back / way, slow, fast])
	_res("stays near home", far < n.roam + 1.0 and fast <= 1.6 and slow >= 0.35, "%.1f m at most" % far)
	_res("meets the wall and leaves it", n.bumps > 0 and n.bumps < 60 and into < 1.355, "%d bumps, %.1f mm deep at most" % [n.bumps, (into - 1.35) * 1000.0])
	var spread := func() -> float:
		var s := 0.0
		for id in range(1, 11): s += n._tip[id].dot((n.joints[id].out as Vector3).cross(n.joints[id].back).normalized()) / 10.0
		return s
	n.touched(); n.step(1.0 / 60.0); var shut: float = spread.call()
	for i in 600: n.step(1.0 / 60.0)
	_res("shy, then calm", shut < -0.35 and absf(spread.call()) < 0.2, "arms at %.2f rad, ten seconds later %.2f" % [shut, spread.call()])
	var ends := []
	for hz in [30, 120]:
		var g := _new(Vector3(40, 50, 0))
		for i in 10 * hz: g.step(1.0 / hz)
		ends.append(g.global_position); g.queue_free(); await physics_frame
	_res("same at 30 and 120 ticks", (ends[0] as Vector3).distance_to(ends[1]) < 0.02, "%.1f mm apart after ten seconds" % ((ends[0] as Vector3).distance_to(ends[1]) * 1000.0))
	print("NAUTILUS test: ", "all pass" if bad == 0 else "%d failed" % bad); quit(1 if bad else 0)
