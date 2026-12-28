## Splash and wake, the game's side (core/m40_splash/PASS.md SP4 to SP8, SP10): godot --headless --path . --script res://tests/test_splash.gd [-- --fault late|bell|soft]
## The water's own waves: tests/test_touch_pool.gd. The picture: tools/splash_lab.gd, tools/bubble_girl.gd CAM=air.
extends SceneTree
var bad := 0; var fault := ""
func _say(id: String, ok: bool, words: String) -> void: print("%s %s: %s" % [id, words, "PASS" if ok else "FAIL"]); if not ok: bad += 1
func _touch(seed_ := 1) -> SeaTouch: var s := SeaTouch.new(); root.add_child(s); s.log_on = true; s.rng.seed = seed_; s._who = seed_; return s
static func _flat(_x: float, _z: float) -> float: return 0.0

const HER := [[0.0, 1.05], [0.0, 0.72], [0.0, 0.50], [0.0, 0.30], [0.07, 0.10], [0.07, -0.18], [0.07, -0.42], [-0.07, 0.10], [-0.07, -0.18], [-0.07, -0.42], [0.25, 0.60], [0.30, 0.42], [-0.25, 0.60], [-0.30, 0.42]]      # x, y over her hip of her fourteen beads, upright
## a body whose way is given: y(t) of its middle
func _go(R: Array, V: Array, off: Array, hz: float, seed_: int, until: float, way: Callable) -> SeaTouch:
	var s := _touch(seed_); var dt := 1.0 / hz
	for k in int(until * hz):
		var t := k * dt; var p := PackedVector3Array(); for o in off: p.append((way.call(t) as Vector3) + o)
		s.move("b", p, PackedFloat32Array(R), PackedFloat32Array(V), dt, t, _flat); s.tick(dt, t)
	return s
func _ball(fast: float, r: float, hz: float, seed_ := 1) -> SeaTouch: return _go([r], [4.19 * r * r * r], [Vector3.ZERO], hz, seed_, 1.4, func(t: float) -> Vector3: return Vector3(0, maxf(r + 0.2 - fast * t, -1.5), 0))
func _her(fast: float, hz: float, seed_ := 1) -> SeaTouch: return _go(SeaTouch.HER_R, SeaTouch.HER_V, HER.map(func(q): return Vector3(q[0], q[1], 0)), hz, seed_, 1.6, func(t: float) -> Vector3: return Vector3(0, maxf(0.7 - fast * t, -2.0), 0))
## a leap's way (tools/splash_lab.gd): straight up, through the air, down and level
static func _leap(s: float, v: float) -> Vector2:
	var a := deg_to_rad(48.0); var c := cos(a); var sn := sin(a); var T := 2.0 * v * sn / 9.81; var L := T * v * 0.86
	if s < 0.0: return Vector2(s * c, s * sn)
	if s < L: var t := s / L * T; return Vector2(v * c * t, v * sn * t - 4.905 * t * t)
	var g := s - L; return Vector2(v * c * T + g * c, -sn * 2.6 * (1.0 - exp(-g / 2.6)))
func _dolphin(v: float, hz: float, seed_ := 1) -> SeaTouch:
	var s := _touch(seed_); var dt := 1.0 / hz; var r := PackedFloat32Array(); var vol := PackedFloat32Array()
	for i in 9: r.append(maxf(BlockoutSpecies.radius(BlockoutSpecies.PROFILES.dolphin, 0.06 + 0.11 * i) * 2.6, 0.05)); vol.append(4.19 * pow(r[i], 3) * 0.42)
	for k in int(2.4 * hz):
		var t := k * dt; var p := PackedVector3Array(); for i in 9: var w := _leap(v * (t - 0.4) - (0.06 + 0.11 * i) * 2.6, v); p.append(Vector3(w.x, w.y, 0))
		s.move("b", p, r, vol, dt, t, _flat); s.tick(dt, t)
	return s

## how high its water flies, over all drops of these kinds (a drop under 2 mm is not seen)
func _highest(s: SeaTouch, kinds := [0, 1, 3, 4]) -> float:
	var hi := 0.0
	for q in s.log:
		if not int(q.kind) in kinds: continue
		for j in SplashFlight.EACH: var d := SplashFlight.drop(q.slot, q, j); if d.v.y > 0.0 and d.r > 0.002: var t := 0.0; while t < 1.2: hi = maxf(hi, SplashFlight.fly(d.p, d.v, d.k, t).y); t += 0.04
	return hi
func _drops(s: SeaTouch) -> int: return s.log.filter(func(q): return q.kind != 4).size() * SplashFlight.EACH
## the rim's height round one splash, twelve ways
func _rim(s: SeaTouch) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(12)
	for q in s.log: if q.kind == 0: for j in SplashFlight.EACH: var d := SplashFlight.drop(q.slot, q, j); if d.v.y > 0.0: var k := int(fposmod(atan2(d.v.z, d.v.x), TAU) / TAU * 12.0) % 12; o[k] = maxf(o[k], d.v.y * d.v.y / 19.62)
	return o

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a in ["late", "bell", "soft"]: fault = a
	_run.call_deferred()
func _run() -> void:
	# SP4: every row leaves from a part that is in the surface then, within 3 cm of its edge
	var s := _her(3.6, 60.0); var worst := 0.0; var off_time := 0.0
	for q in s.log:
		if q.kind == 2 or q.kind == 4: continue
		var tt: float = q.t + (0.12 if fault == "late" else 0.0); var best := INF; var y := maxf(0.7 - 3.6 * tt, -2.0)
		for i in HER.size(): var R: float = SeaTouch.HER_R[i]; var h: float = y + HER[i][1]; if absf(h) < R + 0.07: best = minf(best, Vector2(HER[i][0] - q.at.x, 0.0).length() + maxf(absf(h) - R, 0.0))
		worst = maxf(worst, best); off_time = maxf(off_time, absf(q.at.y))
	_say("SP4", worst < 0.03 and off_time < 1e-3 and s.log.size() > 20, "%d rows of her dive, the farthest %.1f cm from a part in the surface" % [s.log.size(), worst * 100.0 if worst < INF else 999.0])
	var under := 0; var n := 0; var g_worst := 0.0
	for q in s.log: for j in SplashFlight.EACH: var d := SplashFlight.drop(q.slot, q, j); n += 1; var land := SplashFlight.lands(d, 0.0); if land < 3.0: g_worst = maxf(g_worst, absf(SplashFlight.fly(d.p, d.v, d.k, land).y)); under += 1
	_say("SP4", under > n / 2 and g_worst < 0.02, "%d of %d drops come down again; where one lands is known to %.1f mm" % [under, n, g_worst * 1000.0])
	s.free()
	# SP5: size follows speed
	s = _ball(0.3, 0.14, 60.0); _say("SP5", s.log.is_empty(), "a ball lowered at .3 m/s throws %d rows" % s.log.size()); s.free()
	s = _her(3.6, 60.0); var h1 := _highest(s) * (0.3 if fault == "soft" else 1.0); _say("SP5", h1 > 0.4 and h1 < 1.2, "her dive (3.6 m/s) throws water %.2f m high" % h1); s.free()
	s = _dolphin(7.0, 60.0); var h2 := _highest(s); _say("SP5", h2 > 1.0 and h2 < 3.5, "the dolphin's leap (2.6 m, 7 m/s) throws water %.2f m high, %d rows" % [h2, s.log.size()]); s.free()
	# SP6: torn, and never the same twice
	var a := _ball(3.5, 0.2, 60.0, 3); var b := _ball(3.5, 0.2, 60.0, 8); var ra := _rim(a); var rb := _rim(b); if fault == "bell": ra.fill(1.0)
	var lo := 1e9; var hi := 0.0; var other := 0.0; for k in 12: lo = minf(lo, ra[k]); hi = maxf(hi, ra[k]); other += absf(ra[k] - rb[k]) / maxf(maxf(ra[k], rb[k]), 0.01) / 12.0
	_say("SP6", lo < 0.6 * hi and other > 0.15, "round one splash the rim's low place is %.2f of its high one; another splash differs by %.0f %%" % [lo / hi, other * 100.0]); a.free(); b.free()
	# SP7: the same at any pace of the game
	var c := []
	for hz: float in [30.0, 60.0, 120.0]:
		var dd := 0; var hh := 0.0
		for sd in 5: s = _her(3.6, hz, sd + 1); dd += _drops(s) / 5; hh += _highest(s) / 5.0; s.free()
		c.append([dd, hh])
	_say("SP7", absf(c[0][1] / c[1][1] - 1.0) < 0.15 and absf(c[2][1] / c[1][1] - 1.0) < 0.15 and absf(float(c[0][0]) / c[1][0] - 1.0) < 0.1 and absf(float(c[2][0]) / c[1][0] - 1.0) < 0.1, "her dive at 30, 60, 120 ticks: %.2f, %.2f, %.2f m high, %d, %d, %d drops" % [c[0][1], c[1][1], c[2][1], c[0][0], c[1][0], c[2][0]])
	# SP8: rest
	s = _her(3.6, 60.0); _say("SP8", s.until - 1.6 < SeaTouch.STAY + 0.05 and s.until > 1.6, "asleep %.1f s after the last touch at the latest" % (s.until - 1.6)); s.free()
	# SP10: thinking
	var most := 0; var sum := 0.0; var ticks := 0; s = _touch(); var q3 := _dolphin(7.0, 60.0); q3.free()
	var us := Time.get_ticks_usec(); s.free(); s = _her(3.6, 60.0); sum = Time.get_ticks_usec() - us; ticks = 96
	_say("SP10", sum / ticks < 150.0, "her dive costs %.0f us a tick on average (%d rows)" % [sum / ticks, s.log.size()]); s.free()
	print("splash: ", "all PASS" if bad == 0 else "%d FAIL" % bad); quit(1 if bad else 0)
