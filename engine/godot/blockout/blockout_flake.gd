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

func plug_tick(dt: float, services) -> void:
	_t += dt
	if rest_y == -INF:
		services.world.top = global_position.y
		rest_y = services.world.floor_height(global_position.x, global_position.z) + 0.03
	var left := global_position.y - rest_y
	if left <= 0.001: return
	_v = move_toward(_v, 0.22, dt * 0.2)
	var k := clampf(left / 0.4, 0.0, 1.0)
	global_position = Vector3(_from.x + 0.22 * sin(_t * 1.7) * minf(_t, 1.0) * k + global_position.x * 0.0, maxf(rest_y, global_position.y - _v * dt), _from.z + 0.10 * sin(_t * 1.1) * k)
	rotation = Vector3(0.6 * sin(_t * 1.7 + 1.2) * k, _t * 0.4 * k, 0.35 * sin(_t * 1.3) * k)

func sample_target() -> Dictionary:
	return {"id": "sample:%s" % get_instance_id(), "pos": global_position, "verb": "Take the " + what, "range": 2.6, "hold": 1.4}
