## Blockout stirred light 0.2.0 (blockout kit, ecosystem thread, 22 Dec 2026): in the dark the water glows for a moment where something moves through
## it (plankton; real, research/bioluminescence report No. 21). Whoever moves fast draws a line of light, whoever hangs still is dark: a fish on its
## way out of a cave, and she as well. Give it each mover every tick with stir(); it only writes a flash when one is made, the shader fades it.
## Our guesses: STRENGTH (what a fish's wake gives in all, the single flash is brighter), how many flashes a metre.
extends MultiMeshInstance3D

const MOST := 2400
const STRENGTH := 9.0                # cd/m2
const FADE := 0.30                   # s
const FROM_V := 0.25                 # m/s: slower water does not set them off (0.24 Pa of shear)
const SMALL := 0.07                  # m, half-width
const PER_M := 14.0                  # flashes along one metre of way at full strength
var now := 0.0
var _k := 0
var _rng := RandomNumberGenerator.new()
var made := 0

func _init() -> void:
	name = "StirredLight"; top_level = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _rng.seed = 9
	var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 10; s.rings = 5
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true; multimesh.mesh = s; multimesh.instance_count = MOST
	for i in MOST: multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-3), Vector3(0, -900, 0))); multimesh.set_instance_custom_data(i, Color(-99, 0, 0.1, 0))
	var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_stir.gdshader"); m.render_priority = 2; material_override = m
	custom_aabb = AABB(Vector3(-500, -200, -500), Vector3(1000, 400, 1000))

func tick(dt: float) -> void: now += dt; (material_override as ShaderMaterial).set_shader_parameter("now", now)

## Something of half-width r passes p at v for dt. What is smaller than SMALL sets off smaller and fainter flashes, or a fish of ten centimetres carries lamps.
func stir(p: Vector3, v: Vector3, r: float, dt: float) -> void:
	var sp := v.length()
	if sp < FROM_V: return
	var k := clampf((sp - FROM_V) / 1.0, 0.0, 1.6)
	if _rng.randf() > sp * dt * PER_M * (0.4 + k): return
	var few := minf(1.0, r / SMALL); var side := Vector3(_rng.randfn(), _rng.randfn(), _rng.randfn()).normalized() * r * _rng.randf_range(0.5, 1.1)
	multimesh.set_instance_transform(_k, Transform3D(Basis.from_scale(Vector3.ONE * _rng.randf_range(0.02, 0.045) * few), p + side - v / sp * r * _rng.randf_range(0.0, 2.0)))
	multimesh.set_instance_custom_data(_k, Color(now, STRENGTH * few * (0.35 + k) * _rng.randf_range(0.4, 1.6), FADE * _rng.randf_range(0.7, 1.8), _rng.randf()))
	_k = (_k + 1) % MOST; made += 1
