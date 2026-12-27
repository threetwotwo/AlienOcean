## Harlequin shrimp test 0.1.0 (fish/harlequin_shrimp.gd, fish/shell_animal.gd).
## Pass checks (written first): 3 detail levels, <= 20,000 / 6,500 / 2,500 triangles, one surface, the same height within 4 %; what the finest skin of back, tail and claws shows is inside its solids within 3 mm;
## a round walked at half its top speed over a bumpy floor: a standing foot moves less than 0.01 mm, its drawn toe is within 1.5 mm of where it stands, never fewer than 3 of 6 feet on the floor, no foot more
## than 1 mm inside it; standing still, no foot steps; one tick costs under 0.4 ms (headless, this machine); two animals of one kind don't move as one.
## Run: godot --headless --path . --script res://tests/test_harlequin.gd     (-- --fault slide: the feet are dragged along, must FAIL)
extends SceneTree
const LIMIT := [20000, 6500, 2500]
var bad := 0
func _initialize() -> void: _run.call_deferred()
func _res(what: String, ok: bool, msg: String) -> void: bad += int(not ok); print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", what, msg])
func _floor(p: Vector3, _up: Vector3) -> Vector3: return Vector3(p.x, 0.004 * sin(p.x * 60.0) * cos(p.z * 47.0), p.z)
func _eye() -> Vector3: return Vector3(0, 0.5, 0)
func _new(n: int) -> HarlequinShrimp: var a := HarlequinShrimp.new(); root.add_child(a); a.dress("", n); a.ground = _floor; a.eye_at = _eye; return a

func _run() -> void:
	if not HarlequinShrimp.available(): _res("harlequin shrimp", false, "asset missing: tools/fetch_assets.py"); quit(1); return
	var slide := "slide" in OS.get_cmdline_user_args(); var a := _new(1); var b := _new(2); var tall := 0.0
	for i in 3:
		var m: Mesh = (a.skel.get_node("skin%d" % i) as MeshInstance3D).mesh; var tris: int = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size() / 3; var h := m.get_aabb().size.y; tall = h if i == 0 else tall
		_res("level %d" % i, tris <= LIMIT[i] and absf(h - tall) < 0.04 * tall and m.get_surface_count() == 1, "%d triangles, %.1f cm tall" % [tris, h * 100.0])
	a.pose(Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.0); await physics_frame; await physics_frame
	var arr := ((a.skel.get_node("skin0") as MeshInstance3D).mesh).surface_get_arrays(0); var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var J: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]; var per := J.size() / V.size()
	var sk: Skin = (a.skel.get_node("skin0") as MeshInstance3D).skin; var q := PhysicsShapeQueryParameters3D.new(); var ball := SphereShape3D.new(); ball.radius = 0.003; q.shape = ball; q.collision_mask = 2; var space := root.get_world_3d().direct_space_state; var seen := 0; var out := 0
	for i in range(0, V.size(), 11):
		var bn := sk.get_bind_name(J[i * per]); var bone: int = a.id[bn] if a.id.has(bn) else sk.get_bind_bone(J[i * per]); var nm := a.skel.get_bone_name(bone)
		if W[i * per] < 0.9 or not (nm in ["thorax", "a1", "a2", "a3", "a4", "clawc_l", "clawc_r"]): continue
		seen += 1; q.transform.origin = a.global_transform * a.skel.get_bone_global_pose(bone) * sk.get_bind_pose(J[i * per]) * V[i]; if space.intersect_shape(q, 1).is_empty(): out += 1
	_res("touched where seen", seen > 200 and out < 0.02 * seen, "%d of %d points further than 3 mm from its solids" % [out, seen])
	# the walk
	var v := a.top_speed() * 0.5; var r := 0.25; var slip := 0.0; var miss := 0.0; var least := 6; var into := 0.0; var steps := 0; var was := []; var up_ := []; var t0 := 0; var us := 0
	for i in 900:
		var w := i / 30.0 * v / r; var p := Vector3(cos(w) * r, 0, sin(w) * r); p = _floor(p, Vector3.UP); t0 = Time.get_ticks_usec(); a.pose(p, Vector3(-sin(w), 0, cos(w)), Vector3.UP, 1.0 / 30.0); us += Time.get_ticks_usec() - t0
		if slide: for l in a.legs: l.at += Vector3(0.0004, 0, 0)
		if i == 0: was = a.legs.map(func(l): return l.at); up_ = a.legs.map(func(l): return l.k < 1.0); continue
		var down := 0
		for j in a.legs.size():
			var l: Dictionary = a.legs[j]; var fl: bool = l.k < 1.0
			if fl and not up_[j]: steps += 1
			if not fl:
				down += 1
				if not up_[j]: slip = maxf(slip, (l.at as Vector3).distance_to(was[j]))
				var d: int = a.id[l.bones[3]]; var toe: Vector3 = a.global_transform * (a.skel.get_bone_global_pose(d) * (l.p[4] - l.p[3])); if i > 30: miss = maxf(miss, toe.distance_to(l.at))
			into = maxf(into, _floor(l.at, Vector3.UP).y - l.at.y); was[j] = l.at; up_[j] = fl
		if i > 30: least = mini(least, down)
	_res("feet stand still", slip < 1e-5 and into < 0.001, "%.3f mm slip, %.2f mm inside the floor, %d steps in 30 s at %.1f cm/s" % [slip * 1e3, into * 1e3, steps, v * 100.0])
	_res("legs reach their feet", miss < 0.0015, "%.2f mm at most" % (miss * 1e3)); _res("three on the floor", least >= 3, "%d at least" % least)
	_res("cost", us / 900.0 < 400.0, "%.2f ms a tick" % (us / 9e5))
	steps = 0; var p0 := a.global_position; var f0 := -a.global_basis.z; var same := 0.0; b.pose(p0, f0, Vector3.UP, 0.0)
	for i in 300:
		a.pose(p0, f0, Vector3.UP, 1.0 / 30.0); b.pose(p0, f0, Vector3.UP, 1.0 / 30.0); if i > 60: for l in a.legs: steps += int(l.k < 1.0)
		same = maxf(same, a.where("flap_l").distance_to(b.where("flap_l")))
	_res("stands when it stands", steps == 0, "%d ticks with a foot up" % steps); _res("no two alike", same > 0.0003, "%.1f mm apart" % (same * 1e3))
	print("%d failed" % bad); quit(int(bad > 0))
