## Sky share 0.1.0 (adapters/godot, 22 Dec 2026, open world map thread): how much open sky stands over the eye, measured by rays against
## what is solid, for levels with a roof of rock (caves). It dims the water's own light there (WorldRoot.roof_light). A GameRoot plug.
## Share = the part of the sky's light on level ground that is not blocked: RAYS directions spread evenly over the cosine-weighted
## half sphere, a few each tick, at three places: the eye and two ahead of it. Four rays a tick; it settles in half a second.
class_name SkyShare
extends Node

const RAYS := 32
const AT := [0.0, 9.0, 22.0]       # m ahead of the eye where it measures, and what each counts
const SEE := [0.30, 0.35, 0.35]
const ADAPT_S := 3.0             # s for twice the light (tests/rest_rule.py: more than that within 3 s is a jolt)
const NONE := 0.15                 # at this share and less, only the dark's own light is left
const ROOF_PANCAKE_M := 30.0        # m
const FULL := 0.95                 # at this share the water is as bright as in the open. (0.35 until 23 Dec: under the hole the hall was as bright as open sea)
var dark := 0.10                   # what is left where no sky is seen: light that has bounced in. GUESS, tuned by eye in grey
var clear := 0.30                  # the water's scattering under the roof (WorldRoot.scat_k): no plankton grows in the dark, so cave water is clear. GUESS
var pools := []                    # the sun's pools on the floor light the rooms: [{"at": [x, y, z], "r": m, "k", "reach": m}, ...]. STAND-IN for the bounce
                                   # "fill" (below 0 = a room round a corner, that the light bounced in from its neighbours does not reach), "fill_m": what this opening adds to `dark` around it, and how far it carries (light bounced many times fades
                                   # with the way it has come). Without them every closed room of a long cave had the same dark. GUESS, until the cave has its bake
var seen := 1.0                    # the share of the sky over what she looks at. (Measured at the eye alone until 23 Dec: from right under the hole every
                                   # far wall was lit as in the open, one flat blue)
var deep := 0.0                    # a place with its own light grid: how far the eye opens in its dark (adapters/godot/place_light.gd)
var _far := 0.0
var _left := -1.0
var _eye := Vector3.INF
var _open_scat := -1.0
var _lamps: Array[RoundLamp] = []
var _open := [PackedByteArray(), PackedByteArray(), PackedByteArray()]
var _sum := [RAYS, RAYS, RAYS]       # how many of each are open, kept as they change: adding all 96 up each tick was two fifths of this
var _k := 0

func _init() -> void:
	name = "SkyShare"
	for o in _open: o.resize(RAYS); o.fill(1)

## from the level's record: "cave": {"dark", "clear", "pool" or "pools"}
func set_look(d: Dictionary) -> void:
	deep = d.get("deep", deep); dark = d.get("dark", dark); clear = d.get("clear", clear); pools = d.get("pools", [d.pool] if d.has("pool") else pools)

static func dir(k: int) -> Vector3:              # sunflower points on the disc, lifted onto the half sphere: even in cosine
	var r := sqrt((k + 0.5) / RAYS); var a := k * 2.3999632
	return Vector3(r * cos(a), sqrt(maxf(1.0 - r * r, 0.0)), r * sin(a))

func plug_tick(dt: float, services) -> void:
	var g = get_parent()
	var eye: Vector3 = g.cam.global_position; var ahead: Vector3 = -g.cam.global_basis.z
	var hit: Dictionary = services.world.ray(eye, eye + ahead * AT[2])      # how far she looks through water, every tick: measured once a round, a turn put the
	_far = AT[2] if hit.is_empty() else maxf(eye.distance_to(hit.get("position", hit.get("pos", eye + ahead * AT[2]))) - 0.5, 0.0)      # places ahead behind the wall, where the sky seems open
	var d := dir(_k)
	for s in 3:
		var p := eye + ahead * minf(AT[s], _far)
		var up: float = services.water_y(p.x, p.z) - p.y
		if up <= 0.0: _open[s].fill(1); _sum[s] = RAYS
		else:
			var was: int = _open[s][_k]; _open[s][_k] = 1 if d.y < 0.08 or services.world.ray(p, p + d * minf(up / maxf(d.y, 0.08), 160.0)).is_empty() else 0; _sum[s] += _open[s][_k] - was
	_k = (_k * 5 + 7) % RAYS                               # every direction once in 32 ticks, neighbours far apart
	var soft := 1.0 - exp(-3.0 * dt)
	seen = lerpf(seen, (_sum[0] * SEE[0] + _sum[1] * SEE[1] + _sum[2] * SEE[2]) / RAYS, soft)
	var wr = g.world_root
	wr.sky_seen = seen
	var left := dark
	for q in (pools if wr.place_light == null else []):      # (a place with its own light grid does not ask)
		if q.has("fill"):
			var c := Vector3(q.at[0], q.at[2] + LagoonWaterField.SURFACE_Y, -q.at[1])
			for s in 3: left += float(q.fill) * SEE[s] * exp(-pow((eye + ahead * minf(AT[s], _far)).distance_to(c) / float(q.get("fill_m", 25.0)), 2.0))
	# The whole picture carries this one light, so a turn of her head from a black corner to a bright door would light the corner too, at once. It follows
	# as an eye does: at most twice or half as bright in ADAPT_S. A jump of the camera (a cut, a new place) starts afresh.
	left = clampf(left, 0.02, 1.0); var step := pow(2.0, dt / ADAPT_S)
	_left = left if _left < 0.0 or eye.distance_to(_eye) > 3.0 else clampf(left, _left / step, _left * step); _eye = eye
	if wr.place_light != null: wr.place_light.deep = deep
	wr.roof_light = lerpf(_left, 1.0, smoothstep(NONE, FULL, seen)) if wr.place_light == null else 1.0      # (a place with its own light grid knows how dark each spot is)
	# Under a roof the shadow's camera backs off as far as the roof can be. At the open reef's 1 m (WorldRoot, 22 Dec: dots under thin corals) the sun
	# came through 20 m of rock as bright bands on the walls next to her. No thin corals grow in the dark, so nothing is lost here.
	wr.light.directional_shadow_pancake_size = lerpf(ROOF_PANCAKE_M, wr.SUN_PANCAKE_M, smoothstep(NONE, FULL, seen))
	if _open_scat < 0.0: _open_scat = wr.scat_k if wr._lw_own.is_empty() else wr._lw_own[2]
	var open: float = wr.of_water("silt", _open_scat)      # (a level may change its water while she is in it)
	# The lagoon's silt stays outside the mouth: clear as soon as part of the sky is roof. A place with its own light grid already has the dark of each spot in its water, so there only a
	# real roof counts: under a big coral tree or between canyon walls (24 Dec: 0.3 to 0.5 of the sky) the open water went as clear and black as in a cave.
	# "clear" is a guess for caves that say nothing: a room with a haze of its own ("rooms": "silt") keeps it (24 Dec: the First Cave asked for 4 and was left with 0.55, no sunbeam stood in it).
	wr.scat_k = lerpf(lerpf(minf(clear, open), open, WorldRoot.room_says("silt")), open, smoothstep(0.08, 0.30, seen) if wr.place_light != null else smoothstep(0.55, FULL, seen))
	wr.silt_left = wr.scat_k / maxf(open, 1e-6)      # (a room that changes the level's silt keeps this share of it)
	for k in pools.size() if wr.place_light == null else 0:
		var q: Dictionary = pools[k]
		if k >= _lamps.size():
			var o := RoundLamp.new(); o.name = "PoolBounce%d" % k; o.light_specular = 0.0; g.add_child(o); _lamps.append(o)
		var lamp := _lamps[k]; var at: Array = q.at; lamp.global_position = Vector3(at[0], at[2] + LagoonWaterField.SURFACE_Y, -at[1])
		lamp.omni_range = q.get("reach", 60.0); lamp.omni_attenuation = q.get("fall", 1.0)
		lamp.light_color = Color(0.55, 0.85, 1.0); lamp.light_intensity_lumens = wr.light.light_intensity_lux * wr.light.light_energy * PI * pow(float(q.get("r", 16.0)), 2.0) * float(q.get("k", 0.05))      # k = what the water left of the sun on the way down x the sand's albedo
