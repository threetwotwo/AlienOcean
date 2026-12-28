## Runs each kind without a picture: script faults, hand misses, jumps, cost. godot --headless --path engine/godot -s res://tests/shell_ways_run.gd [-- KIND ...]
extends SceneTree
func _process(_d: float) -> bool:
	var kinds := OS.get_cmdline_user_args(); if kinds.is_empty(): kinds = PackedStringArray(ShellWays.file().kinds.keys())
	for kind in kinds: _one(kind)
	quit(); return true
func _one(kind: String) -> void:
	var a: ShellAnimal = load("res://fish/%s.gd" % kind).new(); root.add_child(a); a.dress("", 1); a.ground = func(p: Vector3, _u: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
	a.eye_at = func() -> Vector3: return a.global_position
	a.move_as(kind, 1, kind)
	var m = load("res://fish/shell_mind.gd").new(a, 1); m.start(Vector3.ZERO, Vector3.FORWARD); var dt := 1.0 / 30.0; var cost := 0; var worst := 0; var miss := {}; var hits := {}; var jump := {}; var was := {}; var step_v := {}; var seen := {}
	var every: Array = m.acts.keys(); var n := 0
	for i in range(int(120.0 / dt)):
		if m.t >= m.long - dt and m.flip_t < 0.0 and i > 200: m._next(every[n % every.size()]); n += 1
		var t0 := Time.get_ticks_usec(); m.step(dt); m.pose(dt); var c := Time.get_ticks_usec() - t0; if i > 30: cost += c; worst = maxi(worst, c)
		seen[m.act] = seen.get(m.act, 0) + 1
		for w in a.ways.limb:
			var L: ShellLimb = a.ways.limb[w]; if L.leg != null and not L.leg.get("lent", false): continue
			if L.there:
				var key: String = "%s:%s" % [w.trim_suffix("_l").trim_suffix("_r"), "+".join(a.ways.todo.keys())]; if not hits.has(key): hits[key] = []
				hits[key].append(L.end.distance_to(L.aim) / a.unit)
		for bn in a.id:
			var q := a.skel.get_bone_global_pose(a.id[bn]).origin; var v: float = q.distance_to(was.get(bn, q)) / a.unit / dt; was[bn] = q
			if i > 30 and m.flip_t < 0.0 and v > step_v.get(bn, [0.0])[0]: step_v[bn] = [v, m.act, i]
	print("== %s  bl %.3f unit %.3f  mean %d us worst %d us  limbs %s" % [kind, m.bl, a.unit, cost / int(120.0 / dt - 30), worst, ",".join(a.ways.limb.keys())]); print("   acts ", seen)
	for h in hits: var q: Array = hits[h]; q.sort(); print("   hand %-26s n %4d  median %.3f u  90%% %.3f u" % [h, q.size(), q[q.size() / 2], q[int(q.size() * 0.9)]])
	var top := step_v.keys(); top.sort_custom(func(x, y): return step_v[x][0] > step_v[y][0]); print("   fastest (units/s): ", top.slice(0, 7).map(func(x): return "%s %.0f %s@%d" % [x, step_v[x][0], step_v[x][1], step_v[x][2]])); a.free()
