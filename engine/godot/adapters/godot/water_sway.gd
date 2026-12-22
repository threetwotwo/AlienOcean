## Water sway 0.1.0 (lagoon surfaces thread, 22 Dec 2026): writes the water's own current into every material whose plants answer it, once a
## drawn frame. A material that includes look/water_sway.gdshaderinc joins with WaterSway.join(material, tau) and is written while the
## node lives; the maths is core/world/plant_sway.gd (PlantSway), so grass, sea fans and the swimmer feel the same wave at the same moment.
## GameRoot owns the one node and gives it the flow and the game clock. Without the node nothing sways (sway_tau stays 0).
class_name WaterSway
extends Node

static var _mats := {}              # ShaderMaterial -> tau (s: how slowly that plant comes back to rest)
var flow: LagoonCurrent
var time_fn := Callable()           # Callable() -> float: game time at this drawn frame
var _sway: PlantSway = null

static func join(m: ShaderMaterial, tau: float) -> void:
	_mats[m] = tau

func _exit_tree() -> void:
	for m in _mats: (m as ShaderMaterial).set_shader_parameter("sway_tau", 0.0)
	_mats.clear()

func _process(_dt: float) -> void:
	if flow == null or not time_fn.is_valid() or _mats.is_empty(): return
	if _sway == null: _sway = PlantSway.new(flow)
	var u := _sway.uniforms(time_fn.call())
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("sway_tau", _mats[m])
		m.set_shader_parameter("sway_k", u[0]); m.set_shader_parameter("sway_u", u[1]); m.set_shader_parameter("sway_mean", u[2])
