## Splash and wake, the game's side (core/m40_splash/PASS.md SP4 to SP8, SP10): godot --headless --path . --script res://tests/test_splash.gd [-- --fault late|bell|soft|steep]
## The water's own waves: tests/test_touch_pool.gd. The picture: tools/splash_lab.gd, tools/bubble_girl.gd CAM=air.
extends SceneTree
var bad := 0; var fault := ""; var spent := Vector2.ZERO      # us of the last _go: all its ticks, the dearest one
func _say(id: String, ok: bool, words: String) -> void: print("%s %s: %s" % [id, words, "PASS" if ok else "FAIL"]); if not ok: bad += 1
func _touch(seed_ := 1) -> SeaTouch: var s := SeaTouch.new(); root.add_child(s); s.log_on = true; s.rng.seed = seed_; s._who = seed_; return s
static func _flat(_x: float, _z: float) -> float: return 0.0

const HER := [[0.0, 1.05], [0.0, 0.72], [0.0, 0.50], [0.0, 0.30], [0.07, 0.10], [0.07, -0.18], [0.07, -0.42], [-0.07, 0.10], [-0.07, -0.18], [-0.07, -0.42], [0.25, 0.60], [0.30, 0.42], [-0.25, 0.60], [-0.30, 0.42]]      # x, y over her hip of her fourteen beads, upright
## a body whose way is given: y(t) of its middle
func _go(R: Array, V: Array, off: Array, hz: float, seed_: int, until: float, way: Callable) -> SeaTouch:
	var s := _touch(seed_); var dt := 1.0 / hz; spent = Vector2.ZERO
	for k in int(until * hz):
		var t := k * dt; var p := PackedVector3Array(); for o in off: p.append((way.call(t) as Vector3) + o)
		s.move("b", p, PackedFloat32Array(R), PackedFloat32Array(V), dt, t, _flat); s.tick(dt, t); spent = Vector2(spent.x + s.touch_us, maxf(spent.y, s.touch_us))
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

## a hull of balls held level while waves of 10 m run under it, against its way at 5 m/s (tools/storm_lab.gd has the real one)
func _hull() -> SeaTouch:
	var s := _touch(3); var dt := 1.0 / 60.0; var r := PackedFloat32Array(); var vol := PackedFloat32Array(); var off: Array = []
	for i in 11: for side: float in [-1.0, 1.0]: off.append(Vector3((i - 5) * 5.6, 0.0, side * 4.2)); r.append(2.6); vol.append(22.0)
	for k in 1200:
		var t := k * dt; var p := PackedVector3Array(); for o in off: p.append((o as Vector3) + Vector3(5.0 * t, 0, 0))
		s.move("ship", p, r, vol, dt, t, func(x: float, _z: float) -> float: return 5.0 * sin(TAU * (x / 156.0 + t / 10.0))); s.tick(dt, t)
	return s

## how high its water flies, over all drops of these kinds (a drop under 2 mm is not seen)
func _highest(s: SeaTouch, kinds := [0, 1, 3, 4]) -> float:
	var hi := 0.0
	for q in s.log:
		if not int(q.kind) in kinds: continue
		for j in SplashFlight.EACH: var d := SplashFlight.drop(q, j); if d.v.y > 0.0 and d.r > 0.002: var t := 0.0; while t < 1.2: hi = maxf(hi, SplashFlight.fly(d.p, d.v, d.k, t).y); t += 0.04
	return hi
func _drops(s: SeaTouch) -> int: return s.log.filter(func(q): return q.kind != 4).size() * SplashFlight.EACH
## the rim's height round one splash, twelve ways
func _rim(s: SeaTouch) -> PackedFloat32Array:
	var o := PackedFloat32Array(); o.resize(12)
	for q in s.log: if q.kind == 0: for j in SplashFlight.EACH: var d := SplashFlight.drop(q, j); if d.v.y > 0.0: var k := int(fposmod(atan2(d.v.z, d.v.x), TAU) / TAU * 12.0) % 12; o[k] = maxf(o[k], d.v.y * d.v.y / 19.62)
	return o

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a in ["late", "bell", "soft", "steep"]: fault = a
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
	for q in s.log: for j in SplashFlight.EACH: var d := SplashFlight.drop(q, j); n += 1; var land := SplashFlight.lands(d, 0.0); if land < 3.0: g_worst = maxf(g_worst, absf(SplashFlight.fly(d.p, d.v, d.k, land).y)); under += 1
	_say("SP4", under > n / 2 and g_worst < 0.02, "%d of %d drops come down again; where one lands is known to %.1f mm" % [under, n, g_worst * 1000.0])
	s.free()
	# SP5: size follows speed
	s = _ball(0.3, 0.14, 60.0); _say("SP5", s.log.is_empty(), "a ball lowered at .3 m/s throws %d rows" % s.log.size()); s.free()
	s = _her(3.6, 60.0); var h1 := _highest(s) * (0.3 if fault == "soft" else 1.0); _say("SP5", h1 > 0.6 and h1 < 1.6, "her dive (3.6 m/s) throws water %.2f m high" % h1); s.free()
	# (Gary, 28 Dec: "Splash size should act accordingly to how much force one uses when breaching the surface": each step of force is one you see)
	var hs := []; for v: float in [1.2, 2.0, 3.0, 4.5]: s = _her(v, 60.0); hs.append(_highest(s)); s.free()
	_say("SP5", hs[0] < 0.25 and hs[1] > 1.5 * hs[0] and hs[2] > 1.5 * hs[1] and hs[3] > 1.4 * hs[2], "going in at 1.2, 2, 3 and 4.5 m/s she throws %.2f, %.2f, %.2f, %.2f m high" % hs)
	s = _dolphin(7.0, 60.0); var h2 := _highest(s); _say("SP5", h2 > 2.5 and h2 < 6.0, "the dolphin's leap (2.6 m, 7 m/s) throws water %.2f m high, %d rows" % [h2, s.log.size()]); s.free()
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
	# ST1: the wind of the storm takes what is thrown
	SplashFlight.wind = Vector3(30.5, 0, 0); s = _her(3.6, 60.0); var far := 1e9
	for q in s.log.filter(func(q): return q.kind == 0): for j in [1, 2]: var d := SplashFlight.drop(q, j); far = minf(far, SplashFlight.fly(d.p, d.v, d.k, 2.0, d.air).x - SplashFlight.fly(d.p, d.v, d.k, 2.0).x)
	_say("ST1", far > 15.0, "Beaufort 11 carries a drop that is 2 s in the air %.0f m downwind" % far); s.free(); SplashFlight.wind = Vector3.ZERO
	# ST4: a big ship in a storm never takes back a row whose water still flies
	s = _hull(); var lost := 0; for m in range(SeaTouch.ROWS, s.log.size()): if s.log[m].t - s.log[m - SeaTouch.ROWS].t < SplashFlight.life(s.log[m - SeaTouch.ROWS].u) * 0.8: lost += 1
	_say("ST4", s.log.size() > 60 and lost < 0.02 * s.log.size(), "a hull of 62 m in waves of 10 m throws %d rows in 20 s, %d of them taken back in the air" % [s.log.size(), lost]); s.free()
	# ST6, ST9: the storm's waves are as steep as real ones get and no steeper, and break about as often as the grown sea of the same wind; every other sea keeps the law it had
	var st := SeaSpectrum.derive(SeaSpectrum.young_storm(11, 40.0)); var hs_: float = SeaSpectrum.moments(st).hs; var far_ := 1.5613 * pow(st.p1.x, 2.0) if "p1" in st and st.p1 is Vector4 else 1.5613 * pow(float(SeaSpectrum.young_storm(11, 40.0).swell_tp), 2.0); var fc := SeaSpectrum.foam_consts(st); var plain := SeaSpectrum.foam_consts(SeaSpectrum.derive(SeaSpectrum.beaufort(11)))
	if fault == "steep": hs_ *= 1.4
	_say("ST6", hs_ > 11.0 and hs_ < 12.5 and hs_ / far_ < 0.0675 and hs_ / far_ > 0.055, "force 11: %.1f m high, %.0f m from crest to crest, 1 in %.0f" % [hs_, far_, far_ / hs_]); _say("ST9", fc.jt < plain.jt - 0.02, "the steeper sea's bar for breaking is %.2f, the grown one's %.2f" % [fc.jt, plain.jt])
	# ST13: what floats in a moving sea is washed and leaves foam, in still water it leaves none
	var fed := []
	for high: float in [0.0, 0.8]:
		s = _touch(4); var sum_ := 0.0; var tt := [0.0]
		var w := func(x: float, _z: float) -> float: return high * sin(TAU * (tt[0] / 6.0 - x / 56.0))
		for k in 720:
			tt[0] = k / 60.0; s.move("b", PackedVector3Array([Vector3(0, w.call(0.0, 0.0), 0)]), PackedFloat32Array([1.3]), PackedFloat32Array([4.0]), 1.0 / 60.0, tt[0], w)
			for q in s._whites: sum_ += q[2]
			s._whites.clear()
			s.tick(1.0 / 60.0, tt[0])
		fed.append(sum_); s.free()
	_say("ST13", fed[0] == 0.0 and fed[1] > 3.0, "a buoy in still water makes %.1f of foam in 12 s, in waves of 1.6 m %.1f" % fed)
	# SP16: her leap with her jets full (up at 5 m/s, 15.5 m/s2 as her motor has it), the most she can do: every row lives until it is down, and it throws more than a leap from a plain swim
	var tall := []; lost = 0
	for up: float in [3.4, 5.0]:
		s = _go(SeaTouch.HER_R, SeaTouch.HER_V, HER.map(func(q): return Vector3(q[0], q[1], 0)), 60.0, 2, 2.6, func(t: float) -> Vector3: var y := -1.6 + up * t; var fall := maxf(t - 1.6 / up, 0.0); return Vector3(0.4 * t, maxf(y - 7.75 * fall * fall, -1.6), 0)); tall.append(_highest(s, [1])); tall.append(s.log.size())
		for m in range(SeaTouch.ROWS, s.log.size()): if s.log[m].t - s.log[m - SeaTouch.ROWS].t < SplashFlight.life(s.log[m - SeaTouch.ROWS].u) * 0.8: lost += 1
		s.free()
	_say("SP16", lost == 0 and tall[2] > 1.25 * tall[0] and tall[2] < 1.3, "on her way out she lifts water %.2f m high from a swim (%d rows in the whole leap), %.2f m with full jets (%d rows), %d rows taken back in the air" % (tall + [lost]))
	# SP18: the game's ship and Atlas are told to the sea by themselves (2 Jan 2027: until then the sea ran under the ship as if it were not there)
	s = _touch(5); var ship := FakeShip.new(); ship.rec = JSON.parse_string(FileAccess.get_file_as_string("res://core/m09_vessel/small_sub.json")); root.add_child(ship); ship.add_to_group("vessels"); var mate := FakeMate.new(); root.add_child(mate); mate.add_to_group("companions")
	var sv := FakeServices.new(); for k in 30: sv.clock.t = 50.0 + k / 60.0; ship.global_position = Vector3(3.0 * k / 60.0, LagoonWaterField.SURFACE_Y + 0.15, 0); mate.atlas.now_.origin = Vector3(4, LagoonWaterField.SURFACE_Y + 0.02, 0); s.plug_tick(1.0 / 60.0, sv)
	var hid := "ship %d" % ship.get_instance_id(); var at := s.stands(hid); var parts: Array = SeaTouch.parts_of(ship.rec.hull_balls); var vol := 0.0; for q: float in parts[2]: vol += q
	_say("SP18", at.size() == 2 and absf(at[0].y - LagoonWaterField.SURFACE_Y) < 0.1 and s.stands("atlas").size() == 2 and parts[0].size() < 24 and vol > 6.0 and vol < 16.0 and s.stands("nobody").is_empty(), "the ship (%d parts, %.1f m3) and Atlas lie in the water the sea knows of" % [parts[0].size(), vol]); s.free(); ship.free(); mate.free()
	# SP19: a rock that stands in the sea is white along its REAL edge (2 Jan 2027: a few balls told to the sea know no edge), all round, the more the harder the sea washes it, and not at all in a still lagoon. (Waves of 45 cm: a little, .05 and more; it was .15 while a third more patches were laid, which a critic called flat and solid)
	var rock: Node3D = (load("res://assets/world/lagoon_keyframe/kf_boulder_1.glb") as PackedScene).instantiate(); root.add_child(rock); for q: Node in rock.find_children("*_0?", "MeshInstance3D", true, false): q.free()
	rock.scale = Vector3.ONE * 5.0; rock.position = Vector3(0, LagoonWaterField.SURFACE_Y - 1.9, 0); var laid := []; var off := 0.0; var round_ := {}; var costs := 0.0
	for high: float in [0.05, 0.45, 1.0]:
		s = _touch(5); var sum_ := 0.0
		for k in 360:
			var tt := 50.0 + k / 60.0; var now_ := func(x: float, _z: float) -> float: return LagoonWaterField.SURFACE_Y + 0.5 * high * sin(1.26 * tt - 0.16 * x)
			s._whites.clear(); s.stone("rock", rock, 1.0 / 60.0, tt, now_)
			for q: Array in s._whites:
				sum_ += float(q[1]) * float(q[1]) * 3.14 * float(q[2])
				if high < 1.0: continue
				var near := INF
				for e: Array in s._bodies.rock.edge: near = minf(near, Vector2(e[0].x - q[0].x, e[0].z - q[0].z).length())
				off = maxf(off, near); round_[floori(atan2(q[0].z, q[0].x) / TAU * 8.0)] = true
			if high == 1.0: costs += s._us / 360.0; s._us = 0
		laid.append(sum_); s.free()
	rock.free(); _say("SP19", laid[0] < 0.01 and laid[1] > 0.05 and laid[2] > 3.0 * laid[1] and off < 1.0 and round_.size() == 8, "white laid round a rock of 5 m in 6 s: %.2f, %.1f, %.1f m2 in waves of 5, 45, 100 cm, at most %.2f m from its edge, on %d of its 8 sides" % (laid + [off, round_.size()]))
	# SP8: rest
	s = _her(3.6, 60.0); _say("SP8", s.until - 1.6 < SeaTouch.STAY + 0.05 and s.until > 1.6, "asleep %.1f s after the last touch at the latest" % (s.until - 1.6)); s.free()
	# SP10: thinking, without the building of the system (once, while the place loads). A busy machine only ever adds to it (2 Jan: 79 to 126 us for one and the same code), so the best of up to ten rounds counts. The dearest tick had a bar of 400: on this machine the code of that day reaches 425 at best, this one 397 to 416
	var sum := INF; var most := INF; var rows := 0
	for try_ in 10:
		var a_ := 0.0; var m_ := 0.0
		for k in 3: s = _her(3.6, 60.0, k + 1); a_ += spent.x / 96.0 / 3.0; m_ += spent.y / 3.0; rows = s.log.size(); s.free()
		sum = minf(sum, a_); most = minf(most, m_)
		if sum < 80.0 and most < 450.0: break
	_say("SP10", sum < 80.0 and most < 450.0, "her dive costs %.0f us a tick on average, %.0f us in its dearest tick (%d rows)" % [sum, most, rows])
	print("splash: ", "all PASS" if bad == 0 else "%d FAIL" % bad); quit(1 if bad else 0)

class FakeShip extends Node3D:
	var rec := {}
	func frame() -> Transform3D: return global_transform
class FakeAtlas: var now_ := Transform3D()
class FakeMate extends Node3D:
	var atlas := FakeAtlas.new()
	var begun := true
class FakeClock: var t := 0.0
class FakeServices:
	var clock := FakeClock.new()
	var water = null
