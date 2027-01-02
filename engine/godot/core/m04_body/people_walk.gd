## M04 people's walk 0.1.0 (25 Dec 2026, Gary: "Just use high quality mocap or ready made animations first?"): on land the girl is moved by recordings
## of a real person walking, running, starting, stopping and turning, not by a walk made of rules. Portable core (no nodes, no rendering).
##  - WHAT PLAYS: ten times a second, and at once when the stick changes, the recorded frame is looked up whose next 0.6 s goes where she is going and
##    whose feet and hips stand and move as hers do now (motion matching, Clavet 2016); in between the recording simply plays on.
##  - NO JUMPS: what the new place differs from the old one, in every joint and its speed, dies away in about a third of a second.
##  - BOOTS STAND: a boot that stands in the recording keeps its place on her ground (heel, then ball); a leg that is too short lifts the heel.
##  - PACE: she moves exactly as the motor says; the recording's clock and stride share the difference.
## Data: assets/girl/walk/<name>.json + .walk, written by tools/mocap/people_walk.py (which also holds this same code in python, with the numbers it is tested by).
extends RefCounted

const DIR := "res://assets/girl/walk/"
const NQ := 23; const NP := 12; const NF := 26; const BLOCK := 16
const LOOK_S := 0.1            # s between two looks into the recordings
const STAY := 0.35             # how much better another place must fit before she leaves the one that plays
const HL_BODY := 0.16          # s: half-life in which a change of place dies away
const HL_TRUNK := 0.24; const TRUNK := 7      # the first seven bones, hips to head: the heavy part takes longer
const HL_FOOT := 0.10
const FREE_FAR := 0.28         # m: a standing boot this far from where the recording has it lets go
const REACH := 0.996
const ROLL_MAX := 0.75
const WALK_RUN := Vector2(1.70, 1.95)     # m/s
const CLEAR := Vector2(0.025, 0.06)   # m, walking and running: the least a boot is off the ground in the middle of its swing
const TIP := 1.15              # rad: the most a boot is tipped over its toes
const TOE_IN := 0.03; const TOE_OUT := 0.40; const SWIVEL := 0.55      # rad
const TOE_LEN := 0.085       # m: her boot's toe beyond the ball of her foot, with a finger's room
const PUSH_HL := 0.035       # s
var paces := [Vector3.ZERO, Vector3.ZERO]     # m/s: how each boot goes in the recording; one that is let go starts from standing, so from so much less
const PASS_S := 0.12; const PASS_HL := 0.03       # s: so long before its way past the other boot it goes aside; and how soon
var kept := [Vector3.ZERO, Vector3.ZERO]; var kept_to := [Vector3.ZERO, Vector3.ZERO]; var kept_v := [Vector3.ZERO, Vector3.ZERO]
const DRAG := 0.02           # m: the most a boot's toes are drawn along behind her before it leaves the ground
const USED_UP := 0.03        # s before a boot lands that its room over the ground is used up: the recording calls the contact up to a frame early, and held up until then it fell the last 5 to 8 cm in one tick, the knee snapping straight after it
const FALL_V := 1.15        # m/s
var hip_was := NAN
const SPRINT_ARM := 0.17      # rad
var wide_arm := 0.0
const BRAKE := 0.60            # rad
const HILL := 0.25             # of the slope
const UPPER := ["spine_01", "spine_02", "spine_03", "neck_lower", "neck_upper", "head", "clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]
const HALF_W := 0.092          # m from her middle line to the ankle at least: her trouser legs are 85 mm thick inwards of the bone, a boot 71 mm
const EDGE := 0.046            # m, half the narrow part of a sole, from its middle
const STILL := 64              # the table's mark on frames of standing
const SPRINGY := 128           # the table's mark on frames of the springy walk
const APART := 0.180            # m between the ankles where one leg passes the other
const SINK := 0.06             # m: her hips may come down this much further where only one boot stands and is out of reach
const DIP := 0.05              # m
const HOME := 0.05             # m: standing still, a boot further than this from where the recording stands steps home
const HOME_S := 0.38           # s such a step takes
const HOME_UP := 0.045         # m

static var _cache := {}
var d: Dictionary                       # the table (shared)
var frame := 100.0
var t_look := 0.0
var oq: PackedVector3Array; var ow: PackedVector3Array      # joint offsets left of the last change (rotation vector) and their speed
var op := Vector3.ZERO; var opv := Vector3.ZERO
var oa := [Vector3.ZERO, Vector3.ZERO]; var oav := [Vector3.ZERO, Vector3.ZERO]
var lock := [null, null]; var kind := [0, 0]
var of := [Vector3.ZERO, Vector3.ZERO]; var ofv := [Vector3.ZERO, Vector3.ZERO]; var last_w := [null, null]
var gy := [NAN, NAN]                    # the ground under each boot, eased while it swings
var gn := [Vector3.UP, Vector3.UP]
var roll := [0.0, 0.0]; var drop := 0.0; var sr := 1.0
var want_was := Vector3.INF
var changes := 0
var springy_was := false; var springy := false                    # she is in the mood for the springy walk, and there is room for it (body_rig _pw_mood)
var con := [true, true]
var home := [-1.0, -1.0]                # share of a step home that is done (-1: none)
var land := [Vector3.ZERO, Vector3.ZERO]; var land_t := [0.0, 0.0]      # where and in how many s a swinging boot comes down
var up := [0.0, 0.0]; var up_kind := [0, 0]
var down_t := [0.0, 0.0]               # s a boot has stood
var take := [null, null]
var turn_off := [Vector3.ZERO, Vector3.ZERO]      # what a boot was turned off the recording's when she came to it
var flat_w := [0.0, 0.0]
var foot_yaw := [NAN, NAN]              # the way each boot points (world)
var side_w := [0.0, 0.0]                # how far a standing boot is laid flat sideways
var away := [0.0, 0.0]                 # m from where the recording has it
var vel_was := Vector3.INF; var fast := 0.0; var lean := 0.0
var last_ank := [Vector3.ZERO, Vector3.ZERO]
var short := [0.0, 0.0]                 # m a swinging boot was held back by the reach of its leg
var dragged := [0.0, 0.0]               # m its toes have been drawn along since it came down
var held := [Vector3.ZERO, Vector3.ZERO]      # the same, level, as it was drawn last
var off_t := [0.0, 0.0]                # s a boot has swung
var ank := [Vector3.ZERO, Vector3.ZERO]; var boot := [Basis(), Basis()]
var ank_l := [null, null]              # where her ankles are, in her own frame (last step): what the next look goes by

static func available(name_: String) -> bool: return FileAccess.file_exists(DIR + name_ + ".json") and FileAccess.file_exists(DIR + name_ + ".walk")

static func table(name_: String) -> Dictionary:
	if _cache.has(name_): return _cache[name_]
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + name_ + ".json"))
	var b := FileAccess.get_file_as_bytes(DIR + name_ + ".walk"); var n := int(j.frames); var o := {"n": n, "raw": b}
	o["oq"] = 0; o["op"] = n * NQ * 4 * 2; var at: int = o.op + n * NP * 2
	var ft := PackedFloat32Array(); ft.resize(n * NF)
	for i in n * NF: ft[i] = b.decode_half(at + i * 2)
	at += n * NF * 2; var left := PackedInt32Array(); left.resize(n); var fl := PackedInt32Array(); fl.resize(n)
	for i in n: left[i] = b.decode_s16(at + i * 2); fl[i] = b.decode_s16(at + (n + i) * 2)
	at += n * 4; var k := (n + BLOCK - 1) / BLOCK
	o["lo"] = b.slice(at, at + k * NF * 4).to_float32_array(); o["hi"] = b.slice(at + k * NF * 4, at + k * NF * 8).to_float32_array(); o["blocks"] = k
	o["ft"] = ft; o["left"] = left; o["fl"] = fl; o["mean"] = PackedFloat32Array(j.mean); o["scale"] = PackedFloat32Array(j.scale)
	var bi := {}; var rp := {}; var rb := {}
	for i in j.bones.size(): bi[j.bones[i]] = i
	for q in j.rest:
		var v: Array = j.rest[q]; rp[q] = Vector3(v[0], v[1], v[2]); rb[q] = Basis(Vector3(v[3], v[4], v[5]), Vector3(v[6], v[7], v[8]), Vector3(v[9], v[10], v[11]))
	o["bi"] = bi; o["rp"] = rp; o["rb"] = rb; o["sole"] = float(j.sole); o["heel"] = float(j.heel); o["ball"] = float(j.ball)
	_cache[name_] = o
	return o

func _init(name_ := "") -> void:
	if name_ != "": d = table(name_)
	oq.resize(NQ); ow.resize(NQ)

# ---- the table
func _q(i: int, k: int) -> Quaternion:
	var o := (i * NQ + k) * 8; var r: PackedByteArray = d.raw
	return Quaternion(r.decode_s16(o) / 32767.0, r.decode_s16(o + 2) / 32767.0, r.decode_s16(o + 4) / 32767.0, r.decode_s16(o + 6) / 32767.0)
func _p3(i: int, k: int) -> Vector3:
	var o: int = d.op + (i * NP + k) * 2; var r: PackedByteArray = d.raw
	return Vector3(r.decode_s16(o), r.decode_s16(o + 2), r.decode_s16(o + 4)) / 4000.0
func _at(f: float) -> Dictionary:
	# a smooth curve (cubic B-spline) through the recording's 30 poses a second: joined by straight lines it had a corner at each, and at 60 pictures a second her hips and knees hopped at every other one
	var i := clampi(int(f), 0, int(d.n) - 1); var k := clampf(f - i, 0.0, 1.0); var j := i + 1 if d.left[i] > 0 else i
	var h := i - 1 if i > 0 and d.left[i - 1] == d.left[i] + 1 else i; var g := j + 1 if j > i and d.left[j] > 0 else j
	var a := (1.0 - k) * (1.0 - k) * (1.0 - k) / 6.0; var e := k * k * k / 6.0; var b0 := (3.0 * k * k * k - 6.0 * k * k + 4.0) / 6.0; var c := 1.0 - a - b0 - e
	var q: Array[Quaternion] = []; q.resize(NQ)
	for b in NQ:
		var m := _q(i, b).normalized(); var x := _q(h, b).normalized(); var y := _q(j, b).normalized(); var z := _q(g, b).normalized()
		q[b] = (m * b0 + x * (a if m.dot(x) >= 0.0 else -a) + y * (c if m.dot(y) >= 0.0 else -c) + z * (e if m.dot(z) >= 0.0 else -e)).normalized()
	var at := func(o: int) -> Vector3: return _p3(h, o) * a + _p3(i, o) * b0 + _p3(j, o) * c + _p3(g, o) * e
	var near := i if k < 0.5 else j; var fl: int = d.fl[near]
	return {"q": q, "pel": at.call(0), "ank": [_p3(i, 3).lerp(_p3(j, 3), k), _p3(i, 6).lerp(_p3(j, 6), k)], "vl": _p3(i, 9).lerp(_p3(j, 9), k),      # vl: x, z, turn
		"con": [fl & 1 != 0, fl & 2 != 0], "ball": [fl & 4 != 0, fl & 8 != 0]}

func _find(q: PackedFloat32Array, stay: int, stay_cost: float, not_: int, only: int) -> Vector2:
	## the frame nearest to q; a block of frames is only read when its box can hold something nearer
	var best := stay_cost; var bi := stay; var lo: PackedFloat32Array = d.lo; var hi: PackedFloat32Array = d.hi; var ft: PackedFloat32Array = d.ft; var left: PackedInt32Array = d.left; var fl: PackedInt32Array = d.fl; var n: int = d.n
	for b in int(d.blocks):
		var o := b * NF; var c := 0.0; var k := 0
		while k < NF:
			var x := q[k]; var l := lo[o + k]
			if x < l: c += (l - x) * (l - x)
			else:
				var h := hi[o + k]
				if x > h: c += (x - h) * (x - h)
			k += 1
			if c >= best: break
		if c >= best: continue
		for i in range(b * BLOCK, mini(n, (b + 1) * BLOCK)):
			if left[i] <= 24 or fl[i] & not_ or fl[i] & only != only: continue
			var p := i * NF; var e := 0.0; k = 0
			while k < NF:
				var y := ft[p + k] - q[k]; e += y * y; k += 1
				if e >= best: break
			if e < best: best = e; bi = i
	return Vector2(bi, best)

## her boots are wider than a person's shoes: each keeps to its own side of the line she walks on
static func side_x(x: float, sg: float) -> float: return sg * maxf(sg * x, HALF_W + 0.15 * minf(sg * x - HALF_W, 0.0))

static func _log(q: Quaternion) -> Vector3:
	if q.w < 0.0: q = -q
	var v := Vector3(q.x, q.y, q.z); var s := v.length()
	return v / s * 2.0 * atan2(s, q.w) if s > 1e-8 else v * 2.0
static func _exp(v: Vector3) -> Quaternion:
	var a := v.length()
	return Quaternion(v / a, a) if a > 1e-7 else Quaternion.IDENTITY
static func _decay(x: Vector3, v: Vector3, hl: float, dt: float) -> Array:
	var y := 2.0 * 0.69314718 / hl; var j := v + x * y; var e := exp(-y * dt)
	return [(x + j * dt) * e, (v - j * y * dt) * e]

static func cur_hip(X: Dictionary, s: int) -> Vector3: return X["thigh_l" if s == 0 else "thigh_r"]

## a boot beside the other keeps off it by the thickness of her trouser legs; one well before or behind it may stand on her line
func _apart(at: Vector3, s: int, R: Basis) -> Vector3:
	var d2: Vector3 = R.transposed() * (at - (last_ank[1 - s] as Vector3)); var sg := -1.0 if s == 0 else 1.0
	# (a boot she turns over points across her way: its toes need that much more)
	var o_yaw: float = foot_yaw[1 - s]; var across := 0.0 if is_nan(o_yaw) else 0.19 * maxf(0.0, sin(-sg * wrapf(o_yaw - atan2(-R.x.z, R.x.x), -PI, PI)))
	var room := (APART + across) * (1.0 - smoothstep(0.24, 0.34, absf(d2.z)))
	return at + R.x * sg * maxf(room - d2.x * sg, 0.0)

## a boot does not swing into a wall: where its toe would go in, it stays out by as much (toes: from her ankle to the ball of her foot)
func _off_wall(c: Vector3, toes: Vector3, at: Vector3, ray_) -> Vector3:
	if ray_ == null: return c
	toes.y = 0.0; var tip := Vector3(c.x, at.y + 0.12, c.z) + toes + toes.normalized() * TOE_LEN; var from := at + Vector3(0, 0.12, 0); var hit: Dictionary = ray_.call(from, tip)
	if hit.is_empty() or absf((hit.normal as Vector3).y) > 0.3: return c
	return c + (hit.normal as Vector3) * maxf((hit.position - tip).dot(hit.normal), 0.0)

func at_home() -> bool: return bool(con[0]) and bool(con[1]) and home[0] < 0.0 and home[1] < 0.0 and away[0] < HOME and away[1] < HOME

## feet: her boots (world Transform3D, ankle and frame), when she comes to the recordings from standing or landing
## going: m/s, how those boots go. (2 Jan: one taken over in the air stood still at once, and stood on the ground at once if the recording's did. It goes on as it went and comes down where it is to stand)
func reset(f := -1.0, feet := [null, null], going := [Vector3.ZERO, Vector3.ZERO]) -> void:
	take_v = going.duplicate(); for s in 2: aloft[s] = (going[s] as Vector3).length() > ALOFT and (going[1 - s] as Vector3).length() < ALOFT
	take = feet.duplicate(); foot_yaw = [NAN, NAN]; held = [Vector3.ZERO, Vector3.ZERO]; turn_off = [Vector3.ZERO, Vector3.ZERO]; vel_was = Vector3.INF; fast = 0.0; lean = 0.0; side_w = [0.0, 0.0]; flat_w = [0.0, 0.0]; off_t = [0.0, 0.0]; away = [0.0, 0.0]
	frame = f if f >= 0.0 else 100.0
	oq.fill(Vector3.ZERO); ow.fill(Vector3.ZERO); op = Vector3.ZERO; opv = Vector3.ZERO; oa = [Vector3.ZERO, Vector3.ZERO]; oav = oa.duplicate()
	lock = [null, null]; of = oa.duplicate(); ofv = oa.duplicate(); last_w = [null, null]; gy = [NAN, NAN]; drop = 0.0; roll = [0.0, 0.0]; t_look = 1.0; home = [-1.0, -1.0]; ank_l = [null, null]; kept = [Vector3.ZERO, Vector3.ZERO]; kept_to = [Vector3.ZERO, Vector3.ZERO]; kept_v = [Vector3.ZERO, Vector3.ZERO]; hip_was = NAN

## One step. at: her place on the ground (world), yaw, vel (world), way: [place, yaw] of her in 0.2, 0.4 and 0.6 s; want: the velocity the stick asks for.
## len: {"thigh", "shin"} m. floor_at(x, z) -> y, normal_at(x, z) -> Vector3 or null.
## Returns {"W": {bone: Basis, the turn from her rest}, "X": {joint: Vector3}, "foot": [Transform3D, ...] (rest frame applied), "con": [...]}
func step(dt: float, at: Vector3, yaw: float, vel: Vector3, way: Array, want: Vector3, len_: Dictionary, floor_at = null, normal_at = null, ray_ = null) -> Dictionary:
	t_look += dt; frame += 30.0 * dt * pow(sr, 0.65)
	var n: int = d.n; var i := mini(int(frame), n - 1); var bi: Dictionary = d.bi; var rp: Dictionary = d.rp
	var turned := want_was.is_finite() and want.distance_to(want_was) > 0.35; var r_inv := Basis(Vector3.UP, -yaw)
	if t_look >= LOOK_S or turned or springy_was != springy or d.left[i] < 2:
		want_was = want; t_look = 0.0; springy_was = springy
		var q := PackedFloat32Array(); q.resize(NF); var ft: PackedFloat32Array = d.ft
		for k in NF: q[k] = ft[i * NF + k]
		for h in 3:
			var g: Vector3 = r_inv * ((way[h][0] as Vector3) - at); var dy: float = way[h][1] - yaw; var v4 := [g.x, g.z, sin(dy), cos(dy)]
			for k in 4: q[h * 4 + k] = (float(v4[k]) - d.mean[h * 4 + k]) * d.scale[h * 4 + k]
		for s in 2:
			if ank_l[s] != null:
				for k in 3: q[12 + s * 3 + k] = ((ank_l[s] as Vector3)[k] - d.mean[12 + s * 3 + k]) * d.scale[12 + s * 3 + k]
		var stay := 0.0
		if d.left[i] > 8:
			for k in NF: stay += pow(ft[i * NF + k] - q[k], 2.0)
			stay -= STAY
		else: stay = 1e9
		# people change from a walk to a run at one speed, not by taste (Froude 0.5): below it no running frame is looked at, above it no walking one
		var soon := ((way[2][0] as Vector3) - (way[1][0] as Vector3)).length() / 0.2; var not_ := 16 if soon < WALK_RUN.x else (32 if soon > WALK_RUN.y else 0)
		var only := STILL if soon < 0.05 and want.length() < 0.05 and vel.length() < 0.3 else 0      # she stands: only standing is looked at, however her boots are; they step home
		if springy and only == 0 and soon < WALK_RUN.x: only = SPRINGY
		else: not_ |= SPRINGY
		if d.fl[i] & not_ or d.fl[i] & only != only: stay = 1e9
		var got := _find(q, i, maxf(stay, 0.0), not_, only); var b := int(got.x)
		if not from.is_empty(): _come(b)
		elif b != i and not (absi(b - i) < 8 and d.left[b] - d.left[i] == i - b): _go(b, dt)
	i = mini(int(frame), n - 1)      # (changed over in this step: the boots' next landing is read in the new recording, not from the old one's line)
	var P := _at(frame); var y := 2.0 * 0.69314718 / HL_TRUNK; var e := exp(-y * dt)
	for k in NQ:
		if k == TRUNK: y = 2.0 * 0.69314718 / HL_BODY; e = exp(-y * dt)
		var j := ow[k] + oq[k] * y; oq[k] = (oq[k] + j * dt) * e; ow[k] = (ow[k] - j * y * dt) * e
	var x := _decay(op, opv, HL_BODY, dt); op = x[0]; opv = x[1]
	for s in 2: x = _decay(oa[s], oav[s], HL_BODY, dt); oa[s] = x[0]; oav[s] = x[1]
	# pace
	var va := Vector2(P.vl.x, P.vl.y).length(); var vs := Vector2(vel.x, vel.z).length()
	sr += ((clampf(vs / va, 0.7, 1.7) if va > 0.25 and vs > 0.1 else 1.0) - sr) * (1.0 - exp(-dt / 0.12)); var stride := pow(sr, 0.35)
	var R := Basis(Vector3.UP, yaw); var W := {}; var X := {}
	for b in bi: W[b] = R * Basis(_exp(oq[bi[b]]) * (P.q[bi[b]] as Quaternion))
	# at a sprint her elbows go close by the jacket, which is thicker than the recorded people's: they keep a little wider of it
	wide_arm += (SPRINT_ARM * smoothstep(2.6, 3.6, vs) - wide_arm) * (1.0 - exp(-dt / 0.15))
	if wide_arm > 1e-3:
		for s in 2: for b in ["upperarm", "lowerarm", "hand"]: var sd: String = "_l" if s == 0 else "_r"; W[b + sd] = Basis(R.z, wide_arm * (-1.0 if s == 0 else 1.0)) * (W[b + sd] as Basis)
	# she brakes against her own weight: stopping hard the trunk goes back over the hips (the recorded people stop softer than the stick does)
	var brake := 0.0
	if vel_was.is_finite() and vs > 0.6: brake = clampf(-(vel - vel_was).dot(vel) / vs / dt / 6.5, 0.0, 1.0) * BRAKE * smoothstep(1.3, 2.0, maxf(vs, fast))
	# and going up she leans into the hill, going down away from it
	var up_hill: float = -((gn[0] as Vector3) + (gn[1] as Vector3)).dot(vel) / maxf(vs, 0.3) * 0.5; brake -= HILL * up_hill
	vel_was = vel; fast = maxf(vs, fast - 4.0 * dt); lean += (brake - lean) * (1.0 - exp(-dt / (0.07 if brake > maxf(lean, 0.0) else 0.30)))
	if absf(lean) > 1e-4:
		var tip := Basis(R.x, lean)
		for b in UPPER: W[b] = tip * (W[b] as Basis)
	var hips: Vector3 = at + R * ((P.pel as Vector3) + op); X["pelvis"] = hips
	for s in 2:
		var sd := "_l" if s == 0 else "_r"
		X["thigh" + sd] = hips + W.pelvis * ((rp["thigh" + sd] as Vector3) - rp.pelvis)
	# the boots
	# (a thick boot rolls over the joint of its toes, which stands toe_h over the ground, the toes flat before it; not over its underside)
	var toe_h := 0.0; var F := [Basis(), Basis()]; var sole: Array = []
	for s in 2:
		var sd := "_l" if s == 0 else "_r"
		var a: Vector3 = (P.ank[s] as Vector3) + oa[s]; a.z *= stride; a.x = side_x(a.x, -1.0 if s == 0 else 1.0); var w: Vector3 = at + R * a; w.y = a.y
		var down: float = d.sole - (rp["foot" + sd] as Vector3).y; sole = [Vector3.ZERO, Vector3(0, down, d.heel), (rp["ball" + sd] as Vector3) - (rp["foot" + sd] as Vector3)]; toe_h = (rp["ball" + sd] as Vector3).y - float(d.sole)
		var on: int = (2 if P.ball[s] else 1) if P.con[s] else 0
		# walking, one boot stays down until the other has come: only a run flies
		if on == 0 and lock[s] != null and (lock[1 - s] == null or home[1 - s] >= 0.0) and vs < WALK_RUN.x and (d.fl[i] & 16) == 0: on = kind[s]
		# one that has just come down stays down when she changes over to a recording whose boot is about to (let go and put down again it slid 7 cm)
		if on == 0 and lock[s] != null and home[s] < 0.0 and down_t[s] < 0.10:
			for q in 4:
				if i + q < n and d.left[i] >= q and (d.fl[i + q] & (1 << s)) != 0: on = kind[s]; break
		# a boot that has just left does not come down again where it left from
		if on > 0 and lock[s] == null and off_t[s] > 0.0 and off_t[s] < 0.10 and lock[1 - s] != null: on = 0
		# nor does it come down where the leg, already behind her, could not hold it
		if on > 0 and lock[s] == null and vs > 0.8 and (cur_hip(X, s) - (w + of[s])).dot(vel) > 0.30 * vs: on = 0
		# nor while it is still up in the air because she changed over to a recording whose boot stands already: it comes down first
		if on > 0 and lock[s] == null and lock[1 - s] != null and (oa[s] as Vector3).y > 0.018 and vs < WALK_RUN.x: on = 0; oa[s].y *= exp(-0.69314718 * dt / 0.04); oav[s].y = 0.0
		if aloft[s] and take[s] == null and Vector2(of[s].x, of[s].z).length() < 0.04 and (of[s] as Vector3).y < 0.018 or off_t[s] > 0.35: aloft[s] = false
		if aloft[s]: on = 0
		var on_w: float = 1.0 if on > 0 else 0.0
		var from_y := NAN
		if take[s] != null:
			var tk: Transform3D = take[s]; take[s] = null; from_y = tk.origin.y
			of[s] = Vector3(tk.origin.x - w.x, tk.origin.y - at.y - a.y, tk.origin.z - w.z); ofv[s] = Vector3.ZERO
			if aloft[s]:
				var a2: Vector3 = (_at(frame + 0.5).ank[s] as Vector3) - (P.ank[s] as Vector3); a2.z *= stride; var goes: Vector3 = vel + R * a2 * 60.0 * pow(sr, 0.65)
				ofv[s] = (take_v[s] as Vector3) - goes; of[s] = (of[s] as Vector3) - (ofv[s] as Vector3) * dt
			turn_off[s] = _log(((tk.basis.orthonormalized() * (d.rb["foot" + sd] as Basis).orthonormalized().transposed()) * (W["foot" + sd] as Basis).transposed()).get_rotation_quaternion())
		turn_off[s] *= exp(-0.69314718 * dt / 0.05)
		# a stiff thick sole stands on its whole width: the person's ankle may roll in, her boot may not
		F[s] = Basis(_exp(turn_off[s])) * (W["foot" + sd] as Basis); side_w[s] += (on_w - side_w[s]) * (1.0 - exp(-dt / 0.03)); F[s] = Basis((F[s] as Basis).z.normalized(), -asin(clampf((F[s] as Basis).x.y, -0.9, 0.9)) * maxf(side_w[s], 0.5)) * (F[s] as Basis)
		# once the ball carries her the toes do not stay up
		flat_w[s] += ((1.0 if on == 2 else 0.0) - flat_w[s]) * (1.0 - exp(-dt / 0.05)); var tu := -(F[s] as Basis).z.y
		if tu > 0.0: F[s] = Basis((F[s] as Basis).x.normalized(), -asin(minf(tu, 0.9)) * flat_w[s]) * (F[s] as Basis)
		var heel_up := asin(clampf((F[s] as Basis).z.y, -1.0, 1.0))      # (a stiff boot is never stood on its toe's end)
		if heel_up > TIP: F[s] = Basis((F[s] as Basis).x.normalized(), heel_up - TIP) * (F[s] as Basis)
		# a boot that stands does not swivel, and none turns its toes in: thick boots would stand in each other
		var yw := atan2(-(F[s] as Basis).x.z, (F[s] as Basis).x.x); var sg_ := -1.0 if s == 0 else 1.0; var to_yaw := yaw + sg_ * clampf(sg_ * wrapf(yw - yaw, -PI, PI), -TOE_OUT, TOE_IN)
		if is_nan(foot_yaw[s]): foot_yaw[s] = yw
		var by := wrapf(to_yaw - float(foot_yaw[s]), -PI, PI)
		foot_yaw[s] += by * (1.0 - exp(-dt / 0.04)) if lock[s] == null or home[s] >= 0.0 else by - clampf(by, -SWIVEL, SWIVEL)
		F[s] = Basis(Vector3.UP, wrapf(float(foot_yaw[s]) - yw, -PI, PI)) * (F[s] as Basis)
		var cur: Vector3 = w + of[s]
		if lock[s] != null: var l: Vector3 = (lock[s] as Vector3) - (F[s] as Basis) * (sole[kind[s]] as Vector3); cur = Vector3(l.x, w.y, l.z)
		var far := Vector2(cur.x - w.x, cur.z - w.z).length(); away[s] = far
		# standing still with a boot away from home (she stopped in mid stride, or turned on the spot): it steps home, one at a time
		if lock[s] != null and home[s] < 0.0 and home[1 - s] < 0.0 and far > HOME and vs < 0.08 and va < 0.15 and lock[1 - s] != null: home[s] = 0.0
		if on == 0:      # where it will come down: the recording read on to its next contact, her way going on
			var j := i; var bit := 1 << s
			if (cur - cur_hip(X, s)).dot(vel) < 0.0:      # (she had to lift it before the recording does: that stand is over, the next one counts)
				while j < mini(i + 24, n - 1) and d.left[j] > 0 and (d.fl[j] & bit) != 0: j += 1
			while j < mini(i + 24, n - 1) and d.left[j] > 0 and (d.fl[j] & bit) == 0: j += 1
			var tt := maxf(j - frame, 0.0) / 30.0 / pow(sr, 0.65); var pl := _p3(j, 3 + 3 * s) + (_decay(oa[s], oav[s], HL_BODY, tt)[0] as Vector3); pl.z *= stride; pl.x = side_x(pl.x, -1.0 if s == 0 else 1.0)
			land[s] = at + vel * tt + R * pl; land_t[s] = tt
			if lock[s] == null: land[s] += _decay(of[s], ofv[s], clampf(tt * 0.3, 0.035, HL_FOOT), tt)[0]
		else: land[s] = w; land_t[s] = 0.0
		if home[s] >= 0.0:
			w = _apart(w, s, R); land[s] = w      # (the other boot may stand a little inside its own place: keep her trouser legs off each other)
			home[s] += dt / HOME_S; var u := clampf(home[s], 0.0, 1.0); var k := u * u * (3.0 - 2.0 * u)
			if vs > 0.25 or u >= 1.0:
				home[s] = -1.0; of[s] = Vector3.ZERO if u >= 1.0 else (cur - w).lerp(Vector3.ZERO, k); ofv[s] = Vector3.ZERO
				if u >= 1.0: short[s] = 0.0; lock[s] = w + (F[s] as Basis) * (sole[2] as Vector3); kind[s] = 2; cur = w
				else: lock[s] = null; cur = w + of[s]
			else: cur = cur.lerp(w, k) + Vector3(0, HOME_UP * sin(PI * u), 0); last_w[s] = w
		elif on == 0 or far > FREE_FAR and (lock[s] == null or lock[1 - s] != null or vs >= WALK_RUN.x or far > FREE_FAR + 0.22):
			if lock[s] != null:
				# (2 Jan: where it stands is where it is in this very tick, so less the step its speed makes in it, which comes next: without that every boot hopped 3 cm back as it left the ground)
				ofv[s] = -((w - (last_w[s] as Vector3)) / dt) if last_w[s] != null else Vector3.ZERO; of[s] = cur - w - (ofv[s] as Vector3) * dt; lock[s] = null
			x = _decay(of[s], ofv[s], clampf(land_t[s] * 0.3, 0.035, HL_FOOT), dt); of[s] = x[0]; ofv[s] = x[1]; cur = _off_wall(w + of[s], F[s] * (sole[2] as Vector3), at, ray_)
		elif lock[s] == null or kind[s] != on:
			if lock[s] == null: cur = _off_wall(_apart(cur + (kept[s] as Vector3) - (held[s] as Vector3), s, R), F[s] * (sole[2] as Vector3), at, ray_); short[s] = 0.0      # (it comes down where its leg could take it, not where it should have been)
			lock[s] = cur + (F[s] as Basis) * (sole[on] as Vector3); kind[s] = on
		var pace: Vector3 = (w - (last_w[s] as Vector3)) / dt if last_w[s] != null else vel
		paces[s] = pace; last_w[s] = w; con[s] = lock[s] != null and home[s] < 0.0; down_t[s] = down_t[s] + dt if con[s] else 0.0
		if down_t[s] <= dt * 1.5: dragged[s] = 0.0
		# the ground it stands on, or comes to
		if floor_at != null:
			var u: Vector3 = lock[s] if lock[s] != null else cur; var g: float = floor_at.call(u.x, u.z)
			if lock[s] == null:
				var g2: float = floor_at.call(u.x + vel.x * 0.06, u.z + vel.z * 0.06)
				if is_finite(g2): g = maxf(g, g2) if is_finite(g) else g2
				# (and its toe, which comes to a lip first; a slope's own rise is not a lip)
				var ahead: Vector3 = (F[s] as Basis) * (sole[2] as Vector3) * 1.7 + pace * 0.06; g2 = floor_at.call(u.x + ahead.x, u.z + ahead.z)
				var gs: Vector3 = gn[s]; g2 += (gs.x * ahead.x + gs.z * ahead.z) / gs.y
				if is_finite(g2) and is_finite(g) and g2 > g + 0.02 and g2 - at.y < 0.25: g = g2
			if not is_finite(g): g = at.y
			gy[s] = g if is_nan(gy[s]) else gy[s] + (g - gy[s]) * (1.0 - exp(-dt / (0.02 if g > gy[s] or lock[s] != null else 0.06)))
			var nn: Vector3 = normal_at.call(u.x, u.z) if normal_at != null else Vector3.UP
			if nn.y < 0.6: nn = Vector3.UP
			gn[s] = (gn[s] as Vector3).lerp(nn, 1.0 - exp(-dt / 0.05)).normalized()
			if (gn[s] as Vector3).y < 0.9999:
				var lift: Vector3 = (F[s] as Basis) * (sole[maxi(kind[s], 1)] as Vector3); var q2 := Basis(Quaternion(Vector3.UP, gn[s])); F[s] = q2 * (F[s] as Basis)
				if lock[s] != null: cur += lift - q2 * lift
		else: gy[s] = at.y
		cur.y += gy[s]
		# a boot that stands is ON the ground: heel or ball, whichever carries it (the recording has them up to 2 cm off)
		if con[s]:
			off_t[s] = 0.0; kept[s] = Vector3.ZERO; kept_to[s] = Vector3.ZERO; kept_v[s] = Vector3.ZERO
			var st: Vector3 = (F[s] as Basis) * (sole[kind[s]] as Vector3); var hl := (F[s] as Basis) * (sole[1] as Vector3) - st; var bl := (F[s] as Basis) * (sole[2] as Vector3) - st; var g3: Vector3 = gn[s]
			var y0: float = gy[s] - st.y - minf(hl.y + (g3.x * hl.x + g3.z * hl.z) / g3.y, bl.y + (g3.x * bl.x + g3.z * bl.z) / g3.y - toe_h)
			if down_t[s] <= dt * 1.5 or up_kind[s] != kind[s]: up[s] = clampf(maxf(cur.y, (last_ank[s] as Vector3).y) - y0, -0.004, 0.04 if vs > WALK_RUN.x else 0.028) if down_t[s] <= dt * 1.5 else (ank[s] as Vector3).y - y0; up_kind[s] = kind[s]
			if is_finite(from_y): up[s] = from_y - y0
			up[s] *= exp(-dt / 0.02); cur.y = y0 + up[s]
		else:
			# a swinging boot passes over the ground, never through it: a thick sole is lifted that much more than the person's bare one
			up[s] = 0.0; var low := minf(((F[s] as Basis) * (sole[1] as Vector3)).y, ((F[s] as Basis) * (sole[2] as Vector3)).y - toe_h * absf((F[s] as Basis).y.y)) - EDGE * absf((F[s] as Basis).x.y)
			low -= 0.085 * sin(maxf(0.0, asin(clampf((F[s] as Basis).z.y, -1.0, 1.0)) - 0.85))      # (her toes bend back 57 deg at most)
			off_t[s] += dt; cur.y = maxf(cur.y, gy[s] - low + 0.006 + minf(lerpf(CLEAR.x, CLEAR.y, smoothstep(1.2, 2.0, vs)), 0.55 * maxf(vs, 0.8) * minf(off_t[s], maxf(land_t[s] - USED_UP, 0.0))))
			# past the standing leg it swings with room between the boots
			if lock[1 - s] != null:
				# (2 Jan: asked only where the boot is now, the room came within two steps of 1/60 s: in a curve, where her boots cross, the swinging one jumped 12 cm aside. She sees to it PASS_S before)
				for h in 3:
					var c2 := cur + pace * (PASS_S * 0.5 * h); var aside: Vector3 = _apart(c2, s, R) - c2
					if aside.length() > (kept_to[s] as Vector3).length(): kept_to[s] = aside
			# (past it the way it was kept out dies away: let go at once it jumped back a hand's width in a tick)
			x = _decay((kept[s] as Vector3) - (kept_to[s] as Vector3), kept_v[s], PASS_HL, dt); kept[s] = (kept_to[s] as Vector3) + (x[0] as Vector3); kept_v[s] = x[1]
			cur = _off_wall(cur + (kept[s] as Vector3), (F[s] as Basis) * (sole[2] as Vector3), at, ray_); kept_to[s] = (kept_to[s] as Vector3) * exp(-0.69314718 * dt / PUSH_HL)
		ank[s] = cur; last_ank[s] = cur
	# a leg too short for its standing boot lifts the heel; a swinging boot stays within reach
	var L: float = (len_.thigh + len_.shin) * REACH; var fwd := R * Vector3(0, 0, -1)
	for s in 2:
		var sd := "_l" if s == 0 else "_r"; var h: Vector3 = X["thigh" + sd] - Vector3(0, drop, 0); var ask := 0.0; var pv: Vector3 = sole[2]
		if con[s] and fwd.dot((ank[s] as Vector3) - h) < 0.0:
			var b0: Vector3 = ank[s] + (F[s] as Basis) * pv
			# (what the recording lifts her heel and what her own leg lacks share one limit: together they stood her boot on its toe's end and past it)
			var most := clampf(TIP - asin(clampf((F[s] as Basis).z.y, -1.0, 1.0)), 0.05, ROLL_MAX)
			while ask < most and (b0 - (F[s] as Basis) * Basis(Vector3.RIGHT, -ask) * pv).distance_to(h) > L: ask += 0.05
			if ask > 0.0 and ask < most:
				var lo_ := ask - 0.05
				for q in 5:
					var mid := (lo_ + ask) * 0.5
					if (b0 - (F[s] as Basis) * Basis(Vector3.RIGHT, -mid) * pv).distance_to(h) > L: lo_ = mid
					else: ask = mid
			if ask >= most and lock[1 - s] == null and vs < WALK_RUN.x:      # (walking, with the other boot in the air: she drags the toes the last bit instead)
				var a1: Vector3 = b0 - (F[s] as Basis) * Basis(Vector3.RIGHT, -most) * pv; var v1 := a1 - h; var over := v1.normalized() * maxf(0.0, v1.length() - L - SINK); over.y = 0.0
				ank[s] = (ank[s] as Vector3) - over; lock[s] = (lock[s] as Vector3) - over
				dragged[s] += over.length()
				if dragged[s] > DRAG: lock[s] = null; con[s] = false; off_t[s] = 1e-4; of[s] = (ank[s] as Vector3) - (last_w[s] as Vector3); of[s].y = 0.0; ofv[s] = -paces[s]; ask = roll[s]      # (no further than that: then it leaves the ground, its other boot a few hundredths away)
			elif ask >= most:      # out of reach even on its toes: it is behind her and leaves the ground
				lock[s] = null; con[s] = false; off_t[s] = 1e-4; of[s] = (ank[s] as Vector3) - (last_w[s] as Vector3); of[s].y = 0.0; ofv[s] = -paces[s]; ask = roll[s]
		roll[s] += (ask - roll[s]) * (1.0 - exp(-dt / 0.03))
		if roll[s] > 0.002:
			var b1: Vector3 = ank[s] + (F[s] as Basis) * pv; F[s] = (F[s] as Basis) * Basis(Vector3.RIGHT, -roll[s]); ank[s] = b1 - (F[s] as Basis) * pv
		if not con[s]:
			var v: Vector3 = ank[s] - h
			short[s] = maxf(0.0, v.length() - L)
			if v.length() > L: ank[s] = h + v.normalized() * L
			held[s] = Vector3(h.x + v.x - (ank[s] as Vector3).x, 0, h.z + v.z - (ank[s] as Vector3).z)
	# hips come down for a standing boot, but no further than a walk's own dip: past that the boot is let go (it catches up in the air)
	for s in 2:
		if not con[s]: continue
		var h: Vector3 = X["thigh_l" if s == 0 else "thigh_r"]; var v: Vector3 = ank[s] - h
		if -v.y - sqrt(maxf(1e-4, L * L - v.x * v.x - v.z * v.z)) > DIP + absf(at.y - float(gy[s])) and (lock[1 - s] != null or vs >= WALK_RUN.x):
			lock[s] = null; con[s] = false; off_t[s] = 1e-4; of[s] = (ank[s] as Vector3) - (last_w[s] as Vector3); of[s].y = 0.0; ofv[s] = -paces[s]; h.y -= drop; v = ank[s] - h
			if v.length() > L: ank[s] = h + v.normalized() * L
	var need := 0.0
	for s in 2:
		if not con[s]: continue
		var h: Vector3 = X["thigh_l" if s == 0 else "thigh_r"]; var v: Vector3 = ank[s] - h
		need = maxf(need, -v.y - sqrt(maxf(1e-4, L * L - v.x * v.x - v.z * v.z)))
	drop = maxf(0.0, drop + (need - drop) * (1.0 - exp(-dt / (0.03 if need > drop else 0.1))))
	for k in X: X[k] -= Vector3(0, drop, 0)
	# (nor do they fall faster than a person's do, when a dip of the recording is played at a quicker pace: a hard stop out of a sprint)
	var hy: float = (X.pelvis as Vector3).y - at.y; var hold := maxf(0.0, hip_was - FALL_V * dt - hy) if is_finite(hip_was) else 0.0
	if hold > 0.0: for k in X: X[k] += Vector3(0, hold, 0)
	hip_was = hy + hold
	for s in 2: ank_l[s] = r_inv * ((ank[s] as Vector3) - at)
	boot = F
	if OS.has_environment("PW_DBG"): print("pw lean%.2f vs%.2f t%d f%.1f ch%d kind%s con%s home%s sr%.2f drop%.3f ankL %s ankR %s rollrad %s land %s %s of %s oa %s" % [lean, vs, Engine.get_process_frames(), frame, changes, kind, con, home, sr, drop, (ank[0] - at).snappedf(0.001), (ank[1] - at).snappedf(0.001), roll, (land[0] - at).snappedf(0.001), (land[1] - at).snappedf(0.001), of, oa])
	return {"W": W, "X": X, "ank": ank, "F": F, "con": con, "ball": P.ball}

## She comes to the walks from another recording (a jump's landing): from: what was drawn in its last two ticks, {"q", "pel", "ank"} in her own frame, and the
## s between them. The first look goes from that pose, in place and speed, as from any other place in the table.
var from: Array = []; var from_dt := 0.0
var take_v := [Vector3.ZERO, Vector3.ZERO]; var aloft := [false, false]; const ALOFT := 0.5      # m/s: a boot that goes so fast is in the air
func take_over(feet: Array, last: Dictionary, before: Dictionary, dt: float) -> void:
	reset(-1.0, feet); from = [last, before]; from_dt = dt; ank_l = last.ank.duplicate()

func _come(b: int) -> void:
	var A: Dictionary = from[0]; var A2: Dictionary = from[1]; from = []; var N := _at(b); var k := 1.0 / maxf(from_dt, 1e-3)
	for j in NQ:
		oq[j] = _log((A.q[j] as Quaternion) * (N.q[j] as Quaternion).inverse()); ow[j] = (_log((A.q[j] as Quaternion) * (A2.q[j] as Quaternion).inverse()) * k).clamp(Vector3(-8, -8, -8), Vector3(8, 8, 8))
	op = A.pel - N.pel; opv = ((A.pel - A2.pel) * k as Vector3).limit_length(1.5)
	for s in 2: oa[s] = A.ank[s] - N.ank[s]; oav[s] = Vector3.ZERO
	frame = b; changes += 1

func _go(b: int, dt: float) -> void:
	# (each speed is read forwards: half a frame back from a recording's first frame lies another recording)
	# what she is off is taken at the two frames that stand for this very tick, less the step its speed makes in it (step() takes that one next): taken half a frame on, her hips hopped by 1 cm at every change
	var A := _at(frame); var A1 := _at(frame + 0.5); var N := _at(b); var N1 := _at(b + 0.5); var k := 60.0
	for j in NQ:
		var q: Quaternion = _exp(oq[j]) * (A.q[j] as Quaternion) * (N.q[j] as Quaternion).inverse(); oq[j] = _log(q)
		var wv := ((_log((A1.q[j] as Quaternion) * (A.q[j] as Quaternion).inverse()) - _log((N1.q[j] as Quaternion) * (N.q[j] as Quaternion).inverse())) * k).clamp(Vector3(-8, -8, -8), Vector3(8, 8, 8))
		ow[j] += wv
	var v: Vector3 = ((A1.pel - A.pel) - (N1.pel - N.pel)) * k; op += A.pel - N.pel - v * dt; opv += v
	for s in 2: v = ((A1.ank[s] - A.ank[s]) - (N1.ank[s] - N.ank[s])) * k; oa[s] += A.ank[s] - N.ank[s]; oav[s] += v
	frame = b; changes += 1

## The same where her body turns after her way (swimmer_locomotion.gd _land_face): it comes round to where the stick points.
static func way_turning(at: Vector3, yaw: float, rate: float, vel: Vector3, want: Vector3, yaw_rate: float, hl: float, acc: float, turn_hl: float, turn_max: float) -> Array:
	var out := []; var p := at; var v := vel; var h := 1.0 / 30.0; var k := 1.0 - exp(-0.69314718 * h / maxf(hl, 1e-3)); var y := 4.0 * 0.69314718 / turn_hl; var e := exp(-y * h)
	var x := wrapf(yaw - atan2(-want.x, -want.z), -PI, PI) if want.length() > 0.05 else 0.0; var x0 := x; var w := rate
	if absf(x) > 2.4 and x * w > 0.4: x -= signf(x) * TAU; x0 = x
	for i in 18:
		var by := yaw_rate * h * (i + 1)      # (the view's own turn takes her and her way along)
		v += ((want.rotated(Vector3.UP, by) - v) * k).limit_length(acc * h); p += v * h
		var j := w + x * y; var x1 := x + clampf((x + j * h) * e - x, -turn_max * h, turn_max * h); w = clampf((w - j * y * h) * e, -turn_max, turn_max); x = x1
		if i % 6 == 5: out.append([p, yaw + by + x - x0])
	return out

## Where she will be in 0.2, 0.4 and 0.6 s: the motor's own rule for her speed on land (half-life hl, at most acc m/s2), her turn going on
static func way_ahead(at: Vector3, yaw: float, vel: Vector3, want: Vector3, yaw_rate: float, hl: float, acc: float) -> Array:
	var out := []; var p := at; var v := vel; var h := 1.0 / 30.0; var k := 1.0 - exp(-0.69314718 * h / maxf(hl, 1e-3))
	for i in 18:
		var dv := (want.rotated(Vector3.UP, yaw_rate * h * (i + 1)) - v) * k
		v += dv.limit_length(acc * h); p += v * h
		if i % 6 == 5: out.append([p, yaw + yaw_rate * h * (i + 1)])
	return out
