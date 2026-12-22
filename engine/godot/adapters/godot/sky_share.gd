## Sky share 0.1.0 (adapters/godot, 22 Dec 2026, open world map thread): how much open sky stands over the eye, measured by rays against
## what is solid, for levels with a roof of rock (caves). It dims the water's own light there (WorldRoot.roof_light). A GameRoot plug.
## Share = the part of the sky's light on level ground that is not blocked: RAYS directions spread evenly over the cosine-weighted
## half sphere, a few each tick, at three places: the eye and two ahead of it. Three rays a tick; it settles in half a second.
class_name SkyShare
extends Node

const RAYS := 32
const AT := [0.0, 9.0, 22.0]       # m ahead of the eye where it measures, and what each counts
const SEE := [0.30, 0.35, 0.35]
const NONE := 0.15                 # at this share and less, only the dark's own light is left
const FULL := 0.95                 # at this share the water is as bright as in the open. (0.35 until 23 Dec: under the hole the hall was as bright as open sea)
var dark := 0.10                   # what is left where no sky is seen: light that has bounced in. GUESS, tuned by eye in grey
var clear := 0.30                  # the water's scattering under the roof (WorldRoot.scat_k): no plankton grows in the dark, so cave water is clear. GUESS
var pool := {}                     # the sun's pool on the floor lights the hall: {"at": [x, y, z], "r": m, "k", "reach": m}. STAND-IN for the bounce
var seen := 1.0                    # the share of the sky over what she looks at. (Measured at the eye alone until 23 Dec: from right under the hole every
                                   # far wall was lit as in the open, one flat blue)
var _far := 0.0
var _open_scat := -1.0
var _lamp: OmniLight3D
var _open := [PackedByteArray(), PackedByteArray(), PackedByteArray()]
var _k := 0

func _init() -> void:
	name = "SkyShare"
	for o in _open: o.resize(RAYS); o.fill(1)

## from the level's record: "cave": {"dark", "clear", "pool"}
func set_look(d: Dictionary) -> void:
	dark = d.get("dark", dark); clear = d.get("clear", clear); pool = d.get("pool", pool)

static func dir(k: int) -> Vector3:              # sunflower points on the disc, lifted onto the half sphere: even in cosine
	var r := sqrt((k + 0.5) / RAYS); var a := k * 2.3999632
	return Vector3(r * cos(a), sqrt(maxf(1.0 - r * r, 0.0)), r * sin(a))

func plug_tick(dt: float, services) -> void:
	var g = get_parent()
	var eye: Vector3 = g.cam.global_position; var ahead: Vector3 = -g.cam.global_basis.z
	if _k == 0:                                        # how far she looks through water, once a round
		var hit: Dictionary = services.world.ray(eye, eye + ahead * AT[2])
		_far = AT[2] if hit.is_empty() else maxf(eye.distance_to(hit.get("position", hit.get("pos", eye + ahead * AT[2]))) - 0.5, 0.0)
	var d := dir(_k)
	for s in 3:
		var p := eye + ahead * minf(AT[s], _far)
		var up: float = services.water_y(p.x, p.z) - p.y
		if up <= 0.0: _open[s].fill(1)
		else: _open[s][_k] = 1 if d.y < 0.08 or services.world.ray(p, p + d * minf(up / maxf(d.y, 0.08), 160.0)).is_empty() else 0
	_k = (_k * 5 + 7) % RAYS                               # every direction once in 32 ticks, neighbours far apart
	var n := [0.0, 0.0, 0.0]
	for s in 3:
		for o in _open[s]: n[s] += float(o) / RAYS
	var soft := 1.0 - exp(-3.0 * dt)
	seen = lerpf(seen, n[0] * SEE[0] + n[1] * SEE[1] + n[2] * SEE[2], soft)
	var wr = g.world_root
	wr.roof_light = lerpf(dark, 1.0, smoothstep(NONE, FULL, seen))
	if _open_scat < 0.0: _open_scat = wr.scat_k
	wr.scat_k = lerpf(clear, _open_scat, smoothstep(0.55, FULL, seen))      # the lagoon's silt stays outside the mouth: clear as soon as part of the sky is roof
	if pool.is_empty(): return
	if _lamp == null:
		_lamp = OmniLight3D.new(); _lamp.name = "PoolBounce"; _lamp.shadow_enabled = false; _lamp.light_specular = 0.0; g.add_child(_lamp)
	var at: Array = pool.at; _lamp.global_position = Vector3(at[0], at[2] + LagoonWaterField.SURFACE_Y, -at[1])
	_lamp.omni_range = pool.get("reach", 60.0); _lamp.omni_attenuation = pool.get("fall", 1.0)
	_lamp.light_color = Color(0.55, 0.85, 1.0); _lamp.light_intensity_lumens = wr.light.light_intensity_lux * wr.light.light_energy * PI * pow(float(pool.get("r", 16.0)), 2.0) * float(pool.get("k", 0.05))      # k = what the water left of the sun on the way down x the sand's albedo
