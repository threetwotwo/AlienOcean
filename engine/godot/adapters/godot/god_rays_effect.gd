## God rays effect 1.3.0 (25 Dec 2026): the light shafts under water at half size each way, after the opaque pass and before the transparent one.
## Each frame: the picture of the light at the surface round the eye (look/god_beams.glsl: the sand's net and the sun traced through the sea's waves, with mips), then the sums along
## the view rays (look/god_rays_post.glsl, whose maths is look/god_rays.gdshaderinc's own, pasted in). look/underwater_view and look/sea_under read them.
## WorldRoot owns it and feeds it; AO_GOD_HALF=0 = the sums per pixel in those two shaders instead (checks, adapters/godot/water_checks.gd).
class_name GodRaysEffect
extends CompositorEffect

const PX := 512                # the picture of the light at the surface
const NEAR_M := 48.0           # its width; it grows from DEEP_FROM metres of water to twice that at twice the depth, where the net has melted and beams are seen farther
const DEEP_FROM := 12.0
var cam := Vector3.ZERO        # the eye as the underwater view takes it: over the wave below it, clamped under the surface
var water_y := 0.0
var sun_w := Vector3.UP        # the refracted sun's direction under water (toward the sun)
var max_path := 400.0
var frame := 0.0               # moves the shade's look-up inside its step where frames are averaged, else 0
var org := Vector4.ZERO        # god_beam_org, god_beam_k, god_loss as WorldRoot gave them to the shaders too
var k := Vector4.ZERO
var loss := Vector4.ZERO
var net_tex := RID()           # CausticsMap's map, the sea's slopes (FftSea), the sun map and the two shade pictures: RD textures, empty = none
var sea_tex := RID()
var sea_patch := Vector2(21.4, 2.56)
var sea_way := 0.0             # how far a slope of 1 moves a ray on its way to the floor under the eye, m (look/god_beams.glsl far)
var sea_fine := 0.0            # the share of the waves under 0.7 m
var sun_tex := RID()
var sun_org := Vector4.ZERO
var sun_soft := 0.0            # m, over how much of the sun map a beam is spread (a level's "beam_soft")
var rock: Array = []           # [RD texture, clip from world, camera, beam] (RockShade), the same for movers (MoverShade)
var mover: Array = []
var rock_drawn := 0            # RockShade.drawn: its cells are made again only with a new picture
var soft := Vector4.ZERO       # god_soft: how a rock's shade widens
var spread := 0.0             # god_spread: how far a beam widens a metre down, by the ripples a level leaves out of its sea
var active := false            # off: nothing is drawn
var tex := Texture2DRD.new()   # the globals god_tex and god_beam_tex
var beam_tex := Texture2DRD.new()

var rd: RenderingDevice
var _pipe := {}; var _sh := {}
var _near: RID; var _lin: RID; var _wrap: RID; var _ubo: RID
var _blank: RID; var _blank_arr: RID
var _lit: RID                  # the rays' light, one whole number a texel of the picture
var _net: RID; var _net_mips: Array[RID] = []
var _beam: RID; var _beam_mips: Array[RID] = []
var _cells: Array[RID] = []    # rock, movers, and the picture between two steps: look/god_shade_cells.glsl
const CELLS := 64
var _cells_for := [RID(), -1]; var _cells_due := 0
const PATCH_PX := PX + 64
var _patch: RID; var _patch_mips: Array[RID] = []; var _patch_org := Vector4.ZERO; var patches_drawn := 0      # look/god_beams.glsl 4: drawn round the eye, 32 texels wider than the picture to each side
const SOFT_M := 3.0            # look/god_rays.gdshaderinc GOD_SOFT_M
var out_rid := RID(); var out_size := Vector2i.ZERO
var _retired := RID()          # the texture before the last resize, freed at the next one (the material has swapped by then)
static var GPU_MARKS := OS.get_environment("AO_GPU_MARKS") == "1"

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	needs_motion_vectors = false
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in _net_mips + _beam_mips + _cells + _patch_mips + [_patch, _ubo, _lit, _blank, _blank_arr, _net, _beam, _near, _lin, _wrap, out_rid, _retired] + _pipe.values() + _sh.values():
			if r.is_valid(): rd.free_rid(r)

static func source() -> String:
	var g := FileAccess.get_file_as_string("res://look/god_rays.gdshaderinc"); var a := g.find("\n//@GOD_SUM"); var b := g.find("\n//@GOD_END")
	return FileAccess.get_file_as_string("res://look/god_rays_post.glsl").replace("//@GOD_SUM_HERE", g.substr(a, b - a))

func _build(nm: String, code: String) -> void:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = code
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("SHADER ERROR %s: %s" % [nm, spirv.compile_error_compute]); return
	_sh[nm] = rd.shader_create_from_spirv(spirv); _pipe[nm] = rd.compute_pipeline_create(_sh[nm])

func _sampler(linear: bool, wrap: bool) -> RID:
	var s := RDSamplerState.new();
	if linear: s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; s.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	if wrap: s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	return rd.sampler_create(s)

func _image(px: int, mips: int, views: Array[RID]) -> RID:
	var f := RDTextureFormat.new(); f.width = px; f.height = px; f.mipmaps = mips; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t := rd.texture_create(f, RDTextureView.new())
	for m in mips: views.append(rd.texture_create_shared_from_slice(RDTextureView.new(), t, 0, m))
	return t

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	_build("sum", source()); _build("beams", FileAccess.get_file_as_string("res://look/god_beams.glsl")); _build("cells", FileAccess.get_file_as_string("res://look/god_shade_cells.glsl"))
	_near = _sampler(false, false); _lin = _sampler(true, false); _wrap = _sampler(true, true)
	_ubo = rd.uniform_buffer_create(28 * 16)
	_patch = _image(PATCH_PX, 1, _patch_mips)
	for i in 4: var one: Array[RID] = []; _cells.append(_image(CELLS, 1, one)); rd.free_rid(one[0])
	_net = _image(64, 7, _net_mips); _beam = _image(PX, 7, _beam_mips)
	var bf := RDTextureFormat.new(); bf.width = 1; bf.height = 1; bf.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM; bf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_blank = rd.texture_create(bf, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])
	var no := PackedByteArray(); no.resize(PX * PX * 4); _lit = rd.storage_buffer_create(no.size(), no); bf.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; bf.array_layers = 2; _blank_arr = rd.texture_create(bf, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0]), PackedByteArray([0, 0, 0, 0])])
	FirstPicture.hand_out(_set_tex.bind(beam_tex, _beam))

func _make(hs: Vector2i) -> void:
	var fmt := RDTextureFormat.new(); fmt.width = hs.x; fmt.height = hs.y; fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	if _retired.is_valid(): rd.free_rid(_retired)
	_retired = out_rid; out_rid = rd.texture_create(fmt, RDTextureView.new()); out_size = hs

## As CortaoEffect.prepare: the screen's size before there is a place
func prepare(full: Vector2i) -> void: RenderingServer.call_on_render_thread(_prepare.bind(Vector2i((full.x + 1) / 2, (full.y + 1) / 2)))
func _prepare(hs: Vector2i) -> void:
	if rd != null and hs != out_size and hs.x > 0 and hs.y > 0: _make(hs); _set_tex(tex, out_rid)

func _set_tex(to: Texture2DRD, r: RID) -> void: to.texture_rd_rid = r
func _ok(t: RID) -> bool: return t.is_valid() and rd.texture_is_valid(t)

static func _pack_mat(m: Projection, out: PackedFloat32Array) -> void:
	for c in 4: var q: Vector4 = m[c]; out.append_array([q.x, q.y, q.z, q.w])
static func _v4(v: Vector4, out: PackedFloat32Array) -> void: out.append_array([v.x, v.y, v.z, v.w])

func _tex(b: int, s: RID, t: RID, other: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(s); u.add_id(t if _ok(t) else other); return u
func _img(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = b; u.add_id(t); return u

func _buf(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = b; u.add_id(t); return u

func _step(cl: int, mode: int, src: RID, dst: RID, px: int) -> void:
	var tx := maxf(org.z, 0.01) / PX; var at := Vector2(roundf((org.x - _patch_org.x) / tx), roundf((org.y - _patch_org.y) / tx)) + Vector2(32, 32)
	var pc := PackedFloat32Array([org.x, org.y, tx * px if mode == 4 else org.z, float(mode), sun_org.x, sun_org.y, sun_org.z, sun_org.w if _ok(sun_tex) else 0.0, sea_patch.x, sea_patch.y, 1.0 if _ok(sea_tex) else 0.0, 1.0 if _ok(net_tex) else 0.0, sun_soft if mode == 2 else sea_way, sea_fine, at.x, at.y]).to_byte_array()
	var set_ := UniformSetCacheRD.get_cache(_sh.beams, 0, [_tex(0, _wrap, src, _blank), _tex(1, _wrap, sea_tex, _blank_arr), _tex(2, _lin, sun_tex, _blank), _img(3, dst), _buf(4, _lit), _tex(5, _near, _patch if mode == 2 else _blank, _blank)])
	rd.compute_list_bind_compute_pipeline(cl, _pipe.beams); rd.compute_list_bind_uniform_set(cl, set_, 0); rd.compute_list_set_push_constant(cl, pc, pc.size())
	rd.compute_list_dispatch(cl, (px + 7) / 8, (px + 7) / 8, 1)

## with AO_GPU_MARKS each step has its own row in the perf runner's table; else all of them share one list
func _mark(cl: int, what: String) -> int:
	if not GPU_MARKS: return cl
	rd.compute_list_end(); rd.capture_timestamp(what); return rd.compute_list_begin()

func _beams(cl: int) -> int:
	if _ok(net_tex):
		_step(cl, 0, net_tex, _net_mips[0], 64); rd.compute_list_add_barrier(cl)
		for m in range(1, 7): _step(cl, 1, _net_mips[m - 1], _net_mips[m], 64 >> m); rd.compute_list_add_barrier(cl)
		var tx := org.z / PX
		if patches_drawn == 0 or org.z != _patch_org.z or maxf(absf(org.x - _patch_org.x), absf(org.y - _patch_org.y)) > 32.4 * tx: _patch_org = org; patches_drawn += 1; _step(cl, 4, _net, _patch_mips[0], PATCH_PX)
	cl = _mark(cl, "AO god rays: traced rays")
	if _ok(sea_tex): _step(cl, 3, _net, _beam_mips[0], PX)
	rd.compute_list_add_barrier(cl); cl = _mark(cl, "AO god rays: their picture")
	_step(cl, 2, _net, _beam_mips[0], PX); rd.compute_list_add_barrier(cl)
	for m in range(1, 7): _step(cl, 1, _beam_mips[m - 1], _beam_mips[m], PX >> m); rd.compute_list_add_barrier(cl)
	return cl

## the shade picture's cells: what stands in each and round it, as far as a soft shade reaches
func _cell(cl: int, src: RID, dst: RID, size_m: float) -> void:
	rd.compute_list_bind_compute_pipeline(cl, _pipe.cells)
	for i in 3:
		rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_sh.cells, 0, [_tex(0, _near, [src, _cells[2], _cells[3]][i], _blank), _img(1, [_cells[2], _cells[3], dst][i])]), 0)
		var pc := PackedInt32Array([i, ceili(SOFT_M * CELLS / size_m) + 1, 0, 0]).to_byte_array(); rd.compute_list_set_push_constant(cl, pc, pc.size())
		rd.compute_list_dispatch(cl, CELLS / 8, CELLS / 8, 1); rd.compute_list_add_barrier(cl)

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or _pipe.size() < 3: return
	if GPU_MARKS: rd.capture_timestamp("AO god rays (half size)")
	if not active or FirstPicture.small: return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD; var rsd := render_data.get_render_scene_data()
	if rsb == null or rsd == null: return
	var full := rsb.get_internal_size()
	if full.x == 0 or full.y == 0: return
	var hs := Vector2i((full.x + 1) / 2, (full.y + 1) / 2)
	if hs != out_size or not out_rid.is_valid():
		_make(hs)
		_set_tex.call_deferred(tex, out_rid)   # the material side swaps on the main thread; one frame on the old texture at a resize
	var f := PackedFloat32Array(); var r: Array = rock if rock.size() == 4 and _ok(rock[0]) else [RID(), Projection.IDENTITY, Vector4.ZERO, Vector4.ZERO]; var mv: Array = mover if mover.size() == 4 and _ok(mover[0]) else [RID(), Projection.IDENTITY, Vector4.ZERO, Vector4.ZERO]
	_pack_mat(rsd.get_view_projection(0).inverse(), f); _pack_mat(Projection(rsd.get_cam_transform()), f); _pack_mat(r[1], f); _pack_mat(mv[1], f)
	f.append_array([cam.x, cam.y, cam.z, frame, water_y, sun_w.x, sun_w.y, sun_w.z, max_path, float(full.x), float(full.y), MoverShade.BACK_M])
	for v in [org, k, loss, r[2], r[3], mv[2], mv[3], soft, Vector4(spread, 0.0, 0.0, 0.0)]: _v4(v, f)
	rd.buffer_update(_ubo, 0, f.size() * 4, f.to_byte_array())
	var u5 := RDUniform.new(); u5.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; u5.binding = 5; u5.add_id(_ubo)
	if _ok(sea_tex): rd.buffer_clear(_lit, 0, PX * PX * 4)
	var cl := _beams(rd.compute_list_begin()); cl = _mark(cl, "AO god rays: shade cells")
	if _cells_for != [r[0], rock_drawn]: _cells_for = [r[0], rock_drawn]; _cells_due = 3      # (the picture itself may come a frame or two after its order)
	if _cells_due > 0 and _ok(r[0]): _cells_due -= 1; _cell(cl, r[0], _cells[0], RockShade.SIZE_M)
	if _ok(mv[0]): _cell(cl, mv[0], _cells[1], MoverShade.SIZE_M)
	cl = _mark(cl, "AO god rays: along the view"); rd.compute_list_bind_compute_pipeline(cl, _pipe.sum)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_sh.sum, 0, [_tex(0, _near, rsb.get_depth_layer(0), _blank), _tex(1, _lin, _beam, _blank), _tex(2, _near, r[0], _blank), _tex(3, _near, mv[0], _blank), _img(4, out_rid), u5, _tex(6, _near, _cells[0], _blank), _tex(7, _near, _cells[1], _blank)]), 0)
	rd.compute_list_dispatch(cl, (hs.x + 7) / 8, (hs.y + 7) / 8, 1)
	rd.compute_list_end()
