## The flight of thrown water, the game's side (0.2.0: the wind carries it, stronger throws; 0.1.0, bubble and splash thread, 28 Dec 2026): the very drops look/splash_drops.gdshader draws, worked out again from a row and a number,
## for the ones that leave a mark where they land and for the tests. Keep the two in step (tests/test_splash.gd SP4 compares them by the picture).
class_name SplashFlight
extends RefCounted

const EACH := 24
static var wind := Vector3.ZERO      # m/s over the water (SeaTouch.blow)
const BLOWN := [0.6, 0.35]      # how much of it a drop and a clot meet: close over the waves the air is slower, and a clot shields its own middle
static func life(u: float) -> float: return clampf(2.5 + 0.25 * (u - 4.0), 2.5, 6.0)      # s a row is drawn: until its last drop is down
const M := 0xFFFFFFFF

static func mix_(h: int) -> int:
	h = (h ^ (h >> 16)) & M; h = (h * 2246822519) & M; h = h ^ (h >> 13); h = (h * 3266489917) & M; return h ^ (h >> 16)
static func rnd(a: int, b: int) -> float: return float(mix_((((a * 747796405) & M) + ((b * 2891336453) & M) + 1013904223) & M) >> 8) / 16777216.0
static func wave(a: float, n: int, who: int) -> float:
	var x := fposmod(a / TAU, 1.0) * n; var i := floori(x); var f := x - i; f = f * f * (3.0 - 2.0 * f)
	return lerpf(rnd(who, i), rnd(who, (i + 1) % n), f)
static func finger(a0: float, q: Dictionary) -> float:
	var w := int(q.who); var a := a0 + (0.45 * sin(q.clock * 2.3 + w) + 0.2 * sin(q.clock * 5.9) if q.kind == 3 else 0.0); var big := wave(a, 4, w); var mid := wave(a + 0.7, 9, w + 77); var fine := wave(a, 23, w + 191)
	var f := 0.28 + 0.98 * big * big * big + 0.42 * mid * mid + 0.24 * fine * fine; if q.kind == 3: f = lerpf(f, 0.75, 0.55)
	return 1.8 * tanh(f * (1.0 + float(q.bias) * cos(a0 - float(q.lean))) / 1.8)
static func gather(a: float, q: Dictionary, by: float) -> float: return a + clampf((finger(a + 0.16, q) - finger(a - 0.16, q)) * by, -0.30, 0.30)
static func fly(p: Vector3, v: Vector3, k: float, t: float, air := Vector3.ZERO) -> Vector3: var e := (1.0 - exp(-k * t)) / k; var w := Vector3(0, -9.81 / k, 0) + air; return p + (v - w) * e + w * t

## what runs off a body her size: a few uneven strings, RUN_EACH drops of a row and not all of them
const RUN_EACH := 11
static func runs(q: Dictionary) -> bool: return q.kind == 2 and q.r < 0.6
## drop j of a row: where it starts, its speed, the drag's rate, its radius, is it a clot
static func drop(q: Dictionary, j: int) -> Dictionary:
	var s := int(q.who * 16.0 + 0.5) * 131; var h1 := rnd(s, j); var h2 := rnd(s, j + 64); var h3 := rnd(s, j + 128); var h4 := rnd(s, j + 192); var h5 := rnd(s, j + 256)
	var off: bool = q.kind == 2; var clot: bool = j % 3 == 0 and not (off and q.r < 0.09); var a := TAU * (j + h1) / EACH; if not off: a = gather(a, q, 0.55 if clot else 0.35)
	var run := runs(q); if run: a = TAU * (((j % 3) + 0.35 * (h1 - 0.5)) / 3.0 + rnd(int(q.who), 900))
	var f := finger(a, q)
	var rise: float = q.rise + (h3 - 0.5) * 0.5; var sp: float = q.u * f * (0.48 + 0.69 * h2 if clot else 0.70 + 0.62 * h2 * h2); var d := Vector3(cos(a), 0, sin(a))
	var v: Vector3 = q.v * (0.80 + 0.25 * h2 if off else 0.40) + sp * (cos(rise) * d + Vector3(0, sin(rise), 0))
	var low := 0.10 + 1.35 * h5; var p: Vector3 = q.at + (Vector3(d.x * cos(low), -sin(low), d.z * cos(low)) if off else d) * float(q.r)      # (what runs off a body leaves from its under side)
	var r: float = q.drop * exp((h4 - 0.62) + 0.6 * (h5 - 0.5)) * (0.40 + 1.5 * h2 * h2 if run else 1.0); var k := 0.9 if clot else clampf(1.6 - 150.0 * r, 0.75, 1.6)
	if clot: r = clampf(q.r * (0.15 + 0.48 * h4 * h4) * (1.15 - 0.62 * h2), 0.012, 0.30 + 0.3 * maxf(q.r - 0.6, 0.0)) * (0.42 if off else 0.45 if q.kind == 3 else 1.0)
	return {"p": p, "v": v, "k": k, "r": r, "clot": clot, "air": wind * (BLOWN[1] if clot else BLOWN[0])}
## s until it is back at the height y (INF: it starts under it and never comes over). Without the air first, then two steps of Newton with it
static func lands(d: Dictionary, y: float) -> float:
	var up: float = d.v.y; var h: float = d.p.y - y; var q := up * up + 19.62 * h; if q <= 0.0: return INF
	var t := (up + sqrt(q)) / 9.81; if t < 0.02: return INF
	for i in 2: var w := -9.81 / float(d.k); var e := exp(-float(d.k) * t); var yy: float = h + (up - w) * (1.0 - e) / d.k + w * t; t -= yy / minf(w + (up - w) * e, -0.3)
	return maxf(t, 0.02)
