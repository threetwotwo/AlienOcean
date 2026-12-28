## Shell limb 0.1.0 (crab and shrimp movement thread, 28 Dec 2026): one limb that reaches for a PLACE, whatever its lengths. The maker's bodies are made anew every few days; a movement written as angles
## breaks with each, one written as places (the mouth, the eye, this grain of sand) does not. Everything here is in the frame of the body's front part (bone "thorax"), metres.
##   to(target, weight)   may be called several times a tick: the places are weighed; what weight is left stays with the limb's own rest
##   solve(dt)            eases the tip there with its own weight (a spring without overshoot) and bends the limb after it, always the way its joints are bent at rest
class_name ShellLimb
extends RefCounted

var skel: Skeleton3D; var ids := PackedInt32Array(); var p := PackedVector3Array(); var lens := PackedFloat32Array(); var long := 0.0
var tip := Vector3.ZERO               # where its tip rests
var x := Vector3.ZERO; var v := Vector3.ZERO      # where the tip is (eased), and how fast it goes
var end := Vector3.ZERO               # where it truly is: a place too far away is not reached
var omega := 22.0                     # 1/s: how briskly it follows. 12 = heavy, 30 = nimble
var leg = null                        # a walking leg lent as a hand: its entry in ShellAnimal.legs
var aim := Vector3.ZERO               # the last place it was sent to with full weight, and whether it should be there by now (tests)
var there := false
var _sum := Vector3.ZERO; var _w := 0.0; var _q: Array[Basis] = []

func _init(skel_: Skeleton3D, bones: Array, at: Array, tip_: Vector3) -> void:
	skel = skel_; for k in bones: ids.append(skel.find_bone(k))
	for k in at: p.append(k)
	p.append(tip_); tip = tip_; x = tip; end = tip
	for k in ids.size(): lens.append(maxf(p[k].distance_to(p[k + 1]), 1e-5)); long += lens[k]; _q.append(Basis.IDENTITY)

func to(target: Vector3, k: float, arrived := false) -> void:
	_sum += target * k; _w += k
	if arrived and k > 0.98: aim = target; there = true
## a shift from its rest
func by(shift: Vector3, k := 1.0) -> void: _sum += shift * k; _shift = true
var _shift := false
func busy() -> float: return minf(_w, 1.0)
func snap() -> void: x = tip; v = Vector3.ZERO

func solve(dt: float) -> void:
	var goal := tip * maxf(1.0 - _w, 0.0) + _sum * (1.0 / _w if _w > 1.0 else 1.0); _sum = Vector3.ZERO; _w = 0.0; _shift = false
	# (exact for a spring that just does not overshoot, so any length of tick is safe)
	var e := exp(-omega * dt); var d := x - goal; var c := v + d * omega; x = goal + (d + c * dt) * e; v = (v - c * omega * dt) * e
	_bend(x)

## Joints as points: from the tip back to the root and forth again, a few times (FABRIK). It starts from the rest pose each time, so the same place always gives the same bend and nothing drifts.
func _bend(goal: Vector3) -> void:
	var n := ids.size(); var q := p.duplicate(); var root := p[0]; var off := goal - root; var far := off.length()
	if far > long * 0.995: goal = root + off * (long * 0.995 / far)
	for it in 5:
		q[n] = goal
		for k in range(n - 1, -1, -1): q[k] = q[k + 1] + (q[k] - q[k + 1]).normalized() * lens[k]
		q[0] = root
		for k in n: q[k + 1] = q[k] + (q[k + 1] - q[k]).normalized() * lens[k]
		if q[n].distance_squared_to(goal) < 1e-9: break
	end = q[n]; var up := Basis.IDENTITY
	for k in n:
		var a := (p[k + 1] - p[k]) / lens[k]; var b := (q[k + 1] - q[k]) / lens[k]; var g := Basis(Quaternion(a, b)) if a.dot(b) > -0.999 else Basis(Vector3.RIGHT, PI)
		skel.set_bone_pose_rotation(ids[k], (up.inverse() * g).get_rotation_quaternion()); up = g
