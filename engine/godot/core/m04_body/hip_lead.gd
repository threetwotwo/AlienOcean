## M04 her hips and shoulders join her legs and arms 0.1.0 (28 Dec 2026, Gary on her feet: "Looks better. Also what about the torso and especially hips that connect things together").
## ROOT: her trunk bent, but only fore and aft, and it did not know what her legs did: a leg swung from hips that stood still. Seen from the front or from behind her shoulders and her hips were two
## level lines, a plank (swimming ahead her hips tipped aside by 0.7 degrees in eight seconds). A person's pelvis takes about a quarter of every lift of a leg (SOURCES.md, "HER TORSO AND HIPS").
## And going backwards her hip joints rolled to and fro by 25 degrees INSIDE hips that stood still: each leg slid up and down in her trousers by 3.5 cm. The two joints sit in the bone now, and the bone rolls.
##  - THE LEGS PULL AT HER HIPS: the hip of the leg that comes ahead comes ahead with it, the hip of the leg that is drawn up rises, both drawn up tuck her hips under. A little BEFORE the leg: hips lead.
##  - THE ARMS PULL AT HER SHOULDERS the same way: the shoulder goes with the hand that reaches or presses.
##  - THE WAIST LIES BETWEEN: what her hips do her shoulders answer the other way, one flank shortens while the other is drawn long; her head keeps its look.
##  - NO TWO STROKES ON THE SAME SIDE: her big kick leans on one hip, the next on the other; hanging still she shifts from hip to hip, slowly, never the same twice.
## Her legs and arms keep their way in the water and go along with their joints; what her hips do of their own her legs follow a little later; every bone keeps its length; her middle keeps its place. Runs after foot_water.gd, whose share (work) it takes.
## Portable core (no nodes, no rendering). AO_GIRL_HIPS=0 = without.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const D := PI / 180.0
const TUCK := 0.16          # of the lift of both legs: her hips tuck under (a person: 0.13 .. 0.37 of it)
const TUCK_AHEAD := 0.35    # ... of that in her frog kick: her back has its own wave there (foot_water.gd WAVE)
const USUAL := 2.5          # s: ... measured from how she has held them lately: how she carries herself stays as it is
const COMES := 0.17         # of how much further one leg is ahead than the other: that hip comes ahead
const RISES := 38.0         # deg for a whole leg's length one foot is drawn up further than the other: that hip rises
const SMALL := Vector2(0.75, 0.70)       # ... so much less of both in the small fast kicks: at three a second her hips would shimmy (their roll is foot_water.gd's)
const REACH := Vector2(9.0, 8.0)        # deg her chest follows one hand for a whole arm's length: ahead, up
const MOST := Vector3(20.0, 24.0, 18.0)  # deg, the most of each (nearer and nearer, no wall): tuck, turn, tip
const CHEST_MOST := Vector3(1.0, 9.0, 8.0)   # ... of her chest
const ANSWER := 0.50        # of what her hips do her shoulders do the other way
const ANSWER_HIPS := 0.30   # of what her shoulders do her hips do the other way
const WAIST := Vector2(30.0, 23.0)      # deg her hips are ever turned and tipped against her shoulders, all in all (a swimmer's turn: 30 to and fro .. 34); the last two fifths harder and harder
const ARCHED := Vector3(10.0, 26.0, 0.6)   # deg her back is arched (x .. y): as it is, z of all that is gone (a back bent far back turns and tips little; her jacket folds there)
const QUICK := 0.045        # s half-life her hips take a leg's motion up in
const SLOW := 0.09          # ... and the lift of both together (her back is slower than a hip)
const LEAD := 0.135         # s they look ahead: less the lag of the above and of their own weight they are a little before the leg
const HEAVY := 0.030        # s half-life: hips and chest have weight, no start in one picture
const SETTLES := 0.05         # s half-life: ... and no turn is taken back at once as her back arches
const KICK := Vector3(20.0, 20.0, 15.0)  # deg after her big kick: her hips ride up (her chest pressed down by the kick), and lean on one side: turn, tip
const RIDE := Vector3(0.02, 0.24, 0.62) # of her stroke: her hips begin to rise, are highest, are level again
const KICK_AT := 0.30       # of half a round: hips before shoulders (body_rig.gd AS_SWAY)
const CARRY := Vector2(0.80, 0.25)      # of what her hips do of their own her legs go along with: swimming ahead, hanging still (there they hang)
const LATER := 0.085        # s half-life: ... each after them
const SHIFT := Vector3(1.8, 5.0, 10.0)   # deg from hip to hip, hanging still
const LEAN := 9.0           # deg swimming ahead her whole body rolls along with them, to the side of the kick (hanging still it does not: her hands lie on the water)
const LOOKS := 0.35         # ... of it her head
const DOWN := [Vector2(0.35, 0.0), Vector2(0.75, 0.08)]     # share of her hips' motion spine_02 and spine_01 take: swimming, and hanging still (at rest her rib cage hardly bends, body test B61: the give is at her belt)
const UP := [Vector2(0.40, 1.0), Vector2(0.10, 0.92)]       # ... of her chest's
const LOOSE := 0.4          # so much of it while no stroke has her limbs (her jets carry her, she falls through the air)
const START := 0.35         # s: it comes in so slowly after anything else had her body (a fall into the water, the sand)
const ON_HEAD := ["head", "jaw", "eye_l", "eye_r", "lid_l", "lid_r"]
const NECK := [0.70, 0.40, 0.15]        # neck_lower, neck_upper, head: her look stays

var hips := Vector3.ZERO     # rad her hips add now: tuck (+ under), turn (+ right hip ahead), tip (+ right hip up)
var chest := Vector3.ZERO    # ... her chest
var legs := Vector3.ZERO     # ... her legs, about their hips
var _s := {}                 # springs: [where, how fast]
var more_hips := Vector3.ZERO; var more_chest := Vector3.ZERO      # rad, small_moments.gd's: same axes
var reaches := Vector3.ZERO  # rad her ribs go along with a hand that reaches (feel_along.gd): her head does not
var carried := {}            # m each arm was carried along by it: ["l"], ["r"]
var lean := Vector3.ZERO     # ... her whole body, about her middle
var _t := 0.0
var _usual := 0.0
var _on := 0.0

static func _soft(x: float, most: float) -> float: return most * tanh(x / most)
static func _stiff(x: float, most: float) -> float: var a := absf(x); return x if a <= 0.6 * most else signf(x) * most * (0.6 + 0.4 * tanh((a / most - 0.6) / 0.4))
func _follow(key: String, to: float, dt: float, lead := LEAD) -> float:
	var q: Vector2 = _s.get(key, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, QUICK, dt); _s[key] = q; return q.x + q.y * lead
func _heavy(key: String, to: float, dt: float, hl := HEAVY) -> float:      # one weight on another (her legs' pull, her trunk): neither place nor speed ever starts in one picture
	for k: String in [key, key + "b"]: var q: Vector2 = _s.get(k, Vector2(to, 0.0)); q = BM.Crit.step(q.x, q.y, to, 0.0, hl, dt); _s[k] = q; to = q.x
	return to
static func _turned(b: Basis, r: Vector3) -> Basis:      # about her own axes; r: to the front, about her length, to the side
	var v := b * r; var n := v.length(); return Basis(v / n, n) if n > 1e-7 else Basis()

## skel: her finished body; mix: [ahead, back, aside, hanging still, turning from rest] shares (foot_water.gd); half: her stroke, counted in halves of a round trip from side to side; small: 0..1 how much of the small kicks; f: 0..1 how far her trunk and legs are free
func step(skel: Dictionary, mix: Array, half: float, small: float, f: float, dt: float) -> void:
	_t += dt; _on = move_toward(_on, 1.0 if f > 0.001 else 0.0, dt / (START if f > 0.001 else dt)); f *= _on * _on * (3.0 - 2.0 * _on)
	carried = {}
	if f <= 0.0: hips = Vector3.ZERO; chest = Vector3.ZERO; legs = Vector3.ZERO; lean = Vector3.ZERO; _s.clear(); return
	var P: Transform3D = skel["pelvis"]; var C: Transform3D = skel["spine_03"]; var pb := P.basis.orthonormalized(); var cb := C.basis.orthonormalized(); var c: float = mix[0]; var h: float = mix[3]
	# ---- what her legs and arms ask of the joints they hang from
	var lift := {}; var up := {}; var hand := {}
	for s: String in ["l", "r"]:
		var a: Vector3 = (skel["thigh_" + s] as Transform3D).origin; var k: Vector3 = (skel["calf_" + s] as Transform3D).origin; var e: Vector3 = (skel["foot_" + s] as Transform3D).origin
		var d := pb.transposed() * (k - a); lift[s] = _follow("lift" + s, atan2(-d.z, maxf(0.15 * d.length(), -d.y)), dt); up[s] = _follow("up" + s, (pb.transposed() * (e - a)).y / (a.distance_to(k) + k.distance_to(e)), dt)
		var u: Vector3 = (skel["upperarm_" + s] as Transform3D).origin; var w: Vector3 = (skel["lowerarm_" + s] as Transform3D).origin; var g: Vector3 = (skel["hand_" + s] as Transform3D).origin
		var r := cb.transposed() * (g - u) / (u.distance_to(w) + w.distance_to(g)); hand[s] = Vector2(_follow("ahead" + s, -r.z, dt, 0.03), _follow("high" + s, r.y, dt, 0.03))
	var both: float = 0.5 * ((_s.liftl as Vector2).x + (_s.liftr as Vector2).x); var k2: Vector2 = _s.get("both", Vector2(both, 0.0)); k2 = BM.Crit.step(k2.x, k2.y, both, 0.0, SLOW, dt); _usual = lerpf(_usual, both, 1.0 - exp(-dt / USUAL)) if _s.has("both") else both; _s["both"] = k2; both = k2.x
	var p := Vector3(TUCK * (both - _usual) * (1.0 - (1.0 - TUCK_AHEAD) * c), COMES * (1.0 - SMALL.x * small) * (lift.r - lift.l), RISES * D * (1.0 - SMALL.y * small) * (up.r - up.l))
	var q := Vector3(0.0, REACH.x * (hand.r.x - hand.l.x), REACH.y * (hand.r.y - hand.l.y)) * D
	var works := lerpf(LOOSE, 1.0, clampf(float(mix[0]) + mix[1] + mix[2] + mix[3] + mix[4], 0.0, 1.0)); p *= works; q *= works
	# ---- her own: from one hip to the other
	var a1 := PI * (half + KICK_AT); var u := fposmod(half, 1.0); var own := c * D * Vector3(KICK.x * smoothstep(RIDE.x, RIDE.y, u) * (1.0 - smoothstep(RIDE.y, RIDE.z, u)), KICK.y * sin(a1), -KICK.z * sin(a1 + 0.6))
	var x := 0.70 * sin(_t * 1.31) + 0.30 * sin(_t * 2.17 + 1.0); var y := 0.70 * sin(_t * 1.31 + 0.9) + 0.30 * sin(_t * 1.73 + 2.0); own += h * D * Vector3(SHIFT.x * sin(_t * 0.93), SHIFT.y * y, SHIFT.z * x); p += own; lean = f * D * Vector3(0.0, c * LEAN * sin(a1 - 0.5), 0.0)
	for i in 3: var w: Vector2 = _s.get("own%d" % i, Vector2(own[i], 0.0)); w = BM.Crit.step(w.x, w.y, own[i], 0.0, LATER, dt); _s["own%d" % i] = w; legs[i] = f * w.x * (c * CARRY.x + h * CARRY.y)
	p += more_hips; q += more_chest + reaches
	# (the roll the strokes gave her hip joints alone: her whole hips take it)
	var line := pb.transposed() * ((skel["thigh_r"] as Transform3D).origin - (skel["thigh_l"] as Transform3D).origin).normalized(); p += works * Vector3(0.0, asin(clampf(-line.z, -1.0, 1.0)), asin(clampf(line.y, -1.0, 1.0)))
	for i in 3: p[i] = _soft(p[i], MOST[i] * D); q[i] = _soft(q[i], CHEST_MOST[i] * D)
	for i in 3: p[i] = _heavy("p%d" % i, p[i], dt); q[i] = _heavy("q%d" % i, q[i], dt)
	hips = f * (p - q * Vector3(0.0, ANSWER_HIPS, ANSWER_HIPS)); chest = f * (q - p * Vector3(ANSWER * 0.5, ANSWER, ANSWER)) * (1.0 - float(mix[4]))      # (turning from rest her arms do the work: they need her shoulders)
	# (her waist is one joint for all who turn it: the more the strokes and her feet have turned it already, the less is left)
	var r := (cb.transposed() * pb).get_rotation_quaternion(); r = -r if r.w < 0.0 else r; var had := Vector3(r.x, r.y, r.z) * 2.0
	var room := _heavy("room", 1.0 - ARCHED.z * smoothstep(ARCHED.x, ARCHED.y, -had.x / D), dt, SETTLES); hips.y *= room; hips.z *= room; chest.y *= room; chest.z *= room
	hips.y = chest.y + _stiff(had.y + hips.y - chest.y, WAIST.x * D) - _stiff(had.y, WAIST.x * D); hips.z = chest.z + _stiff(had.z + hips.z - chest.z, WAIST.y * D) - _stiff(had.z, WAIST.y * D)
	_lay(skel, pb, cb, f * works, h)

## the bend itself, up and down from the middle of her back
func _lay(skel: Dictionary, pb: Basis, cb: Basis, f: float, h: float) -> void:
	var was := {}
	for b: String in ["pelvis", "spine_01", "spine_02", "spine_03"]: was[b] = (skel[b] as Transform3D).origin
	var up2 := lerpf(UP[0].x, UP[0].y, h); var up1 := lerpf(UP[1].x, UP[1].y, h); var dn2 := lerpf(DOWN[0].x, DOWN[0].y, h); var dn1 := lerpf(DOWN[1].x, DOWN[1].y, h)
	var r2 := _turned(cb, chest * up2) * _turned(pb, hips * dn2); var r1 := _turned(cb, chest * up1) * _turned(pb, hips * dn1); var rp := _turned(pb, hips); var rc := _turned(cb, chest)
	var at := {"spine_02": was.spine_02}; at["spine_03"] = was.spine_02 + r2 * (was.spine_03 - was.spine_02); at["spine_01"] = was.spine_02 + r1 * (was.spine_01 - was.spine_02); at["pelvis"] = at.spine_01 + rp * (was.pelvis - was.spine_01)
	# (her middle keeps its place: half her weight hangs above, half below)
	var home: Vector3 = -0.5 * ((at.spine_03 - was.spine_03) + (at.pelvis - was.pelvis)); var turn := {"pelvis": rp, "spine_01": r1, "spine_02": r2, "spine_03": rc}; var go := {}
	for s: String in ["l", "r"]: var th: Vector3 = (skel["thigh_" + s] as Transform3D).origin; var o: Vector3 = th - was.pelvis; var w := o.length(); o = o.lerp(pb.x * (w if s == "r" else -w), f).normalized() * w; go["leg_" + s] = at.pelvis + rp * o - th; var ua: Vector3 = (skel["upperarm_" + s] as Transform3D).origin; go["arm_" + s] = at.spine_03 + rc * (ua - was.spine_03) - ua; carried[s] = go["arm_" + s] + home
	# (her neck shares what is left for her head)
	var from: Vector3 = was.spine_03; var to: Vector3 = at.spine_03; var with := rc
	for i in 3:
		var b: String = ["neck_lower", "neck_upper", "head"][i]
		if not skel.has(b): continue
		var o: Vector3 = (skel[b] as Transform3D).origin; to += with * (o - from); from = o; with = _turned(cb, (chest - f * more_chest) * float(NECK[i]) + f * more_chest); at[b] = to; was[b] = o; turn[b] = with
	var swing := _turned(pb, legs); var root := {"l": (skel["thigh_l"] as Transform3D).origin, "r": (skel["thigh_r"] as Transform3D).origin}
	for b: String in skel:
		if not skel[b] is Transform3D: continue
		var x: Transform3D = skel[b]; var k: String = b
		if b.begins_with("thigh_") or b.begins_with("calf_") or b.begins_with("foot_") or b.begins_with("ball_"): var o: Vector3 = root[b.right(1)]; skel[b] = Transform3D(swing * x.basis, o + swing * (x.origin - o) + go["leg_" + b.right(1)] + home); continue
		if b.begins_with("clavicle_"): k = "spine_03"
		elif not turn.has(b):
			if b in ON_HEAD: k = "head"
			elif b.ends_with("_l") or b.ends_with("_r"): x.origin += go["arm_" + b.right(1)] + home; skel[b] = x; continue
			else: k = "spine_03"
		skel[b] = Transform3D((turn[k] as Basis) * x.basis, (at[k] as Vector3) + (turn[k] as Basis) * (x.origin - (was[k] as Vector3)) + home)
	if lean.length_squared() < 1e-9: return
	var mid: Vector3 = ((skel["spine_03"] as Transform3D).origin + (skel["pelvis"] as Transform3D).origin) * 0.5; var up := ((skel["spine_03"] as Transform3D).origin - (skel["pelvis"] as Transform3D).origin).normalized(); var side := (pb.x - up * pb.x.dot(up)).normalized()
	var all := _turned(Basis(side, up, side.cross(up)), lean); var hd: Vector3 = (skel["head"] as Transform3D).origin; var keep := _turned(Basis(side, up, side.cross(up)), lean * (LOOKS - 1.0)); var hn := mid + all * (hd - mid)
	for b: String in skel:
		if not skel[b] is Transform3D: continue
		var x: Transform3D = skel[b]; x = Transform3D(all * x.basis, mid + all * (x.origin - mid))
		if b in ON_HEAD: x = Transform3D(keep * x.basis, hn + keep * (x.origin - hn))
		skel[b] = x
