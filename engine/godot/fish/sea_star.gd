## Sea star 0.1.0 (Fromia monilis), 12 cm across, on its back: what a pair of harlequin shrimps feeds on. It lies where it is put and lives slowly: its arms curl up and sink again, each in its own time.
## pose(pos, face, up, dt) as every shell animal (fish/shell_animal.gd), but without legs. Made by creatures/shell/star.py from records/fromia_monilis.json.
## arm(i) = the tip of arm 1 .. 5 in the world, where a shrimp eats. ESTIMATE: how slowly it moves (one curl in 20 to 40 s).
class_name SeaStar
extends ShellAnimal

const DIR := "res://assets/creatures/sea_star/"
var seed_ := 1

static func available() -> bool: return ResourceLoader.exists(DIR + "body.glb")
func dress(which := "", n := 1, k := 1.0) -> bool:
	_belly = Vector3(0.034, 0.0, 0.034); _reach_m = 0.066; seed_ = n; size = k; unit = 0.06; _rng.seed = n; t = _rng.randf() * 200.0; var ok := wear(DIR + which)
	if ok: skin.set_shader_parameter("roughness", 0.42); skin.set_shader_parameter("rim", 0.3)
	return ok
func top_speed() -> float: return 0.001
func _init() -> void: slow = 4
func arm(i: int) -> Vector3: return skel.global_transform * (skel.get_bone_global_pose(id["arm%db" % i]) * ((rest["arm%db" % i] - rest["arm%da" % i]) * 1.1))

func _act(_dt: float) -> void:
	for i in range(1, 6):
		var a: Vector3 = rest["arm%db" % i]; var out := Vector3(a.x, 0, a.z).normalized(); var hinge := out.cross(Vector3.UP); var k := seed_ * 3.7 + i * 1.9
		turn("arm%da" % i, hinge * 0.10 * drift(k, 0.028) + Vector3.UP * 0.07 * drift(k + 5, 0.021)); turn("arm%db" % i, hinge * (0.06 + 0.20 * drift(k + 0.12, 0.034)) + Vector3.UP * 0.10 * drift(k + 8, 0.026))
