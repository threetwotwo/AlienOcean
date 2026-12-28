## Boxer crab 0.1.0 (Lybia tessellata), about 10 cm here across its legs. Walks sideways and holds a small anemone in each claw: it waves them like pom-poms, and punches with them at whoever comes near.
## Made by creatures/shell/crab.py from records/lybia_tessellata.json. What it shows for each reason (fish/shell_animal.gd feel):
##   her: turns its eyes to you, dances wider; rival: rises, both anemones out toward it, short jabs by turns; food: dabs the ground with one, then the mouth; fright: sits low, anemones drawn before its face.
## ESTIMATES, no measurement found: how fast it dances (1.5 s a wave).
class_name BoxerCrab
extends ShellAnimal

const DIR := "res://assets/creatures/boxer_crab/"
var seed_ := 1
var _look := Vector3(0, 0, -1)

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool:
	_belly = Vector3(0.026, 0.0, 0.024); seed_ = n; size = k; unit = 0.034; _rng.seed = n; t = _rng.randf() * 50.0; gait.lift = 0.15; gait.reach = 0.21; gait.step_s = 0.10
	if not wear(DIR + which): return false
	skin.set_shader_parameter("roughness", 0.27); skin.set_shader_parameter("cl_spec_rough_min", 0.24); return true      # a satin shell: only its eyes and the anemones are wet
func claws() -> PackedVector3Array: return PackedVector3Array([where("polyp_l"), where("polyp_r")])

func _act(dt: float) -> void:
	var k := float(seed_) * 3.7; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.85 * fr
	var goal := Vector3(0.4 * drift(k + 1, 0.06), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - Vector3(0, rest["eye_l"].y, 0)).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 6.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.5, 0.7)
	var calls := (0.45 + 0.55 * smoothstep(-0.2, 0.4, drift(k + 30, 0.05)) + 0.5 * her) * busy * (1.0 - 0.5 * _walk); var w := t * TAU / 1.5 + k; var bob := sin(t * 26.0) * _walk
	turn("thorax", Vector3(0.10 * riv + 0.10 * her - 0.10 * fr + 0.02 * sin(w * 2.0) * calls, 0.05 * sin(w) * calls + 0.10 * yaw * her, 0.045 * sin(w) * calls)); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0.05 * sin(w) * calls, 0.03 * cos(w * 2.0) * calls + 0.12 * riv + 0.06 * her - 0.24 * fr + 0.012 * bob, 0.03 * fr) * unit)
	for j in 2:
		var s := "_l" if j == 0 else "_r"; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.2)
		turn("eye" + s, Vector3(0.12 * drift(ph + 3, 0.17) + 0.4 * pit - 0.5 * fr, 0.14 * drift(ph + 4, 0.13) + 0.4 * yaw, 0.08 * m * drift(ph + 5, 0.09)))
		# the dance: each arm swings up and out in turn; a jab is quick out and slow back
		var up := (0.5 + 0.5 * sin(w + j * PI)) * calls; var beat := fposmod(t / 0.9 + j * 0.5 + k, 1.0); var jab := (smoothstep(0.0, 0.10, beat) - smoothstep(0.12, 0.7, beat)) * riv; var dab := maxf(sin(t * TAU / 1.8 + j * PI), 0.0) * food
		turn("clawa" + s, Vector3(0.10 + 0.45 * up + 0.35 * riv + 0.25 * jab - 0.20 * dab, m * (-0.05 - 0.22 * up - 0.10 * riv + 0.35 * fr), m * -0.10 * up))
		turn("clawb" + s, Vector3(0.25 * up + 0.45 * jab, m * (0.12 * sin(w * 0.5 + ph) * calls - 0.25 * jab + 0.25 * fr), 0)); turn("clawc" + s, Vector3(0.20 * sin(w + j * PI - 0.7) * calls + 0.3 * jab, m * 0.15 * sin(w - 0.5) * calls, 0))
		turn("clawe" + s, Vector3.ZERO)
		turn("polyp" + s, Vector3(0.22 * sin(w + j * PI - 1.1) * calls, 0.18 * sin(w - 1.3 + ph) * calls, 0.12 * drift(ph + 8, 0.2)))
		for i in range(1, 7): var a := i * TAU / 6.0; turn("polyp%d%s" % [i, s], Vector3(0.10 * drift(ph + i * 2.3, 0.23) + 0.16 * sin(w + j * PI - 1.9 + i * 0.35) * calls, 0.10 * drift(ph + i * 3.1, 0.19) + 0.12 * cos(a) * sin(w - 2.1) * calls, 0.10 * drift(ph + i, 0.27)))
		# small feelers flick, the mouth's doors work
		var fl := maxf(sin(t * 9.0 + ph), 0.0) * smoothstep(0.1, 0.5, drift(ph + 14, 0.25)); turn("feeler" + s, Vector3(0.15 * drift(ph + 6, 0.3), 0, 0.08 * m * drift(ph + 7, 0.2))); turn("feelerb" + s, Vector3(0.35 * fl, 0, 0)); turn("feelerc" + s, Vector3(0.5 * fl, 0, 0))
		turn("horn" + s, Vector3(0.10 * drift(ph + 18, 0.2), 0.12 * m * drift(ph + 19, 0.15), 0)); for h in range(1, 4): turn("whipd%d%s" % [h, s], Vector3(0.12 * drift(ph + 9 - h * 0.2, 0.3), 0.10 * drift(ph + 11 - h * 0.2, 0.25), 0))
		turn("palp1" + s, Vector3(0, m * (0.05 + 0.10 * food) * (0.5 + 0.5 * sin(t * 3.0 + ph)), 0)); turn("palp2" + s, Vector3(0.18 * sin(t * 4.1 + ph) * (0.3 + food), 0, 0))
