## Motes 0.5.0 (2 Jan 2027, thread "Make the water's motes 10/10"): what drifts in the water round her, in every mood and place. Near ones (look/marine_snow_quads.gdshader) are small quads in cells of 25 cm,
## farther ones (adapters/godot/snow_far.gd) dots in a box round the eye; both are lit, carried and rolled alike (look/mote_light.gdshaderinc). This node moves them: `drift` = where the water has carried the
## cloud since the start (the real current at the eye, core/world/lagoon_current.gd; without a water field the fallback drift_at), the seconds of their rolling and sinking, and the line a speck draws when she
## hurries past it. How many, how bright, how large, how wild: WorldRoot._set_motes, the place ("motes..." in its light file) x the mood ("motes" in moods.json).
## History: 0.1 billboards; 0.2 (28 Nov 2026) ported from the Unreal lagoon (ocean_v34 MOTES_PP_HLSL); 0.3 the real current; 0.4 quads instead of a walk along every pixel's ray.
class_name Motes
extends MultiMeshInstance3D

const CURRENT := 0.025                    # m/s, stand-in mean drift (drift_at)
const SWELL_HS: float = SeaSpectrum.LAGOON.swell_hs   # m, the lagoon's one swell height
const SWELL_TP := 12.0                    # s (swell_tp)
const SWELL_DEG := 40.0                   # heading (swell_deg)
const WIND_DEG := 30.0                    # (wind_deg)
const DEPTH := LagoonWaterField.SURFACE_Y # m, the lagoon's mean depth (sand at y 0)
const REACH := 2.5                        # m, the shader's reach_m
const CELL := 0.25                        # m, MOTE_C
const SHUTTER := 1.0 / 90.0               # s: how long a picture is open. Art: a speck passed at an easy swim stays a dot, at full speed it is a short line
const STREAK_MAX := 0.10                  # m
const LEAP := 25.0                        # m/s: faster than this the eye was put there

@export var density := 20.0               # to a cubic metre
var water: LagoonWaterField = null        # when set, the cloud rides the real current
var stream := Vector3.ZERO                # m/s: a level's own steady current (WorldRoot "stream"), which the specks show; it comes in slow swells, never as one even belt
var churn := 1.0                          # how wildly the water rolls them (1 = a calm day)
var sink := 1.0                           # how fast they sink (1 = as such things do; after a storm the sand comes down)
var _drift := Vector3.ZERO
## the game's clock (core/world/sim_clock.gd), set by GameRoot. The girl and the fish read the water's current at clock.t; the
## cloud ran on its own seconds from its birth, so the same wave passed it at another moment. Null (a tool's bare world): own time
var clock: SimClock = null
var _t := 0.0
var _k := 0.0                             # swell wavenumber, rad/m
var _roll := 0.0; var _sunk := 0.0        # s
var _was := Vector3.INF; var _past := Vector3.ZERO      # where the eye was; how fast the water goes past it, m/s, smoothed

func _init(dens := 20.0) -> void:
	name = "Motes"; density = dens
	var at := quad_cells(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
	var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mm.instance_count = at.size()
	for i in at.size(): mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, at[i]))
	multimesh = mm; top_level = true
	SeaFreshEffect.declare_globals(); var mat := ShaderMaterial.new(); mat.shader = load("res://look/marine_snow_quads.gdshader")
	mat.set_shader_parameter("density", density); mat.set_shader_parameter("drift", Vector3.ZERO)
	mat.render_priority = 1          # after the underwater view quad (it repaints the whole screen)
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	extra_cull_margin = 16384.0     # the quads are placed in the shader
	layers = 1 << 3                 # the eye's own layer (the sea floor map's captures skip it)
	# the swell's wavenumber from the dispersion relation w^2 = g k tanh(k h) (a few Newton steps)
	var w := TAU / SWELL_TP
	_k = w / sqrt(9.81 * DEPTH)
	for i in 8:
		var th := tanh(_k * DEPTH)
		var f := 9.81 * _k * th - w * w
		var df := 9.81 * (th + _k * DEPTH * (1.0 - th * th))
		_k -= f / df

static func quad_cells() -> PackedVector3Array:   # every cell within reach, as steps from the eye's own cell
	var at := PackedVector3Array(); var n := int(ceil(REACH / CELL))
	for x in range(-n, n + 1): for y in range(-n, n + 1): for z in range(-n, n + 1):
		var c := Vector3i(x, y, z); var near := (Vector3(c.abs()) - Vector3.ONE).max(Vector3.ZERO)      # the cell's nearest point, wherever in its own cell the eye is
		if near.length() * CELL <= REACH: at.append(Vector3(c))
	return at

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

## The line a speck draws in a picture: how far the water went past the eye while it was open
static func streak_of(past: Vector3) -> Vector3: return (past * SHUTTER).limit_length(STREAK_MAX)

func _process(dt: float) -> void:
	if clock != null:   # the time drawn this frame: the tick's plus the part of the next one already shown (no stepping between ticks)
		var now := clock.t + (0.0 if clock.paused else Engine.get_physics_interpolation_fraction() * clock.dt)
		now = maxf(now, _t)   # pausing drops the part-tick: hold, never step back
		dt = minf(now - _t, 0.25); _t = now
	else: _t += dt
	var mat := material_override as ShaderMaterial
	_roll += dt * (0.5 + 0.5 * churn); _sunk += dt * sink
	mat.set_shader_parameter("roll_s", _roll); mat.set_shader_parameter("sink_s", _sunk)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var z := 2.0
	if cam: z = LagoonWaterField.SURFACE_Y - cam.global_position.y
	if water and cam:   # the water's own velocity at the eye (mean drift + the waves' orbits + eddies), integrated
		var at := cam.global_position; var v := water.current(at, _t) + stream * (1.0 + 0.22 * sin(_t * 0.29) + 0.13 * sin(_t * 0.67 + 1.3))
		_drift += v * dt
		if dt > 0.0:
			var own := (at - _was) / dt if _was.is_finite() else Vector3.ZERO
			_past = v if own.length() > LEAP else _past.lerp(v - own, 1.0 - exp(-dt / 0.08)); _was = at
		mat.set_shader_parameter("drift", _drift); mat.set_shader_parameter("streak", streak_of(_past))
		return
	mat.set_shader_parameter("drift", drift_at(_t, z))
