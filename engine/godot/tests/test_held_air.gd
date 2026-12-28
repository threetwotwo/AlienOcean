## The air that goes down with her (adapters/godot/held_air.gd), checked on her own swimming in open water.
## Run: AO_GIRL_BODY=girl godot --headless --fixed-fps 60 --path . --script res://tests/test_held_air.gd -- [--fault lag|glue|script]
##   H1 wet        while she swims 2 m under and has not been out, she holds nothing and not one place is worked out
##   H2 leap       a leap fills her hair and the upper part of her suit (over 14 in the hair, over 20 on the suit), and only what was out of the water
##   H3 each its own  no more than a quarter of them go in the same tenth of a second and height does not say when (rank correlation under .6); half is gone 0.5 to 2.5 s after her head is under, all within 5 s; all three ways are there, some join (--fault glue: nothing lets go; --fault script: all go in one row from low to high; both must FAIL)
##   H4 on her     every bead lies within 60 mm of its spot on the stiff suit in the pose she is drawn in: the cloth's own slack (40) and the bead (--fault lag must FAIL)
##   H5 treading   20 s with her head at the surface: not over 15 bubbles a second from her hair, no endless fountain
##   H6 cost       under 1.2 ms a tick on this machine while she holds air, nothing after
##   --fault glue: nothing ever lets go; H3 must FAIL
extends "res://tools/bubble_girl.gd"
var fails := 0; var tops := {}; var fault := ""; var h: HeldAir; var phase := 0; var peak := 0; var start := 0.0; var told := {}; var cost := 0; var ticks := 0; var gone0 := 0; var ghosts := 0; var half := -1.0; var gone := []; var had := PackedFloat32Array(); var tall := []; var born0 := 0; var tread := false; var most_ms := 0.0
func _bad(k: String, s: String) -> void: fails += 1; print("FAIL ", k, " ", s)
func _good(k: String, s: String) -> void: print("PASS ", k, " ", s)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--fault"): fault = a[a.find("--fault") + 1]
	super._initialize(); h = bub.held; wait = 3
func _input_at(s: float):
	var k = Packet.new(); k.cam_yaw = yaw
	if phase == 0: pass      # 1.5 s under water
	elif phase == 1: k.ascend = true; k.thrust = 1.0
	elif phase == 2: k.cam_pitch = -0.7 if s < start + 3.0 else 0.0; k.move = Vector2(0, 1.0); k.descend_amount = 0.6 if s < start + 3.0 else 0.0
	else: k.ascend = true
	return k
func _physics_process(dt: float) -> bool:
	if wait > 0 or rig == null: return false
	super._physics_process(dt)
	if rig.pose.is_empty(): return false
	if int(t / 5.0) != int((t - dt) / 5.0): print("  t ", int(t), " head ", snappedf(rig.pose.headMat.origin.y, 0.01), " holds ", h.held, " clock ", Time.get_ticks_msec())
	rig.draw(1.0)
	if fault == "glue": for i in h.n: h.hold[i] = 999.0; h.since[i] = t
	if fault == "script" and phase == 2: for i in h.n: h.to[i] = -1; h.since[i] = t; h.hold[i] = 999.0 if tall.is_empty() or t < start + 0.4 + 1.2 * (tall[i] - tall.min()) / maxf(tall.max() - tall.min(), 0.01) else 0.0
	var u := h.used_us; cost += u - told.get("u", 0); told.u = u
	var suit := 0; var hair_ := 0
	for i in h.n: if h.rad[i] > 0.0: if h.lock[i] >= 0: hair_ += 1
	for i in h.n: if h.rad[i] > 0.0 and h.lock[i] < 0: suit += 1
	match phase:
		0:
			if t > 1.5:
				if h.n < 100: _bad("H1", "only %d places on her" % h.n)
				elif h.held > 0 or h._know: _bad("H1", "she holds air though she never was out of the water")
				else: _good("H1", "%d places, none with air" % h.n)
				phase = 1
		1:
			peak = maxi(peak, h.held); told.s = maxi(told.get("s", 0), suit); told.h = maxi(told.get("h", 0), hair_)
			if not told.has("up") and rig.pose.headMat.origin.y > 0.3: told.up = true
			for i in h.n: tops[i] = maxf(tops.get(i, -99.0), h.now_at[i].y)
			if told.has("up") and rig.pose.headMat.origin.y < 0.2: phase = 2; start = t; cost = 0; ticks = 0; gone0 = h.let_go
		2:
			if ticks == 0 and rig.pose.headMat.origin.y > -0.6: return false      # still falling in
			if ticks == 0: start = t; cost = 0; gone0 = h.let_go
			ticks += 1
			if ticks == 1:
				var feet := 0
				for i in h.n: if h.lock[i] < 0 and h.rad[i] > 0.0 and tops.get(i, -99.0) < -0.05: feet += 1      # (a place that never was over the water: her shins were with a small leap, with her jets full they come out too)
				if told.h < 14 or told.s < 20 or feet > 0: _bad("H2", "hair %d, suit %d, %d of them where she never was out of the water" % [told.h, told.s, feet])
				else: _good("H2", "hair %d, suit %d, none where she never was out of the water" % [told.h, told.s])
			if ticks == 20: _on_her()
			h._draw_held(); if h.visible and h.shown > h.held: ghosts = maxi(ghosts, h.shown - h.held)
			if ticks == 1: told.n = h.held; told.ways = h.ways.duplicate(); told.joined = h.joined; had = h.rad.duplicate(); for i in h.n: tall.append(h.now_at[i].y)
			for i in h.n: if had[i] > 0.0 and h.rad[i] <= 0.0 and h.to[i] < 0: gone.append([tall[i], t - start]); had[i] = 0.0
			if half < 0.0 and h.held <= told.n / 2: half = t - start
			if h.held > 0: most_ms = cost / float(ticks) / 1000.0
			if h.held == 0 or t > start + 15.0:
				var most := 0.0; for q in gone: most = maxf(most, gone.filter(func(o): return absf(o[1] - q[1]) <= 0.05).size() / float(maxi(gone.size(), 1)))
				var w: Array = range(3).map(func(q): return h.ways[q] - told.ways[q]); var rho := absf(_rank(gone))
				var s := "%d beads, half gone after %.1f s, all after %.1f s; %s pop, vanish, rise; %d joined; at most %.0f%% in a tenth of a second, height and time %.2f; %d drawn that are not there" % [told.n, half, t - start, w, h.joined - told.joined, most * 100.0, rho, ghosts]
				if h.held > 0 or ghosts > 0 or half < 0.5 or half > 2.5 or t - start > 5.0 or most > 0.25 or rho > 0.6 or w.min() < 1 or h.joined == told.joined: _bad("H3", s)
				else: _good("H3", s)
				phase = 3; start = t; cost = 0
		3:
			if not tread and rig.pose.headMat.origin.y > -0.4: tread = true; start = t; born0 = bub.births.get("held", 0)
			if tread and t > start + 20.0:
				var rate: float = (bub.births.get("held", 0) - born0) / 20.0
				if rate > 15.0: _bad("H5", "%.1f bubbles a second while she treads water" % rate)
				else: _good("H5", "%.1f bubbles a second while she treads water" % rate)
				if most_ms > 1.2: _bad("H6", "%.2f ms a tick" % most_ms)
				else: _good("H6", "%.2f ms a tick while she holds air" % most_ms)
				print("test_held_air: ", "FAILED %d" % fails if fails else "all passed"); quit(1 if fails else 0)
	return false
## where a bead is drawn against where the very vertex of her suit is, laid on by all its joints, in the pose of this picture
func _on_her() -> void:
	if fault != "lag": h._place()
	else: for i in h.n: h.now_at[i] -= rig.body.motor.swimmer.vel * 0.05
	var sk: Skeleton3D = h.her.skel; var far := 0.0; var seen := 0
	for i in h.n:
		if h.lock[i] >= 0: continue
		var p := Vector3.ZERO; for j: Array in h.on[i]: p += sk.global_transform * sk.get_bone_global_pose(j[0]) * (j[2] as Vector3) * float(j[1])
		far = maxf(far, p.distance_to(h.now_at[i])); seen += 1
	if far > 0.060 or seen < 60: _bad("H4", "a bead %.0f mm from its place (%d looked at)" % [far * 1000.0, seen])
	else: _good("H4", "no bead over %.0f mm from its place on her skin of cloth" % (far * 1000.0))
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; _drawn(false)      # no picture, no waves to work out
	return false

## how far the order of heights is the order of going (Spearman)
func _rank(g: Array) -> float:
	var n := g.size(); if n < 5: return 1.0
	var a := range(n); a.sort_custom(func(x, y): return g[x][0] < g[y][0]); var b := range(n); b.sort_custom(func(x, y): return g[x][1] < g[y][1])
	var ra := {}; for k in n: ra[a[k]] = k
	var d := 0.0; for k in n: d += pow(ra[b[k]] - k, 2.0)
	return 1.0 - 6.0 * d / (n * (n * n - 1.0))
