class_name SnowFar
extends MultiMeshInstance3D
## Far marine snow 0.1.0 (look thread, v8 brief 13 Dec: "marine snow in two particle layers"). Motes (look/marine_snow.gdshader)
## is the near layer: lens-lit flecks within 2.5 m. This is the second layer: COUNT fine specks in a BOX m cube that wraps round the
## eye (look/snow_far.gdshader places each one in the vertex shader, so the cube never ends), drifting with the near layer's drift,
## lit as the water's own glow toward the eye, fading in past 2.5 m and out into the haze. One draw. AO_SNOW_FAR=1 on,
## AO_SNOW_FAR_K brightness (1), AO_SNOW_FAR_N count (12000: ~7 per m3; the lagoon is 2.4 m deep, so most of the cube is out of the water).

const BOX := 12.0
var motes: Node = null   # the near layer (its shader's drift is shared)

func _ready() -> void:
	var n := int(OS.get_environment("AO_SNOW_FAR_N")) if OS.get_environment("AO_SNOW_FAR_N") != "" else 12000
	var k := float(OS.get_environment("AO_SNOW_FAR_K")) if OS.get_environment("AO_SNOW_FAR_K") != "" else 1.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = n
	var rng := RandomNumberGenerator.new(); rng.seed = 7311
	for i in n:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf(), rng.randf(), rng.randf()) * BOX))
		# x size mm, y brightness, z phase, w sink speed m/s
		mm.set_instance_custom_data(i, Color(rng.randf_range(3.0, 7.0), rng.randf_range(0.4, 1.0), rng.randf() * TAU, rng.randf_range(0.002, 0.008)))
	multimesh = mm
	SeaFreshEffect.declare_globals(); var m := ShaderMaterial.new(); m.shader = load("res://look/snow_far.gdshader")
	m.set_shader_parameter("box", BOX); m.set_shader_parameter("snow_k", k)
	m.render_priority = 2
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0
	layers = 1 << 3
	top_level = true

func shine(k: float) -> void:   # how bright, 1 = as first set
	if material_override and OS.get_environment("AO_SNOW_FAR_K") == "": (material_override as ShaderMaterial).set_shader_parameter("snow_k", k)

func _process(_dt: float) -> void:
	global_transform = Transform3D.IDENTITY
	if motes and motes.material_override:
		(material_override as ShaderMaterial).set_shader_parameter("drift", motes.material_override.get_shader_parameter("drift"))
