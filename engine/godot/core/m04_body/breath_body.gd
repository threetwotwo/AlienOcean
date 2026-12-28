## M04 her breath goes through her whole trunk 0.1.0 (28 Dec 2026, Gary on the first breath film: "Also I am not seeing the torso/chest/belly/shoulder? Move with breath").
## ROOT: her breath sat in her jacket. The cloth swelled by 2 to 3 cm, straight at who looks at her, and from there a swell is not seen; the bones under it, which draw her outline, hardly moved: her breastbone rose
## by 1.4 cm against her hips, her shoulders by 1 to 3, less than her sculling moves them. A breath is seen by what it does to the OUTLINE, and from behind, where the player is, there is nothing else to see.
##  - ONE WAVE, FROM THE BELLY UP: her hips tip and make room, her belly fills, her ribs lift and lean back, her shoulders rise and open, her elbows drift away from her sides, her head comes last. Breathing out it all sinks, a little under where it was.
##  - ABOUT THE MIDDLE: in the water a full breath is as far over how she carries herself as an empty one is under it, so how she hangs, stands and lies stays as it was.
##  - HER HANDS LIE ON THE WATER: hanging still they stay where they press while her shoulders rise and sink between them, so her elbows open and close. A palm on something stays there to the millimetre.
##  - DEEPER AFTER WORK, SMALLER IN A STROKE: there her trunk has work of its own.
##  - SHE SINKS AND RISES BETWEEN HER ARMS: they are the last to come along (the motor's own rise and fall, m02 feel_rest).
## Bone lengths stay; her legs stay with her hip joints. Runs after small_moments.gd, before her fingers. Portable core (no nodes, no rendering). AO_GIRL_BREATH=0 = without.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const D := PI / 180.0
const TIP := [-4.2, -0.7, 4.2, 9.0]                       # deg from breathed out to full, + the top leans back: hips, loins, waist, ribs
const WHEN := [0.06, 0.05, 0.02, 0.0]                     # of a breath each is ahead of her ribs
const HEAD := 2.0                                         # deg her head lifts: her look stays nearly where it was
const HEAD_LATE := 0.07
const RISE := 0.050                                       # m her shoulders rise (over what body_rig.gd BR_SHRUG gives them)
const WIDE := 0.012                                       # m ... and come apart
const OPEN := 9.0                                         # deg ... and go back
const SHOULDER_LATE := 0.04
const ELBOW := 19.0                                       # deg her elbows open, about the line from shoulder to hand
const ELBOW_LATE := 0.10
const SIDES := 0.022                                      # of a breath her left side is ahead of her right, or behind: no one breathes like a mirror
const MIDDLE := Vector2(0.42, 0.06)                       # of a full breath: there she is as the rest of her body asks; in the water, and on the ground: a child who stands up straight grows with a breath, she does not slump without one
const DEEPER := 0.38                                      # how much of a deeper breath her bones show: depth to the power of this
const TRAIL := Vector2(0.24, 0.055)                       # s her hands stay behind as she sinks or rises, m at most
const WRIST := 1.5                                        # how much a hand that lies on the water turns with its forearm, over how much it goes along: else it hangs from its wrist as her elbow sinks
const TRAIL_T := 0.16                                     # s half-life
const GOES_OVER := 0.16                                   # s half-life: how much of it is seen, how far a hand stays, change so softly from one way of hers to the next

var size := 0.0
var _v := Vector2.ZERO        # her rise, as her hands feel it
var dbg := {}
var _s := {}
func _soft(key: String, to: float, dt: float) -> float: var q: Vector2 = _s.get(key, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, GOES_OVER, dt); _s[key] = q; return q.x

var middle := MIDDLE.x
func _b(phase: float, late: float) -> float:
	var p := fposmod(phase - late, 1.0); if p < 0.40: return 0.5 - 0.5 * cos(PI * p / 0.40) - middle
	return 0.5 + 0.5 * cos(PI * pow((p - 0.40) / 0.60, 0.88)) - middle

## skel: her finished body; phase, depth: her breath (character_brain.gd; 1 = at rest); on: how much of it her bones show now; arms: "L", "R" -> [how much the hand stays where it is (0 .. 1), is it held there for good, how much its elbow opens]; climbs: m/s she rises; land: 0 in the water .. 1 on the ground
func step(skel: Dictionary, phase: float, depth: float, on: float, arms: Dictionary, climbs: float, land: float, dt: float) -> void:
	middle = lerpf(MIDDLE.x, MIDDLE.y, land)
	on = _soft("on", on, dt); size = on * pow(maxf(depth, 0.1), DEEPER); _v = BM.Crit.step(_v.x, _v.y, climbs, 0.0, TRAIL_T, dt)
	if on <= 0.001: return
	var P: Transform3D = skel["pelvis"]; var cx := P.basis.x.normalized(); var hip: Vector3 = ((skel["thigh_l"] as Transform3D).origin + (skel["thigh_r"] as Transform3D).origin) * 0.5
	# ---- the trunk, from her hip joints up
	var from := hip; var to := hip; var R := Basis.IDENTITY; var was := {}; var C: Transform3D = skel["spine_03"]
	for i in 4:
		var b: String = ["pelvis", "spine_01", "spine_02", "spine_03"][i]; var x: Transform3D = skel[b]; var r := Basis(cx, TIP[i] * D * size * _b(phase, -float(WHEN[i])))
		if i == 0: R = r
		to += R * (x.origin - from); from = x.origin; R = r; skel[b] = Transform3D(R * x.basis, to)
	var c3 := to; var o3 := from; var rib := R; var cb := (rib * C.basis).orthonormalized()
	# ---- her neck and her head
	var lift := Basis(cx, HEAD * D * size * _b(phase, HEAD_LATE)); var half := Basis(cx, (HEAD * _b(phase, HEAD_LATE) + 0.4 * TIP[3] * _b(phase, 0.0)) * 0.5 * D * size)
	var chain := [["neck", half], ["head", lift]] if skel.has("neck") else [["neck_lower", half], ["neck_upper", lift], ["head", lift]]
	for q: Array in chain:
		if not skel.has(q[0]): continue
		var x: Transform3D = skel[q[0]]; to += R * (x.origin - from); from = x.origin; R = q[1]; skel[q[0]] = Transform3D(R * x.basis, to)
	# ---- her shoulders: up, apart and back, on her ribs
	for s: String in ["l", "r"]:
		var own := phase + (SIDES if s == "l" else -SIDES); var sh := size * _b(own, SHOULDER_LATE)
		var sg := 1.0 if s == "r" else -1.0; var cl: Transform3D = skel["clavicle_" + s]; var up: Transform3D = skel["upperarm_" + s]; var lo: Transform3D = skel["lowerarm_" + s]; var ha: Transform3D = skel["hand_" + s]
		var c0 := c3 + rib * (cl.origin - o3) + cb.x * (sg * WIDE * size * _b(phase, 0.0)); var arm := rib * (up.origin - cl.origin); var ln := maxf(arm.length(), 0.03)
		var turn := Basis(cb.y, -sg * OPEN * D * sh) * Basis(cb.z, sg * RISE * sh / ln); arm = turn * arm; skel["clavicle_" + s] = Transform3D(turn * rib * cl.basis, c0)
		# ---- her arm: the hand stays, or comes along; the elbow gives
		var a: Array = arms.get(s.to_upper(), [0.0, false, 1.0]); var stay := clampf(maxf(_soft("stay" + s, a[0], dt), float(a[0]) if a[1] else 0.0), 0.0, 1.0); var opens := _soft("opens" + s, a[2], dt); var S := c0 + arm; var l1 := (lo.origin - up.origin).length(); var l2 := (ha.origin - lo.origin).length()
		var H := ha.origin + (S - up.origin) * (1.0 - stay)
		if not a[1]: H += Vector3.UP * (-TRAIL.y * tanh(_v.x * TRAIL.x / TRAIL.y) * stay)
		var d0 := ha.origin - up.origin; var most := maxf((l1 + l2) * 0.997, minf(d0.length(), (l1 + l2) * 0.9999)); var d := H - S; var dl := clampf(d.length(), absf(l1 - l2) + 0.02, most); var n := d.normalized(); H = S + n * dl
		var e0 := lo.origin - up.origin; var n0 := d0.normalized(); var p0 := e0 - n0 * e0.dot(n0); var pl := p0.length()
		if pl < 1e-5 or l1 < 1e-4 or l2 < 1e-4: skel["upperarm_" + s] = Transform3D(up.basis, S); skel["lowerarm_" + s] = Transform3D(lo.basis, S + e0); skel["hand_" + s] = Transform3D(ha.basis, S + d0); continue
		var p := Quaternion(n0, n) * (p0 / pl); var away := n.cross(p).dot(cb.x * sg)      # (which way about that line, and how much of it, takes her elbow from her side)
		p = Basis(n, ELBOW * D * size * _b(own, ELBOW_LATE) * away * opens) * p
		var x := (l1 * l1 - l2 * l2 + dl * dl) / (2.0 * dl); var E := S + n * x + p * sqrt(maxf(l1 * l1 - x * x, 0.0))
		var r1 := Basis(Quaternion(e0.normalized(), (E - S).normalized())); var r2 := Basis(Quaternion((ha.origin - lo.origin).normalized(), (H - E).normalized()))
		skel["upperarm_" + s] = Transform3D(r1 * up.basis, S); skel["lowerarm_" + s] = Transform3D(r2 * lo.basis, E); skel["hand_" + s] = Transform3D(Basis(Quaternion.IDENTITY.slerp(r2.get_rotation_quaternion(), minf(WRIST * (1.0 - stay), 1.0))) * ha.basis, H)
	dbg = {"size": size, "ribs": size * _b(phase, 0.0)}
