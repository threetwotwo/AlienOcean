## M04 people's jump 0.1.0 (26 Dec 2026, Gary: "Sprinting and jumping would be good too"): the girl's jumps on land are a real person's: a jump up from a
## stand and a leap out of a run from either boot (CMU mocap), not one pose made of rules. Portable core.
##  - THE CLOCK is the motor's: the recording's crouch and push fill the time before she leaves the ground, its flight is laid over her own (rising by her
##    speed, falling by the time she has left to the ground), and from the touch-down it plays on as it was: she gives in her knees, or runs on.
##  - HER HEIGHT in the air is the motor's arc; the recording says how she holds herself round it (tools/mocap/people_walk.py jump() took its own arc out).
##  - BOOTS that touch the ground stay where they came down.
## Data: assets/girl/walk/jumps.json + .walk (the walks' format, and for each jump its frames: a leaves the ground, p highest, b down again).
extends "res://core/m04_body/people_walk.gd"

enum {NONE, READY, AIR, DOWN}
const READY_S := Vector2(0.15, 0.06)      # s from the button to leaving the ground: from a stand (she has to crouch), in a run
const READY_FRAMES := Vector2(8.0, 3.0)   # of the recording that fill it
const RUN_FROM := 0.7                     # m/s: from here on she leaps from one boot
const FULL := 2.4                         # m/s: a leap as wide as the recorded one; slower she keeps her legs closer
const NARROW := 0.5
const ARCH := Vector2(0.10, 0.21)          # rad: from the first on her back arches less than the recording's, never past the second
const ARMS := ["upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]
const SPREAD := 0.21                      # rad
const TOUCH := 0.012                      # m
var phase := NONE; var j := {}; var t_down := 0.0; var v0 := 3.15; var falls := 0.32; var ready_s := 0.15; var wide := 1.0; var run := false; var last_ := {}; var before := {}

func _init(name_ := "") -> void: super(name_)

static func jumps(name_: String) -> Array: return JSON.parse_string(FileAccess.get_file_as_string(DIR + name_ + ".json")).get("jumps", [])
var _all: Array = []

## v: her speed (m/s); stands: which boot is on the ground, or comes down next (0 left, 1 right)
func start(v: float, stands: int, feet: Array) -> void:
	if _all.is_empty(): _all = jumps("jumps")
	run = v > RUN_FROM; j = {}
	for q in _all: if q.kind == ("run" if run else "stand") and (not run or q.foot == ("l" if stands == 0 else "r")): j = q
	reset(-1.0, feet); take = [null, null]; last_ = {}; before = {}; phase = READY; t_down = 0.0; ready_s = READY_S.y if run else READY_S.x; down_t = [0.0, 0.0]; con = [false, false]
	frame = float(j.at) + float(j.a) - (READY_FRAMES.y if run else READY_FRAMES.x)
	wide = lerpf(NARROW, 1.0, clampf((v - RUN_FROM) / (FULL - RUN_FROM), 0.0, 1.0)) if run else 1.0
	for s in 2: if feet[s] != null: lock[s] = null; last_ank[s] = (feet[s] as Transform3D).origin

## at: the ground under her; off, vy: her height over it and its speed (the motor's); g: gravity; left: s of READY still to go
func play(dt: float, at: Vector3, off: float, vy: float, g: float, left: float, yaw: float, vel: Vector3, len_: Dictionary, floor_at = null) -> Dictionary:
	var a: float = float(j.at) + float(j.a); var p: float = float(j.at) + float(j.p); var b: float = float(j.at) + float(j.b); var last: float = float(j.at) + float(j.n) - 1.001
	match phase:
		READY: frame = a - (READY_FRAMES.y if run else READY_FRAMES.x) * clampf(left / ready_s, 0.0, 1.0)
		AIR:
			if vy > 0.0: frame = maxf(frame, lerpf(a, p, clampf(1.0 - vy / v0, 0.0, 1.0)))
			else: frame = maxf(frame, lerpf(b, p, clampf((vy + sqrt(vy * vy + 2.0 * g * maxf(off, 0.0))) / g / falls, 0.0, 1.0)))
		DOWN: t_down += dt; frame = minf(maxf(frame, b) + 30.0 * dt, last)
	var P := _at(frame); var bi: Dictionary = d.bi; var rp: Dictionary = d.rp; var R := Basis(Vector3.UP, yaw); var W := {}; var X := {}
	for k in bi:
		var q: Quaternion = P.q[bi[k]]; var leg: bool = k.begins_with("thigh") or k.begins_with("calf") or k.begins_with("foot") or k.begins_with("ball")
		W[k] = R * Basis(q if wide >= 1.0 else Quaternion.IDENTITY.slerp(q, wide if leg else lerpf(wide, 1.0, 0.5)))
	# the recorded leaper's back arches up to 35 deg, a walker's or runner's never more than 10: her stiff jacket and pack do not bend that far (a strap sank into her back)
	var pb: Basis = W.pelvis; var arch: float = (pb.transposed() * (W.spine_03 as Basis)).get_euler(EULER_ORDER_YXZ).x
	if arch > ARCH.x:
		var less := arch - ARCH.x - (ARCH.y - ARCH.x) * (1.0 - exp(-(arch - ARCH.x) / (ARCH.y - ARCH.x)))
		for k in UPPER: if W.has(k): W[k] = Basis(pb.x.normalized(), -less * (0.33 if k == "spine_01" else 0.67 if k == "spine_02" else 0.5 if ARMS.has(k) else 1.0)) * (W[k] as Basis)
	for s in 2: for k in ["upperarm", "lowerarm", "hand"]:      # her jacket is thick: the arms keep a little wider of it than the recorded people's
		var kk: String = k + ("_l" if s == 0 else "_r"); W[kk] = Basis(R.z, SPREAD * (-1.0 if s == 0 else 1.0)) * (W[kk] as Basis)
	var body := at + Vector3(0, off, 0); var hips: Vector3 = body + R * (P.pel as Vector3); X["pelvis"] = hips
	for s in 2:
		var sd := "_l" if s == 0 else "_r"; X["thigh" + sd] = hips + W.pelvis * ((rp["thigh" + sd] as Vector3) - rp.pelvis)
	var F := [Basis(), Basis()]; var sole: Array = []; var toe_h := 0.0; var va := Vector2(P.vl.x, P.vl.y).length(); var vs := Vector2(vel.x, vel.z).length()
	for s in 2:
		var sd := "_l" if s == 0 else "_r"; var c: Vector3 = P.ank[s]
		if wide < 1.0: c.z = lerpf(0.0, c.z, wide); c.y = lerpf(0.115, c.y, wide)
		c.x = side_x(c.x, -1.0 if s == 0 else 1.0); var w: Vector3 = body + R * c
		var down: float = d.sole - (rp["foot" + sd] as Vector3).y; sole = [Vector3.ZERO, Vector3(0, down, d.heel), (rp["ball" + sd] as Vector3) - (rp["foot" + sd] as Vector3)]; toe_h = (rp["ball" + sd] as Vector3).y - float(d.sole)
		F[s] = W["foot" + sd]; F[s] = Basis((F[s] as Basis).z.normalized(), -asin(clampf((F[s] as Basis).x.y, -0.9, 0.9)) * maxf(side_w[s], 0.5)) * (F[s] as Basis)
		side_w[s] += ((1.0 if lock[s] != null else 0.0) - side_w[s]) * (1.0 - exp(-dt / 0.03)); flat_w[s] += ((1.0 if lock[s] != null and down_t[s] > 0.03 else 0.0) - flat_w[s]) * (1.0 - exp(-dt / 0.05))
		var tu := -(F[s] as Basis).z.y
		if tu > 0.0: F[s] = Basis((F[s] as Basis).x.normalized(), -asin(minf(tu, 0.9)) * flat_w[s]) * (F[s] as Basis)
		var heel_up := asin(clampf((F[s] as Basis).z.y, -1.0, 1.0))
		if heel_up > TIP: F[s] = Basis((F[s] as Basis).x.normalized(), heel_up - TIP) * (F[s] as Basis)
		# no boot turns its toes in or far out, and one that stands does not swivel
		var yw := atan2(-(F[s] as Basis).x.z, (F[s] as Basis).x.x); var sg := -1.0 if s == 0 else 1.0; var to_yaw := yaw + sg * clampf(sg * wrapf(yw - yaw, -PI, PI), -TOE_OUT, TOE_IN)
		if is_nan(foot_yaw[s]) or lock[s] == null: foot_yaw[s] = to_yaw
		var by := wrapf(to_yaw - float(foot_yaw[s]), -PI, PI); foot_yaw[s] += by - clampf(by, -SWIVEL, SWIVEL)
		F[s] = Basis(Vector3.UP, wrapf(float(foot_yaw[s]) - yw, -PI, PI)) * (F[s] as Basis)
		of[s] *= exp(-dt / 0.06); var cur: Vector3 = w + of[s]
		# the ground: a boot over it is held off it; one that comes down on it stands
		var gd: float = floor_at.call(cur.x, cur.z) if floor_at != null else at.y
		if not is_finite(gd) or gd > body.y + 0.35: gd = at.y
		gy[s] = gd; var hl := (F[s] as Basis) * (sole[1] as Vector3); var bl := (F[s] as Basis) * (sole[2] as Vector3); var y0 := gd - minf(hl.y, bl.y - toe_h)
		var on: bool = P.con[s] if phase == READY else (phase == DOWN and (P.con[s] or lock[s] != null and frame < b + 3.0) or (phase != READY and frame > p and cur.y <= y0 + TOUCH))
		if phase == AIR and frame <= p: on = false
		if on and lock[s] == null: lock[s] = Vector3(cur.x, gd, cur.z) + Vector3(bl.x, 0, bl.z); up[s] = maxf(cur.y - y0, 0.0); down_t[s] = 0.0
		elif not on and lock[s] != null:
			of[s] = (ank[s] as Vector3) - w; of[s].y = maxf(of[s].y, 0.0) * 0.5; lock[s] = null; cur = w + of[s]
		if on: var l: Vector3 = lock[s]; up[s] *= exp(-dt / 0.02); down_t[s] += dt; cur = Vector3(l.x - bl.x, y0 + up[s], l.z - bl.z)
		else: down_t[s] = 0.0; cur.y = maxf(cur.y, y0 + (0.012 if phase == AIR else 0.02))
		con[s] = on; ank[s] = cur; land[s] = cur; land_t[s] = 0.1
	# hips come down for a boot that stands; a boot in the air stays within reach
	var L: float = (len_.thigh + len_.shin) * REACH; var need := 0.0
	for s in 2:
		var v: Vector3 = ank[s] - (X["thigh_l" if s == 0 else "thigh_r"] as Vector3)
		if con[s] and phase == DOWN: need = maxf(need, minf(-v.y - sqrt(maxf(1e-4, L * L - v.x * v.x - v.z * v.z)), 0.12))
	drop += (need - drop) * (1.0 - exp(-dt / (0.02 if need > drop else 0.08)))
	for k in X: X[k] -= Vector3(0, drop, 0)
	for s in 2:
		var h: Vector3 = X["thigh_l" if s == 0 else "thigh_r"]; var v: Vector3 = ank[s] - h
		if v.length() > L:
			ank[s] = h + v.normalized() * L
			if con[s]: con[s] = false; lock[s] = null; of[s] = Vector3.ZERO      # (out of reach: it leaves the ground)
		last_ank[s] = ank[s]; ank_l[s] = R.transposed() * ((ank[s] as Vector3) - at)
	boot = F; before = last_; var qs: Array = []; qs.resize(NQ)
	for k in bi: qs[bi[k]] = (R.transposed() * (W[k] as Basis)).get_rotation_quaternion()
	last_ = {"q": qs, "pel": R.transposed() * ((X.pelvis as Vector3) - at), "ank": ank_l.duplicate()}
	if before.is_empty(): before = last_
	return {"W": W, "X": X, "ank": ank, "F": F, "con": con, "ball": P.ball}

func over() -> bool: return frame >= float(j.at) + float(j.n) - 1.01
