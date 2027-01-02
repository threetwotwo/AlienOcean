## Anemone shrimp 0.1.0 (Thor amboinensis), about 9 cm here from brow to tail tip, as large as the other shrimps (a living one: 2): amber, with round pearl shields; lives in small groups at the foot of an anemone, tail carried high over its back, and waves it from side to side all the time.
## Made by creatures/shell/shrimp.py from records/thor_amboinensis.json. What it shows for each reason (fish/shell_animal.gd feel):
##   her: eyes and feelers turn to you, the tail waves faster; food: the small claws pick by turns; rival: tail higher, rises on its legs; fright: it ducks, tail folded over its head.
## ESTIMATES, no measurement found: how fast it waves (1.1 s) and how far. In the game it lives by its own record (fish/shell_ways.json); _act here is only what it does with AO_SHELL_WAYS=0.
class_name AnemoneShrimp
extends ShellAnimal

const DIR := "res://assets/creatures/anemone_shrimp/"
var seed_ := 1
var _look := Vector3(0, 0, -1)
var _tick := 0
var _b := {}                            # its bones by number, a list for every row of them: a name put together anew each tick cost as much as the turn itself

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool:
	_belly = Vector3(0.008, 0.0, 0.018); seed_ = n; size = k; unit = 0.0185; gait.reach = 0.25; _rng.seed = n; t = _rng.randf() * 50.0
	if not wear(DIR + which): return false
	_b = {a = range(1, 7).map(func(n_): return id["a%d" % n_])}
	for s: String in ["_l", "_r"]:
		_b[s] = {eye = id["eye" + s], feeler = id["feeler" + s], flap = id["flap" + s], horn = id["horn" + s], scale = id["scale" + s], whipa = range(1, 6).map(func(n_): return id["whipa%d%s" % [n_, s]]), whipd = range(1, 7).map(func(n_): return id["whipd%d%s" % [n_, s]]), palp = [id["palp1" + s], id["palp2" + s]], swim = range(1, 6).map(func(n_): return id["swim%d%s" % [n_, s]])}
		for q: String in ["jaw", "claw", "pick"]: _b[s][q] = [id[q + "a" + s], id[q + "b" + s], id[q + "c" + s]]
	skin.set_shader_parameter("clearness", 0.22); hair.set_shader_parameter("window_k", 0.35); return true      # (amber is no window: thin amber took on the water's pale blue)
func claws() -> PackedVector3Array: return PackedVector3Array([where("clawd_l"), where("clawd_r"), where("pickd_l"), where("pickd_r")])

func _act(dt: float) -> void:
	var k := float(seed_) * 3.7; var her: float = mood.her; var riv: float = mood.rival; var food: float = mood.food; var fr: float = mood.fright; var busy := 1.0 - 0.8 * fr
	var goal := Vector3(0.3 * drift(k + 1, 0.06), 0.1, -1).normalized()
	if reason != "calm" and toward != Vector3.ZERO: goal = (global_transform.affine_inverse() * toward - rest["eye_l"]).normalized()
	_look = _look.lerp(goal, 1.0 - exp(-dt * 5.0)).normalized(); var yaw := clampf(atan2(-_look.x, -_look.z), -1.0, 1.0); var pit := clampf(asin(clampf(_look.y, -1, 1)), -0.6, 0.6)
	_tick += 1
	# the dance: the tail swings over, the body leans the other way, a small bob at each end
	var w := t * TAU / (1.1 - 0.25 * her) + k; var much := (0.35 + 0.65 * smoothstep(-0.3, 0.3, drift(k + 30, 0.07))) * busy * (1.0 - 0.5 * _walk); var sw := sin(w); var bob := cos(w * 2.0)
	_spin(id.thorax, Vector3(0.05 * riv - 0.10 * fr + 0.03 * sin(w * 2.0) * much, 0.05 * sw * much + 0.12 * yaw * her, -0.05 * sw * much)); skel.set_bone_pose_position(id.thorax, rest.thorax - rest.root + Vector3(0.02 * sw * much, 0.015 * bob * much - 0.12 * fr + 0.03 * riv, 0) * unit)
	for i in 6: _spin(_b.a[i], Vector3((0.05 * riv + 0.10 * fr + 0.012 * sin(w * 2.0 - i * 0.5 - 0.5) * much) * (1.0 if i > 0 else 0.4), 0, (0.065 + 0.02 * i) * sin(w - i * 0.45 - 0.45) * much))
	_spin(id.tail, Vector3(0.05 * drift(k + 9, 0.2) + 0.2 * fr, 0, 0.16 * sin(w - 3.2) * much))
	for j in 2:
		var b: Dictionary = _b["_l" if j == 0 else "_r"]; var m := 1.0 if j == 0 else -1.0; var ph := k + (0.0 if j == 0 else 2.2)
		_spin(b.eye, Vector3(0.10 * drift(ph + 3, 0.15) + 0.35 * pit, 0.12 * drift(ph + 4, 0.11) + 0.35 * yaw, 0.08 * m * drift(ph + 5, 0.07)))
		var part := (_tick + j) % 4      # its small parts live by turns, every fourth tick, one side and then the other: they drift so slowly that no step is a pixel, and it costs half
		if part == 1: _feelers(b, m, ph, yaw, her)
		elif part == 3: _small(b, m, ph, food, busy, j)
func _spin(bone: int, w: Vector3) -> void:
	var a := w.length(); skel.set_bone_pose_rotation(bone, Quaternion(w / a, a) if a > 1e-5 else Quaternion.IDENTITY)
func _feelers(b: Dictionary, m: float, ph: float, yaw: float, her: float) -> void:
	_spin(b.feeler, Vector3(0.10 * drift(ph + 6, 0.3) + 0.10 * her, 0.15 * yaw * her, 0.06 * m * drift(ph + 7, 0.25))); _spin(b.flap, Vector3(0.18 * drift(ph + 8, 0.6), 0, 0.10 * m * drift(ph + 9, 0.5)))
	# a slow wave runs out along each feeler; sideways it is the same wave, half a wander later
	var q0 := ph * 1.7; var wa := 0.0; var wd := drift(q0 + 7.0, 0.144)
	for h in 5: var v := 0.07 * drift(q0 - h * 0.10, 0.30); _spin(b.whipa[h], Vector3(v, 0.8 * wa + 0.02, 0)); wa = v
	for h in 6: var v := 0.07 * drift(q0 - h * 0.10, 0.18); _spin(b.whipd[h], Vector3(v, 0.07 * wd - 0.5 * v, 0))
	_spin(b.horn, Vector3(0.05 * drift(ph + 18, 0.13), 0.06 * m * drift(ph + 19, 0.11), 0)); _spin(b.scale, Vector3(0.05 * drift(ph + 10, 0.13), 0, 0.04 * m * drift(ph + 11, 0.1)))
func _small(b: Dictionary, m: float, ph: float, food: float, busy: float, j: int) -> void:
	var idle := sin(t * TAU / 3.0 + ph) * busy; var pk := maxf(sin(t * TAU / 0.8 + ph * 1.4), 0.0) * maxf(food, 0.25 * smoothstep(0.2, 0.6, drift(ph + 40, 0.06)))
	for q: Array in [[b.jaw, 0.5], [b.claw, 1.0], [b.pick, 0.8]]: _spin(q[0][0], Vector3(0.05 * idle + 0.18 * pk * q[1], 0.04 * m * idle, 0)); _spin(q[0][1], Vector3(0.05 * idle + 0.25 * pk * q[1], 0, 0)); _spin(q[0][2], Vector3(-0.08 * idle - 0.3 * pk * q[1], 0, 0))
	for i in 2: _spin(b.palp[i], Vector3(0.08 * sin(t * 3.1 + ph + i + 1) * (0.4 + food), 0, 0.05 * m * sin(t * 2.3 + ph)))
	for i in 5: _spin(b.swim[i], Vector3(0.20 * sin(t * TAU / 0.9 - i * 0.7 - 0.7 + j * 0.3) * (0.3 + 0.7 * _walk), 0, 0))
