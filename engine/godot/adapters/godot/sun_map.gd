## Sun map 0.1.1 (water and light thread, 22 Dec 2026): one picture, drawn once a frame from above round the eye, of how much of the sun comes
## through the surface at each spot (look/sun_map.gdshader). Everything the sun lights under water reads it, and so do the light shafts, so a
## shaft ends in a bright patch on something. WorldRoot owns it (.sun_map) and steps it with the eye, the level, the sun and the sea's clock.
## A level says where the sun lands in its manifest (world_dress/<name>.json, read by DressCell):
##   "sun": {"base": 1.0, "waves": 0.4, "wave_m": 2.7, "haze": 0.13, "places": [{"what": "...", "at": [x, y, z], "r": 0.8, "k": 1.35}]}
## ART: "places" stand still and nothing in the sea makes them. A level that can leave them out should: the long waves alone reach 1.45 x at waves 0.2 (the garden, 23 Dec).
## "turn": 212 = which way the place lies: degrees it is turned under the sun's path (WorldRoot.noon_yaw). It decides which sides of a reef the sun reaches in the afternoon; find it
## with tools/light_truth/coral_light.py turn. Left out = the world's own. Only for a place with its own sky; in the open world, turn the place on the map
## at = the thing that is lit (key frame frame, z up), r m, k = x plain sun there, base = x plain sun elsewhere, waves = what the long waves gather, wave_m = their length in m,
## (k under base does nothing). "sunny" of a place (0): how far it keeps the drifting shade of "clouds" off itself, 1 = it always stands in the sun, -1 = always in that shade (bright sand that must not outshine the reef): for the star of a view that no
## placing of the gaps can serve without losing another (ART, like the places)
## "glints": [[x, y, r], ...], at most two: spots of the SURFACE (m) where the level's "under_patch" gives the pale patches firm edges, over the star of a view (ART); none named = everywhere
## haze = an even haze in all water the sun reaches, as a share of a full beam (look/god_rays.gdshaderinc god_haze; 0 = none, left out = 0.32 x waves).
## HOW MUCH WAVES GATHER ("waves"), by physics: water d m deep under waves L m long whose height varies by h m (root mean square) gathers and thins the sun by
##   0.25 d (6.28 / L)^2 h (root mean square, while small), and waves = 1 draws 0.80. The game's 9 cm swell (h 0.023) as waves 3.5 m long over 9 m: 0.2; as 2.7 m
##   waves over the lagoon's 2.4 m: 0.1. Deep water keeps to it: more makes the open water behind everything swing from light to dark as they pass.
## ART GAIN, not physics: "waves" (default 0 = none; the lagoon 0.4). Water 2.4 m deep gathers light into patches 2.7 m wide only under waves 25 cm high; the
## lagoon's swell is 9 cm (Gary's pick). The patches are his locked garden picture's (22 Dec 2026, over 9 m of water). Off: "waves": 0 in the level, AO_SUN_WAVES=0,
## or AO_SUN_MAP=0 for the whole map (places too).
## ART GAIN: "haze". It is the light the beams used to add, now standing still. It gives the lagoon's open water the locked picture's turquoise (L* 50, a* -11); with "haze": 0 it is 42 and navy.
## BROAD GAPS OF SUN: "clouds": the share of the sun taken between them, "cloud_m" how far they lie apart (16), "cloud_at": [x, y, m over the sea, so under it is less than 0] the
## thing one of them lights at "cloud_t" s of the sea's clock (0). In films one group stands in the sun and soft, coloured shade lies round it; an even sun gives no order to a reef
## (25 Dec, the garden beside film stills). ART GAIN, like "waves": thin broken cloud and long swell both do this, but cloud's edges are 9 m wide (the sun is a disc) and swell
## 8 m long would need waves about 15 cm high (root mean square) and more; they drift at some 10 to 20 cm a second, far slower than either, and the sky seen through the surface
## stays clear. No spot is laid on a thing: they go on for ever, so some group is sunlit wherever she swims. Past the map's 64 m, and in the light the sand throws back
## up, their mean (gaps_mean).
## "cloud_edge": [where a gap begins, where it is whole] (-0.45, 0.35): under a wood's crowns the gaps are few and hard rimmed (0.05, 0.25).
## "cloud_sand": how much of that shade falls on open sand, away from the level's stones (1 = as much as on them). Gary, 27 Dec 2026, on dark patches with nothing over them: "What's causing the dark shadows
## on the sand". Near 0 the shade stays among the corals, and sand is dark only where something stands in the sun. The places' stones say where the reefs are (reefs, ScenePlace)
## "beam_soft": over how many metres the shafts spread this map (0): the ground keeps the crisp rim, a shaft seen along its side is no curtain. An art choice at 2.5: true
## water 9 m down spreads a shaft by about 1 m to each side
## The spot at the surface follows the sun, so the light stays on the thing all day. No "sun" in the manifest and AO_SUN_WAVES 0 = plain sun (the map is not drawn).
class_name SunMap
extends Node

const PX := 256
const SIZE_M := 64.0
const MAX := 16
const HAZE_OF_WAVES := 0.32   # what the beams of waves 1 added on the whole while only they counted (look/god_rays 0.6): levels tuned then keep their water
static var off := OS.get_environment("AO_SUN_MAP") == "0"
static var level := {}                      # {owner, base, waves, places: [Vector4(x, y, z, r)], k: [..]} in world metres
static var gain := 1.0                      # x what the places add over the base (trials; tools/water_levers.gd)
static var waves_env := OS.get_environment("AO_SUN_WAVES")
var vp: SubViewport
var _mat: ShaderMaterial
var held_time := -1.0         # >= 0 holds the waves and the gaps at that second of the sea's clock (stills, comparisons; caustics_map.gd frozen_time holds the fine net), -1 = they drift

static func set_level(sun: Dictionary, frame: Transform3D, by: Object) -> void:
	var l := {"by": by.get_instance_id(), "base": float(sun.get("base", 1.0)), "waves": float(sun.get("waves", 0.0)), "wave_m": float(sun.get("wave_m", 1.5)), "haze": float(sun.get("haze", HAZE_OF_WAVES * float(sun.get("waves", 0.0)))), "at": [], "k": [], "sunny": [], "glints": [], "clouds": clampf(float(sun.get("clouds", 0.0)), 0.0, 0.9), "cloud_m": float(sun.get("cloud_m", 16.0)), "cloud_t": float(sun.get("cloud_t", 0.0)), "cloud_at": frame * Vector3.ZERO}
	if sun.has("cloud_at"): var c := frame * Vector3(float(sun.cloud_at[0]), 0.0, -float(sun.cloud_at[1])); l.cloud_at = Vector3(c.x, float(sun.cloud_at[2]), c.z)
	if sun.has("cloud_edge"): l.cloud_edge = Vector2(float(sun.cloud_edge[0]), float(sun.cloud_edge[1]))
	l.gap_share = gap_share(l.get("cloud_edge", GAP_EDGE))      # (once a level: the mean is asked for several times a frame)
	l.cloud_sand = clampf(float(sun.get("cloud_sand", 1.0)), 0.0, 1.0)
	l.beam_soft = maxf(float(sun.get("beam_soft", 0.0)), 0.0)
	if sun.has("turn"): l.turn = float(sun.turn)
	for p in sun.get("places", []):
		var a: Array = p.at; var w := frame * Vector3(float(a[0]), float(a[2]) if a.size() > 2 else 0.0, -float(a[1]))
		l.at.append(Vector4(w.x, w.y, w.z, float(p.get("r", 1.0)))); l.k.append(float(p.get("k", 1.3))); l.sunny.append(clampf(float(p.get("sunny", 0.0)), -1.0, 1.0))
	for p: Array in sun.get("glints", []).slice(0, 2):
		var g := frame * Vector3(float(p[0]), 0.0, -float(p[1])); l.glints.append(Vector4(g.x, g.z, float(p[2]), 0.0))
	level = l; l.on = _any()

## how much sun the level lets fall everywhere ("base"): the light the sand throws back up, and all that is lit by it, is of that same sun
static func base() -> float:
	return maxf(float(level.get("base", 1.0)), 0.05) * gaps_mean() if not off and WorldRoot.REDONE and _any() else 1.0

const GAP_EDGE := Vector2(-0.45, 0.35)
## the mean of the shader's gap() over a wide sea (0.55 at GAP_EDGE): five waves without a common beat are spread as a bell of root mean square 1 / sqrt(10)
static func gap_share(e: Vector2) -> float:
	var sum := 0.0; var all := 0.0
	for i in 81: var x := -1.0 + i * 0.025; var w := exp(-5.0 * x * x); sum += w * smoothstep(e.x, e.y, x); all += w
	return sum / all
static func gaps_mean() -> float: return 1.0 - float(level.get("clouds", 0.0)) * (1.0 - float(level.get("gap_share", 1.0)))
## Has the level a sun of its own? That is asked of the level and its rooms ("on"), not of how high the waves stand this moment: half way through a door they lie flat, and the whole
## sun fell from its "base" to 1 for that one step (Canyons 7.5: a dark flash at the First Cave's doors, and dark for good if she stopped there; 29 Dec 2026).
static func _any() -> bool: return bool(level.get("on", false)) or float(level.get("waves", 0.0)) > 0.0 or float(level.get("clouds", 0.0)) > 0.0 or not level.get("at", []).is_empty()

static func drop_level(by: Object) -> void:
	if level.get("by", 0) == by.get_instance_id(): level = {}; reefs = {}

## where the level's rock stands out of the sand, corals and all: squares of REEF_M, as ScenePlace finds them (stand)
static var reefs := {}
const REEF_M := 1.5; const REEF_PX := 256; const REEF_RIM := 3.0      # points across the picture of them; m over which the shade runs out into the sand
var _reef_n := 0             # how many the picture was made of
## faces: a stone's in the world; ground: Callable(x, z) -> the sand's height there. What lies buried is no reef
static func stand(faces: PackedVector3Array, ground: Callable) -> void:
	for i in range(0, faces.size() - 2, 3):
		var a := faces[i]; var u := faces[i + 1] - a; var v := faces[i + 2] - a; var n := clampi(ceili(maxf(maxf(u.length(), v.length()), (u - v).length()) / REEF_M), 1, 24)
		for j in n + 1: for k in n + 1 - j:
			var p := a + u * (float(j) / n) + v * (float(k) / n); var c := Vector2i((Vector2(p.x, p.z) / REEF_M).floor())
			if not reefs.has(c) and p.y > float(ground.call(p.x, p.z)) + 0.2: reefs[c] = true
static func reef_picture(cells: Array) -> Array:
	var lo := Vector2(INF, INF); var hi := -lo
	for c: Vector2i in cells: lo = lo.min(Vector2(c)); hi = hi.max(Vector2(c))
	lo = lo * REEF_M - Vector2.ONE * 2.0 * REEF_RIM; var wide := maxf(hi.x * REEF_M - lo.x, hi.y * REEF_M - lo.y) + 2.0 * REEF_RIM + REEF_M; var px := wide / REEF_PX; var d := PackedByteArray(); d.resize(REEF_PX * REEF_PX); var far := 0.5 * REEF_M + REEF_RIM
	for c: Vector2i in cells:
		var m := (Vector2(c) + Vector2.ONE * 0.5) * REEF_M - lo; var a := Vector2i(((m - Vector2.ONE * far) / px).floor()); var b := Vector2i(((m + Vector2.ONE * far) / px).ceil())
		for y in range(maxi(a.y, 0), mini(b.y, REEF_PX - 1) + 1): for x in range(maxi(a.x, 0), mini(b.x, REEF_PX - 1) + 1):
			var i := y * REEF_PX + x; if d[i] < 255: d[i] = maxi(d[i], int(255.0 * (1.0 - smoothstep(0.7 * REEF_M, far, ((Vector2(x, y) + Vector2.ONE * 0.5) * px - m).length()))))
	return [Image.create_from_data(REEF_PX, REEF_PX, false, Image.FORMAT_R8, d), Vector4(lo.x, lo.y, wide, 1.0)]

func _init() -> void:
	name = "SunMap"
	vp = CausticsMap._pass(PX, "res://look/sun_map.gdshader"); vp.name = "Map"; vp.transparent_bg = true;   # (alpha carries the waves' height)
	add_child(vp)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_mat = CausticsMap._mat(vp)

func _enter_tree() -> void:
	RenderingServer.global_shader_parameter_set("water_sun_map", vp.get_texture().get_rid())

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("water_sun_org", Vector4.ZERO)

var org := Vector4.ZERO      # centre x, z, size m, base; w 0 = off
var haze := 0.0              # god_haze now

## A room of the level with waves of its own (world_root.gd set_rooms "sun"), k = how far she is in it. A pattern cannot change its length without racing over the sand, so the level's
## waves lie down in the first half of the door and the room's rise in the second.
static func room(k: float, sun: Dictionary) -> void:
	if level.is_empty(): return
	if not level.has("own"): level.own = [level.waves, level.wave_m, level.haze]
	var o: Array = level.own; var w := float(sun.get("waves", o[0])); var inside := k >= 0.5 and not sun.is_empty()
	level.waves = o[0] if sun.is_empty() else w * (2.0 * k - 1.0) if inside else o[0] * (1.0 - 2.0 * k)
	level.wave_m = float(sun.get("wave_m", o[1])) if inside else o[1]; level.haze = lerpf(o[2], float(sun.get("haze", HAZE_OF_WAVES * w)), k) if not sun.is_empty() else o[2]
## where the light that falls on p came through the surface (as look/caustics.gdshaderinc)
static func entry(p: Vector3, water_y: float, sun_w: Vector3) -> Vector2:
	return Vector2(p.x, p.z) + Vector2(sun_w.x, sun_w.z) * (maxf(water_y - p.y, 0.0) / maxf(sun_w.y, 0.2))

func step(eye: Vector3, water_y: float, sun_w: Vector3, time_s: float) -> void:
	if held_time >= 0.0: time_s = held_time
	var wv := float(waves_env) if waves_env != "" else float(level.get("waves", 0.0))
	var use: bool = not off and (WorldRoot.REDONE or OS.get_environment("AO_SUN_MAP") == "1") and sun_w.y > 0.0 and (wv > 0.0 or _any())
	var gl: Array = level.get("glints", [])
	for i in 2: RenderingServer.global_shader_parameter_set("water_glint%d" % i, gl[i] if i < gl.size() else Vector4.ZERO)
	org = Vector4.ZERO
	if use:
		var tx := SIZE_M / PX
		org = Vector4(roundf(eye.x / tx) * tx, roundf(eye.z / tx) * tx, SIZE_M, maxf(float(level.get("base", 1.0)), 0.05))
		var pts: Array = level.get("at", []); var near: Array = range(pts.size())
		if pts.size() > MAX: near.sort_custom(func(a, b): return _d2(pts[a], eye) < _d2(pts[b], eye))
		var at := []; var sunny := []
		for i in near.slice(0, MAX):
			var q: Vector4 = pts[i]; var e := entry(Vector3(q.x, q.y, q.z), water_y, sun_w)
			at.append(Vector4(e.x, e.y, q.w, lerpf(org.w, float(level.k[i]), gain))); sunny.append(float(level.sunny[i]) * minf(gain, 1.0))
		while at.size() < MAX: at.append(Vector4.ZERO); sunny.append(0.0)
		_mat.set_shader_parameter("at", at); _mat.set_shader_parameter("sunny", sunny); _mat.set_shader_parameter("n", mini(pts.size(), MAX))
		_mat.set_shader_parameter("org", org); _mat.set_shader_parameter("waves", wv); _mat.set_shader_parameter("wave_m", float(level.get("wave_m", 1.5))); _mat.set_shader_parameter("t", time_s)
		_mat.set_shader_parameter("clouds", float(level.get("clouds", 0.0))); _mat.set_shader_parameter("cloud_m", float(level.get("cloud_m", 16.0)))
		_mat.set_shader_parameter("cloud_edge", level.get("cloud_edge", GAP_EDGE))
		_mat.set_shader_parameter("cloud_shift", float(level.get("cloud_t", 0.0))); _mat.set_shader_parameter("cloud_at", entry(level.get("cloud_at", Vector3.ZERO) + Vector3(0, water_y, 0), water_y, sun_w))
		var sand := float(level.get("cloud_sand", 1.0)) if not reefs.is_empty() else 1.0; _mat.set_shader_parameter("cloud_sand", sand)
		if sand < 1.0:
			var lean := Vector2(sun_w.x, sun_w.z) / maxf(sun_w.y, 0.2); var deep := maxf(water_y - SeaFloorMap.floor_level, 0.0); var top := lean * maxf(deep - 4.0, 0.0); _mat.set_shader_parameter("lean", Vector4(lean.x * deep, lean.y * deep, top.x, top.y))
			if _reef_n != reefs.size():
				var pic := reef_picture(reefs.keys()); _reef_n = reefs.size(); _mat.set_shader_parameter("reefs", ImageTexture.create_from_image(pic[0])); _mat.set_shader_parameter("reefs_at", pic[1])
		org.w *= lerpf(1.0, gaps_mean(), lerpf(sand, 1.0, 0.3))      # (past the map: about a third of a place is reef)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if use else SubViewport.UPDATE_DISABLED
	haze = float(level.get("haze", 0.0)) if use else 0.0
	RenderingServer.global_shader_parameter_set("water_sun_org", org); RenderingServer.global_shader_parameter_set("god_haze", haze)

static func _d2(q: Vector4, eye: Vector3) -> float: return Vector2(q.x - eye.x, q.z - eye.z).length_squared()
