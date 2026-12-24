## Grey hatch test 0.1.0 (24 Dec 2026): core/m35_lives/family.gd through a day, an evening, a night and a morning, without a game. Measured by tests/hatch_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_hatch_alone.gd -- [--from seed] [--age days] [--hz h] [--who none|still|rush] [--log 1]
extends SceneTree
const Family := preload("res://core/m35_lives/family.gd")
const DUSK := 300.0; const DAWN := 640.0
var o := {"from": 3.0, "age": 8.0, "hz": 30.0, "who": "none", "log": 0.0}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	print("RES ", JSON.stringify(_run())); quit()

func _run() -> Dictionary:
	var F = Family.new(); var S = Family.State; var mid := Vector3(0, 1.0, 0); F.setup(mid, 0.297, mid + Vector3(0.36, -0.387, 0.0), Vector3(-0.2, 0, -1), int(o.from)); F.age = float(o.age)
	var dt := 1.0 / float(o.hz); var n := int(760.0 / dt); var every := maxi(1, int(round(1.0 / 30.0 / dt))); var us := 0; var her := Vector3(0, 1e6, 0); var hv := 0.0; var hatch_t := -1.0; var bed := {}; var up := {}
	var at := {"day": [0.0, 0.0], "night": [0.0, 0.0]}; var len_ := {"day": 0.0, "night": 0.0}; var gap := 9.0; var rock := 0.0; var jump := 0.0; var was := []; var both := 0.0; var going := 0.0; var beats := 0
	for f in F.fish: was.append(f.vel)
	for i in n:
		var t := i * dt; hv = 0.0; F.night = smoothstep(DUSK, DUSK + 30.0, t) - smoothstep(DAWN, DAWN + 30.0, t)
		if F.hatch == 1 and hatch_t < 0.0: hatch_t = t
		if o.who != "none" and t > 100.0:
			her = mid + Vector3(1.1, 0.25, 0.2)
			if o.who == "rush" and hatch_t > 0.0 and t > hatch_t + 14.0 and t < hatch_t + 16.0: hv = 3.0; her = mid + Vector3(0.6, 0.2, 0.2)
		var u0 := Time.get_ticks_usec(); F.step(dt, her, hv); us += Time.get_ticks_usec() - u0
		var part := "day" if F.night == 0.0 and t < DUSK else ("night" if F.night == 1.0 and F.hatch == 0 else "")
		if part != "":
			len_[part] += dt
			for k in 2: at[part][k] += dt if F.fish[k].state == S.EGGS else 0.0
		if F.hatch == 1: going += dt; both += dt if F.fish.slice(0, 2).all(func(f): return f.pos.distance_to(F.eggs) < 0.3) else 0.0
		for a in 4:
			var f = F.fish[a]; var q: Vector3 = (f.pos - mid + Vector3.UP * 0.56) / Vector3(0.42, 0.38, 0.42)
			if q.length() < 1.0: rock += dt
			if i % every == 0:
				if i > every and not f.state in [S.HIDE, S.CHASE, S.MEET]: jump = maxf(jump, (f.vel - was[a]).length())
				was[a] = f.vel
			for b in a: gap = minf(gap, f.pos.distance_to(F.fish[b].pos) / (0.5 * F.fish[b].len))
		if o.log > 0.0 and i % int(o.hz * 4) == 0 and t > DUSK - 10.0: print("%5.0f night %.2f out %d  %s" % [t, F.night, F.let_go, F.fish.map(func(f): return "%s %.2f %.2f" % [S.find_key(f.state), Vector2(f.pos.x, f.pos.z).length(), f.pos.y - mid.y])])
	for e in F.events:
		if e[2] == "bed" and e[0] > DUSK and not bed.has(e[1]): bed[e[1]] = e[0] - DUSK
		if e[2] == "up" and e[0] > DAWN: up[e[1]] = e[0] - DAWN
		beats += int(e[2] == "beat")
	return {"who": o.who, "age": o.age, "from": o.from, "hz": o.hz, "bed": range(4).map(func(k): return bed.get(k, -1.0)), "up": range(4).map(func(k): return up.get(k, -1.0)), "day": at.day.map(func(v): return v / len_.day), "night": at.night.map(func(v): return v / maxf(len_.night, dt)), "hatch": hatch_t - DUSK - 30.0 if hatch_t > 0.0 else -1.0,
		"going": going, "both": both / maxf(going, dt), "beats": beats, "out": F.let_go, "gap": gap, "rock": rock, "jump": jump, "ms": us / 1000.0 / n, "events": F.events.filter(func(e): return e[0] > DUSK)}
