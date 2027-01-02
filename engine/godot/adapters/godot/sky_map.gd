## Sky map 0.1.0 (sky thread, 28 Dec 2026): keeps the picture of the sky that everyone reads (look/sky_map.glsl draws it, look/sky_map.gdshaderinc reads it).
## A mood (world_dress/sky/moods.json) says which clouds there are and how the air is; the clock says where the sun and moons stand. Clouds are bodies that grew
## (tools/sky/grow_clouds.py) and travel in streets along the wind. In play one small piece is drawn a frame: the picture shown fades from the last whole one to the next
## while the wind carries both, so nothing ever jumps. now() draws all of it at once, for a start or a still.
class_name SkyMap
extends RefCounted
const MOODS := "res://world_dress/sky/moods.json"
const CAST := "res://assets/sky/cloud_cast.bin.gz"
const CAST_SIZE := Vector3i(96, 64, 768)
const HEIGHTS := [.42, .42, .54, .54, .54, .86, .86, .36]      # each body's box, height / width
const KINDS := {"humilis": [0, 1], "mediocris": [2, 3, 4], "congestus": [5, 6], "fractus": [7]}
const AIR := Vector2i(256, 128)
const PLANE := 800.0          # m: the height the wind carries the picture at
const PIECE := Vector2i(512, 8)
const MOST := 96
const OFF_K := Vector4.ZERO              # what the shaders read while no mood is asked for: the plain dome
const OFF_UNIT := Vector4(1, 0, 128, 512)
static var SIZE := Vector2i(int(OS.get_environment("AO_SKY_W")), int(OS.get_environment("AO_SKY_W")) / 4) if OS.get_environment("AO_SKY_W") != "" else Vector2i(2048, 512)
static var _moods := {}

var mood := {}
var tex := Texture2DArrayRD.new()
var air_tex := Texture2DRD.new()
var time_s := 0.0
var still := false            # true = the wind stands still
var _st := {}
var _unit := 1.0
var _gain := 1.0               # the true air x this: its light on level ground is then the clock's, so the eye's exposure fits
var _weighing := false
var hue := Vector3.ONE        # the colour of the air's light on level ground, unit luminance (_weigh)
var _clear := 0.0              # the clock's clear sky light, lux
var _src := []                # [toward (Vector3), lux, colour (Color)] x 3
var _deck_nits := 0.0
var _sky := Basis.IDENTITY; var _night := [0.0, Vector3.ONE]      # how the stars stand; what the night sky itself gives (night_light)
var _field := []              # every cloud: x, z, base, width, body, turn, thickness, wraps
var _rain := []
var _span := 1.0
var _born := [0.0, 0.0, 0.0]  # when each picture was drawn
var _show := Vector2i(0, 0)
var _fill := -1
var _p := PackedByteArray()
var _k := 1.0
var _stale := true
var rd: RenderingDevice
var _shader: RID; var _pipe: RID; var _lin: RID; var _clamp: RID; var _cast: RID; var _ms: RID; var _air: RID; var _map: RID; var _none: RID; var _ubo: RID; var _cb: RID; var _rb: RID; var _milky: RID
var _layers := []

static func declare() -> void:
	var rs := RenderingServer
	rs.global_shader_parameter_add("sky_mood_on", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0); ShaderNumbers.start({"sky_mood_on": 0.0}, NUMBER)
	rs.global_shader_parameter_add("sky_map_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null)
	rs.global_shader_parameter_add("sky_air_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2D, RID())
	rs.global_shader_parameter_add("sky_map_k", rs.GLOBAL_VAR_TYPE_VEC4, OFF_K)
	rs.global_shader_parameter_add("sky_map_drift", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("sky_map_unit", rs.GLOBAL_VAR_TYPE_VEC4, OFF_UNIT)
	rs.global_shader_parameter_add("sky_moon2", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO); rs.global_shader_parameter_add("sky_moon2_c", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ONE)      # the second moon's own light on the sea (look/sea_top)
	rs.global_shader_parameter_add("sky_mist", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)      # the damp air lying on the sea ("mist_m", how far one sees through it): the far sea melts into the light over the horizon

const NUMBER := "res://look/sky_mood_number.gdshaderinc"
static func moods() -> Dictionary:
	if _moods.is_empty(): _moods = JSON.parse_string(FileAccess.get_file_as_string(MOODS))
	return _moods
static var DRAFTS := OS.get_environment("AO_SKY_DRAFTS") == "1"      # tools and tests may show a mood that is not ready ("draft" in moods.json = why not); the game may not
## A mood may stand on its own night ("day", else SkyClock.START_DAY) and tilt the moons' ways ("tilt": {"A": [degrees, where the way crosses the sun's]}), so that both moons stand in one picture side by side.
static func orbits_of(m: Dictionary) -> Dictionary:
	var o := {}; var t: Dictionary = m.get("tilt", {})
	for k in t: o[k] = {"tilt_deg": float(t[k][0]), "node_days": 0.0, "node_deg": float(t[k][1])}
	return o
static func state_of(m: Dictionary, hour: float, turn := 0.0) -> Dictionary: return SkyClock.sky_state(24.0 * float(m.get("day", SkyClock.START_DAY)) + hour, turn, 24.0, SkyClock.MONTHS, {}, orbits_of(m))
## What the night sky itself gives on level ground: [lux, its colour (unit luminance)], from the mood's "stars" (nits: "low" over the sea, "high" overhead, "milky") and how the stars stand now (StarField.axes)
static var _told := [{}, Basis.IDENTITY, [0.0, Vector3.ONE]]      # (the last one: in play the stars stand still)
static func night_light(m: Dictionary, sky: Basis) -> Array:
	var s := StarField.asked(m); if _told[0] == s and _told[1] == sky: return _told[2]
	var lo: Array = s.low; var hi: Array = s.high; var k := float(s.milky); var sum := Vector3.ZERO; var im := StarField.small_image() if k > 0.0 else null; var back := sky.inverse(); const N := 14; const M := 32
	for i in N:
		var e := (i + 0.5) / N * PI * 0.5; var g := Vector3(lo[0], lo[1], lo[2]).lerp(Vector3(hi[0], hi[1], hi[2]), pow(sin(e), 0.6)); for q: Array in s.glow: g += Vector3(q[0], q[1], q[2]) * exp(-pow((e - deg_to_rad(q[3])) / deg_to_rad(q[4]), 2.0)) * lerpf(1.0, 0.6, q[6])
		var w := sin(e) * cos(e) * PI * 0.5 / N * TAU
		if im == null: sum += g * w; continue
		for j in M: var a := TAU * j / M; sum += (g + k * exp(-0.13 * (1.0 / sin(e) - 1.0)) * StarField.milky_at(im, back * Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)))) * w / M
	var y := .2126 * sum.x + .7152 * sum.y + .0722 * sum.z; _told = [s, sky, [y, sum / maxf(y, 1e-12)]]; return _told[2]
## The clock's light with the night's own added, and how the stars stand
static func with_night(st: Dictionary, m: Dictionary) -> Dictionary:
	st["sky"] = StarField.axes(st.frame[1], WorldRoot.sky_turn(st.days)); st["night"] = night_light(m, st.sky); var own: float = st.night[0] * (1.0 - 0.9 * float(st.get("overcast", 0.0))); st.total += own; st.skylux += own; return st
static func named(n: String) -> Dictionary:
	var m: Dictionary = moods().get(n, {}).duplicate(true); return m

## Turning moods on or off builds the sky's and the sea's programs anew: do it while a place loads or she sleeps, not in mid-swim. From one mood to the next nothing is built.
func setup() -> void: ShaderNumbers.put("sky_mood_on", 1.0); RenderingServer.call_on_render_thread(_init_rd)
func _fmt(w: int, h: int, layers := 1) -> RDTextureFormat:
	var f := RDTextureFormat.new(); f.width = w; f.height = h; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.array_layers = layers
	f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY if layers > 1 else RenderingDevice.TEXTURE_TYPE_2D
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return f
func _init_rd() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	var t := FileAccess.get_file_as_string("res://look/sky_map.glsl"); src.source_compute = t.substr(t.find("#version"))
	var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error(sp.compile_error_compute); rd = null; return
	_shader = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_shader)
	var s := RDSamplerState.new(); s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; _clamp = rd.sampler_create(s)
	s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(s)
	var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_3D; f.format = RenderingDevice.DATA_FORMAT_R8_UNORM; f.width = CAST_SIZE.x; f.height = CAST_SIZE.y; f.depth = CAST_SIZE.z
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	var raw := FileAccess.get_file_as_bytes(CAST).decompress(CAST_SIZE.x * CAST_SIZE.y * CAST_SIZE.z, FileAccess.COMPRESSION_GZIP)
	_cast = rd.texture_create(f, RDTextureView.new(), [raw])
	var mi := StarField.soft_image(); if mi == null: mi = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	var mf := RDTextureFormat.new(); mf.width = mi.get_width(); mf.height = mi.get_height(); mf.mipmaps = mi.get_mipmap_count() + 1; mf.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM; mf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	_milky = rd.texture_create(mf, RDTextureView.new(), [mi.get_data()])
	_ms = rd.texture_create(_fmt(32, 32), RDTextureView.new()); _air = rd.texture_create(_fmt(AIR.x, AIR.y), RDTextureView.new()); _none = rd.texture_create(_fmt(1, 1), RDTextureView.new())
	_map = rd.texture_create(_fmt(SIZE.x, SIZE.y, 3), RDTextureView.new())
	for i in 3: _layers.append(rd.texture_create_shared_from_slice(RDTextureView.new(), _map, i, 0, 1, RenderingDevice.TEXTURE_SLICE_2D))
	_ubo = rd.uniform_buffer_create(30 * 16); _cb = rd.storage_buffer_create(MOST * 32); _rb = rd.storage_buffer_create(8 * 32)
	_wear.call_deferred()
func _wear() -> void:
	tex.texture_rd_rid = _map; air_tex.texture_rd_rid = _air
	RenderingServer.global_shader_parameter_set("sky_map_tex", tex.get_rid()); RenderingServer.global_shader_parameter_set("sky_air_tex", air_tex.get_rid())

## The clouds of a mood, laid once: near ones by hand (angle from the sun, distance, width), the others in streets along the wind, small ones many, large ones few.
func wear(m: Dictionary) -> void:
	mood = m; _field = []; _rain = []; time_s = 0.0; _stale = true
	var c: Dictionary = m.get("clouds", {}); var f: Dictionary = c.get("field", {})
	var rng := RandomNumberGenerator.new(); rng.seed = int(c.get("seed", 1))
	var w := _wind(); var along := w.normalized() if w.length() > .01 else Vector2.RIGHT; var side := Vector2(-along.y, along.x)
	_span = 2000.0 * float(f.get("far_km", 30.0)); var n := int(f.get("count", 0)); var near := 1000.0 * float(f.get("near_km", 3.0))
	var streets: float = 1000.0 * float(f.get("street_km", 5.0)); var rows := maxi(int(_span / streets), 1); var tries := 0
	while _field.size() < n and tries < n * 30:
		tries += 1
		var row := rng.randi_range(0, rows - 1); var u := (row + .5 + .22 * rng.randfn()) * streets - _span / 2; var v := rng.randf_range(-_span / 2, _span / 2)
		u += 900.0 * sin(v / 6000.0 + row * 2.1)      # streets wander
		var big := pow(rng.randf(), 2.2); var wide := lerpf(float(f.get("small_m", 500.0)), float(f.get("large_m", 1600.0)), big)
		var p := along * v + side * u
		if p.length() < near + wide * .6: continue
		if .5 + .5 * sin(v / 2600.0 + row * 1.7) * cos(u / 7100.0 + v / 9000.0) < .25 + rng.randf() * .75: continue      # they gather where the air rises, and leave clear sky between
		var ok := true
		for o in _field: if Vector2(o.x, o.z).distance_to(p) < .55 * (o.w + wide): ok = false; break
		if not ok: continue
		var kinds: Array = f.get("kinds", ["humilis", "mediocris"]); var kind: String = kinds[mini(int(big * kinds.size() * 1.15), kinds.size() - 1)]
		_field.append(_cloud(p, float(c.get("base_m", 620.0)) * rng.randf_range(.97, 1.05), wide, kind, rng, true, float(f.get("thick", 1.0))))
	var hs: Array = c.get("near", [])
	for h in hs: _field.append({"rel": deg_to_rad(float(h.from_sun)), "far": 1000.0 * float(h.km), "x": 0.0, "z": 0.0, "base": float(h.get("base_m", c.get("base_m", 620.0))), "w": 1000.0 * float(h.wide_km),
			"body": KINDS[h.kind][int(h.get("pick", 0)) % KINDS[h.kind].size()], "turn": deg_to_rad(float(h.get("turn", 0.0))), "thick": float(h.get("thick", 1.0)), "wraps": false})
	for r in c.get("rain", []): _rain.append(r)
func _cloud(p: Vector2, base: float, wide: float, kind: String, rng: RandomNumberGenerator, wraps: bool, thick: float) -> Dictionary:
	return {"x": p.x, "z": p.y, "base": base, "w": wide, "body": KINDS[kind][rng.randi() % KINDS[kind].size()], "turn": rng.randf() * TAU, "thick": thick, "wraps": wraps}
func _wind() -> Vector2:
	var w: Dictionary = mood.get("wind", {}); return Vector2.from_angle(-deg_to_rad(float(w.get("toward", 40.0)))) * float(w.get("m_s", 6.0))      # counted as the sea counts its waves, from x toward -z: clouds and waves of one mood go one way (29 Dec: they parted by twice the angle)

## The colour of a moon's light, luminance 1. Moonlight is cool and blue (SkyClock.MOON_TINTS), but a moon that a mood paints warm ("moons": {"A": [r, g, b]}) also gives warm light: until 30 Dec it hung golden in the sky and lit its clouds blue
static func moon_hue(m: Dictionary, k: String) -> Color:
	var q: Array = m.get("moons", {}).get(k, []); var c: Color = SkyClock.MOON_TINTS[k] if q.is_empty() else Color(q[0], q[1], q[2])
	return c / (.2126 * c.r + .7152 * c.g + .0722 * c.b)
## The other moon beside the one that is the key light: its own path on the sea. "moons": {"path": .4} = how much of its light the path shows, {"path": [r, g, b]} = in this colour (the night eye and the film take warmth out of it, so it is given fuller than the face)
static func second_moon(st: Dictionary, m: Dictionary) -> Array:      # [where it stands and its light, lux; its colour; half its drawn width, radians]
	var k := "A" if float(st.A.horiz) < float(st.B.horiz) else "B"; var b: Dictionary = st[k]; var lux := 0.0
	if float(b.elev) > 0.0 and float(st.sun.elev) < -4.0: lux = SkyClock.beam_lux(b.elev) * float(b.toa) / SkyClock.STAR.toa_lux / maxf(sin(deg_to_rad(b.elev)), .02) * float(st.get("oc_beam_k", 1.0))
	var d := WorldRoot.to_godot(b.dir).normalized(); var c := moon_hue(m, k); var path = m.get("moons", {}).get("path", 1.0)
	if path is Array: c = Color(path[0], path[1], path[2])
	else: lux *= float(path)
	if lux < .005: lux = 0.0      # nobody would see it beside the bright moon's (the blue hour): the sea is spared the work
	return [Vector4(d.x, d.y, d.z, lux), Vector3(c.r, c.g, c.b), deg_to_rad(float(SkyClock.MOONS[0 if k == "A" else 1].drawn_deg) * WorldRoot.MOON_DRAWN_K * .5)]

## The light of this moment (SkyClock's state): the maps are drawn anew only where it has changed
func light(st: Dictionary, m: Dictionary) -> void:
	if m != mood: wear(m)
	var two := second_moon(st, m); RenderingServer.global_shader_parameter_set("sky_moon2", two[0]); RenderingServer.global_shader_parameter_set("sky_moon2_c", Vector4(two[1].x, two[1].y, two[1].z, two[2]))
	var src := []; _clear = maxf(float(SkyClock.sky_state(24.0 * float(st.days), 0.0, 24.0, SkyClock.MONTHS, {}, orbits_of(m)).skylux) - SkyClock.NIGHT_SKY_LUX, 1e-4)
	for k in ["sun", "A", "B"]:
		var b: Dictionary = st[k]; var up: Vector3 = WorldRoot.to_godot(b.dir)
		var on: bool = float(b.elev) > (-14.0 if k == "sun" else -4.0) and float(b.toa) > 0.0
		var col := Color.WHITE
		if k != "sun": col = moon_hue(m, k)
		if m.get("moons", {}).has(k): var air := WorldRoot.air_tint(float(b.elev)); col = Color(col.r / air.r, col.g / air.g, col.b / air.b); col = col / (.2126 * col.r + .7152 * col.g + .0722 * col.b)      # (the painted colour is the one seen from the sea; over the air the light still has the blue that the long way takes out)
		if k != "sun" and float(st.sun.elev) > -4.0: on = false      # by day the moons give nothing
		src.append([up, float(b.toa) if on else 0.0, col])
	var unit := pow(10.0, roundf(log(maxf(float(st.skylux), .003) / PI) / log(10.0)))
	var deck := maxf(float(st.skylux) - SkyClock.NIGHT_SKY_LUX, 2e-4) * 9.0 / (7.0 * PI) * float(mood.get("clouds", {}).get("deck", {}).get("light", 1.0))
	var turned: bool = st.has("sky") and not (st.sky as Basis).is_equal_approx(_sky); if turned: _sky = st.sky
	_night = st.get("night", [0.0, Vector3.ONE])
	if _src.is_empty() or turned or src != _src or unit != _unit or absf(deck - _deck_nits) > .002 * deck: _src = src; _unit = unit; _deck_nits = deck; _stale = true

func step(dt: float) -> void:      # once a frame
	if rd == null or _src.is_empty(): return
	if not still: time_s += dt
	if _stale: now(); return
	var n := (SIZE.x / PIECE.x) * (SIZE.y / PIECE.y)
	if _wind().length() < .01 or still: _push(); return
	if _fill < 0: _fill = 0; _p = _pack(2, SIZE); var c := _free_one(); _born[c] = time_s; RenderingServer.call_on_render_thread(_lists.bind(_clouds(), _rains()))
	var at := Vector2i(_fill % (SIZE.x / PIECE.x), _fill / (SIZE.x / PIECE.x)) * PIECE
	RenderingServer.call_on_render_thread(_draw.bind(_at(_p, at), _free_one(), PIECE))
	_fill += 1; _k = float(_fill) / n
	_push()
	if _fill >= n: _show = Vector2i(_show.y, _free_one()); _fill = -1; _k = 0.0; _push()
func now() -> void:
	_stale = false; _fill = -1; _show = Vector2i.ZERO; _born = [time_s, time_s, time_s]; _k = 0.0
	var rs := RenderingServer
	rs.call_on_render_thread(_lists.bind(_clouds(), _rains())); rs.call_on_render_thread(_draw.bind(_pack(0, Vector2i(32, 32)), -2, Vector2i(32, 32))); _gain = 1.0; _weighing = true; rs.call_on_render_thread(_draw.bind(_pack(1, AIR), -1, AIR)); rs.call_on_render_thread(_weigh); rs.force_sync(); _weighing = false; rs.call_on_render_thread(_draw.bind(_pack(1, AIR), -1, AIR))
	if has_clouds():
		var p := _pack(2, SIZE); var h := 32
		for i in SIZE.y / h: rs.call_on_render_thread(_draw.bind(_at(p, Vector2i(0, i * h)), 0, Vector2i(SIZE.x, h)))
	_push()
func _free_one() -> int: return 0 if _show.x != 0 and _show.y != 0 else (1 if _show.x != 1 and _show.y != 1 else 2)
func has_clouds() -> bool: return not _field.is_empty() or not _rain.is_empty() or mood.get("clouds", {}).has("deck") or mood.get("clouds", {}).has("cirrus") or mood.get("clouds", {}).has("alto")
func _push() -> void:
	var rs := RenderingServer; var w := _wind() / PLANE; var a: Vector2 = w * (time_s - _born[_show.x]); var b: Vector2 = w * (time_s - _born[_show.y])
	rs.global_shader_parameter_set("sky_map_k", Vector4(1.0 if has_clouds() else 0.0, _show.x, _show.y, smoothstep(0.0, 1.0, _k)))
	rs.global_shader_parameter_set("sky_map_drift", Vector4(a.x, a.y, b.x, b.y)); rs.global_shader_parameter_set("sky_map_unit", Vector4(_unit, float(mood.get("true_air", 1.0)), AIR.y, SIZE.y))
	rs.global_shader_parameter_set("sky_mist", mist(mood))
const RAIN_MIST := 1.0 / 75.0      # rain hangs between the eye and the far sea too: in a downpour (Rain.hard 1) the far sea is lost in it after so many metres (truly one or two km; but from a swimmer's eye that is a line two dots thick, and photographs of rain at sea are taken from higher up)
static func mist(m: Dictionary) -> float: var far := float(m.get("air", {}).get("mist_m", 0.0)); return (1.0 / far if far > 0.0 else 0.0) + RAIN_MIST * Rain.hard_of(float(m.get("rain", 0.0)))
func off() -> void: RenderingServer.global_shader_parameter_set("sky_moon2", Vector4.ZERO); RenderingServer.global_shader_parameter_set("sky_mist", 0.0); ShaderNumbers.put("sky_mood_on", 0.0); RenderingServer.global_shader_parameter_set("sky_map_k", OFF_K); RenderingServer.global_shader_parameter_set("sky_map_unit", OFF_UNIT)

## While the hours run by (adapters/godot/sky_pass.gd): the clouds stay where they were composed instead of swinging round with the sun, and thin away or gather (share 1 = as composed)
var hold_turn := NAN; var share := 1.0
var veil := 1.0      # the same for the high veils and the closed layer: they cross later, so the afterglow still finds the old ones (1 Jan: they changed from one picture to the next, a flicker at dusk)
func _sun_turn() -> float:
	if not is_nan(hold_turn): return hold_turn
	var s: Vector3 = _src[0][0] if _src[0][0].y > -.3 else (_src[2][0] if _src[2][0].y > _src[1][0].y else _src[1][0]); return atan2(s.z, s.x)
func _clouds() -> PackedFloat32Array:
	var all := []; var go := _wind() * time_s
	for c in _field:
		var p := Vector2(c.x, c.z) + go; var thick: float = c.thick
		if c.has("rel"): p = Vector2.from_angle(_sun_turn() + float(c.rel)) * float(c.far) + go
		elif c.wraps:
			p = Vector2(fposmod(p.x + _span / 2, _span) - _span / 2, fposmod(p.y + _span / 2, _span) - _span / 2)
			thick *= smoothstep(0.0, .1, .5 - maxf(absf(p.x), absf(p.y)) / _span)      # they come and go far away
		thick *= share
		if thick > .01: all.append([p.length(), PackedFloat32Array([p.x, c.base, p.y, c.w, c.body, c.turn, HEIGHTS[c.body], thick])])
	all.sort_custom(func(a, b): return a[0] < b[0])
	var out := PackedFloat32Array(); for a in all.slice(0, MOST): out.append_array(a[1])
	return out
func _rains() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var rs := _rain.duplicate(); rs.sort_custom(func(a, b): return float(a.km) < float(b.km))
	for r in rs.slice(0, 8): var p := Vector2.from_angle(_sun_turn() + deg_to_rad(float(r.from_sun))) * 1000.0 * float(r.km); out.append_array([p.x, p.y, 1000.0 * float(r.wide_km), float(r.get("base_m", 600.0)), float(r.get("strength", 1.0)) * share, float(r.get("slant", .4)), float(r.get("seed", 3.0)), float(r.get("dark", 0.0))])
	return out
func _pack(mode: int, size: Vector2i) -> PackedByteArray:
	var c: Dictionary = mood.get("clouds", {}); var a: Dictionary = mood.get("air", {}); var lit: Dictionary = c.get("light", {}); var ci: Dictionary = c.get("cirrus", {}); var al: Dictionary = c.get("alto", {}); var d: Dictionary = c.get("deck", {})
	var i := PackedInt32Array([0, 0, size.x, size.y, mode, _clouds().size() / 8, _rains().size() / 8, 0]); var w := _wind(); var f := PackedFloat32Array()
	for s in _src: f.append_array([s[0].x, s[0].y, s[0].z, s[1]])
	var mo: Array = lit.get("moon", [1, 1, 1]) if mode == 2 else [1, 1, 1]; var ml: float = .2126 * mo[0] + .7152 * mo[1] + .0722 * mo[2]      # "moon": the moons' light on the clouds alone, its colour (as bright as before): the long way through the air leaves it grey. Not for a moon with a colour of its own (moon_hue)
	var mm: Dictionary = mood.get("moons", {}); var own: float = mm.get("on_clouds", 1.0) if mode == 2 else 1.0      # "on_clouds": how much more of its light a moon with a colour of its own gives the clouds. They hang low, in the same light as the eye: they get the colour its face shows
	for n in 3:
		var q: Color = _src[n][2]
		if n > 0: var k: String = ["", "A", "B"][n]; q = (moon_hue(mood, k) * own if mode == 2 else q) if mm.has(k) else Color(q.r * mo[0] / ml, q.g * mo[1] / ml, q.b * mo[2] / ml)
		var glow: float = lit.get("glow", 1.0) if n == 0 else float(mm.get("in_air", .1)) if mm.has(["", "A", "B"][n]) else 0.0      # "in_air": how brightly the air round such a moon glows in its colour, beside the air's own "light"
		if n > 0 and glow > 0.0 and _weighing:      # (the mood's own colour and strength are off while the air is weighed, and such a moon's glow never had them: it goes on the scales as so much more)
			var own_t: Array = a.get("tint", [1, 1, 1]); q = Color(q.r / own_t[0], q.g / own_t[1], q.b / own_t[2]); glow /= float(a.get("light", 1.0))
		f.append_array([q.r, q.g, q.b, glow])
	f.append_array([a.get("haze", 1.0), 1.0 / _unit, a.get("ozone", 1.0), a.get("vivid", 1.0)])
	f.append_array([lit.get("sunny", 1.0), lit.get("shade", 1.0), lit.get("rim", 1.0), lit.get("shade_colour", 1.0)])
	f.append_array([c.get("soft", .02), c.get("wisps", .05), c.get("thick", 1.0), 1000.0 * float(a.get("sight_km", 30.0))])
	f.append_array([float(ci.get("amount", 0.0)) * veil, ci.get("stretch", 3.0), ci.get("size_m", 9000.0), ci.get("seed", 1.0)])
	f.append_array([float(al.get("amount", 0.0)) * veil, al.get("cover", .5), al.get("cell_m", 420.0), al.get("seed", 1.0)])
	f.append_array([d.get("cover", 0.0), float(d.get("thick", 4.0)) * veil, d.get("lump_m", 2600.0), d.get("relief", .6)])
	f.append_array([d.get("base_m", 900.0), _deck_nits / _unit, _sun_turn() + deg_to_rad(float(d.get("from_sun", 0.0))), float(d.get("spread", 0.0))])
	f.append_array([w.x, w.y, time_s, float(c.get("seed", 1)) * .17]); f.append_array([_gain, a.get("no_green", .6), mood.get("rainbow", 0.0), lit.get("inside", 1.0)]); var ti: Array = [1, 1, 1] if _weighing else a.get("tint", [1, 1, 1]); var tl := 1.0 if _weighing else float(a.get("light", 1.0)); f.append_array([ti[0] * tl, ti[1] * tl, ti[2] * tl, c.get("closed", 0.0)])
	var ns := StarField.asked(mood); var b := _sky.inverse(); var on := 0.0 if _weighing else 1.0 / _unit      # (rows: the world's axes to the stars')
	f.append_array([b.x.x, b.y.x, b.z.x, float(ns.milky) * on, b.x.y, b.y.y, b.z.y, 0.0, b.x.z, b.y.z, b.z.z, 0.0, ns.low[0] * on, ns.low[1] * on, ns.low[2] * on, float(lit.get("foot", 0.0)), ns.high[0] * on, ns.high[1] * on, ns.high[2] * on, 0.0])
	var gl: Array = ns.glow; for n in 3: var q: Array = gl[n] if n < gl.size() else [0, 0, 0, 0]; f.append_array([q[0] * on, q[1] * on, q[2] * on, deg_to_rad(q[3])])
	for n in 3: var q: Array = gl[n] if n < gl.size() else [0, 0, 0, 0, 0, 0, 0, 0]; f.append_array([deg_to_rad(q[4]), _sun_turn() + deg_to_rad(q[5]), q[6], q[7]])
	f.append_array([d.get("hang_m", 0.0), d.get("torn", 1.0), d.get("skin_m", 90.0), 0.0])
	return i.to_byte_array() + f.to_byte_array()
static func _at(p: PackedByteArray, at: Vector2i) -> PackedByteArray: var q := p.duplicate(); q.encode_s32(0, at.x); q.encode_s32(4, at.y); return q

func _lists(c: PackedFloat32Array, r: PackedFloat32Array) -> void:
	if c.size() > 0: rd.buffer_update(_cb, 0, c.size() * 4, c.to_byte_array())
	if r.size() > 0: rd.buffer_update(_rb, 0, r.size() * 4, r.to_byte_array())
func _draw(p: PackedByteArray, layer: int, size: Vector2i) -> void:      # layer: 0 to 2 the clouds, -1 the air, -2 the light scattered on
	if rd == null: return
	rd.buffer_update(_ubo, 0, p.size(), p)
	var us: Array[RDUniform] = []
	for b in [[0, _clamp, _cast], [1, _clamp, _ms if layer > -2 else _none], [2, _lin, _air if layer >= 0 else _none], [7, _lin, _milky]]:
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b[0]; u.add_id(b[1]); u.add_id(b[2]); us.append(u)
	for b in [[3, RenderingDevice.UNIFORM_TYPE_IMAGE, _layers[layer] if layer >= 0 else (_air if layer == -1 else _ms)], [4, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, _ubo], [5, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _cb], [6, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, _rb]]:
		var u := RDUniform.new(); u.uniform_type = b[1]; u.binding = b[0]; u.add_id(b[2]); us.append(u)
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_shader, 0, us), 0)
	rd.compute_list_dispatch(cl, (size.x + 7) / 8, (size.y + 7) / 8, 1); rd.compute_list_end()
func free_rd_later() -> void: RenderingServer.call_on_render_thread(free_rd)
func free_rd() -> void:
	if rd == null: return
	tex.texture_rd_rid = RID(); air_tex.texture_rd_rid = RID()
	for r in _layers + [_milky, _map, _air, _ms, _none, _cast, _ubo, _cb, _rb, _lin, _clamp, _pipe, _shader]: if r.is_valid(): rd.free_rid(r)
	rd = null
func _weigh() -> void:      # what the air as worked out gives on level ground, once per change of light (the clock stands still in play)
	if rd == null: return
	var im := Image.create_from_data(AIR.x, AIR.y, false, Image.FORMAT_RGBAH, rd.texture_get_data(_air, 0)); var sum := 0.0; var rgb := Vector3.ZERO
	for y in AIR.y:
		var t := float(y) / (AIR.y - 1); var e := t * t * PI / 2; var k := sin(e) * cos(e) * t * PI / (AIR.y - 1) * TAU / (AIR.x / 8.0)
		for x in range(0, AIR.x, 8): var c := im.get_pixel(x, y); sum += (.2126 * c.r + .7152 * c.g + .0722 * c.b) * k; rgb += Vector3(c.r, c.g, c.b) * k
	_gain = clampf(_clear / maxf(sum * _unit, 1e-9), .05, 8.0)
	var all: Vector3 = rgb * _unit * _gain + _night[1] * float(_night[0]); hue = all / maxf(.2126 * all.x + .7152 * all.y + .0722 * all.z, 1e-12)      # (black under a moonless sky, before the night had its own light)
