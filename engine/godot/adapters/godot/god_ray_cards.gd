class_name GodRayCards
extends MultiMeshInstance3D
## God-ray cards 0.2.0 (look thread, Gary 5 Dec: god rays as cards for quality and speed; 6 Dec: make them from the real-time
## shafts). One card per CELL_M cell round the eye, the full grid (0.1.0 kept a hashed 45%), world-stable so shafts stay put as she
## swims; each card stands for the slab of water CELL_M thick round it and is 2 cells wide, so neighbours' tents sum to one. The
## shader (look/god_ray_cards.gdshader) turns each to face the eye and reads the same light net as the marched shafts. WorldRoot adds this when GOD_CARDS is on and switches the marched shafts off.

const CELL_M := 6.0
const RADIUS_M := 42.0
var water_y := 0.0
var sun_w := Vector3.UP     # the refracted sun, toward it (WorldRoot._push_water)

func _ready() -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	mm.mesh = q
	var n := int(ceil(2.0 * RADIUS_M / CELL_M)) + 1
	mm.instance_count = n * n
	mm.visible_instance_count = 0
	multimesh = mm
	var m := ShaderMaterial.new(); m.shader = load("res://look/god_ray_cards.gdshader")
	m.set_shader_parameter("card_k", WorldRoot.GOD_CARD_K)
	m.render_priority = 2          # after the underwater view (0) and the sea's underside (1)
	material_override = m
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0
	layers = 1 << 3                # the eye's own layer: the sea floor map's captures skip it
	top_level = true

static func _h(x: int, z: int, k: int) -> float:
	var v := sin(float(x) * 127.1 + float(z) * 311.7 + float(k) * 74.7) * 43758.5453
	return v - floor(v)

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or multimesh == null: return
	global_transform = Transform3D.IDENTITY
	var e := cam.global_position
	if e.y >= water_y:
		multimesh.visible_instance_count = 0; return
	var depth := water_y - e.y
	var length_m := clampf(depth + 60.0, 12.0, 140.0)   # down past the march's reach below her (3.5 / a: 52 m in open water), so the shafts below converge as the march's do
	# the cards hang from the surface along the beam: centre the grid on where the eye's own beam came through the surface
	var su := sun_w.normalized() if sun_w.y > 0.05 else Vector3.UP
	var c0 := e + su * (depth / su.y)
	var cx := int(floor(c0.x / CELL_M)); var cz := int(floor(c0.z / CELL_M))
	var r := int(ceil(RADIUS_M / CELL_M))
	var i := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var gx := cx + dx; var gz := cz + dz
			var p := Vector3((float(gx) + 0.5) * CELL_M, water_y, (float(gz) + 0.5) * CELL_M)
			if Vector2(p.x - c0.x, p.z - c0.z).length() > RADIUS_M: continue
			multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
			multimesh.set_instance_custom_data(i, Color(2.0 * CELL_M, length_m, CELL_M, 1.0))
			i += 1
	multimesh.visible_instance_count = i
