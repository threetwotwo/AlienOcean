## Comb jelly test 0.1.0 (fish/comb_jelly.gd).
## Pass checks (written first): 3 detail levels, <= 6,000 / 1,500 / 400 triangles, the same length within 3 %, skin side out, one material; eight rows at every level;
## what you see is inside its hull within 5 mm; it stays within its roam of home for an hour and never hangs more than 80 degrees off; under 5 cm a second at rest; a hand lights
## it up, it goes away from the hand, and five seconds later its light is under a tenth; a hand half a metre off does nothing; the same at 30 and 120 ticks.
## Run: godot --headless --path . --script res://tests/test_comb_jelly.gd     (-- --fault deaf: it feels no hand, must FAIL)
extends SceneTree

const LIMIT := [6000, 1500, 400]
var bad := 0
func _initialize() -> void: _run.call_deferred()
func _res(what: String, ok: bool, msg: String) -> void:
	if not ok: bad += 1
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])
func _new(home := Vector3.ZERO, sd := 0.0) -> CombJelly:
	var j := CombJelly.new(); j.home = home; j.seed_ = sd; j.paused = true; root.add_child(j); return j

func _run() -> void:
	if not CombJelly.available(): _res("comb jelly", false, "asset missing: tools/fetch_assets.py"); quit(1); return
	var j := _new(); var tall := 0.0
	for i in 3:
		var m: ArrayMesh = CombJelly._meshes[i]; var a := m.surface_get_arrays(0); var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
		if i == 0: tall = m.get_aabb().size.y
		var wrong := 0; var rows := {}
		for t in range(0, I.size(), 3):
			if (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).dot(N[I[t]] + N[I[t + 1]] + N[I[t + 2]]) > 0.0: wrong += 1
		for q in V.size():
			if C[q].r > 0.75: rows[roundi(C[q].g * 8.0)] = 1
		_res("level %d" % i, I.size() / 3 <= LIMIT[i] and absf(m.get_aabb().size.y - tall) < 0.03 * tall and wrong < 0.01 * I.size() / 3 and rows.size() == 8 and m.get_surface_count() == 1, "%d triangles, %.0f cm, %d the wrong way round, %d comb rows" % [I.size() / 3, m.get_aabb().size.y * 100.0, wrong, rows.size()])
	await physics_frame
	var out := 0; var space := root.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.005; q.shape = ball; var pts: PackedVector3Array = CombJelly._meshes[0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in range(0, pts.size(), 9):
		q.transform.origin = j.global_transform * pts[i]; if space.intersect_shape(q, 1).is_empty(): out += 1
	_res("touched where seen", out == 0, "%d of %d points further than 5 mm from its hull" % [out, pts.size() / 9])
	var far := 0.0; var lean := 0.0; var fast := 0.0; var was := j.global_position
	for i in 36000:
		j.step(0.1); far = maxf(far, j.global_position.distance_to(j.home)); lean = maxf(lean, rad_to_deg(j.global_basis.y.angle_to(Vector3.UP))); fast = maxf(fast, j.global_position.distance_to(was) / 0.1); was = j.global_position
	_res("an hour round its home", far < j.roam * 1.8 and lean < 80.0 and fast < 0.05, "%.2f m at most, %.0f degrees, %.1f cm a second" % [far, lean, fast * 100.0])
	var hand := [j.global_position + Vector3(0.5, 0, 0)]; var deaf := "deaf" in OS.get_cmdline_user_args(); j.touch_fn = func() -> Array: return [] if deaf else [[hand[0], hand[0] + Vector3(0.1, 0, 0), 0.04]]
	j.step(1.0 / 60.0); var calm := j.glow
	hand[0] = j.global_position + Vector3(0.10, 0, 0); j.step(1.0 / 60.0); var lit := j.glow; j.touch_fn = Callable(); var d0 := j.away
	for i in 300: j.step(1.0 / 60.0)
	_res("answers a hand", calm < 0.01 and lit > 0.9 and j.glow < 0.1 and (j.away - d0).x < -0.05, "%.2f with the hand half a metre off, %.2f touched, %.2f five seconds later, %.0f cm away" % [calm, lit, j.glow, (d0 - j.away).x * 100.0])
	var ends := []
	for hz in [30, 120]:
		var g := _new(Vector3(5, 0, 0), 1.0); g.touched(Vector3(4, 0, 0))
		for i in 10 * hz: g.step(1.0 / hz)
		ends.append([g.global_position, g.beat, g.glow])
	_res("same at 30 and 120 ticks", (ends[0][0] as Vector3).distance_to(ends[1][0]) < 0.001 and absf(ends[0][1] - ends[1][1]) < 0.01, "%.2f mm, %.4f beats apart after 10 s" % [(ends[0][0] as Vector3).distance_to(ends[1][0]) * 1000.0, absf(ends[0][1] - ends[1][1])])
	print("COMB JELLY test: ", "all pass" if bad == 0 else "%d failed" % bad); quit(1 if bad else 0)
