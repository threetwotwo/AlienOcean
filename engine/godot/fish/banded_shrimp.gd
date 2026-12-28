## Banded coral shrimp 0.1.0 (Stenopus hispidus), about 7 cm here from brow to tail, its great arms as long again. Hangs about under a ledge with the claws spread wide and six white feelers out, to call its guests.
## Made by creatures/shell/shrimp.py from records/stenopus_hispidus.json. What it shows for each reason (fish/shell_animal.gd feel):
##   her: turns eyes and feelers to you, lifts the claws a little; food: the claws come in by turns; rival: rises on its legs, arms thrown wide and open; fright: arms folded in, feelers swept back, tail tucked.
## ESTIMATES, no measurement found: how fast it rocks (3.4 s) and beats its swimmerets.
class_name BandedShrimp
extends ShellAnimal

const DIR := "res://assets/creatures/banded_shrimp/"
var seed_ := 1
var _look := Vector3(0, 0, -1)

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool: _belly = Vector3(0.012, 0.010, 0.034); seed_ = n; size = k; unit = 0.024; _rng.seed = n; t = _rng.randf() * 50.0; gait.lift = 0.20; gait.reach = 0.32; gait.step_s = 0.20; return wear(DIR + which)
func claws() -> PackedVector3Array: return PackedVector3Array([where("clawd_l"), where("clawd_r")])

func _act(dt: float) -> void:
	var k := float(seed_) * 2.9; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.8 * fr
	var goal := Vector3(0.3 * drift(k + 1, 0.06), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - rest["eye_l"]).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 4.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.6, 0.6)
	# it rocks slowly over feet that stand, heavier than a cleaner shrimp: the great arms follow late
	var w := t * TAU / 3.4 + k; var sw := sin(w) * busy
	turn("thorax", Vector3(0.06 * riv - 0.12 * fr + 0.018 * sin(w * 2.0), 0.02 * sw + 0.14 * yaw * her, 0.030 * sw)); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0.05 * sw, 0.015 * cos(w * 2.0) - 0.16 * fr + 0.12 * riv + 0.012 * sin(t * 17.0) * _walk, 0.0) * unit)
	for i in range(1, 7): turn("a%d" % i, Vector3((0.012 * sin(t * TAU / 3.4 + k - i * 0.4) + 0.20 * fr) * (1.0 if i > 1 else 0.4), -0.014 * sin(w - i * 0.35) + 0.012 * drift(k + i, 0.12), 0))
	turn("tail", Vector3(0.06 * drift(k + 9, 0.2) + 0.35 * fr, 0, 0))
	for j in 2:
		var s := "_l" if j == 0 else "_r"; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.6)      # m = +1 on its left (-x)
		turn("eye" + s, Vector3(0.10 * drift(ph + 3, 0.15) + 0.35 * pit, 0.12 * drift(ph + 4, 0.11) + 0.35 * yaw, 0.08 * m * drift(ph + 5, 0.07)))
		turn("feeler" + s, Vector3(0.09 * drift(ph + 6, 0.19) + 0.10 * her + 0.25 * fr, 0.20 * yaw * maxf(her, food), 0.06 * m * drift(ph + 7, 0.15)))
		for q: Array in [["whipa", 5, 0.075, 0.17, 1.0], ["whipb", 5, 0.065, 0.14, 0.4], ["whipd", 6, 0.080, 0.12, 1.0]]:
			for h in range(1, int(q[1]) + 1): var p: float = ph * 1.7 + q[3] * 40.0 - h * 0.12; turn("%s%d%s" % [q[0], h, s], Vector3(float(q[2]) * drift(p, q[3]), float(q[2]) * drift(p + 7.0, q[3] * 0.8) + m * float(q[4]) * (0.16 * fr - 0.05 * her - 0.07 * riv), 0))
		turn("horn" + s, Vector3(0.05 * drift(ph + 18, 0.13), 0.08 * m * drift(ph + 19, 0.11), 0)); turn("scale" + s, Vector3(0.05 * drift(ph + 10, 0.13), 0, 0.04 * m * drift(ph + 11, 0.1)))
		# the great arms: they sag and rise with the rocking, reach in one after the other for food, open wide at a rival
		var slow := sin(w - 0.9 + 0.5 * j) * busy; var pk := maxf(sin(t * TAU / 2.6 + ph * 1.4), 0.0) * food
		turn("clawa" + s, Vector3(0.05 * slow + 0.10 * her + 0.22 * riv - 0.20 * fr, m * (0.05 * drift(ph + 20, 0.09) + 0.18 * riv - 0.45 * fr - 0.30 * pk), m * (-0.04 * slow))); turn("clawb" + s, Vector3(0.04 * slow, m * (0.05 * drift(ph + 21, 0.10) + 0.12 * riv - 0.55 * fr - 0.35 * pk), 0))
		turn("clawc" + s, Vector3(-0.05 * slow - 0.10 * pk, m * (0.06 * drift(ph + 22, 0.08) + 0.10 * riv - 0.45 * fr - 0.30 * pk), 0)); turn("clawe" + s, Vector3(0.0, m * (0.10 * maxf(drift(ph + 23, 0.12), 0.0) + 0.35 * riv + 0.30 * maxf(sin(t * 4.0 + ph), 0.0) * food), 0))
		var idle := sin(t * TAU / 3.4 + ph) * busy; var wash := smoothstep(0.45, 0.8, drift(ph + 40, 0.05)) * busy
		turn("jawa" + s, Vector3(0.05 * idle + 0.20 * wash, 0.04 * m * idle, 0)); turn("jawb" + s, Vector3(0.05 * idle + 0.25 * wash * sin(t * 4.4 + ph), 0, 0)); turn("jawc" + s, Vector3(0.08 * idle - 0.30 * wash, 0, 0))
		for i in [1, 2]: turn("palp%d%s" % [i, s], Vector3(0.08 * sin(t * 2.7 + ph + i) * (0.4 + food), 0, 0.05 * m * sin(t * 2.1 + ph)))
		for i in range(1, 6): turn("swim%d%s" % [i, s], Vector3(0.20 * sin(t * TAU / 1.3 - i * 0.7 + j * 0.3) * (0.35 + _walk), 0, 0))
		turn("faninner" + s, Vector3(0.04 * drift(ph + 15, 0.2), m * (0.05 * drift(ph + 16, 0.12) + 0.12 * riv - 0.10 * fr), 0)); turn("fanouter" + s, Vector3(0.04 * drift(ph + 17, 0.2), m * (0.07 * drift(ph + 18, 0.12) + 0.2 * riv - 0.22 * fr), 0))
