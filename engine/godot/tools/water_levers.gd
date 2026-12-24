## The water's and light's levers by short name, for the lab tools (tools/water_lab.gd = the game's own cameras, tools/look_box.gd = a stand-in
## reef that loads in a minute). A lever is one of the names below or any global shader uniform (float).
##   distance: far tint scat silt clear glow cdom red exact      surface from below: ufar unear uedge ufold ulp ucalm ufac mirror mk calm wind fetch      shafts: god (0 = none) shade (0 = waves alone)
##   light on things: reef (own bounce, 0 = SDFGI + SSIL) rwat rred (the water's part in it, red given back) gi ssil aor aos sunlin evart
extends RefCounted
class_name WaterLevers

const SHORT := {"px": "sea_px", "ufar": "water_under_far", "unear": "water_under_near", "uedge": "water_under_edge", "ufold": "water_under_fold", "ulp": "water_under_lp", "exact": "water_glow_exact", "aos": "reef_ao_share", "aown": "reef_ao_own", "mirror": "water_mirror_fe", "mk": "water_mirror_k", "ucalm": "water_under_calm", "ufac": "water_under_facets", "unet": "water_under_net", "usand": "water_under_sand", "uhue": "water_under_hue"}
## the look of main 97b6c1f, before the lagoon's water and light were redone (the same as AO_LAGOON_LIGHT=0)
const BEFORE := {"planar": 0.0, "reef": 0.0, "rwat": 0.0, "silt": 0.0, "far": 1.0, "tint": 1.0, "scat": 0.8, "red": 0.0, "exact": 0.0, "ufar": 0.35, "unear": 0.45, "uedge": 1.0, "ufold": 0.0, "ulp": 0.0, "mirror": 1.0, "shade": 0.0, "sunlin": 0.0,
	"mk": 1.0, "ucalm": 0.0, "ufac": 0.0, "unet": 0.0, "usand": 1.0, "uhue": 0.0, "lens": 0.0, "con": 1.25, "sat": 1.02, "warm": 1.0, "sglow": 1.0, "sunev": 0.55, "net": -0.25, "netd": 24.0, "sbase": 1.0, "swave": 0.0, "sgain": 0.0,
	"sunair": 0.0, "filmair": 0.0, "airev": 0.0, "skyb": 1.0}
## main d260d71: the first half (PR 436) alone, without the shade colour, the calm surface and the sun map
const FIRST := {"planar": 0.0, "rwat": 0.0, "mirror": 1.0, "mk": 1.0, "ucalm": 0.0, "ufac": 0.0, "unet": 0.0, "unear": 0.45, "uedge": 1.0, "usand": 1.0, "uhue": 0.0, "lens": 0.0, "con": 1.25, "sat": 1.02, "warm": 1.0, "sglow": 1.0, "sunev": 0.55, "net": -0.25, "netd": 24.0, "shade": 0.0, "sbase": 1.0, "swave": 0.0, "sgain": 0.0,
	"sunair": 0.0, "filmair": 0.0, "airev": 0.0, "skyb": 1.0}

## + the lead's finish (PR 447) = main 95636fe
const FINISH := {"sunev": 0.0, "con": 1.4, "sat": 1.45}

var wr: WorldRoot
var _now := {}          # global uniform -> its value (the server can't be asked in a running game)
var _own := {}          # lever -> the game's own value, read before the first change

static func parse(text: String) -> Array:
	## "today;clear:scat=2,far=0;before:BEFORE,god=0" -> [[name, {lever: value}], ...]
	var out := []
	for part in text.split(";", false):
		var f := part.split(":", true, 1); var d := {}
		if f.size() > 1:
			for kv in f[1].split(",", false):
				if kv == "BEFORE": d.merge(BEFORE, true)
				elif kv == "FIRST": d.merge(FIRST, true)
				elif kv == "MAIN": d.merge(FIRST, true); d.merge(FINISH, true)
				else: d[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
		out.append([f[0], d])
	return out

func use(variants: Array, i: int) -> void:
	## variant i, every lever any variant names set back to the game's own first
	for v in variants:
		for k in v[1]: if not _own.has(k): _own[k] = read(k)
	for k in _own: put(k, variants[i][1].get(k, _own[k]))

func read(k: String) -> float:
	match k:
		"hour": return wr.hours
		"yaw": return float(SunMap.level.get("turn", wr.noon_yaw))
		"scat": return wr.scat_k
		"cdom": return wr.cdom
		"red": return WorldRoot.of_level("red", WorldRoot.VIEW_RED)
		"shade": return WorldRoot.ROCK_SHADE
		"god": return 1.0 if wr.god_rays else 0.0
		"far": return WorldRoot.FAR_PAINT
		"tint": return WorldRoot.FAR_TINT
		"silt": return WorldRoot.SILT_M
		"glow": return wr.glow_k
		"calm": return wr.sea_params().calm_k
		"wind": return wr.sea_params().U10
		"fetch": return wr.sea_params().fetch_km
		"planar": return 1.0 if SeaMirror.SHOW else 0.0
		"deband": return 1.0 if wr.get_viewport().use_debanding else 0.0
		"gi": return 1.0 if wr.env.sdfgi_enabled else 0.0
		"rwat": return WorldRoot.REEF_WATER
		"sbase": return float(SunMap.level.get("base", 1.0))
		"swave": return float(SunMap.level.get("waves", 0.0))
		"shaze": return float(SunMap.level.get("haze", 0.0))
		"sgain": return SunMap.gain
		"lens": return WorldRoot.LENS_MM
		"lensf": return WorldRoot.LENS_FOCUS_M
		"sat": return WorldRoot.of_level("strength", WorldRoot.FILM_SAT)
		"sglow": return WorldRoot.of_level("glow", WorldRoot.SUNNY_GLOW)
		"sky": return WorldRoot.of_level("whole_sky", WorldRoot.SKY_HUE_IRR)
		"skyf": return wr.sky_fill_k
		"gfilm": return WorldRoot.of_level("film", WorldRoot.LOOK_FILM)
		"gev": return WorldRoot.of_level("film_ev", WorldRoot.LOOK_FILM_EV)
		"veil": return WorldRoot.of_level("veil", WorldRoot.VEIL)
		"gcon": return WorldRoot.of_level("film_contrast", WorldRoot.LOOK_FILM_CON)
		"gblue": return WorldRoot.of_level("film_blue", WorldRoot.LOOK_FILM_BLUE)
		"clear": return WorldRoot.of_level("clear", WorldRoot.CLEAR_M)
		"ripple": return WorldRoot.of_level("ripple", WorldRoot.RIPPLE)
		"gsat": return WorldRoot.of_level("film_strength", WorldRoot.LOOK_FILM_SAT)
		"warm": return WorldRoot.of_level("warmth", WorldRoot.SUNNY_WARM)
		"bwarm": return WorldRoot.of_level("bounce", WorldRoot.BOUNCE_WARM)
		"con": return WorldRoot.of_level("contrast", WorldRoot.FILM_CON)
		"sunev": return WorldRoot.SUN_EV
		"slen": return float(SunMap.level.get("wave_m", 1.5))
		"net": return wr.caustics._soft()
		"deep": return 1.0 if CausticsMap.DEEP else 0.0
		"netd": return CausticsMap.FAR.y
		"rred": return WorldRoot.REEF_RED
		"reef": return 1.0 if wr.reef_light and wr.reef_light.on else 0.0
		"sunlin": return WorldRoot.SUN_LINEAR
		"evart": return WorldRoot.of_level("ev", wr.under_exposure_art)
		"hdr": return 0.0
		"sview": return WorldRoot.SEA_VIEW
		"awhite": return WorldRoot.AIR_WHITE
		"atrue": return WorldRoot.AIR_TRUE
		"clock": return wr._surface.fft.time_s
		"motes": return WorldRoot.of_level("motes", 1.0)
		"motes_far": return WorldRoot.of_level("motes_far", 0.0)
		"feye": return WorldRoot.of_level("eye", WorldRoot.FLOOR_EYE)
		"filmair": return WorldRoot.FILM_AIR
		"airev": return WorldRoot.AIR_EV
		"skyb": return WorldRoot.SKY_BLUE
		"turb": return wr.turbidity
		"hzk": return wr.horizon_k
		"sunair": return WorldRoot.SUN_AIR
		"ssil": return 1.0 if wr.env.ssil_enabled else 0.0
		"aor": return wr.cortao_fx.radius
		"pan": return wr.light.directional_shadow_pancake_size
	if k.begins_with("level."): return WorldRoot.of_level(k.substr(6), NAN)   # NAN = the level says nothing on it
	k = SHORT.get(k, k)
	if WorldRoot.UNDER.has(k): return WorldRoot.UNDER[k][0]
	return _now.get(k, WorldRoot.global_start.get(k, 0.0))

func put(k: String, v: float) -> void:
	if k.begins_with("level."):   # level.neutral=18: a level's own setting by its own name (WorldRoot.LEVEL_WATER)
		if is_nan(v): WorldRoot.level_water.erase(k.substr(6))
		else: WorldRoot.level_water[k.substr(6)] = v
		WorldRoot.level_water["id"] = hash(WorldRoot.level_water.duplicate()); return
	match k:
		"hour": wr.hours = v
		"yaw": wr.noon_yaw = v; SunMap.level.erase("turn")   # which way the place lies: degrees it is turned under the sun
		"scat": wr.scat_k = v
		"cdom": wr.cdom = v
		"red": WorldRoot.VIEW_RED = v; WorldRoot.level_water.erase("red")
		"shade": WorldRoot.ROCK_SHADE = v
		"god": wr.god_rays = v > 0.5
		"far": WorldRoot.FAR_PAINT = v
		"tint": WorldRoot.FAR_TINT = v
		"silt": WorldRoot.SILT_M = v
		"glow": wr.glow_k = v
		"calm": WorldRoot.level_water["slick"] = v; _sea()
		"wind": WorldRoot.level_water["wind"] = v; _sea()
		"fetch": WorldRoot.level_water["fetch"] = v; _sea()
		"planar": SeaMirror.SHOW = v > 0.5
		"deband": wr.get_viewport().use_debanding = v > 0.5
		"gi": wr.env.sdfgi_enabled = v > 0.5
		"rred": WorldRoot.REEF_RED = v; if wr.reef_light: wr.reef_light.again()
		"sbase": SunMap.level["base"] = v
		"swave": SunMap.level["waves"] = v
		"shaze": SunMap.level["haze"] = v
		"sgain": SunMap.gain = v
		"lens": WorldRoot.LENS_MM = v
		"lensf": WorldRoot.LENS_FOCUS_M = v
		"sat": WorldRoot.FILM_SAT = v; WorldRoot.level_water.erase("strength")   # the lever over the level's own
		"sglow": WorldRoot.SUNNY_GLOW = v; WorldRoot.level_water.erase("glow")
		"sky": WorldRoot.SKY_HUE_IRR = v; WorldRoot.level_water.erase("whole_sky")
		"skyf": wr.sky_fill_k = v
		"gfilm": WorldRoot.LOOK_FILM = v; WorldRoot.level_water.erase("film")
		"gev": WorldRoot.LOOK_FILM_EV = v; WorldRoot.level_water.erase("film_ev")
		"veil": WorldRoot.VEIL = v; WorldRoot.level_water.erase("veil")
		"gcon": WorldRoot.LOOK_FILM_CON = v; WorldRoot.level_water.erase("film_contrast")
		"gblue": WorldRoot.LOOK_FILM_BLUE = v; WorldRoot.level_water.erase("film_blue")
		"clear": WorldRoot.CLEAR_M = v; WorldRoot.level_water.erase("clear")
		"ripple": WorldRoot.RIPPLE = v; WorldRoot.level_water.erase("ripple"); SeaMirrorEffect.soft = v >= 0.0; RenderingServer.global_shader_parameter_set("water_ripple", v)
		"gsat": WorldRoot.LOOK_FILM_SAT = v; WorldRoot.level_water.erase("film_strength")
		"warm": WorldRoot.SUNNY_WARM = v; WorldRoot.level_water.erase("warmth")
		"bwarm": WorldRoot.BOUNCE_WARM = v; WorldRoot.level_water.erase("bounce")
		"con": WorldRoot.FILM_CON = v; WorldRoot.level_water.erase("contrast")
		"sunev": WorldRoot.SUN_EV = v
		"slen": SunMap.level["wave_m"] = v
		"deep": CausticsMap.DEEP = v > 0.5; wr.caustics._push()
		"netd": CausticsMap.FAR = CausticsMap.FAR_OLD if v > 20.0 else Vector3(CausticsMap.FAR.x, v, 0.1); wr.caustics._push()
		"net": OS.set_environment("AO_CAUS_GAIN", str(v)); wr.caustics._push()
		"rwat": WorldRoot.REEF_WATER = v; if wr.reef_light: wr.reef_light.again()
		"reef": wr.set_reef_light(v > 0.5)      # needs the floor map's undersides: a game started with AO_REEF_LIGHT=0 can't switch it on
		"sunlin": WorldRoot.SUN_LINEAR = v
		"evart": wr.under_exposure_art = v; WorldRoot.level_water.erase("ev")
		"motes", "motes_far": WorldRoot.level_water[k] = v; wr._set_motes()   # the drifting specks' light, near and far
		"sview": WorldRoot.SEA_VIEW = v
		"awhite": WorldRoot.AIR_WHITE = v
		"atrue": WorldRoot.AIR_TRUE = v
		"hdr": pass     # the stage's own: this version as light before film
		"clock": wr._surface.fft.time_s = v     # the drawn sea's clock, s: every version shows the same moment
		"feye": WorldRoot.FLOOR_EYE = v; WorldRoot.level_water.erase("eye")
		"filmair": WorldRoot.FILM_AIR = v
		"airev": WorldRoot.AIR_EV = v
		"skyb": WorldRoot.SKY_BLUE = v
		"turb": wr.turbidity = v
		"hzk": wr.horizon_k = v
		"sunair": WorldRoot.SUN_AIR = v
		"ssil": wr.env.ssil_enabled = v > 0.5
		"aor": wr.cortao_fx.radius = v
		"pan": wr.light.directional_shadow_pancake_size = v
		_: _glob(SHORT.get(k, k), v)

func _glob(k: String, v: float) -> void:
	if WorldRoot.UNDER.has(k): WorldRoot.UNDER[k][0] = v; return   # the world sets it every frame, by the sun
	RenderingServer.global_shader_parameter_set(k, v); _now[k] = v

func _sea() -> void:   # the drawn sea again, from the changed spectrum
	if is_instance_valid(wr._surface): wr._surface.fft.set_params(wr.sea_params())
