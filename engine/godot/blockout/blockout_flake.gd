## Blockout flake 0.1.0 (blockout kit, 22 Dec 2026): something an animal leaves behind that she may take without harm (a flake of
## a turtle's shell, DESIGN.md "sampling does no harm"). It sinks, rocking, onto whatever is under it, and lies there. Group
## "sample_items": sample_target() for the prompt.
extends Node3D

var species := "turtle"
var label := "Green turtle"
var what := "shell flake"
var rest_y := -INF
var _t := 0.0
var _v := 0.0
var _from := Vector3.ZERO

func _ready() -> void:
	name = "Flake"; add_to_group("sample_items"); SeaFloorMap.mark_mover(self)
	var mi := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.09; cm.bottom_radius = 0.07; cm.height = 0.018; cm.radial_segments = 7; mi.mesh = cm
	var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader"); mat.set_shader_parameter("base", Color(0.95, 0.94, 0.90)); mi.material_override = mat
	add_child(mi); _from = position
	if what.begins_with("crumb"): _crumb(mi, cm)

## A crumb of sponge: a small warm lump, and the dust that broke loose with it sinks after it, so that it is seen to fall. STAND-IN.
func _crumb(mi: MeshInstance3D, _cm: Mesh) -> void:
	var s := SphereMesh.new(); s.radius = 0.055; s.height = 0.08; s.radial_segments = 9; s.rings = 5; mi.mesh = s
	var m := StandardMaterial3D.new(); m.albedo_color = Color(1.0, 0.62, 0.16); m.roughness = 0.9; m.emission_enabled = true; m.emission = Color(0.55, 0.26, 0.03); mi.material_override = m
	var d := CPUParticles3D.new(); d.amount = 46; d.lifetime = 2.6; d.local_coords = false; d.explosiveness = 0.25; d.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; d.emission_sphere_radius = 0.05; d.direction = Vector3.DOWN; d.spread = 70.0
	d.initial_velocity_min = 0.02; d.initial_velocity_max = 0.12; d.gravity = Vector3(0, -0.03, 0); d.damping_min = 0.02; d.damping_max = 0.05; d.scale_amount_min = 0.5; d.scale_amount_max = 1.3
	var g := SphereMesh.new(); g.radius = 0.007; g.height = 0.014; g.radial_segments = 5; g.rings = 3; var gm := m.duplicate() as StandardMaterial3D; gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; gm.emission_enabled = false; g.material = gm; d.mesh = g
	var c := Curve.new(); c.add_point(Vector2(0, 1)); c.add_point(Vector2(0.6, 0.8)); c.add_point(Vector2(1, 0)); d.scale_amount_curve = c; d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(d); _dust = d
var _dust: CPUParticles3D = null

func plug_tick(dt: float, services) -> void:
	_t += dt
	if rest_y == -INF:
		services.world.top = global_position.y
		rest_y = services.world.floor_height(global_position.x, global_position.z) + 0.03
	var left := global_position.y - rest_y
	if left <= 0.001:
		if _dust != null: _dust.emitting = false
		return
	_v = move_toward(_v, 0.22 if _dust == null else 0.065, dt * 0.2)      # (sponge hardly weighs anything in water: it hangs before her long enough to be taken, 2 Jan)
	var k := clampf(left / 0.4, 0.0, 1.0)
	global_position = Vector3(_from.x + 0.22 * sin(_t * 1.7) * minf(_t, 1.0) * k + global_position.x * 0.0, maxf(rest_y, global_position.y - _v * dt), _from.z + 0.10 * sin(_t * 1.1) * k)
	rotation = Vector3(0.6 * sin(_t * 1.7 + 1.2) * k, _t * 0.4 * k, 0.35 * sin(_t * 1.3) * k)

func sample_target() -> Dictionary:
	return {"id": "sample:%s" % get_instance_id(), "pos": global_position, "verb": "Take the " + what, "range": 2.6, "hold": 1.4}
