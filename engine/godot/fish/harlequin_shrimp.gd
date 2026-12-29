## Harlequin shrimp 0.2.0 (Hymenocera picta), about 9 cm here from claw to tail. Lives in pairs, eats sea stars, holds two painted claws before it like shields and rocks them slowly.
## Its feelers' flaps flick all the time: it smells with them. What it shows for each reason (fish/shell_animal.gd feel):
##   her: turns eyes and flaps to you, claws half up; rival: claws high and wide; food: the small claws pick, one after the other; fright: claws shut before the face, tail tucked.
## Made by creatures/shell/shrimp.py from records/hymenocera_picta.json (purple variety).
## ESTIMATES, no measurement found: how fast it rocks (2.6 s) and how often it flicks.
class_name HarlequinShrimp
extends ShellAnimal

const DIR := "res://assets/creatures/harlequin_shrimp/"
var seed_ := 1
var _flick := [0.0, 0.0]
var _next := [0.4, 0.9]
var _look := Vector3(0, 0, -1)
var _ready_ := false

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool: _belly = Vector3(0.022, 0.0, 0.036); seed_ = n; size = k; unit = 0.027; _rng.seed = n; t = _rng.randf() * 50.0; _ready_ = wear(DIR + which); return _ready_
func claws() -> PackedVector3Array: return PackedVector3Array([where("clawd_l"), where("clawd_r"), where("pickd_l"), where("pickd_r")])

func _act(dt: float) -> void:
	var k := float(seed_) * 3.7; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.8 * fr
	# where it looks, in its own frame
	var goal := Vector3(0.25 * drift(k + 1, 0.05), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - rest["eye_l"]).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 5.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.6, 0.6)
	# it leans and rocks on its feet
	var rock := sin(t * TAU / 2.6 + k); var slow := sin(t * TAU / 5.2 + k * 0.7)
	turn("thorax", Vector3(0.035 * rock * busy + 0.10 * riv - 0.12 * fr + 0.10 * food, 0.05 * slow * busy + 0.12 * yaw * her, 0.04 * sin(t * TAU / 2.6 + k + 1.3) * busy)); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0, (0.03 * slow * busy - 0.22 * fr + 0.02 * sin(t * 21.0) * _walk) * unit, 0.0))
	for i in range(1, 7): turn("a%d" % i, Vector3((0.012 * sin(t * TAU / 2.6 + k - i * 0.35) - 0.02 * riv + 0.13 * fr) * (1.0 if i > 1 else 0.4), 0.012 * drift(k + i, 0.12), 0))
	turn("tail", Vector3(0.06 * drift(k + 9, 0.2) + 0.3 * fr, 0, 0))
	for j in 2:
		var s := "_l" if j == 0 else "_r"; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.2)      # the two sides never move as one. m = +1 on its left (-x)
		turn("eye" + s, Vector3(0.10 * drift(ph + 3, 0.15) + 0.35 * pit, 0.12 * drift(ph + 4, 0.11) + 0.35 * yaw, 0.08 * m * drift(ph + 5, 0.07) + 0.25 * m * fr))
		_next[j] -= dt
		if _next[j] <= 0.0: _next[j] = _rng.randf_range(0.18, 0.9) if _rng.randf() < 0.7 else _rng.randf_range(1.0, 2.6); _flick[j] = 1.0
		_flick[j] = maxf(_flick[j] - dt / 0.16, 0.0); var fl := sin(PI * _flick[j]) * busy
		turn("feeler" + s, Vector3(0.10 * drift(ph + 6, 0.21) - 0.18 * her + 0.35 * fr, 0.25 * yaw * maxf(her, food), 0.12 * m * drift(ph + 7, 0.17)))
		turn("flap" + s, Vector3(-0.55 * fl + 0.10 * drift(ph + 8, 0.35), 0.2 * fl * m, 0.22 * m * drift(ph + 9, 0.27)))
		turn("scale" + s, Vector3(0.05 * drift(ph + 10, 0.13) + 0.25 * fr, 0, 0.05 * m * drift(ph + 11, 0.1)))
		for h in range(1, 7): turn("whipd%d%s" % [h, s], 0.55 * Vector3(0.10 * drift(ph + 12 - h * 0.12, 0.16), 0.12 * m * drift(ph + 13 - h * 0.12, 0.13), 0.10 * m * drift(ph + 14 - h * 0.1, 0.19) - 0.2 * m * riv))
		# the great claws: slow rocking, never both alike
		var w := sin(t * TAU / 2.6 + ph) * busy; var lift := 0.10 * w + 0.30 * her * 0.6 + 0.60 * riv - 0.10 * fr; var wide := 0.07 * sin(t * TAU / 5.2 + ph) * busy + 0.30 * riv - 0.16 * fr
		turn("clawa" + s, Vector3(lift * 0.7, m * wide * 0.5, 0)); turn("clawb" + s, Vector3(lift * 0.3, m * wide * 0.5, 0)); turn("clawc" + s, Vector3(0.08 * w + 0.35 * riv, 0.05 * m * w, -0.06 * m * w)); turn("clawd" + s, Vector3(-0.18 * maxf(sin(t * 0.9 + ph), 0.0) * busy - 0.35 * riv, 0, 0))
		# the small ones pick
		var pk := maxf(sin(t * TAU / 1.1 + ph * 1.4), 0.0) * food; var idle := sin(t * TAU / 3.4 + ph) * busy
		turn("picka" + s, Vector3(0.10 * idle - 0.45 * pk - 0.15 * food, 0.06 * m * idle, 0)); turn("pickb" + s, Vector3(0.08 * idle - 0.35 * pk + 0.3 * fr, 0.10 * m * sin(t * 1.3 + ph), 0)); turn("pickc" + s, Vector3(-0.12 * idle - 0.40 * pk, 0.08 * m * idle, 0)); turn("pickd" + s, Vector3(0.22 * maxf(idle, 0.0) + 0.5 * pk, 0, 0))
		if id.has("jawa" + s): turn("jawa" + s, Vector3(0.10 * sin(t * 3.1 + ph + 2.0) * (0.3 + food), 0, 0.08 * m * sin(t * 2.3 + ph))); turn("jawb" + s, Vector3(0.14 * sin(t * 3.1 + ph + 1.2) * (0.3 + food), 0, 0)); turn("jawc" + s, Vector3(0.18 * sin(t * 3.1 + ph + 0.4) * (0.3 + food), 0, 0))      # its outer mouth leaves, where they have knees
		for i in [1, 2]: if id.has("palp%d%s" % [i, s]): turn("palp%d%s" % [i, s], Vector3(0.10 * sin(t * 3.1 + ph + i) * (0.3 + food), 0, 0.08 * m * sin(t * 2.3 + ph)))
		for i in range(1, 5): turn("swim%d%s" % [i, s], Vector3(0.10 * sin(t * TAU / 1.6 - i * 0.8 + j * 0.3), 0, 0))
		turn("faninner" + s, Vector3(0.05 * drift(ph + 15, 0.2), 0, m * (0.05 * drift(ph + 16, 0.12) + 0.12 * riv))); turn("fanouter" + s, Vector3(0.05 * drift(ph + 17, 0.2), 0, m * (0.07 * drift(ph + 18, 0.12) + 0.2 * riv)))
