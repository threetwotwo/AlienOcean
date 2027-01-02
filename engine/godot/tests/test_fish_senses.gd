## M31 fish senses (D11): pass checks F1-F11 (core/m31_school/SENSES_PASS.md). Engine-free: the sim runs in open water
## (no env), so this is the fast loop; the school harness (tests/test_school.gd) runs S1-S19 on Jolt with senses on.
## Run: godot --headless --path . --script res://tests/test_fish_senses.gd -- [--out f.json]
extends SceneTree

const Senses := preload("res://core/m31_school/fish_senses.gd")
const GirlNoise := preload("res://core/m31_school/girl_noise.gd")
const Sim := preload("res://core/m31_school/school_sim.gd")
const Species := preload("res://core/m31_school/school_species.gd")

var results: Array = []
var out_path := ""

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--out": out_path = a[i + 1]
	_run()
	var ok := results.all(func(r): return r.ok)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify({"results": results}, "  ")); f.close()
	print("== fish senses: %s" % ("ALL GREEN" if ok else "FAILURES"))
	quit(0 if ok else 1)

func _add(id: String, name: String, ok: bool, d: Dictionary) -> void:
	results.append({"id": id, "name": name, "ok": ok, "detail": d})
	print("%s  %s %s  %s" % ["PASS" if ok else "FAIL", id, name, JSON.stringify(d)])

func _half_range(ctx: Dictionary, a: Dictionary) -> float:
	var d := 0.05
	while d < 200.0 and Senses.vision(Vector3.FORWARD, Vector3.FORWARD * d, a, ctx) >= 0.5: d += 0.05
	return d

func _school(n: int, sd: int) -> Object:
	var p := Species.params("trevally")
	var s = Sim.new()
	s.setup(p, n, sd, p.bl_m, Vector3(0, 0, 0))
	return s

func _centre_m(s) -> Vector3:
	var c := Vector3.ZERO
	for i in s.N: c += s.world_pos(i)
	return c / s.N

func _aware_share(s, id: String) -> float:
	if not s.aware.has(id): return 0.0
	var n := 0
	for v in s.aware[id]: if v >= 0.5: n += 1
	return float(n) / s.N

## A girl held at a fixed offset from the school centre (re-placed every step), facing nothing in particular.
func _hold(s, off: Vector3, secs: float, girl: Dictionary) -> void:
	for k in int(secs * 30.0):
		var g := girl.duplicate()
		g.pos = _centre_m(s) + off
		s.actors = [g]
		s.step()

func _run() -> void:
	# F1 vision vs clarity
	var f1 := {}
	var ok1 := true
	for c in [0.1, 0.2, 0.5, 1.0]:
		var r := _half_range({"c": c, "light": 1.0}, {"radius": 0.3})
		var want: float = 0.875 * 4.8 / c
		f1[str(c)] = [snappedf(r, 0.01), snappedf(want, 0.01)]
		ok1 = ok1 and absf(r - want) <= 0.05 * want
	_add("F1", "vision range follows water clarity (4.8 / c)", ok1, f1)
	# F2 blind cone
	var aw := 0.0
	var girl_still := {"radius": 0.3, "half_len": 0.44, "vel": Vector3.ZERO, "noise_db": Senses.girl_noise_db(0.0)}
	for k in 300:
		var off := Vector3.BACK * 3.0     # fish faces FORWARD (-z); she is behind (+z)
		aw = Senses.update(aw, {"vision": Senses.vision(Vector3.FORWARD, off, girl_still, {"c": 0.2, "light": 1.0, "fov": deg_to_rad(300.0)}),
			"lateral": Senses.lateral(off, girl_still), "hearing": Senses.hearing(off, girl_still, 95.0)}, 1.0 / 30.0)
	_add("F2", "a still, quiet girl in the blind cone behind is not sensed", aw == 0.0, {"aw": aw})
	# F15 who has seen her keeps an eye on her: 160 degrees off its nose she is unseen by a fish that knows nothing of her, seen by one that does; straight behind nobody sees her
	var seen_at := func(deg: float, knows: float) -> float: return Senses.vision(Vector3.FORWARD, Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(deg)) * 5.0, {"radius": 0.3, "vel": Vector3.ZERO}, {"c": 0.2, "light": 1.0, "fov": deg_to_rad(300.0), "aw": knows})
	_add("F15", "a fish that has seen her keeps an eye on her past the rim of its sight, one that has not does not", seen_at.call(160.0, 0.0) == 0.0 and seen_at.call(160.0, 0.5) == 1.0 and seen_at.call(175.0, 1.0) == 0.0 and seen_at.call(145.0, 0.0) == 1.0, {"160_unaware": seen_at.call(160.0, 0.0), "160_aware": seen_at.call(160.0, 0.5), "175_aware": seen_at.call(175.0, 1.0)})
	# F3 lateral line
	var mv := {"radius": 0.3, "half_len": 0.44, "vel": Vector3.FORWARD * 1.0}
	var l15 := Senses.lateral(Vector3.BACK * 1.5, mv)
	var l5 := Senses.lateral(Vector3.BACK * 5.0, mv)
	var l0 := Senses.lateral(Vector3.BACK * 1.5, girl_still)
	_add("F3", "lateral line: her moving water felt close, not far, not when still", l15 >= 0.5 and l5 == 0.0 and l0 == 0.0, {"1.5m": l15, "5m": l5, "still": l0})
	# F4 light and lamp
	var dark := Senses.vision(Vector3.FORWARD, Vector3.FORWARD * 2.0, {"radius": 0.3}, {"c": 0.2, "light": 0.0})
	var moon := _half_range({"c": 0.2, "light": 0.01}, {"radius": 0.3})
	var lamp := Senses.vision(Vector3.FORWARD, Vector3.FORWARD * 20.0, {"radius": 0.3, "lamp": 1.0}, {"c": 0.2, "light": 0.0})
	_add("F4", "dark = unseen, moonlight a few metres, her lamp seen far at night", dark == 0.0 and moon >= 3.5 and moon <= 4.5 and lamp >= 0.5, {"dark_2m": dark, "moon_range": moon, "lamp_20m": lamp})
	# F5 hearing
	var ex := {"noise_db": Senses.girl_noise_db(0.0, true)}
	var aw5 := 0.0
	var aw5max := 0.0
	for k in 90:
		aw5 = Senses.update(aw5, {"hearing": Senses.hearing(Vector3.BACK * 10.0, ex, 95.0)}, 1.0 / 30.0)
	for k in 90:
		aw5max = Senses.update(aw5max, {"hearing": 1.0}, 1.0 / 30.0)
	var quiet := Senses.hearing(Vector3.BACK * 3.0, girl_still, 95.0)
	_add("F5", "hearing: her exhale heard at 10 m as an alert (capped 0.55); a still girl unheard at 3 m", aw5 >= 0.45 and aw5 <= 0.55 and aw5max <= Senses.ALERT + 1e-9 and quiet == 0.0, {"exhale_10m": aw5, "cap": aw5max, "still_3m": quiet})
	# F6 sound onset startle
	var s6 = _school(80, 3)
	for k in 60: s6.step()
	var c6 := _centre_m(s6)
	var splash := {"id": "girl", "radius": 0.3, "vel": Vector3.ZERO, "pos": c6 + Vector3(10, 0, 0), "noise_db": 88.0}
	s6.actors = [splash]; s6.step()
	splash.noise_db = 150.0
	s6.actors = [splash]; s6.step()
	var snd: int = s6.by_sound
	var s6b = _school(80, 3)
	for k in 60: s6b.step()
	var steady := {"id": "girl", "radius": 0.3, "vel": Vector3.ZERO, "pos": _centre_m(s6b) + Vector3(10, 0, 0), "noise_db": 150.0}
	var snd_b := 0
	for k in 5:
		s6b.actors = [steady]; s6b.step(); snd_b += s6b.by_sound
	snd_b -= 0
	# the first step of a steady 150 dB source is also an onset (no previous level = no jump): count from step 2
	_add("F6", "a sudden loud splash startles fish (Mauthner); a steady sound does not", snd >= 1 and snd_b == 0, {"onset_startled": snd, "steady_startled": snd_b})
	# F7 no twitch + F9-like pass: girl passes the school at 0.8 m/s
	var s7 = _school(80, 5)
	for k in 60: s7.step()
	var c7 := _centre_m(s7)
	var gp := c7 + Vector3(-16, 0, 8)
	var vel := Vector3(0.8, 0, 0)
	var maxstep := 0.0
	var bound := 1.0 - exp(-8.0 / 30.0)
	var prev := PackedFloat64Array(); prev.resize(80)
	var prev_d := PackedFloat64Array(); prev_d.resize(80)
	var rev := PackedInt32Array(); rev.resize(80)
	var rev_sg := PackedInt32Array(); rev_sg.resize(80)
	for k in 1200:
		gp += vel / 30.0
		s7.actors = [{"id": "girl", "pos": gp, "vel": vel, "radius": 0.3, "half_len": 0.44, "axis": Vector3.UP, "kind": "player", "noise_db": Senses.girl_noise_db(0.8)}]
		s7.step()
		var A: PackedFloat64Array = s7.aware["girl"]
		for i in 80:
			maxstep = maxf(maxstep, absf(A[i] - prev[i]))
			prev[i] = A[i]
			# reversals of the REACTION (what the fish shows), with a 0.05 dead band: a swing up then down counts once
			var rf := Senses.react(A[i])
			var d: float = rf - prev_d[i]
			if absf(d) >= 0.05:
				var sg := signf(d)
				if rev_sg[i] != 0 and sg != rev_sg[i]: rev[i] += 1
				rev_sg[i] = int(sg)
				prev_d[i] = rf
	var rs := Array(rev); rs.sort()
	var p95: float = rs[int(0.95 * 79)] / (40.0 / 60.0)
	_add("F7", "awareness changes smoothly (no twitch): step change bounded, few reversals", maxstep <= bound + 1e-9 and p95 <= 4.0, {"max_step": maxstep, "bound": bound, "reversals_p95_per_min": p95})
	# F8 tick-rate free
	var worst := 0.0
	var ref := {}
	for hz in [30, 60, 120]:
		var a8 := 0.0
		var dt: float = 1.0 / hz
		for k in hz * 3:
			var st := {"vision": 1.0} if k * dt < 1.0 else {}
			a8 = Senses.update(a8, st, dt)
			if (k + 1) % (hz / 30) == 0:
				var key: int = (k + 1) / (hz / 30)
				if ref.has(key): worst = maxf(worst, absf(ref[key] - a8))
				else: ref[key] = a8
	# and the school's fast path gives the same awareness as the readable one (random cases)
	var rng := RandomNumberGenerator.new(); rng.seed = 8
	var fast_worst := 0.0
	for k in 2000:
		var a := {"radius": rng.randf_range(0.1, 1.0), "half_len": rng.randf_range(0, 0.6), "vel": Vector3(rng.randf_range(-2, 2), 0, rng.randf_range(-2, 2)),
			"lamp": rng.randf(), "noise_db": rng.randf_range(80, 150)}
		var ctx := {"c": rng.randf_range(0.05, 1.0), "light": rng.randf(), "fov": deg_to_rad(300.0)}
		var fwd := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
		var off := Vector3(rng.randf_range(-30, 30), rng.randf_range(-5, 5), rng.randf_range(-30, 30))
		var aw0 := rng.randf(); ctx.aw = aw0
		var slow := Senses.update(aw0, {"vision": Senses.vision(fwd, off, a, ctx), "lateral": Senses.lateral(off, a), "hearing": Senses.hearing(off, a, 95.0)}, 1.0 / 30.0)
		var fast := Senses.update_fast(aw0, Senses.prepare(a, ctx), fwd, off, 1.0 / 30.0)
		fast_worst = maxf(fast_worst, absf(slow - fast))
	_add("F8", "awareness is the same at 30, 60 and 120 Hz, and the school's fast path matches the readable one", worst <= 1e-6 and fast_worst <= 1e-6, {"worst": worst, "fast_vs_readable": fast_worst})
	# F9 school scenarios
	var sc := {}
	var cases := {"a_night_dark": [0.0, 0.0, 0.2, 8.0], "b_night_lamp": [0.0, 1.0, 0.2, 8.0], "c_day_clear_15m": [1.0, 0.0, 0.2, 15.0], "d_day_murky_15m": [1.0, 0.0, 1.0, 15.0]}
	for name in cases:
		var cs: Array = cases[name]
		var s9 = _school(80, 7)
		s9.light = cs[0]; s9.water_c = cs[2]
		for k in 30: s9.step()
		_hold(s9, Vector3(cs[3], 0, 0), 10.0, {"id": "girl", "radius": 0.3, "half_len": 0.44, "axis": Vector3.UP, "vel": Vector3.ZERO, "kind": "player", "lamp": cs[1], "noise_db": Senses.girl_noise_db(0.0)})
		sc[name] = _aware_share(s9, "girl")
	_add("F9", "school scenarios: unseen in the dark, seen by her lamp, seen in clear water, lost in murk", sc.a_night_dark <= 0.05 and sc.b_night_lamp >= 0.8 and sc.c_day_clear_15m >= 0.8 and sc.d_day_murky_15m <= 0.10, sc)
	# F10 rush in the dark from behind
	var s10 = _school(80, 9)
	s10.light = 0.0
	for k in 60: s10.step()
	var c10 := _centre_m(s10)
	var hd := Vector3.ZERO
	for i in s10.N: hd += s10.e[i]
	hd = hd.normalized()
	var g10 := c10 - hd * 12.0
	var v10 := hd * 2.5
	var first_aware_d := -1.0
	var startled := 0
	for k in 240:
		g10 += v10 / 30.0
		s10.actors = [{"id": "girl", "pos": g10, "vel": v10, "radius": 0.3, "half_len": 0.44, "axis": hd, "kind": "player", "noise_db": Senses.girl_noise_db(2.5)}]
		s10.step()
		startled += s10.by_actor
		if first_aware_d < 0.0 and _aware_share(s10, "girl") > 0.0:
			var dmin := 1e9
			for i in s10.N: dmin = minf(dmin, s10.world_pos(i).distance_to(g10))
			first_aware_d = dmin
	var inside := 0
	for i in s10.N: if s10.world_pos(i).distance_to(g10) < 0.3: inside += 1
	_add("F10", "rush in the dark: sensed before contact (lateral line / hearing), startles, nobody inside her", first_aware_d > 0.3 and startled >= 1 and inside == 0, {"nearest_fish_when_first_aware_m": first_aware_d, "startled": startled, "inside": inside})
	# F12 the world's light at the school (round 2)
	var kd12 := 0.1
	var noon := Senses.light_level(100000.0, 3.0, kd12)
	var moon12 := Senses.light_level(0.32, 0.0, kd12)
	var star := Senses.light_level(0.001, 0.0, kd12)
	var twi := Senses.light_level(10.0, 0.0, kd12)
	var deep := Senses.light_level(10.0, 40.0, kd12)      # twilight seen from 40 m down: 10 x e^-4 = 0.18 lux
	var mono := true
	var prev12 := -1.0
	for k in 80:
		var l := Senses.light_level(pow(10.0, -4.0 + k * 0.1), 2.0, kd12)
		if l < prev12 - 1e-12: mono = false
		prev12 = l
	_add("F12", "the school's light: noon 1, twilight 0.64, full moon 0.25, starlight 0, dimmer with depth, never darker as the sky brightens",
		absf(noon - 1.0) < 1e-9 and absf(twi - 0.64) < 1e-6 and absf(moon12 - 0.25) < 0.01 and star < 1e-9 and deep < twi and mono,
		{"noon_3m": noon, "twilight": twi, "full_moon": moon12, "starlight": star, "twilight_40m": deep, "monotonic": mono})
	# F13 her sounds from the game's events (exhale on the breath clock, splash at the surface)
	var gn := GirlNoise.new()
	var dt13 := 1.0 / 60.0
	var log13 := []
	var ph13 := 0.0
	var nex := 0
	var cool := 0.0
	for k in 600:      # 10 s: an exhale at 2 s (breath phase 0.4 -> 1 over 1.5 s), a splash at 6 s
		var tt := k * dt13
		if absf(tt - 2.0) < dt13 * 0.5: nex += 1
		ph13 = clampf(0.4 + (tt - 2.0) / 1.5 * 0.6, 0.0, 1.0) if tt >= 2.0 and tt < 3.5 else 0.1
		if absf(tt - 6.0) < dt13 * 0.5: cool = 0.4
		cool = maxf(cool - dt13, 0.0)
		log13.append(gn.update(dt13, 0.5, nex, ph13, true, cool))
	var at := func(tt: float) -> float: return log13[int(tt / dt13)]
	var base13: float = Senses.girl_noise_db(0.5)
	var held := 0
	for v in log13: if v >= 150.0: held += 1
	var ok13: bool = at.call(1.0) == base13 and at.call(2.5) >= 125.0 and at.call(4.0) == base13 and at.call(6.1) >= 150.0 and at.call(7.0) == base13 and held >= 9
	_add("F13", "her sounds: exhale loud while the breath runs out, splash held 0.3 s (seen by a 30 Hz step), quiet otherwise",
		ok13, {"1s": at.call(1.0), "2.5s_exhale": at.call(2.5), "4s": at.call(4.0), "6.1s_splash": at.call(6.1), "7s": at.call(7.0), "splash_ticks": held})
	# F14 rock blocks sight (round 3): a wall at x = 6 between the school (tethered at x = 0) and a still, quiet girl at x = 15, day, clear water.
	# The wall is a test segment_hit (the school's ray hook), so this runs without physics; the harness runs real Jolt.
	var wall := func(a: Vector3, b: Vector3) -> Dictionary:
		if (a.x - 6.0) * (b.x - 6.0) < 0.0:
			var u := (6.0 - a.x) / (b.x - a.x)
			return {"point": a.lerp(b, u), "normal": Vector3(-1, 0, 0)}
		return {}
	var f14 := {}
	var casts_max := 0
	for walled in [false, true]:
		var p14 := Species.params("trevally", -1.0, {"R_home": 6.0})     # tethered round x = 0, well clear of the wall
		p14["home"] = Vector3.ZERO
		var s14 = Sim.new()
		s14.setup(p14, 80, 13, p14.bl_m, Vector3.ZERO, Vector3.ZERO)
		for k in 30: s14.step()
		var g14 := {"id": "girl", "pos": Vector3(15, 0, 0), "vel": Vector3.ZERO, "radius": 0.3, "half_len": 0.44, "axis": Vector3.UP, "kind": "player", "noise_db": Senses.girl_noise_db(0.0)}
		for k in 300:
			s14.actors = [g14]
			s14.step({"segment_hit": wall} if walled else {"segment_hit": func(_a, _b): return {}})
			casts_max = maxi(casts_max, s14.occ_cast)
		f14["walled" if walled else "open"] = _aware_share(s14, "girl")
		f14["centre_x_" + ("walled" if walled else "open")] = snappedf(_centre_m(s14).x, 0.1)
	_add("F14", "rock blocks sight: a still, quiet girl behind a wall is not seen (<= 5 %), in the open she is (>= 80 %); <= 4 rays per actor per step",
		f14.walled <= 0.05 and f14.open >= 0.8 and casts_max <= 4, f14.merged({"rays_per_step_max": casts_max}))
	# F11 cost
	var ms := {}
	for on in [false, true]:
		var s11 = _school(120, 11)
		s11.senses = on
		var g := {"id": "girl", "pos": Vector3(6, 0, 0), "vel": Vector3(0.5, 0, 0), "radius": 0.3, "half_len": 0.44, "axis": Vector3.UP, "kind": "player", "noise_db": 95.0}
		var t0 := Time.get_ticks_usec()
		for k in 300:
			s11.actors = [g]; s11.step()
		ms[str(on)] = (Time.get_ticks_usec() - t0) / 300.0 / 1000.0
	var added: float = ms["true"] - ms["false"]
	_add("F11", "cost: senses add <= 1.0 ms a step for 120 fish (cloud CPU)", added <= 1.0, {"off_ms": ms["false"], "on_ms": ms["true"], "added_ms": added})
