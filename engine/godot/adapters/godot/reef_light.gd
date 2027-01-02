## Reef light 0.1.0 (water and light thread, 22 Dec 2026): the lagoon's bounced light, our own, in place of Godot's SDFGI near the seabed.
## Root cause it answers: SDFGI puts its light points in a 3D lattice 1.6 m apart round the eye; in a reef 2.4 m deep many of them sit in sand or
## rock and read black, so a shaded wall got 1/7 to 1/10 of the light it should (measured with one box on sand, and in an empty Godot
## project). Here the points stand 0.5 m apart in the water only, and look out through the shapes that are really there: the floor map's tops
## and the solid stretches under them (adapters/godot/sea_floor_map.gd, reef_shape.gd). What each ray meets is the lagoon's own light: sky through Snell's window, the
## surface's total reflection, the drawn sunlit floor, walls lit by this grid's last result (look/reef_light.glsl). Materials read it with
## w_fill_here (look/reef_light.gdshaderinc). Still light: once settled it costs nothing until the eye has moved or the hour changed.
class_name ReefLight
extends RefCounted

const NX := 64                  # points in x and z
const RAYS := 96                # rays per point and pass: the same ones every pass, so a pass changes only what the light changed (with other
                                # rays each time the shade under a ledge moved by up to 12 % a pass while the eye swam on; now under 1 %)
const PASSES := 6               # passes until it rests: each one also carries the light one bounce further
const SLICES := 2               # a layer is drawn in this many frames
const SNAP := 4                 # the grid moves with the eye in steps of this many points
var spacing := 0.7              # m between points: 64 reach 22 m round the eye
var layers := 8                 # points in height
var step_y := 0.35              # m between layers (wider where the water is deeper than the lagoon)
var tex := Texture3DRD.new()    # the global reef_light_tex
var rd: RenderingDevice
var _shader: RID
var _pipe: RID
var _s_near: RID
var _s_lin: RID
var _ubo: RID
var main_rid := RID()
var _work := RID()
var _pass := PASSES             # the pass running now (PASSES = at rest)
var _layer := 0
var _slice := 0
var _fresh := 0                 # passes left of a start from nothing (all layers in one frame)
var _centre := Vector2(INF, INF)
var _version := -1
var _light := PackedFloat32Array()
var _ref := Vector3.ZERO        # open sand's light (nits) the grid's values belong to
## Rows at the grid's rim (points: -x, -z, +x, +z) that came in empty when it moved and have no light yet: materials let go of the grid before them (reef_light_rim). They took them for cracks no
## light gets into, and a fast ship, whose grid moved on before a round was through, flew over a dark zigzag of cells (27 Dec 2026)
var rim := Vector4.ZERO
var _empty := Vector4.ZERO      # those that are empty now; rim closes in on them softly
const RIM_BACK := Vector2(0.5, 0.08)      # points a picture, and what share of the way
static func _since(ref: Vector3, then: Vector3) -> Vector3: return ref / then.max(Vector3.ONE * 1e-6)
var _p := {}                    # what the passes of this round are drawn with

static func source() -> String:
	var s := FileAccess.get_file_as_string("res://look/reef_light.glsl")
	return s.substr(s.find("#version"))

func setup(on_ready := Callable()) -> void:
	RenderingServer.call_on_render_thread(_init_rd.bind(on_ready))

func _init_rd(on_ready: Callable) -> void:
	if rd == null: rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = source()
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("reef_light: " + spirv.compile_error_compute); return
	_shader = rd.shader_create_from_spirv(spirv); _pipe = rd.compute_pipeline_create(_shader)
	_s_near = rd.sampler_create(RDSamplerState.new())
	var sl := RDSamplerState.new(); sl.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; sl.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_s_lin = rd.sampler_create(sl)
	_ubo = rd.uniform_buffer_create(15 * 16)
	var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_3D
	f.width = NX; f.height = NX; f.depth = layers * 6; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	main_rid = rd.texture_create(f, RDTextureView.new()); _work = rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(main_rid, Color(0, 0, 0, 0), 0, 1, 0, 1); rd.texture_clear(_work, Color(0, 0, 0, 0), 0, 1, 0, 1)
	if on_ready.is_valid(): on_ready.call()
	FirstPicture.hand_out(_set_tex.bind(main_rid))

func _set_tex(r: RID) -> void:
	tex.texture_rd_rid = r; ready = true

var ready := false
var _jumped := false            # the light jumped while the maps were being drawn

func _rescale(ref: Vector3, ratio: Vector3) -> void:   # the whole grid x ratio: it follows the lagoon's light on open sand
	var q := _p.duplicate(); q["mean"] = Vector3.ZERO; q["rescale"] = ratio; _ref = ref
	RenderingServer.call_on_render_thread(dispatch.bind(q, -1, 0, layers))

## main thread, each frame. fm: the floor map; eye; s: water_y, floor_y, sun (toward it, refracted), sun_e, sun_loss, sky_e, loss, sand_nits
func step(fm: SeaFloorMap, eye: Vector3, s: Dictionary) -> void:
	if ready and rim != _empty:
		var r := rim; for i in 4: r[i] = move_toward(rim[i], _empty[i], RIM_BACK.x + RIM_BACK.y * absf(rim[i] - _empty[i]))
		_set_rim(r)
	if not ready or fm == null or fm.version == 0 or fm.light_of == Vector3.ZERO: return   # (a map drawn before the world had its light tells nothing)
	var cell := spacing * SNAP
	var c := (Vector2(eye.x, eye.z) / cell).round() * cell
	var l := PackedFloat32Array([s.water_y, s.floor_y]); for k in ["sun", "sun_e", "sky_e"]: l.append_array([s[k].x, s[k].y, s[k].z])
	var changed := l.size() != _light.size()
	for i in l.size(): if not changed and absf(l[i] - _light[i]) > (0.05 if i < 2 else 0.02 if i < 5 else 0.03 * maxf(absf(l[i]), absf(_light[i]))): changed = true
	# what is kept from before (the grid, the floor map's radiance) was lit by the old light: it follows the lagoon's light by the ratio on
	# open sand, so a jump of the hour leaves nothing of the noon behind (22 Dec: 13 % of it stayed, and night came out white)
	var ref: Vector3 = (s.sand_nits as Vector3).max(Vector3.ONE * 1e-6)
	if _ref == Vector3.ZERO: _ref = ref
	var ratio := ref / _ref; var jump := maxf(ratio[ratio.max_axis_index()], 1.0 / ratio[ratio.min_axis_index()]) > 1.5 or _jumped
	if fm.changing():      # the maps are half drawn: no rays now, but a new map must not be lit by the grid's old light
		if jump and not _jumped and not _p.is_empty(): _rescale(ref, ratio); _jumped = true
		return
	_jumped = false
	var moved := c.distance_to(_centre) > 0.5 * cell
	var far := _light.is_empty() or c.distance_to(_centre) > 0.5 * NX * spacing
	if moved and not far and not jump and _layer + _slice > 0: moved = false; c = _centre      # the round that runs comes first: begun anew at each step, none was ever through at a ship's speed
	if moved or changed or jump or fm.version != _version:
		var maps := fm.rd_maps()
		if maps.is_empty() or fm.centre.x == INF: return
		if moved:
			var dx := NX if far else roundi((c.x - _centre.x) / spacing); var dz := NX if far else roundi((c.y - _centre.y) / spacing)
			RenderingServer.call_on_render_thread(_scroll.bind(dx, dz)); _empty = _shift(_empty, dx, dz); _set_rim(_shift(rim, dx, dz))
		_centre = c; _version = fm.version; _light = l
		if moved or jump: _layer = 0; _slice = 0          # (a light that only drifts lets the round run on: time running fast must not hold the upper layers back)
		if far or jump: _fresh = PASSES; _pass = 0
		else: _pass = mini(_pass, 3)          # from pass 3 on each one weighs a half: the old light turns into the new one without a jump
		var org: Vector2 = fm.org_now
		_p = s.duplicate(); _p["maps"] = maps; _p["map_org"] = Vector3(org.x, org.y, fm.size_m); _p["centre"] = c
		_p["base_y"] = float(s.floor_y) + 0.15
		var rs := RenderingServer
		rs.global_shader_parameter_set("reef_light_org", Vector4(c.x, c.y, spacing, 1.0 if on else 0.0))
		rs.global_shader_parameter_set("reef_light_lay", Vector4(_p.base_y, step_y, layers, NX))
	if _layer == 0 and _slice == 0 and not _p.is_empty() and (ratio - Vector3.ONE).length() > 0.01:
		_rescale(ref, ref / _ref)
	if _pass >= PASSES + (4 if _fresh > 0 else 0):
		if _fresh > 0: fm.refresh()           # settled from nothing: the map was drawn without this fill, so once more
		_fresh = 0; return
	_p["rescale"] = _since(ref, fm.light_of)
	_p["mean"] = fm.mean_nits * _since(ref, fm.mean_light) * s.get("untint", Vector3.ONE) if fm.mean_light != Vector3.ZERO else s.sand_nits
	if _fresh > 0: RenderingServer.call_on_render_thread(dispatch.bind(_p, _pass, 0, layers)); _layer = layers
	else:
		RenderingServer.call_on_render_thread(dispatch.bind(_p, _pass, _layer, 1, _slice)); _slice += 1
		if _slice >= SLICES: _slice = 0; _layer += 1
	if _layer >= layers:
		_layer = 0; _pass += 1; _empty = Vector4.ZERO
		if _fresh > 0: _set_rim(_empty)

static func _shift(r: Vector4, dx: int, dz: int) -> Vector4: return (r + Vector4(-dx, -dz, dx, dz)).clamp(Vector4.ZERO, Vector4.ONE * NX)
func _set_rim(r: Vector4) -> void: rim = r; RenderingServer.global_shader_parameter_set("reef_light_rim", r)

## every light of the grid worked out again (a lever changed how the water carries it)
func again() -> void: _light = PackedFloat32Array(); _version = -1

var on := true
func set_on(v: bool) -> void:
	on = v
	if _centre.x != INF: RenderingServer.global_shader_parameter_set("reef_light_org", Vector4(_centre.x, _centre.y, spacing, 1.0 if on else 0.0))

## render thread: the grid moved by dx, dz points: keep what still lies inside it, the rest is empty (a 0) until the next pass
func _scroll(dx: int, dz: int) -> void:
	var d := layers * 6; var w := NX - absi(dx); var h := NX - absi(dz)
	if w > 0 and h > 0:
		rd.texture_copy(main_rid, _work, Vector3(maxi(dx, 0), maxi(dz, 0), 0), Vector3(maxi(-dx, 0), maxi(-dz, 0), 0), Vector3(w, h, d), 0, 0, 0, 0)
	rd.texture_clear(main_rid, Color(0, 0, 0, 0), 0, 1, 0, 1)
	if w > 0 and h > 0:
		var o := Vector3(maxi(-dx, 0), maxi(-dz, 0), 0)
		rd.texture_copy(_work, main_rid, o, o, Vector3(w, h, d), 0, 0, 0, 0)

## p: maps (RD textures light, top, solid stretches), map_org (Vector3 x, z, size), centre (Vector2), base_y, water_y, floor_y, sun (Vector3), sun_e, sun_loss, sky_e, loss, glow (with glow_g), mean (Vector3)
func pack(p: Dictionary, pass_k: int, layer0: int, slice := -1) -> PackedByteArray:
	var f := PackedFloat32Array([p.map_org.x, p.map_org.y, p.map_org.z, 0.5, p.centre.x, p.centre.y, spacing, step_y]).to_byte_array()
	f.append_array(PackedInt32Array([NX, NX, layers, layer0]).to_byte_array())
	var v := func(a: Vector3, w: float) -> PackedByteArray: return PackedFloat32Array([a.x, a.y, a.z, w]).to_byte_array()
	f.append_array(PackedFloat32Array([p.water_y, p.base_y, 1.0 if pass_k < 3 else 0.5, float(RAYS)]).to_byte_array())
	f.append_array(v.call(p.sun, 0.0)); f.append_array(v.call(p.sun_e, 0.0)); f.append_array(v.call(p.sun_loss, 0.0))
	f.append_array(v.call(p.sky_e, p.floor_y)); f.append_array(v.call(p.loss, 0.0)); f.append_array(v.call(p.mean, float(NX / SLICES * maxi(slice, 0))))
	f.append_array(v.call(p.get("untint", Vector3.ONE), float(p.floor_y) + 0.3))
	f.append_array(v.call(p.get("glow", Vector3.ZERO), float(p.get("glow_g", 0.0))))
	var k: Vector3 = p.get("rescale", Vector3.ONE); f.append_array(v.call(k, 1.0 if pass_k < 0 else 0.0))
	return f

## render thread: draw `count` layers (or one slice of one layer: rows) of pass pass_k from layer0 into the work texture; after the last layer copy it to the one the materials read
func dispatch(p: Dictionary, pass_k: int, layer0: int, count: int, slice := -1) -> void:
	if rd == null or not _pipe.is_valid(): return
	var b := pack(p, pass_k, layer0, slice); rd.buffer_update(_ubo, 0, b.size(), b)
	var us := []
	for i in 3:
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = i; u.add_id(_s_near); u.add_id(p.maps[i]); us.append(u)
	var u3 := RDUniform.new(); u3.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u3.binding = 3; u3.add_id(_s_lin); u3.add_id(main_rid); us.append(u3)
	var u4 := RDUniform.new(); u4.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u4.binding = 4; u4.add_id(_work); us.append(u4)
	var u5 := RDUniform.new(); u5.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; u5.binding = 5; u5.add_id(_ubo); us.append(u5)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipe)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_shader, 0, us) if rd == RenderingServer.get_rendering_device() else rd.uniform_set_create(us, _shader, 0), 0)
	rd.compute_list_dispatch(cl, (NX + 3) / 4, (NX / (SLICES if slice >= 0 else 1) + 3) / 4, count)
	rd.compute_list_end()
	if layer0 + count >= layers and (slice < 0 or slice == SLICES - 1):
		rd.texture_copy(_work, main_rid, Vector3.ZERO, Vector3.ZERO, Vector3(NX, NX, layers * 6), 0, 0, 0, 0)

func free_rd() -> void:
	if rd == null: return
	tex.texture_rd_rid = RID()
	for r in [_ubo, _s_near, _s_lin, _pipe, _shader, main_rid, _work]:
		if r.is_valid(): rd.free_rid(r)
