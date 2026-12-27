## Her swimming has weight (27 Dec 2026, Gary: "like a drone flying. Almost as if she's moving in zero gravity"): what is drawn drives her, and it can be seen in the player's picture.
##   G1 at half stick and at full stick her speed right after the pull and the kick is at least 1.25 times what it is at the ride's end      G2 and over whole strokes it stays within 8 % of what the player asks for
##   G3 swimming on straight she moves at least 14 cm to and fro in the player's picture, never more than 60      G4 the lens itself moves at least as calmly as before: at most 7 m/s2
##   G5 a climb is slower than the level and a dive faster, by 2 to 20 %      G6 stick let go: she glides on at least 1 m and slows without a jerk
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_weight.gd      planted fault: AO_GIRL_WEIGHT=0 (she is carried, main of 26 Dec): G1 and G3 must fail
extends "res://tools/girl_swim_speed.gd"

var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _of(a: float, b: float) -> Array: return rows.filter(func(r): return r.t >= a and r.t < b)
static func _mean(a: Array, k: String) -> float: return a.reduce(func(s, r): return s + float(r[k]), 0.0) / maxf(1.0, a.size())
static func _ends(a: Array, k: String) -> Vector2: return a.reduce(func(s, r): return Vector2(minf(s.x, r[k]), maxf(s.y, r[k])), Vector2(INF, -INF))

func _done() -> void:
	for w: Array in [["half stick", 5.0, 11.0, 0.55], ["full stick", 18.0, 24.0, 1.0]]:
		var a := _of(w[1], w[2]); var on := a.filter(func(r): return r.u > 0.10 and r.u < 0.22); var off := a.filter(func(r): return r.u > 0.62 and r.u < 0.76); var g := _mean(on, "v") / maxf(0.01, _mean(off, "v"))
		_say(not on.is_empty() and not off.is_empty() and g >= 1.25, "G1 %s: after a push she is %.2f times as fast as at the ride's end (1.25)" % [w[0], g])
		var ask: float = w[3] * float(rig.body.motor.swimmer.config.cruise_speed); _say(absf(_mean(a, "v") / ask - 1.0) <= 0.08, "G2 %s: %.2f m/s, asked %.2f" % [w[0], _mean(a, "v"), ask])
		var e := _ends(a, "ahead"); _say(e.y - e.x >= 0.14 and e.y - e.x <= 0.60, "G3 %s: %d cm to and fro in the picture" % [w[0], roundi((e.y - e.x) * 100.0)])
	var acc := 0.0; var s := _of(5.0, 11.0) + _of(18.0, 24.0)
	for i in range(1, s.size() - 1): if s[i + 1].t - s[i - 1].t < 0.1: acc = maxf(acc, (s[i + 1].cam - 2.0 * s[i].cam + s[i - 1].cam).length() * Engine.physics_ticks_per_second ** 2)
	_say(acc <= 7.0, "G4 the lens is pushed %.1f m/s2 at most" % acc)
	var lv := _mean(_of(18.0, 24.0), "v"); var up := _mean(_of(32.5, 36.0), "v") / lv; var dn := _mean(_of(41.5, 45.0), "v") / lv
	_say(up <= 0.98 and up >= 0.80 and dn >= 1.02 and dn <= 1.20, "G5 climbing %.2f, diving %.2f of the level" % [up, dn])
	var o := _of(49.0, 53.0); var way: float = (o[-1].p as Vector3).distance_to(o[0].p); var brake := 0.0
	for i in range(1, o.size()): brake = maxf(brake, (o[i - 1].v - o[i].v) * Engine.physics_ticks_per_second)
	_say(way >= 1.0 and brake <= 6.0, "G6 let go she glides %.1f m, slowed by %.1f m/s2 at most" % [way, brake])
	print("girl weight: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)
