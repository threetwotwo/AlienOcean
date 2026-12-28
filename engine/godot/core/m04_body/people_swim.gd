## M04 people's swim 0.1.0 (26 Dec 2026, Gary: "Use human made animations first, fill in gaps with procedural"): the girl's strokes are one swimmer's, arms, legs
## and back together, animated by hand (Quaternius, CC0), not an arm path beside a kick made of rules. Portable core (no nodes, no rendering).
##  - WHAT PLAYS: the clip "stroke" on the stroke's clock (body_rig _as_u: 0 the pull's end, HOLD her ride on the reach, 1 the next pull's end).
##  - WHAT STAYS HERS: where she is, which way her body lies (bank, turn, dive), where she looks, the ground and what her hands and boots meet.
## Data: assets/girl/walk/swim.json, written by tools/mocap/people_swim.py.
extends RefCounted

const FILE := "res://assets/girl/walk/swim.json"
const BM := preload("res://core/m04_body/body_math.gd")
const PeopleWalk := preload("res://core/m04_body/people_walk.gd")
const KNEE_MAX := 88.0         # deg: further bent her calf stands in her thigh (thick trouser legs)
const KNEE_SOFT := 62.0        # deg: from here on it closes slower and slower: held at a wall and let go, a knee starts its kick with a knock (28 Dec 2026)
const ROOM := 0.13             # m: an ankle stays this far over the ground
const KNEE_ROOM := 0.25        # m: and a knee: low over the sand she draws her legs up less
const HAND_ROOM := 0.21        # m: and a wrist (the hand hangs below it)

static var _cache := {}
var d: Dictionary
var rb: Dictionary

static func available() -> bool: return FileAccess.file_exists(FILE) and PeopleWalk.available("people")

func _init() -> void:
	if _cache.is_empty():
		var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE)); _cache["bones"] = j.bones
		for c: String in j.clips:
			var q: Array = j.clips[c].q; var out: Array[Quaternion] = []
			for i in range(0, q.size(), 4): out.append(Quaternion(q[i], q[i + 1], q[i + 2], q[i + 3]).normalized())
			_cache[c] = {"q": out, "n": int(j.clips[c].n), "seconds": float(j.clips[c].seconds)}
	d = _cache; rb = PeopleWalk.table("people").rb

## every bone's turn from her rest pose at u (0..1), standing upright: smooth through the frames (squad)
func turns(clip: String, u: float) -> Dictionary:
	var c: Dictionary = d[clip]; var n: int = c.n; var x := fposmod(u, 1.0) * n; var i := int(x); var t := x - i; var k: int = d.bones.size(); var W := {}
	for b in k:
		var q := func(f: int) -> Quaternion: return c.q[posmod(f, n) * k + b]
		W[d.bones[b]] = Basis((q.call(i) as Quaternion).spherical_cubic_interpolate(q.call(i + 1), q.call(i - 1), q.call(i + 2), t).normalized())
	return W

static func over(p: Vector3, room: float, get_floor) -> Vector3:
	if get_floor == null: return p
	var f: float = get_floor.call(p.x, p.z)
	if not is_finite(f): return p
	var h := p.y - (f + room); var up := 0.5 * (h + sqrt(h * h + 0.0036)) - h; p.y += up * (1.0 - smoothstep(room + 0.05, room + 0.25, -h)); return p      # (never under it, softly; a floor that lies well over the hand is a rock's top, not her ground)

## the same, but the ground may step under a limb (a ledge, a rock's edge): the limb is lifted over it in LIFT_HL, not in a tick
var lift := {}
const LIFT_HL := 0.05          # s
func _over(k: String, p: Vector3, room: float, get_floor, dt: float) -> Vector3:
	var want := over(p, room, get_floor).y - p.y; lift[k] = lerpf(lift[k], want, 1.0 - exp2(-dt / LIFT_HL)) if lift.has(k) else want
	p.y += lift[k]; return p
static func exp2(x: float) -> float: return pow(2.0, x)

## the swimmer's pose in the rig's own words. lie: which way her body lies (x her right, y toward her head, z her back); her neck stays where it is
func pose(own: Dictionary, W0: Dictionary, lie: Basis, rig, get_floor, dt: float) -> Dictionary:
	var W := {}; for b: String in W0: W[b] = lie * (W0[b] as Basis)
	var p := own.duplicate(); var up := Vector3.UP; var pb: Basis = W.pelvis; var cb: Basis = W.spine_03
	var own_c: Basis = (own.chestMat as Transform3D).basis; var ob := own_c.orthonormalized(); var turn := cb * ob.transposed()
	var waist := (W.spine_01 as Basis) * up * float(rig.pelvis_waist_len); var chest := waist + (W.spine_02 as Basis) * up * float(rig.waist_chest_len)
	var nk: Vector3 = (own.neckPos as Vector3) - own.chestPos; var nk1 := turn * nk; var hips: Vector3 = (own.neckPos as Vector3) - chest - nk1
	p.pelvisPos = hips; p.pelvisMat = Transform3D(pb.scaled_local((own.pelvisMat as Transform3D).basis.get_scale()), hips); p.waistPos = hips + waist; p.chestPos = hips + chest
	p.chestMat = Transform3D(cb.scaled_local(own_c.get_scale()), p.chestPos)
	for side in ["L", "R"]:
		var sd: String = "_l" if side == "L" else "_r"; var sg := -1.0 if side == "L" else 1.0
		var sh: Vector3 = p.chestPos + turn * ((own["shoulder" + side] as Vector3) - own.chestPos); p["shoulder" + side] = sh; p["clavicle" + side] = (p.chestPos as Vector3).lerp(sh, 0.45)
		var ub: Basis = (W["upperarm" + sd] as Basis) * (rb["upperarm" + sd] as Basis); var fb: Basis = (W["lowerarm" + sd] as Basis) * (rb["lowerarm" + sd] as Basis)
		var el := sh + ub.y.normalized() * float(rig.upper_arm_len); var wr := el + fb.y.normalized() * float(rig.forearm_len)
		var ik := BM.two_bone(sh, _over("h" + side, wr, HAND_ROOM, get_floor, dt), el + ub.z.normalized() * 0.04, rig.upper_arm_len, rig.forearm_len, 0.992, 0.01, 142.0); p["arm" + side] = ik
		var tilt := Quaternion(fb.y.normalized(), ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized())
		p["hand" + side + "Mat"] = Transform3D((Basis(tilt) * (W["hand" + sd] as Basis) * (rb["hand" + sd] as Basis)).orthonormalized(), ik.eff)
		var hip: Vector3 = hips + pb.x * sg * float(rig.hip_half_w); p["hip" + side] = hip
		var tb: Basis = (W["thigh" + sd] as Basis) * (rb["thigh" + sd] as Basis); var sb: Basis = (W["calf" + sd] as Basis) * (rb["calf" + sd] as Basis)
		var kn := hip + tb.y.normalized() * float(rig.thigh_len); var an := kn + sb.y.normalized() * float(rig.shin_len)
		var k1 := _over("k" + side, kn, KNEE_ROOM, get_floor, dt)
		if k1.y - kn.y > 0.001: k1 = hip + (k1 - hip).normalized() * float(rig.thigh_len); an += (k1 - kn) * 0.5; kn = k1
		var shut := rad_to_deg((kn - hip).angle_to(an - kn)); var give := KNEE_MAX - KNEE_SOFT
		if shut > KNEE_SOFT: var a := float(rig.thigh_len); var b := float(rig.shin_len); an = hip + (an - hip).normalized() * sqrt(a * a + b * b + 2.0 * a * b * cos(deg_to_rad(KNEE_MAX - give * exp(-(shut - KNEE_SOFT) / give))))
		# (the knee's side: the recording's own while it bends, her shin bone's front while it is straight)
		var line := (an - hip).normalized(); var bend := kn - hip; bend -= line * bend.dot(line); bend -= (W["thigh" + sd] as Basis).z * 0.05
		var lk := BM.two_bone(hip, _over("a" + side, an, ROOM, get_floor, dt), hip + line * 0.3 + bend.normalized(), rig.thigh_len, rig.shin_len, 0.999, 0.0, KNEE_MAX)
		var st := Quaternion(sb.y.normalized(), ((lk.eff as Vector3) - (lk.mid as Vector3)).normalized())
		var ft := (Basis(st) * (W["foot" + sd] as Basis) * (rb["foot" + sd] as Basis)).orthonormalized()
		p["leg" + side] = (own["leg" + side] as Dictionary).duplicate(); p["leg" + side].ik = lk; p["leg" + side].finMat = Transform3D(ft, lk.eff); p["leg" + side].finDir = ft.y
	return p
