## One blink (core/m04_body/blink.gd; 28 Dec 2026, Gary: "More natural, more weight, less robotic"), 400 of them, drawn at 60 pictures a second.
##   B1 a common one: down in 40 to 170 ms (with its lag), open again (95 %) 170 to 680 ms after the start; lifting takes at least twice as long as falling
##   B2 it never hops: open at the start and at the end, and as it opens each picture's step is smaller than a third of the way
##   B3 the last stretch is soft: over the last tenth of the way up the lid moves at less than a third of its best speed upwards
##   B4 no two alike: the slowest of nine common ones takes at least 1.4 times as long as the quickest; pairs, slow ones and short ones all come
##   B5 a short one still closes two thirds of the eye; three in four close nearly all of it
##   B6 between two blinks 1.4 to 9 s, most 2 to 5, 11 to 20 a minute; her brows sink after the lid, not with it
##   B7 one lid behind: in 20 to 40 of 100 blinks by 7 to 30 ms, never a wink (the two eyes at least a tenth and at most 45 hundredths apart for a moment); in the rest by 6 ms at most
##   B8 alert or out of breath she blinks quicker than at ease, by a tenth or more
## Run: godot --headless --path . -s res://tests/test_blink.gd      planted fault: AO_BLINK=0 (the blink before: 50 ms down, 10 shut, 90 up) B1, B3, B4 and B7 must fail
extends SceneTree
const Blink := preload("res://core/m04_body/blink.gd")
var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1
func _at(b, t: float) -> Vector2: return b.at(t)
func _initialize() -> void:
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var kinds := {}; var falls := []; var opens := []; var hop := 0.0; var soft := 0.0; var apart := [9.0, 0.0]; var least := 1.0; var whole := 0; var ends := 0.0
	for n in 400:
		var b = Blink.new(rng, "spont", 0.0); var top := 0.0; var down := 0.0; var up := 0.0; var best := 0.0; var late := 0.0; var was := 0.0; var t := 0.0; kinds[b.kind] = int(kinds.get(b.kind, 0)) + 1
		while t < b.ends: var y := _at(b, t).x; top = maxf(top, y); t += 0.001
		t = 0.0
		while t < b.ends + 0.05:
			var y := _at(b, t).x; var v := (y - was) / 0.001
			if down == 0.0 and y > 0.97 * top: down = t
			if down > 0.0 and v < 0.0 and b.kind != "pair": best = maxf(best, -v); late = maxf(late, -v) if y < 0.10 * top and y > 0.01 else late
			if y > 0.05 * top: up = t
			was = y; t += 0.001
		ends = maxf(ends, maxf(_at(b, 0.0).x, _at(b, b.ends).x)); least = minf(least, top); whole += int(top > 0.9)
		if b.kind != "pair": soft = maxf(soft, late / best); var p := 0.0; while p < b.ends: hop = maxf(hop, _at(b, p).x - _at(b, p + 1.0 / 60.0).x); p += 1.0 / 60.0
		if b.kind == "": falls.append(down); opens.append(up)
		var l: float = maxf(b._late.x, b._late.y); apart = [minf(apart[0], l), maxf(apart[1], l)]
	falls.sort(); opens.sort(); var k: int = falls.size() - 1; var q: float = opens[k * 9 / 10] - opens[k / 10]
	_say(falls[0] > 0.040 and falls[k] < 0.170 and opens[0] > 0.17 and opens[k] < 0.68 and (opens[k / 2] - falls[k / 2]) > 2.0 * falls[k / 2], "B1 down in %.0f to %.0f ms, open after %.0f to %.0f" % [falls[0] * 1000, falls[k] * 1000, opens[0] * 1000, opens[k] * 1000])
	_say(ends < 0.001 and hop < 0.34, "B2 open at both ends, the biggest step up is %.2f of the way in one picture" % hop)
	_say(soft < 0.334, "B3 over the last tenth the lid moves at %.2f of its best speed" % soft)
	_say(opens[k * 9 / 10] > 1.4 * opens[k / 10] and kinds.size() == 3 and apart[0] >= 0.002, "B4 lengths spread by %.0f ms, kinds %s" % [q * 1000, kinds])
	_say(least > 0.66 and whole > 300, "B5 the shortest closes %.2f of the eye, %d of 400 nearly all" % [least, whole])
	var late := 0; var seen := INF; var wink := 0.0; var gap_ := [9.0, 0.0, 0.0]; var quick := [0.0, 0.0, 0.0]
	for n in 600:
		var b = Blink.new(rng, "spont", 0.0); var l: float = maxf(b._late.x, b._late.y); var most := 0.0; var t := 0.0
		if b.lags:
			while t < b.ends: var y := _at(b, t); most = maxf(most, absf(y.x - y.y)); t += 0.004
			late += 1; seen = minf(seen, most); wink = maxf(wink, most); gap_[0] = minf(gap_[0], l); gap_[1] = maxf(gap_[1], l)
		else: gap_[2] = maxf(gap_[2], l)
		for i in 3: var c = Blink.new(rng, "shift", 0.6 if i == 2 else 0.0, 1.0 if i == 1 else 0.0); quick[i] += (0.05 if c._b.is_empty() else c._b[0][1]) / 600.0
	_say(late > 120 and late < 240 and gap_[0] > 0.007 and gap_[1] < 0.030 and seen > 0.1 and wink < 0.45 and gap_[2] <= 0.006, "B7 one lid behind in %d of 600, by %.0f to %.0f ms, the eyes %.2f to %.2f apart; in the rest %.0f ms at most" % [late, gap_[0] * 1000, gap_[1] * 1000, seen, wink, gap_[2] * 1000])
	_say(quick[1] < 0.9 * quick[0] and quick[2] < 0.9 * quick[0], "B8 down in %.0f ms at ease, %.0f alert, %.0f out of breath" % [quick[0] * 1000, quick[1] * 1000, quick[2] * 1000])
	var g := []; var sum := 0.0; for i in 4000: g.append(Blink.gap(rng)); sum += g[-1]
	g.sort(); var mid := g.filter(func(x): return x > 2.0 and x < 5.0).size(); var x := Vector2.ZERO; var peak := 0.0; var when := 0.0; var t := 0.0
	while t < 0.6: x = Blink.drag(x, 1.0 if t > 0.08 and t < 0.12 else 0.0, 0.005); when = t if x.x > peak else when; peak = maxf(peak, x.x); t += 0.005
	_say(g[0] >= 1.4 and g[-1] <= 9.0 and mid > 2000 and 60.0 / (sum / 4000) > 11.0 and 60.0 / (sum / 4000) < 20.0 and when > 0.115, "B6 gaps %.1f to %.1f s, half at %.1f, %.0f a minute; the brows are lowest %.0f ms after the lid's rest began" % [g[0], g[-1], g[2000], 60.0 / (sum / 4000), (when - 0.08) * 1000])
	quit(1 if bad else 0)
