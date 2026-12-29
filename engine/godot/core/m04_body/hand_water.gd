## M04 her hands at work on the water 0.2.0 (28 Dec 2026, Gary on the scull that turns her: "Her hands and fingers also need to do something when sculling. Right now they are limp"; on 0.1.0: "Right direction. But also for all 6dof
## swimming too", and more movement).
## Limp was: the hand hung on behind its wrist while the arm swept it, and all its fingers were one half closed shape, in the scull, in the hover and in every stroke (wrist 10 degrees toward the palm from the first moment to the last,
## the palm 70 degrees off its way in the pull). A swimmer's hand leads. ONE RULE for every way she swims, ahead, back, sideways, up, down, turning: while it presses the palm faces the way it goes, as far as a wrist can; coming back the hand
## goes edge on, long, fingertips first; the fingers open for the water, close to a shallow cup as they press and let go of it one after another. At speed, her arms at her sides, her hands steer her. Rules and sources: plans/girl_body/turn_scull_dec27/SOURCES.md.
## Portable core (no nodes, no rendering). Turns the hand about its wrist only, on the finished arm and before the forearm's own limit; the wrist stays where it is. What the fingers shall do goes to hand_rig.gd as `fingers`.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const AHEAD := 0.14                    # s: her hand answers where the arm will be going so much later: it turns over before the arm does
const SWEEP_V := 0.085                 # m/s of the wrist, in or out: from about here it is a sweep and not a drift
const SMOOTH := 0.05                   # s: half life of the speed she feels in her wrist
const BLADE := 0.72                    # rad: the palm's tilt to its way as she holds herself in place
const NEAR := Vector2(0.10, 0.42)      # m over the sand: from y down her hand tilts less and less, from x it lies flat over it, ready to be set down
const LEVEL := 0.75                    # how far the hand lies level then, though the forearm slopes
const BACK := 0.70                     # rad the wrist bends back at most for it,
const DOWN := 0.03                     # ... and toward the palm: a hand hanging down from its wrist is the limp hand
const SET := 0.16                      # rad: and a little back at all times, the fingertips up, the heel of the hand on the water
const SIDE := 0.36                     # rad: the hand goes ahead of its wrist, to the little finger's side on the way out, to the thumb's on the way in
const SCOOP := 0.30                    # rad: and dips as it turns over
const ROUND := 0.10                    # s: half life of the blade's turning over
const TAKE := Vector2(0.32, 0.22)      # s: half life of her hand's taking up this work, and of leaving it: coming off the sand it settles first
const COME := 0.45                     # s: ... and only then does its blade follow its way
const WRIST := 0.055                   # s: ... of the wrist's bend
const FAR := Vector2(2.2, 2.9)         # rad: a palm that faces quite another way is not hers to turn now
const PRESS := Vector2(-0.75, 0.95)    # rad: how far her wrist bends to keep the palm on the water, toward the palm and back,
const FIRM := 0.80                     # ... of what it would take
## what the wrist adds (rad, + back), how far the palm turns to its way, and the fingers, at u of each thing her arms do: [u, bend, face, curl, spread, cup]
## the scull that turns her (turn_scull.gd turns the palm)
const TURN := [[-0.40, 0.0, 0, 0.22, 0.30, 0], [-0.10, 0.44, 0, 0.0, 1.0, 0], [0.07, 0.58, 0, 0.0, 1.0, 0], [0.20, 0.20, 0, 0.12, 0.26, 10], [0.34, -0.20, 0, 0.17, 0.20, 14], [0.58, -0.26, 0, 0.22, 0.20, 14], [0.71, -0.62, 0, 0.44, 0.34, 6], [0.85, 0.12, 0, 0.03, 0.90, 0], [1.0, 0.0, 0, 0.22, 0.30, 0]]
## her stroke ahead, up, down (body_rig.gd _as_u: 0 the pull's end): it lets go, slips forward long and shut, arrives with its fingertips up, lies long on the ride, cocks and opens, takes the water, presses
const STROKE := [[0.0, -0.10, 0.5, 0.26, 0.34, 4], [0.06, -0.50, 0.0, 0.36, 0.55, 0], [0.14, -0.20, 0.0, 0.18, 0.20, 0], [0.22, 0.02, 0.0, 0.02, 0.04, 0], [0.31, 0.34, 0.0, 0.0, 0.70, 0], [0.44, 0.12, 0.0, 0.13, 0.26, 0], [0.60, 0.16, 0.0, 0.10, 0.22, 0],
	[0.73, 0.52, 0.2, 0.0, 1.0, 0], [0.80, 0.20, 0.7, 0.04, 0.85, 4], [0.87, 0.0, 1.0, 0.15, 0.24, 13], [0.95, 0.0, 1.0, 0.20, 0.20, 13]]
## back and sideways (water_ways.gd turns the palm): it presses from 0 to 0.42, goes back edge on, and cocks for the next
const WAY := [[0.0, 0.0, 0, 0.02, 0.95, 2], [0.12, 0.0, 0, 0.14, 0.26, 12], [0.34, 0.0, 0, 0.20, 0.22, 13], [0.46, -0.30, 0, 0.34, 0.50, 2], [0.62, -0.42, 0, 0.26, 0.18, 0], [0.78, 0.10, 0, 0.06, 0.40, 0], [0.90, 0.40, 0, 0.0, 1.0, 0]]
const INNER := 0.3                     # her inner hand, close before her chest, bends less until it lets go: its way turns under it
## as she holds herself in place: mid sweep, turning over: [curl, spread, cup]
const HOLD := [0.22, 0.24, 11.0]
const OVER := [0.02, 1.0, 0.0]
const CAMBER := 11.0                   # deg: the fingers on the side the hand goes to lie higher, the last ones lower: the blade is a little twisted
## at speed with her arms at her sides: two fins
const FIN_V := Vector2(1.0, 2.6)       # m/s: from x her hands lie long in the stream, from y in full
const FIN := [0.13, 0.20]              # the fingers: long, nearly shut
const FIN_TURN := 0.42                 # rad the hand opens from her side per rad/s of turning, on the side she turns to,
const FIN_NOD := 0.30                  # ... both, as she noses up or down,
const FIN_ROLL := 0.34                 # ... one up, one down, as she rolls
const FIN_MOST := 0.62
const FIN_LIVE := Vector2(0.09, 0.07)  # rad: they are never quite still: up and down, in and out

## (Gary 28 Dec: "Feeling of graceful fingers, tactile. She wants to touch. The water.") no hand moves its fingers as one: at ease the index and the little finger lie a little lifted, the two between them lower;
## and as the wrist turns each finger follows it a little after the one before
const GRACE := [-0.05, 0.03, 0.04, -0.08, 0.06]      # curl, index .. little finger, thumb: what each lies off the row while the hand does not press
const FOLLOW := 0.42                   # curl per rad: how far a finger stays behind the wrist's turn,
const AFTER := 0.050                   # s: and how much later each one comes than the one before
const FEEL := 0.045                    # curl: at ease they are never still, each on its own slow wave, one after the other
const PLAY := Vector2(0.095, 0.055)    # curl: ... and holding herself in place they play on the water, a slower and a quicker ripple through the row (29 Dec 2026, Gary: "The fingers can be as lively as before": her hands now
const PLAY_W := Vector2(2.7, 4.4)      # rad/s: turn over half as often, and with that alone her fingers moved half as much)
const PLAY_FAN := 0.16                 # ... and open and close a little with it
const LINGER := 1.7                    # x: how much longer the row takes to open and to let go than fingers that press

var fingers := {}                      # "L", "R" -> [how much of the hand is at work, curl, spread, cup (deg at the knuckles), camber (deg, + the little finger's side lower), each finger's own curl beside it [index .. little, thumb], how slowly they follow one another (x)]
var bend := {"L": 0.0, "R": 0.0}       # rad the wrist is bent back by this, for tests
var tilt := {"L": 0.0, "R": 0.0}       # -1 on the way in .. 1 on the way out
var press := {"L": 0.0, "R": 0.0}      # 0..1: this hand presses on the water now, for tests
var _was := {}
var _v := {}
var _at := {}
var _w := {}
var _s := {}
var _late := {}
var _t := 0.0
var _calm := {}                        # how far her hand has come to itself since it took this up: until then its blade does not follow every wobble

## the wrist and fingers at u of a table
static func at(tab: Array, u: float, round := false) -> Array:
	var n := tab.size(); var i := 0
	while i < n - (1 if round else 2) and u > float(tab[(i + 1) % n][0]) + (1.0 if i + 1 == n else 0.0): i += 1
	var a: Array = tab[i]; var b: Array = tab[(i + 1) % n]; var k := smoothstep(float(a[0]), float(b[0]) + (1.0 if i + 1 == n else 0.0), u); var out := []
	for j in range(1, 6): out.append(lerpf(a[j], b[j], k))
	return out

func _spring(key: String, to: float, hl: float, dt: float) -> float:
	var q: Vector2 = _s.get(key, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, hl, dt); _s[key] = q; return q.x

## skel: her finished arms; scull: turn_scull.gd; ways: water_ways.gd; hold: "L", "R" -> 0..1 how much that hand holds her in place; free: 0..1 how far nothing else wants the hand; clear: ... or has it already
## swim: {"w": her stroke's share, "u": where in it, "v": her speed (m/s), "turn": how fast she turns in her own frame (rad/s: nose up, to her left, over to her left)}
func step(skel: Dictionary, scull, ways, swim: Dictionary, hold: Dictionary, free: Dictionary, clear: Dictionary, get_floor, dt: float) -> void:
	var cb := (skel["spine_03"] as Transform3D).basis.orthonormalized(); var chest := (skel["spine_03"] as Transform3D).origin; fingers = {}; _t += dt
	for s: String in ["L", "R"]:
		var sd := s.to_lower(); var sg := -1.0 if s == "L" else 1.0; var hx: Transform3D = skel["hand_" + sd]; var fd := (hx.origin - (skel["lowerarm_" + sd] as Transform3D).origin).normalized(); var hb := hx.basis.orthonormalized()
		# how fast the wrist goes out from her side, and where that will be a moment on
		var loc := cb.inverse() * (hx.origin - chest); var out: float = loc.x * sg; var v0: Vector2 = _v.get(s, Vector2.ZERO); var v := (out - float(_was.get(s, out))) / maxf(dt, 1e-4); _was[s] = out
		var k := 1.0 - exp(-dt * 0.6931 / SMOOTH); var v1 := lerpf(v0.x, v, k); _v[s] = Vector2(v1, lerpf(v0.y, (v1 - v0.x) / maxf(dt, 1e-4), k)); var way := tanh((v1 + clampf((_v[s] as Vector2).y * AHEAD, -0.25, 0.25)) / SWEEP_V)
		var go: Vector3 = (_w.get(s, Vector3.ZERO) as Vector3).lerp((loc - (_at.get(s, loc) as Vector3)) / maxf(dt, 1e-4), 1.0 - exp(-dt * 0.6931 / 0.025)); _w[s] = go; _at[s] = loc
		var f := clampf(float(free.get(s, 1.0)), 0.0, 1.0); var t: float = scull.w * f if scull.on else 0.0; var y: float = (ways.w * f if ways != null and ways.on else 0.0) * (1.0 - t); var c: float = clampf(float(swim.get("w", 0.0)), 0.0, 1.0) * f * (1.0 - t) * (1.0 - y); var busy := t + y + c
		var ask := clampf(float(hold.get(s, 0.0)), 0.0, 1.0) * f; var had: float = (_s.get(s + "h", Vector2.ZERO) as Vector2).x
		var h := clampf(_spring(s + "h", ask, TAKE.x if ask > had else TAKE.y, dt), 0.0, 1.0) * float(clear.get(s, 1.0)) * (1.0 - busy); _calm[s] = 0.0 if h < 0.02 else minf(1.0, float(_calm.get(s, 0.0)) + dt / COME * smoothstep(0.3, 0.9, h)); way = _spring(s + "way", way * float(_calm[s]), ROUND, dt); tilt[s] = way
		var fin := smoothstep(FIN_V.x, FIN_V.y, float(swim.get("v", 0.0))) * f * (1.0 - busy) * (1.0 - h); fin = clampf(_spring(s + "f", fin, 0.12, dt), 0.0, 1.0)
		var fy: float = get_floor.call(hx.origin.x, hx.origin.z) if get_floor != null else NAN; var low := smoothstep(NEAR.x, NEAR.y, hx.origin.y - fy) if is_finite(fy) else 1.0
		var over := 1.0 - minf(1.0, way * way * 1.4); var lively := 0.0
		var back := 0.0; var side := 0.0; var want := [0.0, 0.0, 0.0, 0.0]; var all := 0.0; press[s] = 0.0
		if h > 1e-3:
			# holding herself in place: the palm down on the water, tilted to its way, the hand level
			var cs := Vector3(cb.x.x, 0.0, cb.x.z).normalized() * sg; var a := BLADE * way * low; var z := Vector3.UP * cos(a) - cs * sin(a); z = z - fd * z.dot(fd)
			if z.length() > 0.2:
				var z0 := hb.z - fd * hb.z.dot(fd); var d := z0.normalized().signed_angle_to(z.normalized(), fd); d *= h * lerpf(0.3, 1.0, low) * (1.0 - smoothstep(FAR.x, FAR.y, absf(d))) * smoothstep(0.2, 0.6, z.length()); hb = Basis(fd, d) * hb
			back = h * (clampf(-asin(clampf(fd.y, -1.0, 1.0)) * LEVEL, -DOWN, BACK) + SET - SCOOP * over) * lerpf(0.2, 1.0, low); side = h * SIDE * way * low
			for j in 3: want[j] += h * lerpf(HOLD[j], OVER[j], over)
			want[1] += h * low * PLAY_FAN * (1.0 - over) * sin(_t * 2.1 + (0.0 if s == "L" else 1.9)); lively = h * low
			want[3] += -h * CAMBER * way * (1.0 if way > 0.0 else 0.4)     # (her fingers lie a little more bent toward the little one anyway)
			all += h
		if t > 1e-3:
			var q := at(TURN, scull.u); if q[0] < 0.0 and sg != scull.side: q[0] *= lerpf(INNER, 1.0, smoothstep(0.55, 0.70, scull.u))
			var p: float = (scull.fingers.get(s, Vector2.ZERO) as Vector2).x; back += t * (q[0] * (1.0 - 0.5 * p if q[0] > 0.0 else 1.0) + _firm(_square(hb, fd, cb * go, p)) * 1.25); press[s] = p * f; all += t
			for j in 3: want[j] += t * q[j + 2]
		if y > 1e-3:
			var q := at(WAY, ways.moment(s), true); var p: float = (ways.fingers.get(s, Vector2.ZERO) as Vector2).x; press[s] = maxf(press[s], p)
			back += y * float(q[0]) + _square(hb, fd, ways.facing[s], p * f); all += y
			for j in 3: want[j] += y * q[j + 2]
		if c > 1e-3:
			# her stroke: the swimmer it was made from holds the palm to the side of its way and the hand down from the wrist: hers turns to the water by the forearm's roll, then by the wrist
			var q := at(STROKE, float(swim.u), true); var p: float = float(q[1]) * smoothstep(0.35, 1.1, go.length()); var to := (cb * (go.normalized() - Vector3(0, 0.6, 0))).normalized(); press[s] = maxf(press[s], p * c)
			var z := -(to - fd * to.dot(fd)); var d := 0.0
			if p > 1e-3 and z.length() > 0.15: d = hb.z.slide(fd).normalized().signed_angle_to(z.normalized(), fd); d *= p * (1.0 - smoothstep(FAR.x, FAR.y, absf(d))) * smoothstep(0.15, 0.5, z.length())
			d = _spring(s + "r", d * c, 0.05, dt); hb = Basis(fd, d) * hb
			back += c * (float(q[0]) + asin(clampf((hb.inverse() * fd).z, -1.0, 1.0)) * 0.9) + _square(hb, fd, to, p * c); all += c
			for j in 3: want[j] += c * q[j + 2]
		elif _s.has(s + "r"): _s.erase(s + "r")
		if fin > 1e-3:
			# two fins at her sides: the hand on the side she turns to opens, both open as she noses up or down, one up and one down as she rolls; and they are never quite still
			var r: Vector3 = swim.get("turn", Vector3.ZERO); var n := 0.0 if s == "L" else 1.7
			back += fin * (clampf(maxf(0.0, -r.y * sg) * FIN_TURN + absf(r.x) * FIN_NOD, 0.0, FIN_MOST) + FIN_LIVE.x * (0.6 + sin(_t * 2.3 + n) * 0.6 + sin(_t * 3.7 + n * 2.0) * 0.4))
			side += fin * (clampf((r.z * sg + r.x) * FIN_ROLL, -0.35, 0.35) + FIN_LIVE.y * sin(_t * 1.7 + n * 1.3))
			want[0] += fin * (FIN[0] + 0.05 * sin(_t * 1.3 + n)); want[1] += fin * (FIN[1] + 0.35 * clampf(absf(r.y) + absf(r.x), 0.0, 1.0)); all += fin
		if all > 1e-3:
			for j in 4: want[j] /= all
		back = _spring(s + "b", back, WRIST, dt); side = _spring(s + "s", side, WRIST, dt); bend[s] = back
		if absf(back) + absf(side) > 1e-4: hb = Basis(hb.z, side * -sg) * Basis(hb.x, back) * hb      # (the little finger's side: about the back of the hand)
		skel["hand_" + sd] = Transform3D(hb.orthonormalized(), hx.origin)
		var each := []; var lag := back; var ease: float = 1.0 - clampf(press[s], 0.0, 1.0)
		for i in 5:
			var key := "%s%d" % [s, i]; lag = lerpf(float(_late.get(key, lag)), lag, 1.0 - exp(-dt / AFTER)); _late[key] = lag
			each.append(GRACE[i] * ease + clampf((back - lag) * FOLLOW, -0.16, 0.30) + FEEL * ease * sin(_t * 1.9 - 0.75 * i + (0.0 if s == "L" else 2.1)) * (0.7 + 0.3 * sin(_t * 0.53 + i))
				+ lively * ease * (PLAY.x * sin(_t * PLAY_W.x - 0.85 * i + (0.0 if s == "L" else 1.3)) * (0.75 + 0.25 * sin(_t * 0.37 + i)) + PLAY.y * sin(_t * PLAY_W.y - 1.1 * i + (0.6 if s == "L" else 2.7)) * (0.6 + 0.4 * sin(_t * 0.61 - 0.7 * i))))
		if all > 0.01: fingers[s] = [clampf(all, 0.0, 1.0)] + want + [each, lerpf(1.0, LINGER, ease)]

## a hand the water bends back behind its wrist is the limp hand: none of that while she turns
static func _firm(x: float) -> float: return minf(x, 0.0)

## the bend that sets the palm square to its way (world), as far as a wrist goes, by how hard it presses
static func _square(hb: Basis, fd: Vector3, way: Vector3, p: float) -> float:
	if p <= 1e-3 or way.length() < 0.05: return 0.0
	var n := way.normalized(); return clampf(atan2(n.dot(fd), maxf(0.35, absf(n.dot(hb.z)))) * FIRM, PRESS.x, PRESS.y) * p * smoothstep(0.05, 0.5, way.length())
