## The small life of her eyes (core/m04_body/eye_life.gd; 29 Dec 2026, Gary: "Add micro movements to eyeballs like real ones do"), two minutes of each at 60 pictures a second.
##   E1 watching a thing an arm's length and a half away: 70 to 130 hops a minute (people make two or three a second, most of them too small to see), none under half a degree, none over 9; small ones and large ones (a sixth under 2 degrees, half over 1.5: enough to see up close)
##   E2 it reads, it does not shake: quick hops and long looks (the longest at least 5 times the shortest), back in the middle for a third of the time or more, never off the thing (5 degrees)
##   E3 a hop takes 20 to 45 ms: two or three pictures, as real eyes'
##   E4 a long jump of her gaze lands short by 3 to 10 of 100 (now and then over) and is put right within a quarter of a second
##   E5 her pupils are never still: 3 to 14 of 100 between smallest and largest at rest; wider by a tenth after something new catches her; never a leap (1 of 100 in a picture)
##   E6 hard at work she looks where she goes: her eyes wander half as far
## Run: godot --headless --path . -s res://tests/test_eye_life.gd      planted fault: AO_EYE_LIFE=0 E1, E2, E4 and E5 must fail
extends SceneTree
const EyeLife := preload("res://core/m04_body/eye_life.gd")
const DT := 1.0 / 60.0
var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1
func _run(e, secs: float, what: Variant, dist: float, effort: float) -> Dictionary:
	var ways := []; var looks := []; var home := 0; var far := 0.0; var wide := [9.0, 0.0]; var leap := 0.0; var n := int(secs / DT); var last := 0; var was: float = e.pupil; var hop: int = e.hops; var from: Vector2 = e.at; var most := 0.0
	for i in n:
		e.step(DT, what, dist, effort, 0.0, false)
		if e.hops != hop:
			hop = e.hops; ways.append(rad_to_deg(e._from.distance_to(e._to))); if ways.size() > 1: looks.append((i - last) * DT)
			last = i; most = maxf(most, e._dur)
		far = maxf(far, rad_to_deg(e.at.length())); home += int(e.at.length() < 0.6 * PI / 180.0); wide = [minf(wide[0], e.pupil), maxf(wide[1], e.pupil)]; leap = maxf(leap, absf(e.pupil - was)); was = e.pupil
	ways.sort(); looks.sort(); return {"ways": ways, "looks": looks, "home": float(home) / n, "far": far, "wide": wide, "leap": leap, "most": most, "a_minute": ways.size() * 60.0 / secs}
func _initialize() -> void:
	var e = EyeLife.new(); _run(e, 8.0, "coral", 1.5, 0.0); var a := _run(e, 120.0, "coral", 1.5, 0.0); var w: Array = a.ways if not a.ways.is_empty() else [0.0]; var l: Array = a.looks if not a.looks.is_empty() else [1.0]
	_say(a.a_minute > 70.0 and a.a_minute < 130.0 and w[0] > 0.5 and w[-1] < 9.0 and w[w.size() / 2] > 1.5 and w[w.size() / 6] < 2.0, "E1 %.0f hops a minute, %.1f to %.1f degrees, a sixth under %.1f, half over %.1f" % [a.a_minute, w[0], w[-1], w[w.size() / 6], w[w.size() / 2]])
	_say(l[-1] > 5.0 * l[0] and a.home > 0.33 and a.home < 0.8 and a.far < 5.0, "E2 looks of %.2f to %.2f s, in the middle for %.0f of 100, at most %.1f degrees off it" % [l[0], l[-1], a.home * 100.0, a.far])
	_say(EyeLife.dur(deg_to_rad(0.9)) > 0.020 and EyeLife.dur(deg_to_rad(9.0)) < 0.045 and a.most < 0.045, "E3 the longest hop takes %.0f ms" % (a.most * 1000.0))
	var least := INF; var worst := 0.0; var right := 0.0; var over := 0
	for i in 60:
		var way := Vector2(0.5, 0.1 * sin(i)) * (1.0 if i % 2 == 0 else -1.0); e.jumps(Vector2.ZERO, way, 0.05); for k in 4: e.step(DT, "coral", 1.5, 0.0, 0.0, k < 3)
		var miss: float = e.at.length() / way.length(); least = minf(least, miss); worst = maxf(worst, miss); over += int(e.at.dot(way) > 0.0); var t := 0.0
		while t < 1.0 and e.at.length() > 1e-3: e.step(DT, "coral", 1.5, 0.0, 0.0, false); t += DT
		right = maxf(right, t)
	_say(least > 0.02 and worst < 0.10 and right < 0.25 and right > 0.05 and over > 2 and over < 25, "E4 a long jump misses by %.0f to %.0f of 100 (%d of 60 go over), put right after %.2f s at most" % [least * 100.0, worst * 100.0, over, right])
	var calm := _run(e, 60.0, "coral", 1.5, 0.0); var new_ := _run(e, 3.0, "fish", 1.5, 0.0)
	_say(calm.wide[1] - calm.wide[0] > 0.03 and calm.wide[1] - calm.wide[0] < 0.14 and new_.wide[1] > 1.06 and maxf(calm.leap, new_.leap) < 0.01, "E5 her pupils: %.2f to %.2f at rest, %.2f as something new catches her, at most %.3f in a picture" % [calm.wide[0], calm.wide[1], new_.wide[1], maxf(calm.leap, new_.leap)])
	_run(e, 5.0, "fish", 1.5, 1.0); var hard := _run(e, 60.0, "fish", 1.5, 1.0)
	_say(hard.far < 0.6 * a.far or a.far == 0.0, "E6 hard at work her eyes wander %.1f degrees, at rest %.1f" % [hard.far, a.far])
	quit(1 if bad else 0)
