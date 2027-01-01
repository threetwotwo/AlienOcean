class_name SnowFar
extends MultiMeshInstance3D
## The motes beyond the near ones, 0.2.0 (2 Jan 2027, thread "Make the water's motes 10/10"; 0.1.0 look thread, 13 Dec 2026): COUNT dots in a BOX m cube that wraps round the eye, so it never ends
## (look/snow_far.gdshader places each in the vertex shader). Same water, same light as the near layer (adapters/godot/motes.gd), whose numbers it takes over every frame. One draw.

const BOX := 12.0
const COUNT := 12000      # 7 to a cubic metre; a mood shows a share of them
const HAND_ON := ["drift", "churn", "roll_s", "sink_s", "streak", "glint", "tint", "dry"]
var motes: Motes = null

func _init() -> void:
	name = "SnowFar"
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = COUNT
	var rng := RandomNumberGenerator.new(); rng.seed = 7311
	for i in COUNT:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf()) * BOX))
		# x size mm (many small, few large), y brightness, z there or not (share), w sink speed m/s
		mm.set_instance_custom_data(i, Color(1.6 / sqrt(1.0 - 0.9 * rng.randf()), 0.16 + 0.84 * pow(rng.randf(), 2.0), rng.randf(), rng.randf_range(0.0003, 0.0016)))
	multimesh = mm
	SeaFreshEffect.declare_globals(); var m := ShaderMaterial.new(); m.shader = load("res://look/snow_far.gdshader")
	m.set_shader_parameter("box", BOX); m.render_priority = 2; material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0; layers = 1 << 3; top_level = true
	process_priority = 1      # after the near ones have moved

func _process(_dt: float) -> void:
	if motes == null: return
	var from := motes.material_override as ShaderMaterial; var to := material_override as ShaderMaterial
	for k in HAND_ON:
		var v = from.get_shader_parameter(k)
		if v != null: to.set_shader_parameter(k, v)
