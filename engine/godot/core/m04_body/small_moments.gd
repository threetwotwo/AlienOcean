## M04 her small moments at rest 0.1.0 (28 Dec 2026, Gary: "Add life to her", and his rule for every character: "never completely still").
## ROOT: hanging still she sculled with her hands and feet, well, but for half a minute on end she did that one thing and looked straight ahead (31 pictures, one a second: all alike). A child in the
## water is never only busy with staying where she is: she looks at her own hand, swings a leg, looks for the light above her, over her shoulder, at her shoes, she stretches, she sighs.
##  - ONE AT A TIME, with a pause between: the one she has not done for the longest is the likeliest, never the same twice running; which, on which side, how large and when is hashed from their number, so every tick rate draws the same ones.
##  - TOP TO TOE: the eyes begin, then the head, the chest, the hips and the legs, each a little later (hip_lead.gd and foot_water.gd carry the trunk's and the legs' share, inside their own limits).
##  - THE OTHER HAND GOES ON HOLDING HER: a moment takes one arm, only a stretch takes both.
##  - SHE GIVES IT UP AT ONCE: the stick, a creature, a wall, the sand: whatever is not rest ends it in less than half a second.
## Standing on the ground her legs belong to the ground: there she has the ones above her belt.
## Portable core (no nodes, no rendering). AO_GIRL_MOMENTS=0 = without.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const HipLead := preload("res://core/m04_body/hip_lead.gd")
const D := PI / 180.0
const PAUSE := Vector2(1.4, 4.4)        # s from one to the next
const FIRST := 2.4                      # s at rest before the first
const COMES := 0.7                      # s ... so softly she is free for them
const GOES := 0.42                      # s ... and so quickly she is not
const SIZE := Vector2(0.78, 1.0)
const WIDE := Vector2(9.0, 16.0)        # s between two of a kind at least ... (STRETCH and SIGH: the longer waits below)
## [name, how long (s), how often, does it need her eyes, in the water only, seconds until it may come again]
const KINDS := [["hand", 4.6, 1.0, true, false, 14.0], ["leg", 3.6, 1.0, false, true, 7.0], ["light", 4.4, 0.8, true, false, 16.0], ["behind", 3.8, 0.9, true, false, 13.0],
	["shoes", 3.8, 0.7, true, true, 18.0], ["stretch", 4.4, 0.6, false, false, 38.0], ["sigh", 5.2, 0.5, false, false, 45.0]]

var on := OS.get_environment("AO_GIRL_MOMENTS") != "0"
var kind := ""               # what she does now, "" nothing
var x := 0.0                 # s into it (below 0: until the next)
var side := 1.0              # with her right (1), her left (-1)
var free := 0.0              # 0..1 how far she is at rest
var sighs := false           # true for one tick: the breath belongs to it (character_brain.gd)
var look := {}               # {"yaw" (+ right), "pitch" (+ up), "w", "tilt"} off her own look, or {"hand": "L", "w"}
var hips := Vector3.ZERO     # rad for hip_lead.gd, her own axes: tuck, turn (+ to her left), tip (+ right side up)
var chest := Vector3.ZERO
var legs := {}               # "L", "R" -> deg [thigh ahead, knee, ankle (+ drawn up), toes (+ bent back), out]
var arms := {}               # "L", "R" -> {w, at, pole, palm, back, curl, spread, cup}
var only := OS.get_environment("AO_GIRL_ONLY")     # tests, films: this one again and again
var count := 0
var _size := 1.0
var _long := 1.0
var _rest := 0.0
var _last := {}
var _sighed := false
var _was := ""
var _t := 0.0

static func _row(i: int, k: float) -> float: return fposmod(sin(float(i + 3) * 127.1 * k + k * 311.7) * 43758.5453, 1.0)
static func _in(t: float, a: float, b: float) -> float: var u := clampf((t - a) / (b - a), 0.0, 1.0); return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)      # (neither place, speed nor push starts in one picture)
static func _span(t: float, a: float, b: float, c: float, d: float) -> float: return _in(t, a, b) * (1.0 - _in(t, c, d))

## rest: 0..1 she is at rest, water: in it, not standing; eyes: her look is her own (nothing holds it, or only a coral she has looked at long enough); near: something is so near that arms and legs keep still; breathes_in: a breath begins this tick
func step(rest: float, water: bool, eyes: bool, near: bool, breathes_in: bool, dt: float) -> void:
	_t += dt; sighs = false; look = {}; hips = Vector3.ZERO; chest = Vector3.ZERO; legs = {}; arms = {}
	if not on: return
	free = move_toward(free, clampf(rest, 0.0, 1.0), dt / (COMES if rest > free else GOES)); _rest = _rest + dt if rest > 0.9 else 0.0
	if free <= 0.0 or (rest < 0.5 and kind == ""): kind = ""; x = -FIRST; return
	x += dt
	if kind == "" and x >= 0.0 and rest > 0.9: _choose(water, eyes, near)
	if kind == "": x = minf(x, 0.0); return
	if kind == "sigh" and not _sighed: x = 0.0; _sighed = breathes_in; sighs = breathes_in; return      # (a sigh begins with a breath)
	if x >= _long: kind = ""; count += 1; x = -lerpf(PAUSE.x, PAUSE.y, _row(count, 0.5698403)); return
	_do(_in(free, 0.0, 1.0), water)

func _choose(water: bool, eyes: bool, near: bool) -> void:
	var sum := 0.0; var can := []
	for k: Array in KINDS:
		var n: String = k[0]
		if only != "": can.append([k, 1.0 if n == only else 0.0]); sum += can[-1][1]; continue
		if (k[3] and not eyes) or (k[4] and not water) or (near and n in ["leg", "stretch", "shoes"]) or (n == "stretch" and _rest < 16.0) or (n == "sigh" and _rest < 9.0): continue
		var ago: float = (_t - float(_last.get(n, _t - 2.0 * float(k[5])))) / float(k[5]); var w: float = float(k[2]) * maxf(0.0, ago - 0.6) * ago if n != _was else 0.0
		if w > 0.0: can.append([k, w]); sum += w
	if sum <= 0.0: x = -0.6; return
	var at := _row(count, 0.7548777) * sum
	for c: Array in can:
		at -= float(c[1])
		if at <= 0.0 and float(c[1]) > 0.0:
			kind = c[0][0]; _was = kind; x = 0.0; _last[kind] = _t; _long = float(c[0][1]) * lerpf(0.92, 1.12, _row(count, 0.4142136)); _size = lerpf(SIZE.x, SIZE.y, _row(count, 0.8191725)); side = 1.0 if _row(count, 0.6180340) > 0.5 else -1.0; _sighed = false; return
	x = -0.6

func _do(f: float, water: bool) -> void:
	var t := x; var e := _long; var s := "R" if side > 0.0 else "L"; var o := "L" if side > 0.0 else "R"; var k := f * _size
	match kind:
		"hand":      # she lifts one hand before her face, looks at it, turns it over, the fingers run through the water one after the other
			var w := _span(t, 0.12, 1.15, e - 1.15, e); var over := _in(t, 1.35, 2.35) * (1.0 - _in(t, e - 1.7, e - 0.9)); look = {"hand": s, "w": f * _span(t, 0.0, 0.25, e - 1.1, e - 0.7), "tilt": 0.10 * side * k * _span(t, 0.7, 1.6, e - 1.2, e - 0.3)}
			var a := PI * 0.86 * over; var wave := sin(TAU * (t - 1.1) / 0.95) * _span(t, 1.0, 1.4, e - 1.5, e - 1.0)
			arms[s] = {"w": w * f, "at": Vector3(-0.22, 0.10, 0.60), "pole": Vector3(0.62, -0.75, 0.05), "palm": Vector3(sin(a), 0.25, -cos(a)), "back": lerpf(-0.12, 0.30, over) + 0.10 * wave, "curl": 0.24 - 0.10 * wave, "spread": 0.45 + 0.35 * over, "cup": 6.0 * (1.0 - over), "wave": 0.16 * _span(t, 1.0, 1.4, e - 1.5, e - 1.0), "at_wave": TAU * t / 0.95}
			chest = Vector3(-2.0, 5.0 * side, -2.0 * side) * D * k * _span(t, 0.3, 1.4, e - 1.2, e)
		"leg":       # one leg swings forward and far back, its foot trails and points; the other gives a little the other way
			var a := _span(t, 0.0, 0.85, 0.85, 1.85); var b := _span(t, 0.95, 1.95, 2.05, e); var kb := _span(t, 1.10, 2.10, 2.25, e)
			legs[s] = [k * (34.0 * a - 26.0 * b), k * (26.0 * a + 58.0 * kb), k * (10.0 * a - 26.0 * _span(t, 1.2, 2.2, 2.5, e)), k * (12.0 * a - 16.0 * _span(t, 1.3, 2.3, 2.6, e)), k * 6.0 * (a + b)]; legs[o] = [k * (-9.0 * a + 8.0 * b), k * 7.0 * b, 0.0, 0.0, 0.0]
			hips = Vector3(6.0 * a - 6.0 * b, 9.0 * side * (a - b), 7.0 * side * (a + 0.6 * b)) * D * k; chest = Vector3(0.0, -6.0 * side * (a - b), -3.0 * side * a) * D * k
		"light":     # she looks up to the light; her chest opens, her legs drift back, her hands sink
			var w := _span(t, 0.20, 1.40, e - 1.4, e); look = {"yaw": 0.22 * side, "pitch": 0.42, "w": f * _span(t, 0.0, 0.25, e - 1.0, e - 0.6), "tilt": -0.07 * side * k * w}
			chest = Vector3(13.0, 3.0 * side, 0.0) * D * k * w; hips = Vector3(-8.0, 0.0, 2.0 * side) * D * k * _span(t, 0.5, 1.8, e - 1.2, e)
			if water: var g := _span(t, 0.6, 2.0, e - 1.2, e); legs[s] = [-10.0 * k * g, 15.0 * k * g, -9.0 * k * g, -6.0 * k * g, 3.0 * k * g]; legs[o] = [-5.0 * k * g, 7.0 * k * g, -7.0 * k * g, -5.0 * k * g, 0.0]
		"behind":    # what is behind her? Over one shoulder: eyes, head, chest, then the hips a little, the near arm opens
			var w := _span(t, 0.25, 1.10, e - 1.2, e - 0.1); look = {"yaw": 1.45 * side, "pitch": -0.05 + 0.10 * _in(t, 1.4, 2.2), "w": f * _span(t, 0.0, 0.2, e - 1.2, e - 0.8), "tilt": 0.05 * side * k * w}
			chest = Vector3(1.0, -26.0 * side, -4.0 * side) * D * k * w; hips = Vector3(0.0, -12.0 * side, 3.0 * side) * D * k * _span(t, 0.55, 1.6, e - 1.0, e)
			if water: var g := _span(t, 0.7, 1.7, e - 1.0, e); legs[s] = [-9.0 * k * g, 12.0 * k * g, 0.0, -5.0 * k * g, 4.0 * k * g]; legs[o] = [8.0 * k * g, 6.0 * k * g, 0.0, 0.0, 0.0]
		"shoes":     # she looks down at her feet and lets them talk to each other: up and down in turns
			var w := _span(t, 0.30, 1.2, e - 1.1, e); look = {"yaw": 0.10 * side, "pitch": -1.0, "w": f * _span(t, 0.0, 0.25, e - 1.0, e - 0.6), "tilt": 0.06 * side * k * w}; chest = Vector3(-12.0, 0.0, 2.0 * side) * D * k * w; hips = Vector3(9.0, 0.0, 0.0) * D * k * w
			var g := _span(t, 1.0, 1.5, e - 1.3, e - 0.6); var u := TAU * 1.25 * (t - 1.0)
			for l: String in ["L", "R"]: var q := u + (0.0 if l == s else PI); legs[l] = [k * 20.0 * w, k * (13.0 * w + 3.0 * g * sin(q)), k * (g * 19.0 * sin(q)), k * g * 13.0 * sin(q - 0.7), k * 2.0 * w]
		"stretch":   # arms out and back, fingers wide, back long, toes pointed; then she lets go of it all at once and it sinks home
			var w := _span(t, 0.0, 1.55, 2.45, e); var h := _span(t, 0.15, 1.7, 2.35, e - 0.5); chest = Vector3(13.0 * h, 0.0, 4.0 * side * h) * D * k; hips = Vector3(-9.0 * h, 0.0, -3.0 * side * h) * D * k; look = {"tilt": -0.08 * side * k * h}
			for l: String in ["L", "R"]:
				var late := 0.10 if l == o else 0.0; arms[l] = {"w": f * _span(t, late, 1.55 + late, 2.45 + late, e), "at": Vector3(0.90, 0.16 if l == s else 0.04, -0.10), "pole": Vector3(0.15, -0.45, -0.88), "palm": Vector3(0.0, -0.25, 1.0), "back": 0.55 * h, "curl": 0.05, "spread": 1.0, "cup": 0.0}
				if water: legs[l] = [-7.0 * k * h - (3.0 * k * h if l == s else 0.0), -16.0 * k * h, -24.0 * k * h, -12.0 * k * h, 5.0 * k * h]
		"sigh":      # (the breath and the shoulders are character_brain.gd's) her head sinks to one side and comes back, her legs hang
			var w := _span(t, 2.0, 3.1, e - 1.2, e); look = {"tilt": 0.26 * side * k * w}; chest = Vector3(5.0 * _span(t, 0.2, 1.9, 2.0, 3.2) - 7.0 * w, 0.0, 5.0 * side * w) * D * k; hips = Vector3(5.0 * w, 0.0, -6.0 * side * w) * D * k

## standing on the ground her trunk bends over hips that stay (in the water hip_lead.gd does it, about her middle): the belt a little, the ribs all of it; neck, head and shoulders ride on it, her arms go on hanging
const UP := {"spine_01": 0.18, "spine_02": 0.52, "spine_03": 1.0}
func stand(skel: Dictionary) -> void:
	var r := chest + 0.4 * Vector3(0.0, hips.y, hips.z)
	if r.length_squared() < 1e-9: return
	var cb := (skel["spine_03"] as Transform3D).basis.orthonormalized(); var at := {}; var turn := {}; var from: Vector3 = (skel["pelvis"] as Transform3D).origin; var to := from; var b := Basis(); var go := {}
	for n: String in UP: var o: Vector3 = (skel[n] as Transform3D).origin; to += b * (o - from); from = o; var v := cb * (r * float(UP[n])); b = Basis(v.normalized(), v.length()); at[n] = to; turn[n] = b
	for sd: String in ["_l", "_r"]: var u: Vector3 = (skel["upperarm" + sd] as Transform3D).origin; go[sd] = to + b * (u - from) - u
	for n: String in skel:
		if not skel[n] is Transform3D or n == "pelvis" or n.begins_with("thigh_") or n.begins_with("calf_") or n.begins_with("foot_") or n.begins_with("ball_"): continue
		var x: Transform3D = skel[n]; var sd := n.right(2)
		if turn.has(n): skel[n] = Transform3D(turn[n] * x.basis, at[n])
		elif go.has(sd) and not (n.begins_with("clavicle_") or n in HipLead.ON_HEAD): skel[n] = Transform3D(x.basis, x.origin + go[sd])
		else: skel[n] = Transform3D(b * x.basis, to + b * (x.origin - from))

## the arms, last on her finished pose; fingers: hand_water.gd's (it is told what this hand does)
func lay(skel: Dictionary, fingers: Dictionary) -> void:
	if arms.is_empty(): return
	var cb := (skel["spine_03"] as Transform3D).basis.orthonormalized()
	for s: String in arms:
		var a: Dictionary = arms[s]; var w: float = a.w
		if w <= 1e-4: continue
		var sd := s.to_lower(); var sg := -1.0 if s == "L" else 1.0; var U: Transform3D = skel["upperarm_" + sd]; var L: Transform3D = skel["lowerarm_" + sd]; var H: Transform3D = skel["hand_" + sd]
		var l1 := U.origin.distance_to(L.origin); var l2 := L.origin.distance_to(H.origin); var ln := l1 + l2; var f := Basis(cb.x * sg, cb.y, -cb.z)      # out, up, ahead
		# from where her arm is to where it goes, round the shoulder, not through it
		var now := H.origin - U.origin; var to: Vector3 = f * (a.at as Vector3) * ln; var d := now.normalized().slerp(to.normalized(), w); var at := U.origin + d * lerpf(now.length(), to.length(), w)
		var mid := L.origin - (U.origin + H.origin) * 0.5; var pole: Vector3 = (f * (a.pole as Vector3)).normalized()
		if mid.length() > 1e-3 and mid.normalized().dot(pole) > -0.98: pole = mid.normalized().slerp(pole, w)
		var ik := BM.two_bone(U.origin, at, U.origin + pole, l1, l2, 0.995, 0.01, 142.0); var m: Vector3 = ik.mid; var g: Vector3 = ik.eff
		var q1 := Basis(Quaternion((L.origin - U.origin).normalized(), (m - U.origin).normalized())); var q2 := Basis(Quaternion((H.origin - L.origin).normalized(), (g - m).normalized()))
		skel["upperarm_" + sd] = Transform3D(q1 * U.basis, U.origin); skel["lowerarm_" + sd] = Transform3D(q2 * L.basis, m)
		# the palm to where it looks, the wrist bent back by so much
		var fd := (g - m).normalized(); var hb := q2 * H.basis.orthonormalized(); var pz: Vector3 = -(f * (a.palm as Vector3)); pz = (pz - fd * pz.dot(fd)).normalized(); var want := Basis(fd.cross(pz), fd, pz).orthonormalized(); want = Basis(want.x, float(a.back)) * want
		skel["hand_" + sd] = Transform3D(Basis(hb.get_rotation_quaternion().slerp(want.get_rotation_quaternion(), w)), g)
		var had: Array = fingers.get(s, [0.0, 0.2, 0.2, 0.0, 0.0, [0.0, 0.0, 0.0, 0.0, 0.0], 1.0]); var each: Array = (had[5] as Array).duplicate()
		for i in 5: each[i] = lerpf(float(each[i]), float(a.get("wave", 0.0)) * sin(float(a.get("at_wave", 0.0)) - 0.75 * i), w)
		fingers[s] = [maxf(float(had[0]), w), lerpf(had[1], a.curl, w), lerpf(had[2], a.spread, w), lerpf(had[3], a.cup, w), lerpf(had[4], 0.0, w), each, lerpf(had[6], 1.7, w)]
