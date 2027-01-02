## Sea mirror effect 0.1.0 (water and light thread, 22 Dec 2026): runs in the mirror camera of adapters/godot/sea_mirror.gd and keeps its
## picture with the water path in alpha (look/sea_mirror_post.glsl), so ONE capture gives look/sea_under both the light and the place of
## what the surface mirrors. The picture stays as it is while the mirror camera rests (it is drawn every second frame), with the matrix it was
## drawn by: the shader looks it up by places in the world, so an older picture is still in the right place.
class_name SeaMirrorEffect
extends CompositorEffect

var level := 0.0
var tex := Texture2DRD.new()      # the global water_mirror_tex
var rd: RenderingDevice
var shader: RID
var pipeline: RID
var near_s: RID
var ubo: RID
var out_rid := RID()
var out_size := Vector2i.ZERO
var _retired := []          # [the picture, its levels' views]: kept one size longer, a frame may still read it
## Its blurred copies (look/sea_mirror_mip.glsl), each half the size of the one before, the first half the picture's: blur = the light and how much of a texel saw
## anything (the global water_mirror_soft), way = the water path (water_mirror_way). Pictures of their own, not levels of the picture itself, whose alpha means
## something else: a sampler's mip bias (look/mip_bias.gdshaderinc) mixed the two, and the mirror of a dark rock went pale (23 Dec).
const COPIES := 5
var blur := Texture2DRD.new(); var way := Texture2DRD.new()
var _blur := RID(); var _way := RID()
var _blurs := []; var _ways := []      # one view a copy
var mip_shader: RID
var mip_pipe: RID
static var soft := float(OS.get_environment("AO_RIPPLE")) >= 0.0    # a surface asks for them (WorldRoot, level setting "ripple")

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for t: Texture2DRD in [tex, blur, way]: t.texture_rd_rid = RID()      # first out of the materials, all three: when one alone went, they were built again with two that were gone already (an error at the game's end, 24 Dec)
		for r in [ubo, near_s, pipeline, shader, mip_pipe, mip_shader, out_rid] + _blurs + _ways + [_blur, _way] + _retired:
			if r.is_valid(): rd.free_rid(r)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	shader = _compile("sea_mirror_post"); mip_shader = _compile("sea_mirror_mip")
	if not shader.is_valid() or not mip_shader.is_valid(): return
	pipeline = rd.compute_pipeline_create(shader); mip_pipe = rd.compute_pipeline_create(mip_shader)
	near_s = rd.sampler_create(RDSamplerState.new())
	ubo = rd.uniform_buffer_create(36 * 4)

func _compile(n: String) -> RID:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = FileAccess.get_file_as_string("res://look/%s.glsl" % n)
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error(n + ": " + spirv.compile_error_compute); return RID()
	return rd.shader_create_from_spirv(spirv)

func _set_tex(r: RID, b: RID, w: RID) -> void: tex.texture_rd_rid = r; blur.texture_rd_rid = b; way.texture_rd_rid = w

func _make(sz: Vector2i) -> void:
	var fmt := RDTextureFormat.new(); fmt.width = sz.x; fmt.height = sz.y; fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	for r: RID in _retired: rd.free_rid(r)
	_retired = _blurs + _ways + ([out_rid, _blur, _way] if out_rid.is_valid() else []); out_rid = rd.texture_create(fmt, RDTextureView.new()); out_size = sz; _blurs = []; _ways = []
	fmt.width = maxi(sz.x >> 1, 1); fmt.height = maxi(sz.y >> 1, 1); fmt.mipmaps = clampi(int(log(float(mini(sz.x, sz.y))) / log(2.0)) - 1, 1, COPIES)
	_blur = rd.texture_create(fmt, RDTextureView.new()); _way = rd.texture_create(fmt, RDTextureView.new())
	for m in fmt.mipmaps:
		_blurs.append(rd.texture_create_shared_from_slice(RDTextureView.new(), _blur, 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D))
		_ways.append(rd.texture_create_shared_from_slice(RDTextureView.new(), _way, 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D))

## As CortaoEffect.prepare: before there is a place. Until then it came when she first saw the surface from below, in mid-swim, and every material under water went to the graphics card again
func prepare(sz: Vector2i) -> void: RenderingServer.call_on_render_thread(_prepare.bind(sz))
func _prepare(sz: Vector2i) -> void:
	if rd != null and pipeline.is_valid() and sz != out_size: _make(sz); _set_tex(out_rid, _blur, _way)

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid(): return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	var rsd := render_data.get_render_scene_data()
	if rsb == null or rsd == null: return
	var sz := rsb.get_internal_size()
	if sz.x == 0 or sz.y == 0: return
	if sz != out_size or not out_rid.is_valid():
		_make(sz)
		_set_tex.call_deferred(out_rid, _blur, _way)
	var f := PackedFloat32Array()
	for m: Projection in [rsd.get_view_projection(0).inverse(), Projection(rsd.get_cam_transform())]:
		for c in 4: f.append_array([m[c].x, m[c].y, m[c].z, m[c].w])
	f.append_array([level, float(sz.x), float(sz.y), 0.0]); rd.buffer_update(ubo, 0, f.size() * 4, f.to_byte_array())
	var us: Array[RDUniform] = []
	for q in [[0, rsb.get_depth_layer(0)], [1, rsb.get_color_layer(0)]]:
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = q[0]; u.add_id(near_s); u.add_id(q[1]); us.append(u)
	var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; o.binding = 2; o.add_id(out_rid); us.append(o)
	var b := RDUniform.new(); b.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; b.binding = 3; b.add_id(ubo); us.append(b)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipeline)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(shader, 0, us), 0)
	rd.compute_list_dispatch(cl, (sz.x + 7) / 8, (sz.y + 7) / 8, 1)
	rd.compute_list_end()
	if not soft: return
	for m in _blurs.size():
		var s: Array[RDUniform] = []
		for q in [[0, _blurs[m - 1] if m > 0 else out_rid], [2, _ways[m - 1] if m > 0 else out_rid]]:
			var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = q[0]; u.add_id(near_s); u.add_id(q[1]); s.append(u)
		for q in [[1, _blurs[m]], [3, _ways[m]]]:
			var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = q[0]; u.add_id(q[1]); s.append(u)
		var k := PackedFloat32Array([1.0 if m == 0 else 0.0, 0.0, 0.0, 0.0]).to_byte_array(); cl = rd.compute_list_begin()
		rd.compute_list_bind_compute_pipeline(cl, mip_pipe)
		rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(mip_shader, 0, s), 0)
		rd.compute_list_set_push_constant(cl, k, k.size())
		rd.compute_list_dispatch(cl, ((sz.x >> (m + 1)) + 7) / 8, ((sz.y >> (m + 1)) + 7) / 8, 1)
		rd.compute_list_end()
