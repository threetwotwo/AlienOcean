## Kelp torn 0.1.0 (thread "Grow a forest of kelp", 2 Jan 2027; Gary's thumbs up of 30 Dec on "the gap closes behind her"): what stays adrift where she pushed through a wall of kelp: torn bits of leaf, about 20 s.
## Who looks back soon still sees where she came from; who waits has lost it. The gap itself needs no help: leaves come back through the water slowly by themselves (tests/test_kelp_gap.gd: a quarter full 2 s
## after she is out, nine tenths after 8 s; unseen bodies that held it open were tried and changed nothing).
class_name KelpTorn
extends RefCounted
const STEP := 0.40        # m of her way between two places where leaves tear
const BITS := 24
const BIT_S := 20.0
var bits := []            # [place, way m/s, axis, turns rad/s, since when, size]
var mm: MultiMesh; var node: MultiMeshInstance3D
var _last := Vector3.INF; var rng := RandomNumberGenerator.new(); var _n := 0

func _init() -> void: rng.seed = 7
## once a tick: where she is, how deep in a wall 0..1. True: here a leaf tears and some air goes
func tick(at: Vector3, within: float) -> bool:
	if within < 0.05: _last = Vector3.INF; return false
	if _last == Vector3.INF or _last.distance_to(at) > 2.0: _last = at; return false
	if _last.distance_to(at) < STEP: return false
	_last = at; return true
## a bit of leaf torn off beside her
func tear(at: Vector3, v: Vector3, t: float, count: int) -> void:
	for i in count:
		var b := [at + Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.8), rng.randf_range(-1, 1)) * 0.30, v * 0.35 + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.05, Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized(), rng.randf_range(0.25, 0.9), t, rng.randf_range(0.08, 0.17)]
		if bits.size() < BITS: bits.append(b)
		else: bits[_n % BITS] = b
		_n += 1
## where a bit is: it loses her push in a second or so, then goes with the water, sinking a little
static func bit_at(b: Array, age: float, water: Vector3) -> Transform3D:
	var p: Vector3 = b[0] + b[1] * (1.0 - exp(-age / 0.9)) * 0.9 + water * maxf(age - 0.9 * (1.0 - exp(-age / 0.9)), 0.0) + Vector3(sin(age * 0.9 + b[3] * 40.0), 0.0, cos(age * 0.7 + b[3] * 60.0)) * 0.05 * minf(age, 1.0) - Vector3.UP * 0.018 * age
	var s: float = b[5] * smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(BIT_S * 0.75, BIT_S, age)); return Transform3D(Basis(b[2], b[3] * 40.0 + 1.6 * (1.0 - exp(-age)) + b[3] * age * 0.6).scaled(Vector3.ONE * maxf(s, 1e-4)), p)
func draw(parent: Node3D, t: float, water: Vector3) -> void:
	if bits.is_empty(): return
	if mm == null:
		mm = MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = scrap(); mm.instance_count = BITS; mm.visible_instance_count = 0; node = MultiMeshInstance3D.new(); node.multimesh = mm; node.top_level = true; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; node.custom_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 120, 400))
		var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.17, 0.15, 0.04)); m.set_shader_parameter("roughness_base", 0.5); node.material_override = m; parent.add_child(node)
	var live := 0
	for b: Array in bits:
		var age: float = t - b[4]; if age < 0.0 or age >= BIT_S: continue
		mm.set_instance_transform(live, bit_at(b, age, water)); live += 1
	mm.visible_instance_count = live
	if live == 0: bits.clear()
## a torn piece of blade, 1 m long here: one end still a leaf's, the other ragged; curled
static func scrap() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var wide := [0.10, 0.19, 0.24, 0.25, 0.20, 0.23, 0.07]; var v := 0
	for side: float in [1.0]:      # (its shader shows both sides)
		for j in 7:
			var x := j / 6.0; var bow := 0.22 * sin(x * 3.0); var n := Vector3(-0.66 * cos(x * 3.0), 1, 0).normalized()
			for k in 3:
				var u := k - 1.0; var tone := 0.75 + 0.25 * absf(u); st.set_normal((n + Vector3(0, 0, -0.5 * u)).normalized() * side); st.set_color(Color(tone, tone, tone)); st.set_uv(Vector2(x, k * 0.5))
				st.add_vertex(Vector3(x - 0.5 + 0.05 * u * sin(j * 2.4), bow + 0.07 * u * u + 0.03 * u * sin(j * 1.9), u * wide[j] * (1.0 + 0.25 * sin(j * 2.1 + u))))
			if j > 0:
				for k in 2: for e in ([0, 1, 3, 3, 1, 4] if side > 0 else [0, 3, 1, 3, 4, 1]): st.add_index(v - 3 + k + e)
			v += 3
	return st.commit()
