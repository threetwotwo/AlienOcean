## Porcelain crab 0.1.0 (Neopetrolisthes maculatus), about 9 cm here across its claws. Lives on an anemone and fishes the water: two mouth limbs, each with a fan of long hairs, sweep out and close to the mouth in turn.
## Made by creatures/shell/crab.py from records/neopetrolisthes_maculatus.json. What it shows for each reason (fish/shell_animal.gd feel):
##   her: fans fold, eyes on you, claws a little up; rival: both flat claws rise and open wide; food: the fans beat fast; fright: down flat, claws drawn in before its face.
## ESTIMATES, no measurement found: 1.6 s a sweep.
class_name PorcelainCrab
extends ShellAnimal

const DIR := "res://assets/creatures/porcelain_crab/"
var seed_ := 1
var _look := Vector3(0, 0, -1)
var _beat_at := 0.0                    # where in its sweep the pair of fans is

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool:
	_belly = Vector3(0.022, 0.0, 0.024); seed_ = n; size = k; unit = 0.036; _rng.seed = n; t = _rng.randf() * 50.0; gait.lift = 0.10; gait.reach = 0.17; gait.step_s = 0.11
	if not wear(DIR + which): return false
	skin.set_shader_parameter("roughness", 0.22); skin.set_shader_parameter("cl_spec_rough_min", 0.20); return true      # glazed
func claws() -> PackedVector3Array: return PackedVector3Array([where("clawe_l"), where("clawe_r")])

func _act(dt: float) -> void:
	var k := float(seed_) * 3.7; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.9 * fr
	var goal := Vector3(0.4 * drift(k + 1, 0.06), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - Vector3(0, rest["eye_l"].y, 0)).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 6.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.5, 0.7); var bob := sin(t * 24.0) * _walk
	turn("thorax", Vector3(0.05 * riv + 0.05 * her - 0.04 * fr + 0.012 * drift(k + 2, 0.12), 0.06 * yaw * her + 0.02 * drift(k + 5, 0.07), 0.02 * drift(k + 3, 0.09))); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0, 0.012 * drift(k + 4, 0.13) + 0.05 * riv + 0.03 * her - 0.12 * fr + 0.008 * bob, 0.03 * fr) * unit)
	# the fans: out in a wide sweep, then closed over the mouth, combed clean, out again. They rest between bouts and fold when she is near
	var bout := smoothstep(-0.35, 0.15, drift(k + 30, 0.045)); var at_work := maxf(bout, food) * busy * (1.0 - 0.85 * her) * (1.0 - riv); _beat_at += dt / lerpf(1.6, 0.95, food) * (0.25 + 0.75 * at_work)
	for j in 2:
		var s := "_l" if j == 0 else "_r"; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.2); var w := fposmod(_beat_at + 0.5 * j, 1.0)
		turn("eye" + s, Vector3(0.10 * drift(ph + 3, 0.17) + 0.4 * pit - 0.4 * fr, 0.14 * drift(ph + 4, 0.13) + 0.4 * yaw, 0.08 * m * drift(ph + 5, 0.09)))
		var open := (smoothstep(0.0, 0.34, w) - smoothstep(0.52, 0.80, w)); open = lerpf(0.60, open, at_work); var fold := 1.0 - open; var late := (smoothstep(0.06, 0.42, w) - smoothstep(0.58, 0.90, w)) * at_work + 0.75 * (1.0 - at_work)
		# (about y and z a turn times m goes out, away from the middle)
		turn("net1" + s, Vector3(-0.22 * fold, m * (0.22 * open - 0.02 * fold), 0)); turn("net2" + s, Vector3(-0.40 * fold + 0.05 * open, m * (0.38 * open + 0.05 * fold), m * (0.40 * open + 0.12 * fold)))
		turn("net3" + s, Vector3(0.45 * (1.0 - late), m * -0.15 * fold, m * 0.14 * late)); turn("net4" + s, Vector3(0.70 * (1.0 - late), m * -0.10 * fold, 0)); turn("net5" + s, Vector3(0.70 * (1.0 - late), 0, 0))
		# the claws lie flat before it like two shields; a rival sees them rise and open
		var air := 0.5 + 0.5 * drift(ph + 40, 0.05); turn("clawa" + s, Vector3(0.30 * riv + 0.10 * her + 0.03 * air - 0.05 * fr, m * (0.25 * riv - 0.20 * fr + 0.03 * drift(ph + 41, 0.07)), m * 0.10 * riv))
		turn("clawb" + s, Vector3(0.35 * riv + 0.08 * her + 0.03 * air, m * (0.25 * riv - 0.28 * fr), 0)); turn("clawc" + s, Vector3(0.25 * riv + 0.10 * her - 0.03 * air, m * (0.15 * riv - 0.12 * fr), 0))
		var gape := 0.30 * riv + 0.10 * her + 0.10 * smoothstep(0.5, 0.9, drift(ph + 42, 0.11)); turn("clawe" + s, Vector3(0.10 * gape, m * -0.9 * gape, 0))
		var fl := maxf(sin(t * 10.0 + ph), 0.0) * smoothstep(0.1, 0.5, drift(ph + 14, 0.25)); turn("feeler" + s, Vector3(0.15 * drift(ph + 6, 0.3), 0, 0.08 * m * drift(ph + 7, 0.2))); turn("feelerb" + s, Vector3(0.35 * fl, 0, 0)); turn("feelerc" + s, Vector3(0.5 * fl, 0, 0))
		turn("horn" + s, Vector3(0.10 * drift(ph + 18, 0.15), 0.18 * m * drift(ph + 19, 0.10), 0)); for h in range(1, 4): turn("whipd%d%s" % [h, s], Vector3(0.12 * drift(ph + 9 - h * 0.25, 0.22), 0.12 * drift(ph + 11 - h * 0.25, 0.18), 0))
		turn("palp1" + s, Vector3(0, m * (0.05 + 0.12 * food + 0.10 * fold * at_work) * (0.5 + 0.5 * sin(t * 3.4 + ph)), 0))
