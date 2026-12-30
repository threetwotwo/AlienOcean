## Motes 0.3.0 (29 Nov: `water` set = drift from the ported current, LagoonWaterField.current; drift_at stays the fallback)
## Motes 0.2.0 (look thread, 28 Nov 2026): marine snow around the eye under water, PORTED from the Unreal lagoon (ocean_v34
## MOTES_PP_HLSL, v19 walk, v16 shapes; look/marine_snow.gdshader). One full-screen quad drawn after the underwater view; this
## node only moves the cloud: `drift` = where the water has carried it since start, as the Unreal OceanWorld plugin pushed Drift
## (its mean current + MoteSway, the swell's orbit at the eye's depth; Thalassa's particles.js does the same: current + swell).
## The calm lagoon has no current map yet (LagoonWaterField.current is zero), so the mean drift is a stand-in: CURRENT m/s along
## the lagoon wind (SeaSpectrum.LAGOON, 30 deg), about 1% of a 2.5 m/s wind. The swell orbit: LAGOON swell, Tp 12 s
## over 4 m (linear wave theory, the shallow-water orbit: wide and flat). AO_MOTES=0 in the shot tool turns them off.
class_name Motes
extends MeshInstance3D

const CURRENT := 0.025                    # m/s, stand-in mean drift (see above)
const SWELL_HS: float = SeaSpectrum.LAGOON.swell_hs   # m, the lagoon's one swell height
const SWELL_TP := 12.0                    # s (swell_tp)
const SWELL_DEG := 40.0                   # heading (swell_deg)
const WIND_DEG := 30.0                    # (wind_deg)
const DEPTH := LagoonWaterField.SURFACE_Y # m, the lagoon's mean depth (sand at y 0)

@export var density := 20.0               # Unreal MoteDensity (v21)
var water: LagoonWaterField = null        # 0.3.0 (29 Nov): when set, the cloud rides the real current (core/world/lagoon_current.gd)
var stream := Vector3.ZERO                # m/s: a level's own steady current (WorldRoot "stream"), which the specks show; it comes in slow swells, never as one even belt
var _drift := Vector3.ZERO
## the game's clock (core/world/sim_clock.gd), set by GameRoot. The girl and the fish read the water's current at clock.t; the
## cloud ran on its own seconds from its birth, so the same wave passed it at another moment. Null (a tool's bare world): own time
var clock: SimClock = null
var _t := 0.0
var _k := 0.0                             # swell wavenumber, rad/m

func _init(dens := 20.0) -> void:
	name = "Motes"; density = dens
	var qm := QuadMesh.new(); qm.size = Vector2(1, 1)
	mesh = qm
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/marine_snow.gdshader")
	mat.set_shader_parameter("density", density)
	mat.render_priority = 1          # after the underwater view quad (it repaints the whole screen)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0     # the quad is placed in the shader, over the whole screen
	layers = 1 << 3                 # the eye's own layer (the sea floor map's captures skip it)
	if QUADS: _make_quads()
	# the swell's wavenumber from the dispersion relation w^2 = g k tanh(k h) (a few Newton steps)
	var w := TAU / SWELL_TP
	_k = w / sqrt(9.81 * DEPTH)
	for i in 8:
		var th := tanh(_k * DEPTH)
		var f := 9.81 * _k * th - w * w
		var df := 9.81 * (th + _k * DEPTH * (1.0 - th * th))
		_k -= f / df

## 0.4.0 (23 Dec, 60 fps thread): each mote is a small quad of its own (look/marine_snow_quads.gdshader) instead of a search along every pixel's ray; the
## same motes in the same places. AO_MOTES_QUADS=0, or lever "motes_quads": the full-screen walk. This node keeps the walk's material: what is set on it
## (WorldRoot, SnowFar read and write it) is handed on.
static var QUADS := OS.get_environment("AO_MOTES_QUADS") != "0"
const REACH := 2.5                        # m, the shader's reach_m
const CELL := 0.25                        # m, MOTE_C
const HAND_ON := ["density", "size_mm", "focus_m", "snow_k", "fwd_g", "drift", "reach_m", "dry", "near_m"]
var _quads: MultiMeshInstance3D = null

static func quad_cells() -> PackedVector3Array:   # every cell within reach, as steps from the eye's own cell
	var at := PackedVector3Array(); var n := int(ceil(REACH / CELL))
	for x in range(-n, n + 1): for y in range(-n, n + 1): for z in range(-n, n + 1):
		var c := Vector3i(x, y, z); var near := (Vector3(c.abs()) - Vector3.ONE).max(Vector3.ZERO)      # the cell's nearest point, wherever in its own cell the eye is
		if near.length() * CELL <= REACH: at.append(Vector3(c))
	return at

func _make_quads() -> void:
	var at := quad_cells()
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
	_quads = MultiMeshInstance3D.new(); _quads.name = "Quads"; _quads.multimesh = mm; _quads.top_level = true
	SeaFreshEffect.declare_globals(); var m := ShaderMaterial.new(); m.shader = load("res://look/marine_snow_quads.gdshader"); m.render_priority = 1
	_quads.material_override = m; _quads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _quads.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_quads.extra_cull_margin = 16384.0; _quads.layers = layers
	add_child(_quads); set_quads(true)

func set_quads(on: bool) -> void:
	if on and _quads == null: _make_quads(); return
	if _quads: _quads.visible = on
	layers = 0 if on else 1 << 3        # (hidden itself, its quads would be too)

func _hand_on() -> void:
	if _quads == null or not _quads.visible: return
	for k in HAND_ON:
		var v = (material_override as ShaderMaterial).get_shader_parameter(k)
		if v != null: (_quads.material_override as ShaderMaterial).set_shader_parameter(k, v)

func drift_at(t: float, z: float) -> Vector3:
	## the water's displacement at time t for an eye z m under the surface (Godot axes, y up)
	var wd := deg_to_rad(WIND_DEG); var sd := deg_to_rad(SWELL_DEG)
	var mean := Vector3(cos(wd), 0.0, sin(wd)) * CURRENT * t
	var a := 0.5 * SWELL_HS; var w := TAU / SWELL_TP
	var zz := clampf(z, 0.0, DEPTH)
	var sh := sinh(_k * DEPTH)
	var hor := a * cosh(_k * (DEPTH - zz)) / sh
	var ver := a * sinh(_k * (DEPTH - zz)) / sh
	var ph := w * t
	return mean + Vector3(cos(sd), 0.0, sin(sd)) * hor * cos(ph) + Vector3(0.0, ver * sin(ph), 0.0)

func _process(dt: float) -> void:
	if clock != null:   # the time drawn this frame: the tick's plus the part of the next one already shown (no stepping between ticks)
		var now := clock.t + (0.0 if clock.paused else Engine.get_physics_interpolation_fraction() * clock.dt)
		now = maxf(now, _t)   # pausing drops the part-tick: hold, never step back
		dt = minf(now - _t, 0.25); _t = now
	else: _t += dt
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var z := 2.0
	if cam: z = LagoonWaterField.SURFACE_Y - cam.global_position.y
	if water and cam:   # the water's own velocity at the eye (mean drift + the waves' orbits + eddies), integrated
		_drift += (water.current(cam.global_position, _t) + stream * (1.0 + 0.22 * sin(_t * 0.29) + 0.13 * sin(_t * 0.67 + 1.3))) * dt
		(material_override as ShaderMaterial).set_shader_parameter("drift", _drift)
		_hand_on()
		return
	(material_override as ShaderMaterial).set_shader_parameter("drift", drift_at(_t, z))
	_hand_on()
