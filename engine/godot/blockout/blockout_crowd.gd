## A school of thousands in a level, 0.1.0 (2 Jan 2027, thread "Fill the sea with huge fish schools"): SchoolCrowd as a GameRoot plug. It thinks and is drawn on the graphics chip; here it only hears who is near
## (ActorRegistry), how clear and how bright the water is. Record: "crowds": [{"species", "at": [east, north, up from the sea's level], "count", "r": m, "seed", "params": {school_sim numbers}, "why"}].
## It cannot avoid rock yet: setup() complains about any ground nearer than it may come.
extends Node3D

var crowd: SchoolCrowd; var sense_m := 40.0; var _q := {}; var _ground := Callable()

func setup(q: Dictionary, surface_y: float, height: Callable) -> void:
	_q = q; _ground = height; position = Vector3(float(q.at[0]), surface_y + float(q.at[2]), -float(q.at[1])); name = "Crowd_" + str(q.species)
	var r := float(q.get("r", 6.0)); var low := INF
	for k in 16: var h: float = height.call(position.x + r * 1.5 * cos(k * TAU / 16.0), position.z + r * 1.5 * sin(k * TAU / 16.0)); low = minf(low, position.y - r - h) if is_finite(h) else low
	if low < 2.0: push_warning("blockout_crowd: %s has only %.1f m of water under it" % [name, low])

const KEEP_OUT := 0.85      # its own lengths between a fish's middle and her (or the eye): half a fish, its tail and a hand's breadth. At .4 (school_species.json) fish pressed from behind went through her hair
## The heights it keeps to, in its own lengths over the ground: as far up and down from its place as it is wide. A species' own heights (school_species.json) are for a reef: over ground 55 m down a trevally school sank away from
## its place by half a metre a second, to 21 m over the ground (the climb to the Cathedral, 2 Jan 2027). A record that says depth_lo and depth_hi itself is heard.
static func band(over_ground: float, r: float, species: String) -> Dictionary:
	var bl: float = preload("res://core/m31_school/school_species.gd").params(species).bl_m; return {"depth_lo": maxf(over_ground - r, 1.0) / bl, "depth_hi": (over_ground + r) / bl, "keep_out": KEEP_OUT}

func plug_ready(s) -> void:
	crowd = SchoolCrowd.new(); crowd.species_id = str(_q.species); crowd.count = int(_q.get("count", 3000)); crowd.seed_ = int(_q.get("seed", 1)); crowd.home_radius_m = float(_q.get("r", 6.0)); crowd.lens_m = float(_q.get("lens", 1.0))      # (m kept clear round the eye: at .6 a fish filled the picture for a quarter of a second)
	crowd.overrides = _q.get("params", {}); var g: float = _ground.call(position.x, position.z); if is_finite(g): crowd.floor_y = g; crowd.overrides = _q.get("params", {}).merged(band(position.y - g, crowd.home_radius_m, crowd.species_id))
	crowd.surf_y = s.water.level; add_child(crowd); crowd.settle(float(_q.get("settle", 12.0)))      # (a school already when she first sees it, not a cloud of fish that finds together)

func plug_tick(_dt: float, s) -> void:
	if crowd == null: return
	crowd.surf_y = s.water.level; crowd.actors = s.actors.perceived(global_position, sense_m)
	var g := get_parent(); while g != null and not g is GameRoot: g = g.get_parent()
	if g == null: return
	crowd.water_c = g._fish_water_c; crowd.light = preload("res://core/m31_school/fish_senses.gd").light_level(float(g.world_root.state.get("total", 10000.0)), s.water.level - global_position.y, g._fish_kd)
