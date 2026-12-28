## M04 her hands at work on the water 0.1.0 (28 Dec 2026, Gary on the scull that turns her: "Her hands and fingers also need to do something when sculling. Right now they are limp").
## Limp was: the hand hung on behind its wrist while the arm swept it (bent back 21 degrees from the first moment to the last), in the hover it kept its line with the forearm to within 2 degrees, and all its fingers one
## half closed shape. A swimmer's hand leads: the wrist is set before the arm goes back, the palm tilts to its way like a propeller's blade (thumb down on the way out, little finger down on the way in) and turns over at each end
## before the arm does; the fingers open for the water, close to a shallow cup, about 10 degrees apart, and let go of it one after another (plans/girl_body/turn_scull_dec27/SOURCES.md).
## Portable core (no nodes, no rendering). Turns the hand about its wrist only, on the finished arm and before the forearm's own limit; the wrist stays where it is. What the fingers shall do goes to hand_rig.gd as `fingers`.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const AHEAD := 0.14                    # s: her hand answers where the arm will be going so much later: it turns over before the arm does
const SWEEP_V := 0.085                 # m/s of the wrist, in or out: from about here it is a sweep and not a drift
const SMOOTH := 0.05                   # s: half life of the speed she feels in her wrist
const BLADE := 0.54                    # rad: the palm's tilt to its way as she holds herself in place
const NEAR := Vector2(0.10, 0.42)      # m over the sand: from y down her hand tilts less and less, from x it lies flat over it, ready to be set down
const LEVEL := 0.75                    # how far the hand lies level then, though the forearm slopes
const BACK := 0.60                     # rad the wrist bends back at most for it,
const DOWN := 0.03                     # ... and toward the palm: a hand hanging down from its wrist is the limp hand
const SET := 0.11                      # rad: and a little back at all times, the fingertips up, the heel of the hand on the water
const SIDE := 0.26                     # rad: the hand goes ahead of its wrist, to the little finger's side on the way out, to the thumb's on the way in
const SCOOP := 0.16                    # rad: and dips as it turns over
const ROUND := 0.10                    # s: half life of the blade's turning over
const TAKE := Vector2(0.32, 0.22)      # s: half life of her hand's taking up this work, and of leaving it: coming off the sand it settles first
const WRIST := 0.055                   # s: ... of the wrist's bend
const FAR := Vector2(2.2, 2.9)         # rad: a palm that faces quite another way is not hers to turn now
## the scull that turns her: the wrist's bend (rad, + back) and what the fingers do, at u of the scull (turn_scull.gd): [u, bend, curl, spread, cup]
const TURN := [[-0.40, 0.0, 0.22, 0.30, 0.0], [-0.10, 0.34, 0.02, 0.95, 0.0], [0.07, 0.40, 0.02, 1.0, 0.0], [0.20, 0.15, 0.13, 0.24, 9.0], [0.34, -0.17, 0.16, 0.22, 12.0], [0.58, -0.22, 0.20, 0.22, 12.0], [0.71, -0.43, 0.32, 0.26, 6.0], [0.85, 0.06, 0.06, 0.85, 0.0], [1.0, 0.0, 0.22, 0.30, 0.0]]
const INNER := 0.3                     # her inner hand, close before her chest, bends less until it lets go: its way turns under it
## as she holds herself in place: mid sweep, turning over: [curl, spread, cup]
const HOLD := [0.16, 0.30, 8.0]
const OVER := [0.07, 0.80, 0.0]
const CAMBER := 9.0                    # deg: the fingers on the side the hand goes to lie higher, the last ones lower: the blade is a little twisted

var fingers := {}                      # "L", "R" -> [how much of the hand is at work, curl, spread, cup (deg at the knuckles), camber (deg, + the little finger's side lower)]
var bend := {"L": 0.0, "R": 0.0}       # rad the wrist is bent back by this, for tests
var tilt := {"L": 0.0, "R": 0.0}       # -1 on the way in .. 1 on the way out
var _was := {}
var _v := {}
var _s := {}
var _calm := {}                        # how far her hand has come to itself since it took this up: until then its blade does not follow every wobble

## the scull's wrist and fingers at u
static func turning(u: float) -> Array:
	var i := 0
	while i < TURN.size() - 2 and u > float(TURN[i + 1][0]): i += 1
	var a: Array = TURN[i]; var b: Array = TURN[i + 1]; var k := smoothstep(float(a[0]), float(b[0]), u); var out := []
	for j in range(1, 5): out.append(lerpf(a[j], b[j], k))
	return out

func _spring(key: String, to: float, hl: float, dt: float) -> float:
	var q: Vector2 = _s.get(key, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, hl, dt); _s[key] = q; return q.x

## skel: her finished arms; scull: turn_scull.gd; hold: "L", "R" -> 0..1 how much that hand holds her in place; free: 0..1 how far nothing else wants the hand; clear: ... or has it already
func step(skel: Dictionary, scull, hold: Dictionary, free: Dictionary, clear: Dictionary, get_floor, dt: float) -> void:
	var cb := (skel["spine_03"] as Transform3D).basis.orthonormalized(); var chest := (skel["spine_03"] as Transform3D).origin; fingers = {}
	for s: String in ["L", "R"]:
		var sd := s.to_lower(); var sg := -1.0 if s == "L" else 1.0; var hx: Transform3D = skel["hand_" + sd]; var fd := (hx.origin - (skel["lowerarm_" + sd] as Transform3D).origin).normalized(); var hb := hx.basis.orthonormalized()
		# how fast the wrist goes out from her side, and where that will be a moment on
		var out: float = (cb.inverse() * (hx.origin - chest)).x * sg; var v0: Vector2 = _v.get(s, Vector2.ZERO); var v := (out - float(_was.get(s, out))) / maxf(dt, 1e-4); _was[s] = out
		var k := 1.0 - exp(-dt * 0.6931 / SMOOTH); var v1 := lerpf(v0.x, v, k); _v[s] = Vector2(v1, lerpf(v0.y, (v1 - v0.x) / maxf(dt, 1e-4), k)); var way := tanh((v1 + clampf((_v[s] as Vector2).y * AHEAD, -0.25, 0.25)) / SWEEP_V)
		var f := clampf(float(free.get(s, 1.0)), 0.0, 1.0); var t: float = scull.w * f if scull.on else 0.0; var ask := clampf(float(hold.get(s, 0.0)), 0.0, 1.0) * f; var had: float = (_s.get(s + "h", Vector2.ZERO) as Vector2).x
		var h := clampf(_spring(s + "h", ask, TAKE.x if ask > had else TAKE.y, dt), 0.0, 1.0) * float(clear.get(s, 1.0)) * (1.0 - t); _calm[s] = 0.0 if h < 0.02 else maxf(float(_calm.get(s, 0.0)), smoothstep(0.3, 0.9, h)); way = _spring(s + "way", way * float(_calm[s]), ROUND, dt); tilt[s] = way
		var fy: float = get_floor.call(hx.origin.x, hx.origin.z) if get_floor != null else NAN; var low := smoothstep(NEAR.x, NEAR.y, hx.origin.y - fy) if is_finite(fy) else 1.0
		var over := 1.0 - minf(1.0, way * way * 1.4)
		var back := 0.0; var side := 0.0; var want := [HOLD[0], HOLD[1], HOLD[2], 0.0]
		if h > 1e-3:
			# holding herself in place: the palm down on the water, tilted to its way, the hand level
			var cs := Vector3(cb.x.x, 0.0, cb.x.z).normalized() * sg; var a := BLADE * way * low; var z := Vector3.UP * cos(a) - cs * sin(a); z = z - fd * z.dot(fd)
			if z.length() > 0.2:
				var z0 := hb.z - fd * hb.z.dot(fd); var d := z0.normalized().signed_angle_to(z.normalized(), fd); d *= h * lerpf(0.3, 1.0, low) * (1.0 - smoothstep(FAR.x, FAR.y, absf(d))) * smoothstep(0.2, 0.6, z.length()); hb = Basis(fd, d) * hb
			back = h * (clampf(-asin(clampf(fd.y, -1.0, 1.0)) * LEVEL, -DOWN, BACK) + SET - SCOOP * over) * lerpf(0.2, 1.0, low); side = h * SIDE * way * low
			for j in 3: want[j] = lerpf(HOLD[j], OVER[j], over)
			want[3] = -CAMBER * way * (1.0 if way > 0.0 else 0.4)     # (her fingers lie a little more bent toward the little one anyway)
		if t > 1e-3:
			var q := turning(scull.u); if q[0] < 0.0 and sg != scull.side: q[0] *= lerpf(INNER, 1.0, smoothstep(0.55, 0.70, scull.u))
			back = lerpf(back, q[0], t); side *= 1.0 - t; var m := t / maxf(t + h, 1e-3)
			for j in 3: want[j] = lerpf(want[j], q[j + 1], m)
			want[3] *= 1.0 - m
		back = _spring(s + "b", back, WRIST, dt); side = _spring(s + "s", side, WRIST, dt); bend[s] = back
		if absf(back) + absf(side) > 1e-4: hb = Basis(hb.z, side * -sg) * Basis(hb.x, back) * hb      # (the little finger's side: about the back of the hand)
		skel["hand_" + sd] = Transform3D(hb.orthonormalized(), hx.origin)
		if t + h > 0.01: fingers[s] = [clampf(t + h, 0.0, 1.0)] + want
