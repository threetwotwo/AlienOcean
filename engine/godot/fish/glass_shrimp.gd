## Clear cleaner shrimp 0.1.0 (Urocaridella), about 7 cm here from beak to tail: a body of glass one sees by its marks alone. High on thin legs it rocks and bobs as if the water carried it, and feels its way with one long claw at a time.
## Made by creatures/shell/shrimp.py from records/urocaridella_antonbruunii.json. What it shows for each reason (fish/shell_animal.gd feel):
##   her: turns eyes and feelers to you, bobs faster; food: the long claws reach out by turns, tap and pull back, the small ones pick; rival: rises, claws apart; fright: claws and feelers swept back, tail tucked.
## ESTIMATES, no measurement found: how fast it rocks (1.5 s), bobs and beats its swimmerets. Gary's pictures of 28 Dec 2026 show the one claw at a time.
class_name GlassShrimp
extends ShellAnimal

const DIR := "res://assets/creatures/glass_shrimp/"
const LOW := 0.19      # units: it stands a little lower than on its photograph, where its legs are all but straight, so that it can sway over feet that stay
var seed_ := 1
var _look := Vector3(0, 0, -1)
var call_ := 0.0                      # 0 .. 1: a guest is about: it sways wider and its whips lash
var _call := 0.0

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool:
	_belly = Vector3(0.006, 0.004, 0.022); seed_ = n; size = k; unit = 0.016; _rng.seed = n; t = _rng.randf() * 50.0
	gait.lift = 0.30; gait.reach = 0.25; gait.step_s = 0.13
	if not wear(DIR + which): return false
	skin.set_shader_parameter("flesh_k", 0.10); skin.set_shader_parameter("stain", Vector3(0.93, 0.95, 1.0))
	skin.set_shader_parameter("pupil_soft", 0.42)
	if hair != null: hair.set_shader_parameter("marks", 1.0); hair.set_shader_parameter("mirrors", 0.7); hair.set_shader_parameter("rim_pow", 2.2); hair.set_shader_parameter("rim_light", 1.5)
	for q in _rods: q[4] = 0.65      # a body of glass: little stands in the light's way
	return true
func claws() -> PackedVector3Array: return PackedVector3Array([where("pickd_l"), where("pickd_r"), where("clawd_l"), where("clawd_r")])

const WHIPS := [["whipa", 5, 0.085, 0.23, 1.0], ["whipb", 5, 0.075, 0.19, 0.4], ["whipd", 6, 0.090, 0.15, 1.0], ["whipc", 2, 0.10, 0.5, 0.5]]      # [name, joints, how far, how often, how much it follows the mood]
func _act(dt: float) -> void:
	var k := float(seed_) * 3.7; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.8 * fr
	var goal := Vector3(0.3 * drift(k + 1, 0.06), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - rest["eye_l"]).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 5.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.6, 0.6)
	# the dance: the body swings over feet that stand, a little lower at each end of the swing
	_call = lerpf(_call, call_, 1.0 - exp(-dt * 2.0)); var calls := (0.7 * _call + 0.55 + 0.45 * smoothstep(-0.2, 0.5, drift(k + 30, 0.045)) + 0.5 * her) * busy * (1.0 - 0.7 * _walk); var w := t * TAU / 1.5 + k; var sw := sin(w)
	turn("thorax", Vector3(0.05 * riv - 0.10 * fr + 0.02 * sin(w * 2.0) * calls, 0.035 * sin(w - 0.5) * calls + 0.12 * yaw * her, 0.055 * sw * calls)); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0.09 * sw * calls, -LOW + 0.06 * sin(t * TAU / 2.3 + k) * calls + 0.03 * cos(w * 2.0) * calls - 0.30 * fr + 0.05 * riv + 0.015 * sin(t * 19.0) * _walk, 0.0) * unit)
	for i in range(1, 7): turn("a%d" % i, Vector3((0.010 * sin(t * TAU / 3.4 + k - i * 0.4) + 0.20 * fr) * (1.0 if i > 1 else 0.4), -0.020 * sin(w - i * 0.35) * calls + 0.012 * drift(k + i, 0.12), 0))
	turn("tail", Vector3(0.06 * drift(k + 9, 0.2) + 0.35 * fr, 0, 0))
	for j in 2:
		var s := "_l" if j == 0 else "_r"; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.2)      # the two sides never move as one. m = +1 on its left (-x)
		turn("eye" + s, Vector3(0.10 * drift(ph + 3, 0.15) + 0.35 * pit, 0.12 * drift(ph + 4, 0.11) + 0.35 * yaw, 0.08 * m * drift(ph + 5, 0.07) + 0.2 * m * fr))
		turn("feeler" + s, Vector3(0.10 * drift(ph + 6, 0.21) + 0.12 * her + 0.25 * fr, 0.20 * yaw * maxf(her, food), 0.06 * m * drift(ph + 7, 0.17)))
		# whips: each has its own slow wave that runs out to the tip (so slow that the two sides take turns)
		for q: Array in WHIPS if _beat % 2 == j or t < 0.2 else []:
			for h in range(1, int(q[1]) + 1): var p: float = ph * 1.7 + q[3] * 40.0 - h * 0.10; turn("%s%d%s" % [q[0], h, s], Vector3(float(q[2]) * drift(p, q[3]) * (1.0 + 0.5 * calls) + 0.05 * sin(w * 0.5 - h * 0.6 + ph) * calls, float(q[2]) * drift(p + 7.0, q[3] * 0.8) + m * float(q[4]) * (0.16 * fr - 0.05 * her - 0.07 * riv), 0))
		turn("horn" + s, Vector3(0.05 * drift(ph + 18, 0.13), 0.08 * m * drift(ph + 19, 0.11), 0)); turn("scale" + s, Vector3(0.05 * drift(ph + 10, 0.13), 0, 0.04 * m * drift(ph + 11, 0.1)))
		# it washes: jaws' brushes stroke the feelers now and then, claws pick by turns
		var wash := smoothstep(0.35, 0.7, drift(ph + 40, 0.06)) * busy; var pk := maxf(sin(t * TAU / 0.9 + ph * 1.4), 0.0) * maxf(food, 0.35 * wash); var idle := sin(t * TAU / 3.4 + ph) * busy
		turn("jawa" + s, Vector3(0.05 * idle + 0.25 * wash, 0.04 * m * idle, 0)); turn("jawb" + s, Vector3(0.05 * idle + 0.30 * wash * sin(t * 5.0 + ph), 0, 0)); turn("jawc" + s, Vector3(0.08 * idle - 0.35 * wash, 0, 0))
		turn("clawa" + s, Vector3(0.05 * idle + 0.20 * pk, 0.05 * m * idle, 0)); turn("clawb" + s, Vector3(0.05 * idle + 0.35 * pk, 0, 0)); turn("clawc" + s, Vector3(-0.10 * idle - 0.40 * pk, 0, 0)); turn("clawe" + s, Vector3(0.25 * maxf(sin(t * 6.0 + ph), 0.0) * maxf(food, 0.3), 0, 0))
		# the long claws: one reaches while the other waits, folded. It goes out slowly, taps twice, and is pulled back fast
		var turn_ := fposmod(t / 3.2 + k * 0.13 + 0.5 * j, 1.0); var out := smoothstep(0.02, 0.26, turn_) * (1.0 - smoothstep(0.42, 0.50, turn_)); var tap := sin(clampf((turn_ - 0.26) / 0.16, 0.0, 1.0) * TAU * 2.0) * 0.10 * out; var go := maxf(food, 0.55 * smoothstep(-0.1, 0.3, drift(k + 50, 0.05))) * busy; out *= go; tap *= go
		turn("picka" + s, Vector3(0.05 * idle + 0.34 * out - 0.10 * (go - out) + 0.15 * riv - 0.30 * fr, m * (0.06 * idle - 0.10 * out + 0.22 * riv), 0)); turn("pickb" + s, Vector3(0.06 * idle + 0.30 * out - 0.35 * (go - out) - 0.35 * fr, 0.06 * m * idle, 0)); turn("pickc" + s, Vector3(-0.05 * idle + 0.18 * out + tap - 0.30 * (go - out) - 0.3 * fr, 0, 0)); turn("picke" + s, Vector3(0.30 * maxf(tap * 10.0, 0.0) * go + 0.20 * riv, 0, 0))
		for i in [1, 2]: turn("palp%d%s" % [i, s], Vector3(0.08 * sin(t * 3.1 + ph + i) * (0.4 + food), 0, 0.05 * m * sin(t * 2.3 + ph)))
		for i in range(1, 6): turn("swim%d%s" % [i, s], Vector3(0.34 * sin(t * TAU / 0.7 - i * 0.7 + j * 0.3) * (0.6 + 0.4 * _walk), 0, 0))
		turn("faninner" + s, Vector3(0.04 * drift(ph + 15, 0.2), m * (0.05 * drift(ph + 16, 0.12) + 0.12 * riv - 0.10 * fr), 0)); turn("fanouter" + s, Vector3(0.04 * drift(ph + 17, 0.2), m * (0.07 * drift(ph + 18, 0.12) + 0.2 * riv - 0.22 * fr), 0))
