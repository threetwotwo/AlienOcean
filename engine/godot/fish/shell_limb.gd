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
var rough := false                    # seen from farther off: half a millimetre is near enough
var _sum := Vector3.ZERO; var _w := 0.0

func _init(skel_: Skeleton3D, bones: Array, at: Array, tip_: Vector3) -> void:
	skel = skel_; for k in bones: ids.append(skel.find_bone(k))
	for k in at: p.append(k)
	p.append(tip_); tip = tip_; x = tip; end = tip
	for k in ids.size(): lens.append(maxf(p[k].distance_to(p[k + 1]), 1e-5)); long += lens[k]

func to(target: Vector3, k: float, arrived := false) -> void:
	_sum += target * k; _w += k
	if arrived and k > 0.98: aim = target; there = true
## a shift from its rest
func by(shift: Vector3, k := 1.0) -> void: _sum += shift * k; _shift = true
var _shift := false
func busy() -> float: return minf(_w, 1.0)
func forget() -> void: _sum = Vector3.ZERO; _w = 0.0; _shift = false
func snap() -> void: x = tip; v = Vector3.ZERO

## Between two of its turns (ShellWays.between) a hand at work goes on to where it was last sent
var _goal := Vector3.ZERO; var _done := 0.0
func on(dt: float) -> void: _done += dt; _ease(_goal, dt)
func solve(dt: float) -> void:
	dt = maxf(dt - _done, 1e-4); _done = 0.0
	var goal := tip * maxf(1.0 - _w, 0.0) + _sum * (1.0 / _w if _w > 1.0 else 1.0); var held := _w > 0.98; _sum = Vector3.ZERO; _w = 0.0; _shift = false
	if held and not _last.is_zero_approx(): var go := goal; goal += ((goal - _last) * (2.0 / (omega * maxf(dt, 1e-3)))).limit_length(0.22 * long); _last = go      # (a hand that follows something moving does not trail behind it)
	else: _last = goal if held else Vector3.ZERO
	_goal = goal; _ease(goal, dt)
func _ease(goal: Vector3, dt: float) -> void:
	# (exact for a spring that just does not overshoot, so any length of tick is safe)
	var e := exp(-omega * dt); var d := x - goal; var c := v + d * omega; x = goal + (d + c * dt) * e; v = (v - c * omega * dt) * e
	_bend(x, dt)

## Joints as points: from the tip back to the root and forth again, a few times (FABRIK). It starts from where the joints were, drawn a little toward the bend they have at rest: so it never jumps from one bend to another, and does not stray either.
var _q := PackedVector3Array()
var _last := Vector3.ZERO
const TURN := 18.0                    # rad/s: no joint turns faster
func _bend(goal: Vector3, dt: float) -> void:
	var n := ids.size(); var root := p[0]; var off := goal - root; var far := off.length()
	if _q.is_empty(): _q = p.duplicate()
	if far > long * 0.995: goal = root + off * (long * 0.995 / far)
	elif far < long * 0.22: goal = root + (off + 0.02 * (tip - root)).normalized() * long * 0.22      # (nor does it fold flat)
	var home := Basis(Quaternion((tip - root).normalized(), (goal - root).normalized())) if (tip - root).normalized().dot((goal - root).normalized()) > -0.95 else Basis.IDENTITY
	for k in range(1, n): _q[k] = _q[k].lerp(root + home * (p[k] - root), 0.12)
	for it in (2 if rough else 5):
		_q[n] = goal
		for k in range(n - 1, -1, -1): _q[k] = _q[k + 1] + (_q[k] - _q[k + 1]).normalized() * lens[k]
		_q[0] = root
		for k in n: _q[k + 1] = _q[k] + (_q[k + 1] - _q[k]).normalized() * lens[k]
		if _q[n].distance_squared_to(goal) < 1e-9: break
	var up := Basis.IDENTITY; end = root
	for k in n:      # (each bone turns the shortest way from its parent, so none ever spins about itself)
		var a := (p[k + 1] - p[k]) / lens[k]; var b := up.inverse() * ((_q[k + 1] - _q[k]) / lens[k]); var g := Quaternion(a, b) if a.dot(b) > -0.999 else Quaternion(Vector3.RIGHT, PI)
		var was := skel.get_bone_pose_rotation(ids[k]); var turn := was.angle_to(g); if turn > TURN * dt and dt > 0.0: g = was.slerp(g, TURN * dt / turn)
		skel.set_bone_pose_rotation(ids[k], g); up = up * Basis(g); end += up * (p[k + 1] - p[k])
