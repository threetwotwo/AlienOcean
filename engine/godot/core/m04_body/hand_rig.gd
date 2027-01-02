## M04 fingers 0.1 (thread "Give the girl real fingers and spine", 12 Dec 2026; ceiling critique r5 section 4:
## "Fingers should deliver first: fingertip contact, a relaxed curl in the carried and trailing hand opening into the
## reach, grip on the dolphin's fin"). Prior work: none to port. Thalassa v20.19 has mitten hands (style/ue5-mannequin.js
## "minimal sculptural hands": only the hand frame, finger names used to find it on a GLB) and fist poses for cockpit
## levers; the parked Girl body thread planned fingers "after 1.0.0" and never built them. Bone names follow the UE5
## mannequin (thumb_01..03, index_01..03, middle, ring, pinky; _l/_r) so the real model maps onto them by name.
##
## Built the way a hand is built: three phalanges per finger hinged at MCP / PIP / DIP (DIP coupled to PIP, ~2/3, as
## the tendons couple them), the resting cascade (each finger from index to pinky a little more flexed), abduction about
## the palm's normal, a thumb on its own CMC axis. What the hand does comes from what the arm and the reflex are doing,
## never a clip:
##  - free in the water: the relaxed hand (~70 deg of flexion summed over a finger), drifting a little on slow sines of
##    its own per hand and per finger (no mirror), and the water's drag on the fingers (palm leading opens them, the
##    back of the hand leading closes them);
##  - a fast stroke: fingers together and slightly cupped;
##  - a reach toward a surface (limb_reflex phase "reaching"): the hand opens and spreads;
##  - on a surface: soft contact (_contact): the pads settle onto it and it pushes the joints back as a pad pressing
##    is pushed (the knuckle most, the middle joint least), never into it; spread to take the load; a hand tipped onto
##    its fingertips holds them long;
##  - riding (pose mode ride*): the fingers wrap the grip;
##  - on land: the relaxed standing hand.
## Off when the rig runs thalassa_exact (the port's golden traces have no fingers). Adds bones to skel only: no hand,
## arm or body pose changes, so every existing check measures what it measured before.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")

## per finger: name, knuckle (hand local: x toward the thumb's side, y along the hand), phalanx lengths, radius at the
## knuckle, abduction per unit spread (deg, + toward the thumb), cascade (extra curl share)
const FINGERS := [
	["index", Vector2(0.0165, 0.060), [0.022, 0.013, 0.010], 0.0064, 9.0, -0.05],
	["middle", Vector2(0.0055, 0.063), [0.024, 0.015, 0.011], 0.0068, 1.5, 0.0],
	["ring", Vector2(-0.0055, 0.060), [0.022, 0.014, 0.010], 0.0062, -5.0, 0.05],
	["pinky", Vector2(-0.0165, 0.054), [0.017, 0.011, 0.009], 0.0054, -11.0, 0.10]]
const KNUCKLE_Z := -0.002
const PLACE := {"index": 0, "middle": 1, "ring": 2, "pinky": 3}
const THUMB_CMC := Vector3(0.017, 0.010, -0.004)   # x toward the thumb's side
const THUMB_LEN := [0.026, 0.016, 0.013]
const THUMB_R := 0.0068
const THUMB_IN := Vector2(0.0, 14.0)       # deg, open .. closed: her own thumb towards the index finger,
const THUMB_UNDER := Vector2(-4.0, 40.0)   # under the palm,
const THUMB_BEND := Vector2(2.0, 34.0)     # and in both its joints
const OWN_CURL := 0.80                     # her own hand rests more open than the mitt these numbers were found on,
const OWN_LONG := Vector2(0.065, 0.64)     # but a stroke makes it long, never flat (least curl, what is added of the curl asked for),
const OWN_ROW := [-0.10, -0.01, 0.06, 0.11]      # the index finger longest, each one after it a little more bent
const OWN_APART := 0.16                    # and its fingers never press each other: the least spread
## joint angles (deg) at curl 0 (open) and curl 1 (closed); DIP follows PIP
const MCP_RANGE := Vector2(-8.0, 82.0)
const PIP_RANGE := Vector2(2.0, 100.0)
const DIP_RANGE := Vector2(0.0, 65.0)
## anatomical limits the solve keeps (J99 checks the drawn bones against them)
const LIM_MCP := Vector2(-30.0, 90.0)
const LIM_PIP := Vector2(0.0, 110.0)
const LIM_DIP := Vector2(-15.0, 80.0)
## what each state asks of the hand: [curl, spread]
const RELAX_WATER := Vector2(0.40, 0.22)     # (r2: 0.30 read as an open fan from the game camera; a relaxed hand rests ~MCP 30, PIP 45)
const RELAX_LAND := Vector2(0.36, 0.22)
const STROKE := Vector2(0.20, 0.06)
const REACH := Vector2(0.10, 0.60)
const SCULL_OPEN := Vector2(0.20, 0.62)      # her fingers spread as the hand takes the water,
const SCULL_PRESS := Vector2(0.30, 0.10)     # and close to a shallow paddle, about 10 degrees apart, while it pushes
const SURFACE := Vector2(0.34, 0.70)
const GRIP := Vector2(0.64, 0.12)
const SEEK_GAP := 0.001                    # m: a pad settles to within this of the surface
const COMPLY := [1.0, 0.25, 0.7]           # how readily the MCP, PIP and DIP give to a surface's push
const SEEK_V := 0.04                       # m/s: a pad settles onto the surface no faster
const SEEK_STEP := 3.0                     # deg: and its knuckle turns at most this in a tick for it
const SEEK_MAX := 12.0                     # deg: the most a knuckle bends to settle a pad (more curls the finger under)
const PUSH_DAMP := 0.012                   # m: damped least squares: a joint whose lever on the point is shorter than this turns less (a pad straight under its knuckle slides, it is not flicked)
const PUSH_STEP := 12.0                    # deg: the most one push pass turns a joint (the Jacobian is a local answer)
const TIP_CURL := 0.10                     # curl of a hand on its fingertips
const REST_POSE := Vector2(0.42, 0.25)
const STROKE_V := Vector2(0.35, 0.85)      # m/s of the hand against the chest: a stroke from .. in full by
const STROKE_HL := 0.20                    # s: the stroke weight eases in and out over about this (r2: with the deeper relaxed curl, the hand speed crossing STROKE_V reversed knuckles 5x in 0.5 s at a wall)
const DRAG_K := 0.16                       # curl per m/s of the hand along its palm's normal (water)
const DRAG_MAX := 0.18
const DRAG_HL := 0.08                      # s: the hand's velocity low-passed for the drag and the stroke
const RELEASE_T := 0.5                     # s: a hand that let go of a surface relaxes back over about this
const FREE_MAX := 0.55                     # and the back of the hand leading never closes it into a fist (r2: relaxed 0.40 + drag made B22 a fist)
const FREE_MIN := 0.20                     # a hand in the water is never the flat mitt: the drag opens it this far at most
const HL := 0.11                           # s: the curl / spread springs
const HL_OPEN := 0.075                     # s: opening into a reach is quicker
const HL_WORK := 0.055                     # s: a hand at work on the water
const HL_SETTLE := 0.16                    # s: on the surface the fingers settle into it more slowly
const RELEASE_HYST := 0.0015              # m: (lever 1b) ... and only once its points are this far off the surface (no tick-to-tick see-saw on it)
const RELEASE_RATE := 420.0               # deg/s: a finger the surface bent springs back at most this fast once it is free
const PLANE_KEEP := 1.0                    # s: a surface the reflex let go of stays one for the fingers this long
const NEAR := 0.16                         # m: a surface this close to the palm is looked at for the fingers
const SURF := ["swim_touch", "wall_touch", "ceiling_brace"]

## (Route A lever 1) the hand's measured lengths (body_lengths.gd; the consts above are Thalassa's mitt-sized hand, kept
## for thalassa_exact): FINGERS' layout with the knuckles, phalanges and radii of the body's table, the thumb's
var fingers_def: Array = FINGERS
var thumb_cmc := THUMB_CMC
var thumb_len: Array = THUMB_LEN
var thumb_r := THUMB_R
var knuckle_z := KNUCKLE_Z
var thumb_rest := Basis.IDENTITY           # (her hand by an artist) the thumb's first bone at rest, left hand: x its hinge, y along it, z the way it bends
var own_thumb := false
## (Gary 27 Dec, "elegant hand and fingers motion") the fingers of a living hand don't move as one block: they close one after the other from
## the little finger and open from the index finger, and in every finger the middle joint follows the knuckle and the last one the middle:
## s: how far each trails. Only her own hand (own_thumb); the stand-ins keep one curl for all
const TRAIL := Vector2(0.020, 0.030)       # the first finger of the row, and more for each after it
const TRAIL_JOINT := 0.045
var trail := {}
var knuckle := {}

## each joint's own curl for one finger (place 0 the index finger .. 3 the little finger, the thumb opens first and closes last)
func _trail(key: String, c: float, place: float, dt: float, more := 0.0, slow := 1.0) -> Vector3:
	var q: Vector3 = trail.get(key, Vector3.ONE * c)
	var k := 1.0 - exp(-dt / (TRAIL.x + TRAIL.y * (3.0 - place if c > q.x else maxf(place, 0.0)) * slow))
	q.x = lerpf(q.x, c, k); knuckle[key] = lerpf(float(knuckle.get(key, 0.0)), more, k)      # (more: deg at the knuckle alone, in step with it)
	q.y = lerpf(q.y, q.x, 1.0 - exp(-dt / TRAIL_JOINT / sqrt(slow))); q.z = lerpf(q.z, q.y, 1.0 - exp(-dt / TRAIL_JOINT / sqrt(slow)))
	trail[key] = q
	return q

## FINGERS with the table's knuckles (hand local x, y), phalanx lengths and knuckle radii; the rest kept
static func finger_table(v: Dictionary) -> Array:
	if not v.has("fingers"): return FINGERS
	var out := []
	for f in FINGERS:
		var m: Array = v.fingers[f[0]]
		out.append([f[0], Vector2(float(m[0][0]), float(m[0][1])), [float(m[1][0]), float(m[1][1]), float(m[1][2])], float(v.finger_r[f[0]]), f[4], f[5]])
	return out

func set_lengths(v: Dictionary) -> void:
	fingers_def = finger_table(v)
	var tc: Array = v.get("thumb_cmc", [THUMB_CMC.x, THUMB_CMC.y])
	thumb_cmc = Vector3(float(tc[0]), float(tc[1]), THUMB_CMC.z * float(v.get("palm_z", 0.016)) / 0.016)
	thumb_len = (v.get("thumb_len", THUMB_LEN) as Array).duplicate()
	thumb_r = float(v.get("thumb_r", THUMB_R))
	knuckle_z = float(v.get("knuckle_z", KNUCKLE_Z)); own_thumb = v.has("thumb_way")
	if own_thumb:
		thumb_cmc.z = float(v.thumb_z); var y := Vector3(v.thumb_way[0], v.thumb_way[1], v.thumb_way[2]).normalized(); var z := Vector3(v.thumb_bend[0], v.thumb_bend[1], v.thumb_bend[2]); z = (z - y * z.dot(y)).normalized(); thumb_rest = Basis(y.cross(z), y, z)

var fault := ""                 # tests: "paddle" (fingers straight, the mitt), "fingerclip" (no surface stop)
var curl := {"L": RELAX_WATER.x, "R": RELAX_WATER.x}
var curl_v := {"L": 0.0, "R": 0.0}
var spread := {"L": RELAX_WATER.y, "R": RELAX_WATER.y}
var spread_v := {"L": 0.0, "R": 0.0}
const TAKES_OVER := 0.05          # s: ... and on a hand that runs along something its own aim takes over what the surface bent it by
const LET_GO := 0.16              # s: a finger that a surface bent opens slowly at first when it comes off: a hand that lifts and turns touches again and again, and it shook
var off_t := {}                   # s since each finger last touched
var stop_u := {}                # per side+finger: the joints' contact offsets (deg), carried tick to tick
var last_plane := {}            # per side: the last wall / sand plane a reflex had the hand on, and when
var last_p := {}                # hand positions last tick (drag, stroke speed)
var last_c := Vector3.INF
var hv_s := {}
var cvel_s := Vector3.ZERO
var t := 0.0
var seek := {"L": 0.0, "R": 0.0}       # 0..1: the fingers settle their pads onto the surface the hand is on
var wander_w := {"L": 1.0, "R": 1.0}
var wander_wv := {"L": 0.0, "R": 0.0}
var seek_v := {"L": 0.0, "R": 0.0}
var stroke_w := {"L": 0.0, "R": 0.0}     # the stroke weight, eased (a stroke is a phase of the whole arm, not each jink of the hand)
var stroke_wv := {"L": 0.0, "R": 0.0}
var cup := {"L": Vector2.ZERO, "R": Vector2.ZERO}     # deg at the knuckles: all fingers, and more toward the little finger (hand_water.gd)
var each := {}      # (hand_water.gd) each finger's own curl beside the row's, how much of it, and how slowly the row follows
var each_w := {}
var each_slow := {}
var cup_v := {"L": Vector2.ZERO, "R": Vector2.ZERO}
var since_born := {"L": 0.0, "R": 0.0}       # s since her hand was first drawn
var since_touch := {"L": 99.0, "R": 99.0}   # s since the hand last reached for or lay on a surface
## (28 Dec, Gary: "almost as of they have a mind of their own") her own hands only: little gestures in the water, and fingers that find what is near (finger_mind.gd; AO_GIRL_MIND=0 = without)
const FingerMind := preload("res://core/m04_body/finger_mind.gd")
var mind = FingerMind.new() if OS.get_environment("AO_GIRL_MIND") != "0" else null
var _felt := {}                 # per hand: what its last question to the world found
var off := {}                    # per hand: from her fingers to the nearest rock (INF = none about)
var _asks := 0
const EvenRock := preload("res://core/m04_body/even_rock.gd")
var _even := {}; var _dt := 1.0 / 60.0
var _own := {}

## what lies nearest to this palm, asked every other tick for each hand
func _feel(k: String, hx: Transform3D, env: Dictionary) -> Dictionary:
	var ask = env.get("nearest_surface"); var c: Vector3 = hx * Vector3(0, lerpf(0.07, 0.12, float(mind.along.get(k, 0.0))), 0)      # (a hand that runs along something asks under its fingers, not under its palm: over an edge the two are not the same, and they were drawn through it)
	if ask == null: return {}
	if (_asks % 2 == 0) == (k == "L") or not _felt.has(k): _felt[k] = ask.call(c, FingerMind.REACH.y + 0.02, null)
	var hit: Dictionary = _felt[k]; off[k] = (hit.point as Vector3) - c if hit.has("point") else Vector3.INF
	if hit.is_empty() or not hit.has("normal"): return {}
	var n: Vector3 = (hit.normal as Vector3).normalized(); var go: Vector3 = mind.past.get(k, Vector3.ZERO)
	if go != Vector3.ZERO: var m := n - go * n.dot(go); n = m.normalized() if m.length() > 0.2 else n      # (an edge she goes past: to her fingers it is the side they run along. Round its corner the rock's own way out swings by 90 degrees in three steps, and took them with it)
	if float(mind.along.get(k, 0.0)) > 0.5:      # (running along rock her fingers feel it as a whole, not knob by knob: even_rock.gd)
		if not _even.has(k): _even[k] = [EvenRock.new(), c]
		var ev: Array = (_even[k][0] as EvenRock).step(c, hit.point, n, (c - (_even[k][1] as Vector3)).length(), _dt); _even[k][1] = c; return {"point": ev[0], "normal": ev[1], "dist": maxf(0.0, (c - (ev[0] as Vector3)).dot(ev[1]))}
	_even.erase(k)
	return {"point": hit.point, "normal": n, "dist": maxf(0.0, (c - (hit.point as Vector3)).dot(n))}

## the rock under this hand's fingers, as they last felt it, or INF
## Beside the face of the rock as a whole each finger feels what is under its own tip: a knob under the little finger lifts it, over a hollow it goes in a little (two fingers a step ask, in turn)
const OWN_KNOB := Vector2(-0.016, 0.080)      # m: so far in and out
const KNOB := Vector2(0.022, 0.100)           # s: out with it .. in after it
var too_deep := {"L": 0.0, "R": 0.0}          # m: what a finger could not get out of by bending; then the whole hand gives way (feel_along.gd)
var _knob := {}; var _knob_to := {}; var _tip := {}
func _under(k: String, i: int, plane: Array, env: Dictionary, dt: float, lies := false) -> Array:
	var key := k + str(i); var ray = env.get("ray")
	if ray == null or plane.size() != 2 or not lies and float(mind.along.get(k, 0.0)) <= 0.5 or mind.past.get(k, Vector3.ZERO) != Vector3.ZERO: _knob.erase(key); _knob_to.erase(key); return plane
	var n: Vector3 = plane[1]
	if i % 2 == _asks % 2 and _tip.has(key):
		var at: Vector3 = _tip[key]; at -= n * (at - (plane[0] as Vector3)).dot(n); var hit: Dictionary = ray.call(at + n * 0.10, at - n * 0.08)
		if not hit.is_empty(): _knob_to[key] = clampf(((hit.position as Vector3) - (plane[0] as Vector3)).dot(n), OWN_KNOB.x, OWN_KNOB.y)      # (finding nothing it is on a knob's steep side, no hollow: it stays as it was)
	var had: float = _knob.get(key, 0.0); var to: float = _knob_to.get(key, 0.0); _knob[key] = lerpf(had, to, 1.0 - exp(-dt / (KNOB.x if to > had else KNOB.y)))
	return [(plane[0] as Vector3) + n * float(_knob[key]), n]
func felt_at(k: String) -> Vector3: return _felt[k].point if float(mind.along.get(k, 0.0)) > 0.5 and _felt.has(k) and (_felt[k] as Dictionary).has("normal") else Vector3.INF

var dbg := {}                   # tests and films: per side the state, curl, spread, joint angles, drawn points
var cost_us := 0

static func _bone(o: Vector3, d: Vector3, n: Vector3) -> Transform3D:
	var z := (n - d * n.dot(d)).normalized()
	return Transform3D(Basis(d.cross(z), d, z), o)

## the support plane under / against this hand, or [] (point, normal)
var _sinks := {}
const COMES_UP := 0.30          # m/s
const OVERHANG := 0.08          # m: rock so much higher than her palm hangs over it, it is no ground under it (1 Jan 2027: a finger on rough rock took a knob above it for the sand and bent the other way, 14 mm in, in one tick)
func _plane(hx: Transform3D, ro: Dictionary, env: Dictionary) -> Array:
	# a wall or a ceiling the reflex has the hand on: its plane. The sand: the floor itself, under the hand (the reflex's
	# touched point steps when a re-grip creeps the hand; the sand does not)
	var fh = env.get("floor_height")
	if str(ro.get("kind", "")) in SURF and float(ro.get("w", 0.0)) > 0.3 and ro.get("point") != null and ro.get("normal") != null:
		if fh == null or (ro.normal as Vector3).normalized().y < 0.7: return [ro.point, (ro.normal as Vector3).normalized()]
	if fh == null: return []
	var c: Vector3 = hx * Vector3(0, 0.07, 0)
	var g0: float = fh.call(c.x, c.z)
	if not is_finite(g0) or c.y - g0 > NEAR or g0 - c.y > OVERHANG: return []
	return [Vector3(c.x, g0, c.z), Vector3.UP, fh]     # each finger point against the ground under it (_hgt)

## A finger (or thumb) on a surface, solved as soft contact the way tissue meets sand: the joints are its asked angles
## plus an offset it carries from tick to tick (off, deg). Each tick:
##  - letting go: the offset eases back toward 0 at RELEASE_RATE (the finger springs back, it does not snap), all of it
##    while the hand is off the surface, none of it while the hand is on it (seek 1);
##  - settling (seek > 0, the hand on the surface): a pad hanging over the surface comes down onto it through the
##    knuckle, at SEEK_V at most;
##  - the surface pushes: each joint centre or pad inside it (radius counted) moves the joints before it by the least
##    rotation that lifts it out (the Jacobian's pseudo-inverse: dh/dtheta_i = N . (ax x (p - p_i))), a few passes.
## Every step is a small linear move from the last tick's state, so nothing jumps between two solutions; joint limits
## hold. Returns [p0, p1, p2, p3, d1, d2, d3, angles, off]
static func _contact(p0: Vector3, d0: Vector3, ax: Vector3, lens: Array, rads: Array, ask: Vector3, off: Vector3, lim: Array, plane: Array, seek_w: float, dt: float, gone := 1.0) -> Array:
	var o := off; var touched := false
	var rel_step := RELEASE_RATE * dt * (1.0 - seek_w) * gone
	for j in 3: o[j] = move_toward(o[j], 0.0, rel_step)
	var a := Vector3.ZERO
	var pts := []
	var lim_fn := func(v: Vector3) -> Vector3:
		var r := v
		for j in 3: r[j] = clampf(ask[j] + v[j], (lim[j] as Vector2).x, (lim[j] as Vector2).y) - ask[j]
		return r
	o = lim_fn.call(o)
	if not plane.is_empty() and rel_step > 0.0 and seek_w <= 0.001 and plane.size() > 2:
		# (Route A lever 1b) a finger the surface bent springs back only once it is off it (RELEASE_HYST): the measured
		# fingers (middle 74 mm, pinky 48, Thalassa's 50 and 37) hang their pads onto the sand under a free hand the fend
		# holds 35 mm up, and there each sub-mm dip of the hand pushed the finger and the next tick's spring-back took it
		# straight back, its knuckle reversing 5 times in 0.5 s (stress J99, B44 at 120 Hz). It now springs back as the
		# hand rises off the sand, not on every tick it touches
		var top0 := p0.y + 0.01
		var ins := func(v: Vector3) -> bool:
			var q := _fk(p0, d0, ax, lens, ask + v)
			for j in [1, 2, 3]:
				if _hgt(plane, q[j], top0) - float(rads[j - 1]) < RELEASE_HYST: return true
			return false
		var o0: Vector3 = lim_fn.call(off)
		if ins.call(o) and ins.call(o0): o = o0
		elif ins.call(o):
			var lo := 0.0
			var hi := 1.0
			for _i in 8:
				var mid := 0.5 * (lo + hi)
				if ins.call(o0.lerp(o, mid)): hi = mid
				else: lo = mid
			o = o0.lerp(o, lo)
	if not plane.is_empty():
		var N: Vector3 = plane[1]
		var top := p0.y + 0.01     # (the floor: ground higher than her knuckle is a step's face beside the finger, not under it)
		# which way the surface bends a finger: back (extension) when the palm faces it, toward the palm when the back of
		# the hand does
		var away := -1.0 if N.dot(ax.cross(d0)) < 0.0 else 1.0
		# settle: the pads toward the surface through the knuckle, no point brought into it
		if seek_w > 0.001:
			pts = _fk(p0, d0, ax, lens, ask + o)
			var ct: float = _hgt(plane, pts[3], top) - float(rads[2])
			if ct > SEEK_GAP:
				var g0: float = N.dot(ax.cross(pts[3] - pts[0]))
				if absf(g0) > 1e-4:
					var dth := rad_to_deg(-minf(ct - SEEK_GAP, SEEK_V * dt * seek_w) / g0)
					for j in [1, 2]:     # no joint centre taken below its radius on the way
						var gj: float = N.dot(ax.cross(pts[j] - pts[0]))
						var hj: float = _hgt(plane, pts[j], top) - float(rads[j - 1])
						if gj * deg_to_rad(dth) < 0.0: dth = signf(dth) * minf(absf(dth), rad_to_deg(maxf(0.0, hj) / absf(gj)))
					var step_x := clampf(dth, -SEEK_STEP, SEEK_STEP)
					if step_x * away < 0.0:     # toward the surface: the settle's own bend stays within SEEK_MAX
						step_x = signf(step_x) * minf(absf(step_x), maxf(0.0, SEEK_MAX + o.x * away))
					o.x += step_x
					o = lim_fn.call(o)
		# push out: the joints before a point inside the surface turn to lift it, each by its compliance (the knuckle
		# most, the middle joint least) and only the way the surface bends them (or undoing a settle)
		for _it in 4:
			pts = _fk(p0, d0, ax, lens, ask + o)
			var moved := false
			for j in [1, 2, 3]:
				var c: float = _hgt(plane, pts[j], top) - float(rads[j - 1])
				if c >= 0.0: continue
				var g := Vector3.ZERO
				var ok := [false, false, false]
				var ss := 0.0
				for i in j:
					g[i] = N.dot(ax.cross(pts[j] - pts[i]))
					# lifting needs dtheta of sign(g); allowed if that is the surface's way or it undoes an offset
					var dsg := signf(g[i])
					ok[i] = absf(g[i]) > 1e-5 and (dsg == away or o[i] * dsg < 0.0)
					if ok[i]: ss += COMPLY[i] * g[i] * g[i]
				if ss < 1e-9: continue
				for i in j:
					if ok[i]: o[i] += clampf(rad_to_deg(-c * COMPLY[i] * g[i] / (ss + PUSH_DAMP * PUSH_DAMP)), -PUSH_STEP, PUSH_STEP)
				o = lim_fn.call(o)
				moved = true; touched = true
				pts = _fk(p0, d0, ax, lens, ask + o)
			if not moved: break
	a = ask + o
	pts = _fk(p0, d0, ax, lens, a)
	return [pts[0], pts[1], pts[2], pts[3], pts[4], pts[5], pts[6], a, o, touched]

## a point's height over the surface: along the plane's normal, or (the floor) over the ground right under it, which
## follows a step or a rise the hand reaches over; ground above top is no support (INF)
static func _hgt(plane: Array, p: Vector3, top: float) -> float:
	if plane.size() > 2:
		var g: float = (plane[2] as Callable).call(p.x, p.z)
		if not is_finite(g) or g > top: return INF
		return p.y - g
	return (p - (plane[0] as Vector3)).dot(plane[1])

## forward kinematics in the flexion plane (rotating d0 about ax by +angle bends it toward the palm)
static func _fk(p0: Vector3, d0: Vector3, ax: Vector3, lens: Array, a: Vector3) -> Array:
	var phi := 0.0
	var p := p0
	var out := [p0, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for j in 3:
		phi += a[j]
		var d := (Basis(ax, deg_to_rad(phi)) * d0).normalized()
		p = p + d * float(lens[j])
		out[j + 1] = p; out[4 + j] = d
	return out

func step(rig, skel: Dictionary, pose: Dictionary, dt: float, s, env: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	t += dt
	var gw := clampf(float(s.ground_walk_blend), 0.0, 1.0) if s != null and "ground_walk_blend" in s else 0.0
	var mode := str(pose.get("mode", ""))
	var chest: Vector3 = (skel["spine_03"] as Transform3D).origin
	var cvel := Vector3.ZERO
	if last_c != Vector3.INF and dt > 1e-5: cvel = (chest - last_c) / dt
	last_c = chest; _asks += 1; _dt = dt
	cvel_s = cvel_s.lerp(cvel, 1.0 - exp(-dt * 0.6931 / DRAG_HL))
	var rout: Dictionary = rig.reflex_out if rig._reflex_on() else {}
	for k in ["L", "R"]:
		var sd: String = k.to_lower()
		var ts: float = 1.0 if k == "L" else -1.0       # the thumb's side of the hand, hand-local x (body_skin)
		var hx: Transform3D = skel["hand_" + sd]
		hx = Transform3D(hx.basis.orthonormalized(), hx.origin)
		var ro: Dictionary = rout.get(k, {})
		var plane: Array = [] if fault == "fingerclip" else _plane(hx, ro, env)
		# a wall the reflex let go of stays a surface for the fingers a while: they peel off it as the hand moves away
		# (the surface does not vanish under them)
		if plane.is_empty() and fault != "fingerclip" and last_plane.has(k) and t - float(last_plane[k][1]) < PLANE_KEEP:
			plane = last_plane[k][0]
		elif not plane.is_empty() and str(ro.get("kind", "")) in SURF:
			last_plane[k] = [plane, t]
		var calm := 0.0      # how far these fingers are their own now
		if mind != null and own_thumb:
			calm = (1.0 - float(rig.hand_water.press.get(k, 0.0))) * (1.0 - 0.5 * gw) if not (mode.begins_with("ride") or mode.begins_with("rest") or str(ro.get("kind", "")) in SURF and float(ro.get("w", 0.0)) > 0.05) else 0.0
			calm = lerpf(float(_own.get(k, 0.0)), calm, 1.0 - exp(-dt / 0.10)); _own[k] = calm
			since_born[k] += dt; calm *= smoothstep(0.2, 0.8, float(since_born[k]))      # (put into the world beside a wall her fingers were at it in the same moment as her arm: first she arrives)
			mind.step(k, _feel(k, hx, env) if gw < 0.5 and not (str(ro.get("kind", "")) in SURF and float(ro.get("w", 0.0)) > 0.05) else {}, cvel_s.length(), calm, dt)      # (a hand the reflex lays on something has its own rules)
			if plane.is_empty() and float(mind.along.get(k, 0.0)) > 0.0 and mind.near.has(k): plane = mind.near[k]
		if plane.size() == 2 and mind != null:      # (1 Jan 2027: a rock her fingers learn of while they are in it already, its knobs are under no plane, comes up under them, it does not throw them out: 45 deg in a tick)
			if not _sinks.has(k): _sinks[k] = 0.0; for f: Array in (dbg.get(k, {}) as Dictionary).get("pts", []): for p: Vector3 in f: _sinks[k] = clampf(-(p - (plane[0] as Vector3)).dot(plane[1]) + 0.022, float(_sinks[k]), 0.20)
			_sinks[k] = move_toward(float(_sinks[k]), 0.0, COMES_UP * dt); if float(_sinks[k]) > 0.0: plane = [(plane[0] as Vector3) - (plane[1] as Vector3) * float(_sinks[k]), plane[1]]
		else: _sinks.erase(k)
		# ---- what the hand is doing
		var hv := Vector3.ZERO
		if last_p.has(k) and dt > 1e-5: hv = (hx.origin - last_p[k]) / dt
		last_p[k] = hx.origin
		# (the hand's velocity low-passed over DRAG_HL: water presses on the fingers and the stroke reads over a stroke,
		# neither flicks them each tick, at any tick rate)
		var hvs: Vector3 = hv_s.get(k, hv)
		hvs = hvs.lerp(hv, 1.0 - exp(-dt * 0.6931 / DRAG_HL))
		hv_s[k] = hvs
		var rel := (hvs - cvel_s).length()
		var phase := str(ro.get("phase", "idle"))
		var kind := str(ro.get("kind", ""))
		var rw := float(ro.get("w", 0.0))
		var want := RELAX_WATER.lerp(RELAX_LAND, smoothstep(0.2, 0.8, gw))
		var state := "free"
		var hl := HL
		var work: Array = (pose.get("work", {}) as Dictionary).get(k, [])
		var wander := 0.0     # how much each finger drifts on its own (the free hand), eased (no step at a change of state)
		if mode.begins_with("ride"):
			want = GRIP; state = "grip"
		elif mode.begins_with("rest"):
			want = REST_POSE; state = "rest"
		elif kind in SURF and rw > 0.05 and phase in ["reaching", "contact"]:
			var on := phase == "contact" and (bool(ro.get("contact", false)) or rw > 0.85)
			want = SURFACE if on else REACH
			state = "surface" if on else "reach"
			hl = HL_SETTLE if on else HL_OPEN
		else:
			if since_touch[k] < RELEASE_T: state = "release"     # (relaxing back from the open hand: not yet the free hand)
			var rsk := BM.Crit.step(stroke_w[k], stroke_wv[k], smoothstep(STROKE_V.x, STROKE_V.y, rel) * (1.0 - gw), 0.0, STROKE_HL, dt)
			stroke_w[k] = clampf(rsk.x, 0.0, 1.0); stroke_wv[k] = rsk.y
			var sk: float = stroke_w[k]
			want = want.lerp(STROKE, sk)
			if sk > 0.25 and state == "free": state = "stroke"
			var sc: Vector2 = (pose.get("scull", {}) as Dictionary).get(k, Vector2.ZERO)      # (27 Dec) the scull that turns her: the hand opens for the water, then its fingers come together and press
			if sc != Vector2.ZERO: want = want.lerp(SCULL_OPEN, sc.y).lerp(SCULL_PRESS, sc.x); sk = maxf(sk, maxf(sc.x, sc.y)); state = "stroke"; hl = HL_OPEN
			# (28 Dec, hand_water.gd) a hand at work on the water: open to take it, a shallow cup while it presses, and it lets go of it finger by finger
			if not work.is_empty(): want = want.lerp(Vector2(work[1], work[2]), work[0]); sk = maxf(sk, work[0]); hl = lerpf(hl, HL_WORK, work[0]); state = "stroke"
			# the free hand drifts on slow sines of its own (the two hands never mirror)
			var ph := 0.0 if k == "L" else 2.3
			want.x += (0.035 * sin(t * 0.61 + ph) + 0.02 * sin(t * 1.73 + 1.7 * ph)) * (1.0 - sk)
			want.y += 0.05 * sin(t * 0.43 + 0.7 * ph) * (1.0 - sk)
			wander = 1.0 - sk
		# the water on the fingers: the palm leading opens them, the back of the hand leading closes them
		if gw < 1.0 and state in ["free", "stroke", "release"]:
			var pn := -hx.basis.z
			want.x += clampf(-DRAG_K * hvs.dot(pn), -DRAG_MAX, DRAG_MAX) * (1.0 - gw) * (1.0 - (float(work[0]) if not work.is_empty() else 0.0))
		since_touch[k] = 0.0 if state in ["reach", "surface", "grip"] else since_touch[k] + dt
		# a hand tipped onto its fingertips (limb_reflex's tip hand, ~30-40 deg) holds its fingers long, pads down: the
		# curled surface hand is the flat palm's
		if state == "surface" and not plane.is_empty():
			var steep := clampf(-hx.basis.y.normalized().dot(plane[1]) / 0.6, 0.0, 1.0)
			want.x = lerpf(want.x, TIP_CURL, steep)
		want.x = clampf(want.x, FREE_MIN * (1.0 - (float(work[0]) if not work.is_empty() else 0.0)) if state in ["free", "stroke", "release"] else 0.0, FREE_MAX if state in ["free", "stroke", "release"] else 1.0); want.y = clampf(want.y, 0.0, 1.0)
		var r1 := BM.Crit.step(curl[k], curl_v[k], want.x, 0.0, hl, dt)
		curl[k] = r1.x; curl_v[k] = r1.y
		var r2 := BM.Crit.step(spread[k], spread_v[k], want.y, 0.0, hl, dt)
		spread[k] = r2.x; spread_v[k] = r2.y
		var rw2 := BM.Crit.step(wander_w[k], wander_wv[k], wander, 0.0, 0.15, dt)
		wander_w[k] = clampf(rw2.x, 0.0, 1.0); wander_wv[k] = rw2.y
		var rs := BM.Crit.step(seek[k], seek_v[k], 1.0 if state == "surface" else 0.0, 0.0, HL, dt)
		seek[k] = clampf(rs.x, 0.0, 1.0); seek_v[k] = rs.y
		var to_cup := Vector2(work[3], work[4]) * float(work[0]) if not work.is_empty() and state == "stroke" else Vector2.ZERO
		for i in 2: var rc := BM.Crit.step(cup[k][i], cup_v[k][i], to_cup[i], 0.0, hl, dt); cup[k][i] = rc.x; cup_v[k][i] = rc.y
		# (28 Dec) and each finger's own share of the work, eased in and out with it
		var own_w: float = lerpf(float(each_w.get(k, 0.0)), float(work[0]) if work.size() > 5 and state == "stroke" else 0.0, 1.0 - exp(-dt / 0.10)); each_w[k] = own_w
		if work.size() > 5: each[k] = work[5]; each_slow[k] = work[6]
		var mine: Array = each.get(k, [0.0, 0.0, 0.0, 0.0, 0.0]); var slow := lerpf(1.0, each_slow.get(k, 1.0), own_w)
		# ---- the fingers
		var deep := 0.0
		var n := -hx.basis.z      # the palm's side: flexion bends toward it
		var info := {"state": state, "curl": curl[k], "spread": spread[k], "mcp": [], "pip": [], "dip": [], "abd": [], "flex": [],
			"pts": [], "r": [], "u": [], "plane": plane}
		for f in fingers_def:
			var nm: String = f[0]
			var kn: Vector2 = f[1]
			var lens: Array = f[2]
			var rad: float = f[3]
			var c := clampf((curl[k] + float(f[5]) * (0.5 + curl[k])) if not own_thumb else (maxf(curl[k] * OWN_CURL, OWN_LONG.x + OWN_LONG.y * curl[k]) + float(OWN_ROW[PLACE[nm]]) * (0.5 + curl[k])), 0.0, 1.0)
			# each finger wanders a little on its own (fingers are not one block)
			c = clampf(c + wander_w[k] * 0.025 * sin(t * (0.9 + 0.17 * kn.x * 100.0) + kn.x * 300.0 + (0.0 if k == "L" else 1.1)), 0.0, 1.0)
			if calm > 0.0: c = c + mind.play(k, PLACE[nm]) * calm
			c = clampf(c + float(mine[PLACE[nm]]) * own_w, -0.14 * maxf(own_w, calm), 1.0)      # (under 0: the knuckle lets the finger lift a little over the hand's line)
			var abd: float = float(f[4]) * ((maxf(spread[k], OWN_APART) if own_thumb else spread[k]) - 0.15) * 1.8
			var cj := _trail(k + nm, c, float(PLACE[nm]), dt, cup[k].x + cup[k].y * (float(PLACE[nm]) - 1.5) / 1.5, slow) if own_thumb else Vector3.ONE * c
			var a := Vector3(lerpf(MCP_RANGE.x, MCP_RANGE.y, cj.x), lerpf(PIP_RANGE.x, PIP_RANGE.y, maxf(cj.y, 0.0)), 0.0)
			a.z = lerpf(DIP_RANGE.x, DIP_RANGE.y, maxf(cj.z, 0.0))
			a.x += float(knuckle.get(k + nm, 0.0))
			if fault == "paddle": a = Vector3.ZERO; abd = 0.0
			var kl := Vector3(kn.x * ts, kn.y, knuckle_z)
			var d0 := hx.basis * (Basis(Vector3(0, 0, 1), deg_to_rad(-abd * ts)) * Vector3(0, 1, 0))
			d0 = d0.normalized()
			var key: String = k + nm; var own_: Array = _under(k, PLACE[nm], plane, env, dt, str(ro.get("kind", "")) in SURF and float(ro.get("w", 0.0)) > 0.3) if mind != null and own_thumb else plane
			if mind != null and mind.want[k] > 0.0 or calm > 0.0 and mind.turned.has(k + str(PLACE[nm])):
				var ax1 := d0.cross((n - d0 * n.dot(d0)).normalized()).normalized(); var q := _fk(hx * kl, d0, ax1, lens, mind.bent(k, PLACE[nm], a)); var to: Array = own_ if _knob.has(k + str(PLACE[nm])) else mind.near.get(k, [])
				mind.reach(k, PLACE[nm], _hgt(to, q[3], 0.0) - rad * 0.8 if not to.is_empty() else INF, -(to[1] as Vector3).dot(ax1.cross(q[3] - q[0])) if not to.is_empty() else 0.0, dt); a = mind.bent(k, PLACE[nm], a)
			var n0 := (n - d0 * n.dot(d0)).normalized()
			var ax := d0.cross(n0).normalized()
			var D := _contact(hx * kl, d0, ax, lens, [rad, rad, rad * 0.8], a, stop_u.get(key, Vector3.ZERO), [LIM_MCP, LIM_PIP, LIM_DIP],
				own_ if fault != "paddle" else [], seek[k] if fault != "paddle" and state == "surface" else 0.0, dt, smoothstep(0.0, LET_GO, float(off_t.get(key, LET_GO))) * (1.0 - float(mind.want[k]) * float(mind.along.get(k, 0.0)) if mind != null else 1.0) if own_thumb else 1.0)
			# (1 Jan 2027) ROOT of a little finger that trembled as her hand came to lie along a wall (stress B90): what the rock had bent it by sprang back while the finger's own aim, slower, was still on its way there. On a hand that runs along something the aim takes it over, so there is nothing to spring back
			if mind != null and float(mind.along.get(k, 0.0)) > 0.0 and (D[8] as Vector3).x < 0.0:
				var bent: float = (D[8] as Vector3).x * float(mind.want[k]) * float(mind.along[k]) * (1.0 - exp(-dt / TAKES_OVER)); var mk: String = k + str(PLACE[nm]); mind.turned[mk] = float(mind.turned.get(mk, 0.0)) + bent; D[8].x -= bent
			stop_u[key] = D[8]; off_t[key] = 0.0 if D[9] else minf(float(off_t.get(key, LET_GO)) + dt, LET_GO)
			a = D[7]
			var u: float = (absf((D[8] as Vector3).x) + absf((D[8] as Vector3).y) + absf((D[8] as Vector3).z)) / 40.0
			var P := [D[0], D[1], D[2], D[3], D[4], D[5], D[6]]
			for i in 3:
				skel[nm + "_0" + str(i + 1) + "_" + sd] = _bone(P[i], P[4 + i], Basis(ax, deg_to_rad(90.0)) * P[4 + i])
			info.mcp.append(a.x); info.pip.append(a.y); info.dip.append(a.z); info.abd.append(abd); info.flex.append(a.x + a.y + a.z)
			info.pts.append([P[0], P[1], P[2], P[3]]); info.r.append(rad); info.u.append(u); _tip[k + str(PLACE[nm])] = P[3]
			if _knob.has(k + str(PLACE[nm])): deep = maxf(deep, float(_knob_to.get(k + str(PLACE[nm]), 0.0)) + rad * 0.4 - _hgt(plane, P[3], 0.0))
		too_deep[k] = deep
		# ---- the thumb: on its own axis, lying along the index's side close to the palm's plane (in profile it hides behind
		# the index; it was a spike hanging off the palm in r1's first films), swinging across the palm as the hand closes
		var tc: float = curl[k] * (OWN_CURL if own_thumb else 1.0)
		var opp: float = 0.05 + 0.35 * tc if fault != "paddle" else 0.0
		var dt0 := Vector3(0.50 * ts, 0.85, -0.05).normalized().lerp(Vector3(0.15 * ts, 0.75, -0.55).normalized(), opp).normalized()
		var tn := Vector3(-ts * 0.85, 0.1, -0.3).normalized()     # it bends toward the fingers more than under the palm (r2: it hung 20-30 deg below the palm)
		var ta := Vector3(0.0, lerpf(6.0, 32.0, tc), lerpf(8.0, 45.0, tc)) if fault != "paddle" else Vector3.ZERO
		if own_thumb and fault != "paddle":
			# her own thumb: from where the artist let it rest, nearer to the index finger and under the palm as the hand closes
			var cj := _trail(k + "thumb", clampf(tc + float(mine[4]) * own_w + (mind.play(k, 4) * calm if calm > 0.0 else 0.0), 0.0, 1.0), -1.0, dt, 0.0, slow); var B := Basis(Vector3(0, 0, 1), deg_to_rad(lerpf(THUMB_IN.x, THUMB_IN.y, cj.x))) * Basis(Vector3(0, 1, 0), deg_to_rad(lerpf(THUMB_UNDER.x, THUMB_UNDER.y, cj.x))) * thumb_rest
			dt0 = B.y * Vector3(ts, 1, 1); tn = B.z * Vector3(ts, 1, 1); ta = Vector3(0.0, lerpf(THUMB_BEND.x, THUMB_BEND.y, cj.y), lerpf(THUMB_BEND.x, THUMB_BEND.y, cj.z))
		var tp0 := thumb_cmc * Vector3(ts, 1, 1)
		var tlens := thumb_len
		var td0 := (hx.basis * dt0).normalized()
		var tn0 := hx.basis * tn
		tn0 = (tn0 - td0 * tn0.dot(td0)).normalized()
		var tax := td0.cross(tn0).normalized()
		var TD := _contact(hx * tp0, td0, tax, tlens, [thumb_r, thumb_r, thumb_r * 0.8], ta, stop_u.get(k + "thumb", Vector3.ZERO),
			[Vector2(-10, 30), Vector2(-15, 60), Vector2(-15, 80)], plane if fault != "paddle" else [], 0.0, dt)
		stop_u[k + "thumb"] = TD[8]
		ta = TD[7]
		var TP := [TD[0], TD[1], TD[2], TD[3], TD[4], TD[5], TD[6]]
		for i in 3:
			skel["thumb_0" + str(i + 1) + "_" + sd] = _bone(TP[i], TP[4 + i], Basis(tax, deg_to_rad(90.0)) * TP[4 + i])
		info["thumb"] = [TP[0], TP[1], TP[2], TP[3]]
		info["thumb_a"] = ta
		var ut := 0.0
		for uu in info.u: ut += float(uu) * 0.25
		if state == "free" and ut > 0.25 or mind != null and float(mind.along.get(k, 0.0)) > 0.1: info.state = "touch"     # its fingers lie on what they met (the hand itself is free)
		dbg[k] = info
	cost_us = Time.get_ticks_usec() - t0
