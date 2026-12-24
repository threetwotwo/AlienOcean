## What the game keeps instead of working it out again gives the same answers (24 Dec 2026, thread "Audit the Unreal to Godot move"):
##   K1 the fish's poses shared over the processor's cores are those of one core, number for number, over 300 frames
##   K2 a fish out of the picture runs its head every fourth frame, for all four at once: its breath and its fins are where they would be
##   K3 the water's current does not depend on what was asked before (rows, eddies and noise cells are kept)
##   K4 a kept question to the world: a new mask, a new exception, a filter that asks something itself
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_kept_work.gd [-- --fault]      (--fault: a hidden fish's time is lost: K2 must fail)
extends SceneTree

const HeadMotion := preload("res://fish/head_motion.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
var fails := 0

func check(id: String, ok: bool, what: String) -> void:
	print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); fails += int(not ok)

func _initialize() -> void: _go.call_deferred()

func _go() -> void:
	await _poses(); _heads("--fault" in OS.get_cmdline_user_args()); _current(); await _questions()
	quit(1 if fails > 0 else 0)

func _poses() -> void:
	var cam := Camera3D.new(); root.add_child(cam); var two: Array[FishSchool] = []
	for shared in [false, true]:
		var s := FishSchool.new(); s.species_id = "trevally"; s.count = 200; s.home = Vector3(0, 2, 0); s.threaded = false; s.process_mode = Node.PROCESS_MODE_DISABLED
		s.lod_px = Vector2(10, 6); s.near_px = 30.0; root.add_child(s); two.append(s)      # (the headless window is small: so every level is drawn)
	await process_frame
	var off := 0; var levels := {}
	for n in 300:
		var a := n * 0.02; cam.look_at_from_position(Vector3(4.0 * cos(a), 2.2, 4.0 * sin(a)), Vector3(1.5, 2, 0))
		for k in 2:
			var s := two[k]; s.actors = [{"pos": cam.global_position, "vel": Vector3(-3, 0, 0) if n > 200 else Vector3.ZERO, "radius": 0.3, "kind": "player"}]
			s.advance(1.0 / 60.0, false); s.threaded = k == 1; s.draw_now(0.004, 1.0 / 60.0); s.threaded = false
		var o := two[0]; var q := two[1]
		for i in 200:
			levels[o._want[i]] = true
			if o._want[i] != q._want[i] or o._shown[i] != q._shown[i] or (o._want[i] >= 0 and (o._xf[i] != q._xf[i] or o._cd[i] != q._cd[i])) or o._bank[i] != q._bank[i]: off += 1
	check("K1", off == 0 and levels.size() >= 5, "%d of 60000 poses differ; levels drawn: %d" % [off, levels.size()])
	for s in two: s.queue_free()
	cam.queue_free()

func _heads(fault: bool) -> void:
	var ex := {"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {}}}; var n := 40
	var a := HeadMotion.new(ex, n); var b := HeadMotion.new(ex, n); a.hold_acts(); b.hold_acts(); b.sharp.resize(n); a.close.resize(n); b.close.resize(n); var fear := PackedFloat64Array(); fear.resize(n)
	for i in n: b.sharp[i] = i % 3      # out of the picture, small, near
	var worst := 0.0; var most := 0.0
	for f in 401:
		if f == 200: fear.fill(1.0)
		if f == 230: fear.fill(0.0)
		a.advance(1.0 / 60.0, fear); b.advance(1.0 / 60.0, fear)
		if fault: b._owed.fill(Vector2.ZERO)
		for i in n:
			var late: float = b._owed[i].x; var d := absf(wrapf(a._br[i] - b._br[i] - late * b.breath_hz * b._rate[i], -0.5, 0.5)); worst = maxf(worst, d)
			if b.sharp[i] > 0 or (b._owed[i].y == 0.0 and (f > 45 and f < 200 or f > 275)): most = maxf(most, absf(a._fold[i].r - b._fold[i].r))      # (a hidden one hears of a fright up to 3 frames late)
	check("K2", worst < 1e-3 and most < 0.01, "breath off by %.6f of one breath, fins by %.6f of a fold" % [worst, most])

func _current() -> void:
	var used := LagoonWaterField.new(); var r := RandomNumberGenerator.new(); r.seed = 5; var worst := 0.0
	for i in 60:
		used.set_clock(9.0 + i * 0.05); var t := i * 7.3
		for k in 5: used.current(Vector3(r.randf_range(-20, 20), r.randf_range(0, 2.3), r.randf_range(-20, 20)), t)
		var p := Vector3(r.randf_range(-20, 20), r.randf_range(0, 2.3), r.randf_range(-20, 20)); var fresh := LagoonWaterField.new(); LagoonCurrent._cells.clear(); fresh.set_clock(9.0 + i * 0.05)
		worst = maxf(worst, used.current(p, t).distance_to(fresh.current(p, t)))
	check("K3", worst < 1e-6, "the current, asked before or not: %.9f m/s apart" % worst)

func _questions() -> void:
	var bodies: Array[StaticBody3D] = []
	for k in 2:
		var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(10, 1, 10); c.shape = x; b.add_child(c); b.position.y = -2.0 * k; b.collision_layer = 1 << k; root.add_child(b); bodies.append(b)
	await physics_frame; await physics_frame
	var q := WorldQuery.new(root.get_world_3d(), 1); q.top = 3.0
	var ok := is_equal_approx(q.floor_height(0, 0), 0.5)
	q.mask = 2; ok = ok and is_equal_approx(q.floor_height(0, 0), -1.5); q.mask = 3; ok = ok and is_equal_approx(q.floor_height(0, 0), 0.5)
	q.exclude.append(bodies[0].get_rid()); ok = ok and is_equal_approx(q.floor_height(0, 0), -1.5) and q.nearest_surface(Vector3(0, 0.6, 0), 0.3).is_empty()
	q.exclude.clear(); ok = ok and is_equal_approx(q.nearest_surface(Vector3(0, 0.6, 0), 0.3).get("dist", 0.0), 0.1)
	check("K4", ok, "a new mask and a new exception reach the kept questions")
	# a filter that turns the first contact down after asking about another place with another size: the rest of the answer is still about the first
	var asked := [0]; var no := func(_p: Vector3, nn: Vector3) -> bool: asked[0] += 1; q.nearest_surface(Vector3(4.9, 0.55, 4.9), 0.07); return nn.y > 2.0
	ok = q.nearest_surface(Vector3(0, 0.6, 0), 0.3, no).is_empty() and asked[0] >= 2
	check("K5", ok, "a filter that asks something itself (%d times)" % asked[0])
