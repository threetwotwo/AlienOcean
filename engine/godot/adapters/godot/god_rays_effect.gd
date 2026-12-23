## God rays effect 0.1.0 (perf thread, 28 Nov 2026): the light shafts' sum along the view ray at half size each way, after the
## opaque pass and before the transparent one (look/god_rays_post.glsl), so look/underwater_view reads it per pixel instead of
## marching 20 steps of the light net for every pixel itself. Same maths (god_acc is pasted in from look/god_rays.gdshaderinc,
## one copy), a quarter of the pixels; the view picks among the 4 nearest half-size texels by path length, so shafts stay sharp
## against a near rock or fish (god_rays_half in the .gdshaderinc).
## WorldRoot owns it, feeds it the eye (cam), the still level and the sun under water, and switches the view to it with the
## global god_half (1 = this texture, 0 = the old per-pixel march: AO_GOD_HALF=0, or the effect off).
class_name GodRaysEffect
extends CompositorEffect

var cam := Vector3.ZERO        # the eye as the underwater view takes it: over the wave below it, clamped under the surface
var water_y := 0.0
var sun_w := Vector3.UP        # water_sun_w: the refracted sun's direction under water (toward the sun)
var max_path := 400.0
var frame8 := 0.0
var vis_m := 15.0              # the haze visibility weighting the sum (WorldRoot: 15 m lagoon .. 45 m over deep water)
var caus_on := true            # the light net's map is on (CausticsMap: water_caus_k.x)
var wide := 0.0                # the gain of the broad beams (look/god_rays god_wide)
var haze := 0.0                # the sunlit haze beside them (look/god_rays god_haze, SunMap.haze)
var sun_tex := RID()           # the sun map (SunMap.vp, RD texture) and its place (SunMap.org)
var sun_org := Vector4.ZERO
var shade_tex := RID()         # the movers' shade map (MoverShade, RD texture), its camera's clip matrix, place and beam
var shade_vp := Projection.IDENTITY
var shade_o := Vector4.ZERO
var shade_t := Vector4.ZERO
var rock_shade := false        # rock takes the sun out of the water behind it (needs floor_tex)
var floor_tex := RID()         # SeaFloorMap's height capture (RD texture) and water_floor_org
var floor_org := Vector4.ZERO
var active := false            # WorldRoot: the underwater view is drawn and the god rays are on
var caus_tex := RID()          # the map's RD texture (WorldRoot: RenderingServer.texture_get_rd_texture of CausticsMap's map)
var tex := Texture2DRD.new()   # the global god_tex (WorldRoot declares it)

var rd: RenderingDevice
var shader: RID
var pipeline: RID
var depth_sampler: RID
var caus_sampler: RID
var lin_sampler: RID
var ubo: RID
var out_rid := RID()
var out_size := Vector2i.ZERO
var _blank := RID()
var _retired := RID()          # the texture before the last resize, freed at the next one (the material has swapped by then)
static var GPU_MARKS := OS.get_environment("AO_GPU_MARKS") == "1"

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
	needs_motion_vectors = false
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [ubo, _blank, depth_sampler, caus_sampler, lin_sampler, pipeline, shader, out_rid, _retired]:
			if r.is_valid(): rd.free_rid(r)

## look/god_rays_post.glsl with god_acc and its constants pasted in from the shared .gdshaderinc files
static func source() -> String:
	var g := FileAccess.get_file_as_string("res://look/god_rays.gdshaderinc")
	var a := g.find("const float GOD_VIS"); var b := g.find("// The shafts in nits")
	var body := g.substr(a, b - a)
	var consts := ""
	var re := RegEx.create_from_string("(?m)^const float CAUS_(TILE|D0|DSTEP|TB_CELL) .*$")
	for f in ["res://look/caustic_waves.gdshaderinc", "res://look/caustics.gdshaderinc"]:
		var t := FileAccess.get_file_as_string(f)
		for m in re.search_all(t): consts += m.get_string() + "\n"
		for fn in ["vec2 caus_tb_x1(", "vec2 caus_tb_x2("]:
			var i := t.find(fn)
			if i >= 0: consts += t.substr(i, t.find("\n", i) - i) + "\n"
	consts += RegEx.create_from_string("(?m)^const float W_G .*$").search(FileAccess.get_file_as_string("res://look/water_physics.gdshaderinc")).get_string() + "\n"
	return FileAccess.get_file_as_string("res://look/god_rays_post.glsl").replace("//@GOD_ACC", consts + body)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = source()
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("god_rays_post: " + spirv.compile_error_compute); return
	shader = rd.shader_create_from_spirv(spirv)
	pipeline = rd.compute_pipeline_create(shader)
	var sd := RDSamplerState.new()   # depth: nearest (texelFetch)
	depth_sampler = rd.sampler_create(sd)
	var sl := RDSamplerState.new(); sl.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; sl.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	lin_sampler = rd.sampler_create(sl)
	var sc := RDSamplerState.new()
	sc.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; sc.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	sc.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; sc.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	caus_sampler = rd.sampler_create(sc)
	ubo = rd.uniform_buffer_create(21 * 16)
	var bf := RDTextureFormat.new(); bf.width = 1; bf.height = 1; bf.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM; bf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	_blank = rd.texture_create(bf, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])

static func _pack_mat(m: Projection, out: PackedFloat32Array) -> void:
	for c in 4:
		var col: Vector4 = m[c]
		out.append_array([col.x, col.y, col.z, col.w])

func _ok(t: RID) -> bool: return t.is_valid() and rd.texture_is_valid(t)

func _set_tex(r: RID) -> void:
	tex.texture_rd_rid = r

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid(): return
	if GPU_MARKS: rd.capture_timestamp("AO god rays (half size)")
	if not active or not caus_tex.is_valid() or not rd.texture_is_valid(caus_tex): return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var rsd := render_data.get_render_scene_data()
	if rsb == null or rsd == null: return
	var full := rsb.get_internal_size()
	if full.x == 0 or full.y == 0: return
	var hs := Vector2i((full.x + 1) / 2, (full.y + 1) / 2)
	if hs != out_size or not out_rid.is_valid():
		var fmt := RDTextureFormat.new()
		fmt.width = hs.x; fmt.height = hs.y; fmt.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		if _retired.is_valid(): rd.free_rid(_retired)
		_retired = out_rid
		out_rid = rd.texture_create(fmt, RDTextureView.new())
		out_size = hs
		_set_tex.call_deferred(out_rid)   # the material side swaps on the main thread; one frame on the old texture at a resize
	var f := PackedFloat32Array()
	_pack_mat(rsd.get_view_projection(0).inverse(), f)
	_pack_mat(Projection(rsd.get_cam_transform()), f)
	f.append_array([cam.x, cam.y, cam.z, frame8, water_y, sun_w.x, sun_w.y, sun_w.z, max_path, float(full.x), float(full.y), 1.0 if caus_on else 0.0, vis_m, wide, 1.0 if rock_shade and _ok(floor_tex) else 0.0, 1.0 if rock_shade and _ok(shade_tex) and shade_o.w > 0.5 else 0.0,
		floor_org.x, floor_org.y, floor_org.z, floor_org.w, sun_org.x, sun_org.y, sun_org.z, sun_org.w if _ok(sun_tex) else 0.0])
	_pack_mat(shade_vp, f)
	f.append_array([shade_o.x, shade_o.y, shade_o.z, shade_o.w, shade_t.x, shade_t.y, shade_t.z, MoverShade.BACK_M, haze, 0.0, 0.0, 0.0])
	rd.buffer_update(ubo, 0, f.size() * 4, f.to_byte_array())
	var u0 := RDUniform.new(); u0.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u0.binding = 0; u0.add_id(depth_sampler); u0.add_id(rsb.get_depth_layer(0))
	var u1 := RDUniform.new(); u1.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u1.binding = 1; u1.add_id(caus_sampler); u1.add_id(caus_tex)
	var u2 := RDUniform.new(); u2.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u2.binding = 2; u2.add_id(out_rid)
	var u3 := RDUniform.new(); u3.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; u3.binding = 3; u3.add_id(ubo)
	var u4 := RDUniform.new(); u4.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u4.binding = 4; u4.add_id(depth_sampler); u4.add_id(floor_tex if _ok(floor_tex) else _blank)
	var u5 := RDUniform.new(); u5.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u5.binding = 5; u5.add_id(lin_sampler); u5.add_id(sun_tex if _ok(sun_tex) else _blank)
	var u6 := RDUniform.new(); u6.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u6.binding = 6; u6.add_id(depth_sampler); u6.add_id(shade_tex if _ok(shade_tex) else _blank)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipeline)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(shader, 0, [u0, u1, u2, u3, u4, u5, u6]), 0)
	rd.compute_list_dispatch(cl, (hs.x + 7) / 8, (hs.y + 7) / 8, 1)
	rd.compute_list_end()
