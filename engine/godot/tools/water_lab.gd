## Water lab 0.1.0 (water and light thread, 22 Dec): many settings of the water in ONE run of the game, so a look is compared in a minute a
## picture instead of a fresh load and shader build each. The coherence cameras and the random swimmer cameras (tools/coherence_shots.gd,
## AO_COH_VIEWS, AO_COH_ROAM), shader TIME stopped, each view shot once per variant.
## AO_LAB="today;clear:scat=2,far=0,red=0.5;...": variant name, then lever=value pairs. A lever is one of LEVERS below or the name of a
## global shader uniform (float). Values a variant leaves out are the game's own.
## Run: as coherence_shots, with --script res://tools/water_lab.gd. Writes <view>__<variant>.png, and mask and depth once per view.
extends "res://tools/coherence_shots.gd"

const SHORT := {"ufar": "water_under_far", "unear": "water_under_near", "uedge": "water_under_edge", "ufold": "water_under_fold", "ulp": "water_under_lp", "exact": "water_glow_exact", "aob": "ao_bounce_k"}
var variants := []      # [name, {lever: value}]
var ki := -1
var _own := {}          # lever -> the game's own value, read before the first change

func _initialize() -> void:
	for part in OS.get_environment("AO_LAB").split(";", false):
		var f := part.split(":", true, 1); var d := {}
		if f.size() > 1:
			for kv in f[1].split(",", false): d[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
		variants.append([f[0], d])
	if variants.is_empty(): variants = [["today", {}]]
	ab = "lab"          # the base tool then runs only the wanted views and stops shader TIME (it never flips: _advance is ours)
	super._initialize()

func _lever(k: String, v = null):
	## read (v null) or set one lever
	var wr = g.world_root
	if SHORT.has(k): k = SHORT[k]
	if v == null:
		match k:
			"scat": return wr.scat_k
			"cdom": return wr.cdom
			"red": return WorldRoot.VIEW_RED
			"shade": return WorldRoot.ROCK_SHADE
			"wide": return WorldRoot.GOD_WIDE
			"far": return WorldRoot.FAR_PAINT
			"calm": return SeaSpectrum.LAGOON.calm_k
			"mirror": return 1.0
			"gi": return 1.0 if wr.env.sdfgi_enabled else 0.0
			"wind": return SeaSpectrum.LAGOON.U10
			"reef": return 1.0 if wr.reef_light and wr.reef_light.on else 0.0
			"sunlin": return WorldRoot.SUN_LINEAR
			"evart": return wr.under_exposure_art
			"ssil": return 1.0 if wr.env.ssil_enabled else 0.0
			"aor": return wr.cortao_fx.radius
		return _glob.get(k, 0.0)
	match k:
		"scat": wr.scat_k = v
		"cdom": wr.cdom = v
		"red": WorldRoot.VIEW_RED = v
		"shade": WorldRoot.ROCK_SHADE = v; RenderingServer.global_shader_parameter_set("water_rock_shade", v)
		"wide": WorldRoot.GOD_WIDE = v; RenderingServer.global_shader_parameter_set("god_wide", v)
		"far": WorldRoot.FAR_PAINT = v
		"calm": OS.set_environment("AO_CALM_K", str(v)); _sea()
		"wind": _wind = v; _sea()
		"gi": wr.env.sdfgi_enabled = v > 0.5
		"reef": wr.set_reef_light(v > 0.5); wr.sdfgi_wanted = v < 0.5; wr.env.sdfgi_enabled = v < 0.5   # needs AO_REEF_LIGHT=1 (the undersides capture)
		"sunlin": WorldRoot.SUN_LINEAR = v
		"evart": wr.under_exposure_art = v
		"ssil": wr.env.ssil_enabled = v > 0.5
		"aor": wr.cortao_fx.radius = v
		"mirror": RenderingServer.global_shader_parameter_set("water_mirror_fe", v)
		_: RenderingServer.global_shader_parameter_set(k, v); _glob[k] = v
	return v
var _glob := {"water_under_far": 0.35, "water_under_near": 0.45, "water_under_edge": 1.0, "water_under_fold": 0.0, "water_under_lp": 0.0, "water_glow_exact": 0.0, "ao_bounce_k": 0.0, "cortao_on": 1.0}
var _wind := 2.5
func _sea() -> void:   # the drawn sea again, from the changed spectrum
	var p: Dictionary = g.world_root.sea_params(); p.U10 = _wind
	if is_instance_valid(g.world_root._surface): g.world_root._surface.fft.set_params(p)

func _variant(i: int) -> void:
	ki = i
	for v in variants:
		for k in v[1]: if not _own.has(k): _own[k] = _lever(k)
	for k in _own: _lever(k, variants[i][1].get(k, _own[k]))
	g.world_root.apply(g.cam.global_position.y)
	if views[vi][1] == "fixed": g.world_root.set_fov(views[vi][4]); _aim(views[vi])

func _start(s: String, frames: int) -> void:
	if s == "beauty" and (stage != "beauty" or ki < 0 or ki >= variants.size() - 1): _variant(0)
	print("LAB ", views[vi][0], " ", s, " ", variants[ki][0] if s == "beauty" else "", " t ", Time.get_ticks_msec() / 1000)
	super._start(s, frames)

func _advance() -> void:
	if stage == "beauty":
		if ki < variants.size() - 1:
			_variant(ki + 1); stage = "beauty"; wait = int(OS.get_environment("AO_LAB_SETTLE")) if OS.get_environment("AO_LAB_SETTLE") != "" else 20
			print("LAB ", views[vi][0], " beauty ", variants[ki][0], " t ", Time.get_ticks_msec() / 1000)
			return
		_variant(0); ki = -1; _restore(); super._start("mask", 3); return
	super._advance()

func _save(view: String, s: String) -> void:
	super._save(view + ("__" + variants[ki][0] if s == "beauty" else ""), s)
