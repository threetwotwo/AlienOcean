## ONE BLINK (28 Dec 2026, Gary: "Can blinking be improved also. More natural, more weight, less robotic"). Before, every blink was 50 ms down, 10 shut, 90 up, both
## lids together and nothing else: a switch. What people's lids do (25 people filmed with a fast camera, Kwon et al. 2013, J. R. Soc. Interface; Trutoiu et al. 2011, ACM TAP):
##  - down in 76 ms, its speed one arch; shut 58; open to 97 % 299 ms after the start, then as long again for the last bit. Down is up to half as fast again as up.
##  - about half of all blinks do not close the eye whole. Viewers like whole ones better, so here one in five stops short (never two thirds or less).
##  - viewers call the uneven curve natural (4.6 of 5) and the even one we had less so (4.0).
## Ours: the lid falls (speed one arch, its peak past the middle, as a thing with weight), rests, and is lifted as by a damped spring, so it settles without a stop.
## Kinds: "" a common one; a pair (one in ten: the second falls before the first is open); a slow one (one in six while she is at ease, one in three as she breathes out: the lids are heavy and stay shut a moment); with a turn of the eyes, a little quicker.
## Their speed (Gary, 28 Dec: "and vary the blink speed?"): each blink has its own pace, from a flick (a third quicker) to a lazy one (half as long again), most of them near the middle; quicker while she is alert or works hard, slower at ease.
## One lid behind (Gary, 28 Dec: "can one eye lid lag slightly behind sometimes?"): one blink in four, and half of the slow ones, one lid starts LAG late (less in a quick one) and takes a little longer to come up, so for a moment she looks out of one eye more than the other. In the rest they are 2 to 6 ms apart, too little to see. (Half of what the film he saw had, 22 to 40 ms, which came close to a wink: his card, "Yes, but less lag".) Mostly the same side: people have a lazier lid too.
## Switch: AO_BLINK=0 (the blink before).
extends RefCounted
static var NEW := OS.get_environment("AO_BLINK") != "0"
const FALL := 0.080; const REST := 0.034; const LIFT := 0.044      # s: down, shut, the spring's time (95 % open after 4.7 of it)
const PAIR := 0.10; const SLOW := 0.16; const SHORT := 0.20        # share of them
const PACE := Vector2(0.68, 1.55); const LAG := Vector2(0.011, 0.020); const LAGS := 0.25; const LAZY := 0.75      # quickest and slowest; s one lid may be behind; share of blinks where it is; how often that is her left one
const BROW := 0.16; const BROW_HL := 0.055                         # of a full brow raise: how far her brows sink with a blink, and how far behind they are (s)
const DONE := 7.6                                                  # of the spring's times: the lid is within half a percent of open
var ends := 0.0; var pull := 1.0; var kind := ""
var _b := []      # [start, fall, rest, lift, depth] of one or two
var lags := false; var _late := Vector2.ZERO; var _deep := Vector2.ONE; var _slow := Vector2.ONE

## s from the start of one blink to the next: most come after two to five seconds, a few much later
static func gap(rng: RandomNumberGenerator) -> float: return rng.randf_range(2.0, 6.0) if not NEW else minf(1.4 - 2.7 * log(1.0 - 0.96 * rng.randf()), 9.0)

func _init(rng: RandomNumberGenerator, why: String, effort: float, alert := 0.0, before := "") -> void:
	if not NEW: ends = 0.15; pull = 0.0; return
	var r := rng.randf(); var ease := 1.0 - smoothstep(0.15, 0.40, effort)
	var x := (rng.randf() + rng.randf()) - 1.0 - 0.45 * maxf(alert, 1.0 - ease); var own: float = lerpf(1.0, PACE.y, x) if x > 0.0 else lerpf(1.0, PACE.x, minf(-x, 1.0))
	if why != "shift" and r < SLOW * ease * (2.0 if why == "breath" else 1.0): kind = "slow"      # they come most on a long breath out
	elif why != "shift" and r > 1.0 - PAIR: kind = "pair"
	if kind == before: kind = ""      # never two pairs or two slow ones in a row: that is a tic
	var one := [0.0, FALL * own, REST * rng.randf_range(0.6, 1.5), LIFT * own * rng.randf_range(0.9, 1.15), 1.0]
	if kind == "slow": own = clampf(own, 0.85, 1.25); one = [0.0, FALL * 1.75 * own, REST * rng.randf_range(2.0, 3.6), LIFT * 1.75 * own, 1.0]; pull = 1.7
	elif kind == "" and rng.randf() < SHORT: one[4] = rng.randf_range(0.70, 0.86); one[1] *= 0.9; one[2] *= 0.4; pull = 0.7
	if why == "shift": one[1] *= 0.92; one[3] *= 0.92
	_b.append(one)
	if kind == "pair": one[4] = rng.randf_range(0.80, 1.0); _b.append([one[1] + one[2] + one[3] * rng.randf_range(2.2, 3.4), FALL * own * 0.95, REST * 0.9, LIFT * own * 1.2, 1.0])
	lags = why != "shift" and rng.randf() < (0.5 if kind == "slow" else LAGS); var side := 0 if rng.randf() < (LAZY if lags else 0.5) else 1
	var a: float = rng.randf_range(LAG.x, LAG.y) * clampf(own * (1.4 if kind == "slow" else 1.0), 0.72, 1.4) if lags else rng.randf_range(0.002, 0.006)
	_late[side] = a; _deep[side] = rng.randf_range(0.97, 1.0); _slow[side] = rng.randf_range(1.06, 1.14) if lags else 1.0
	var last: Array = _b[-1]; ends = last[0] + last[1] + last[2] + last[3] * DONE * maxf(_slow.x, _slow.y) + a

static func _one(b: Array, t: float, longer := 1.0) -> float:
	t -= b[0]
	if t <= 0.0: return 0.0
	if t < b[1]: var q := pow(t / b[1], 1.25); return b[4] * q * q * (3.0 - 2.0 * q)
	t -= b[1] + b[2]
	if t <= 0.0: return b[4]
	var u: float = t / (b[3] * longer); return b[4] * (1.0 + u) * exp(-u)

## how far the left and the right lid are down, t seconds after the start
func at(t: float) -> Vector2:
	if not NEW: return Vector2.ONE * (smoothstep(0.0, 1.0, t / 0.05) if t < 0.06 else 1.0 - smoothstep(0.0, 1.0, (t - 0.06) / 0.09))
	var o := Vector2.ZERO
	for side in 2:
		var keep := 1.0
		for b in _b: keep *= 1.0 - _one(b, t - _late[side], _slow[side])      # the second of a pair takes the lid from where it is
		o[side] = (1.0 - keep) * _deep[side]
	return o * (1.0 - smoothstep(ends - 0.03, ends, t))

func told() -> String: return "%s down %d ms%s" % [kind if kind != "" else "common", int(_b[0][1] * 1000.0) if NEW else 50, ", one lid %d ms behind" % int(maxf(_late.x, _late.y) * 1000.0) if lags else ""]      # for films

## what hangs on the lid (her brows) comes after it, as a weight on a spring: [place, speed]
static func drag(was: Vector2, to: float, dt: float) -> Vector2:
	var w := 1.678 / BROW_HL; var x := was.x - to; var j := was.y + w * x; var e := exp(-w * dt); return Vector2(to + (x + j * dt) * e, (was.y - w * j * dt) * e)
