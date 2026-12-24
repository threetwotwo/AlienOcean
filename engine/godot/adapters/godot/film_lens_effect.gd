## Film lens effect 0.1.0 (water and light thread, 24 Dec 2026): runs look/film_lens_post.glsl, the soft discs of a real camera's lens, on the
## finished light of the picture, before the AgX tonemapper and the anti-aliasing. For photos and key frame pictures only (WorldRoot.LENS_MM);
## off in play, where it is not run at all.
class_name FilmLensEffect
extends CompositorEffect

const SRC := &"film_lens_src"
const NEAR_Z := 0.25          # m: nothing in a picture so far stands closer and still counts
var open_m := 0.0             # how wide the opening is
var focus_m := 0.6
var frame8 := 0.0             # WorldRoot, each frame

var rd: RenderingDevice
var shader: RID
var pipeline: RID
var copy_shader: RID
var copy_pipeline: RID
var sampler: RID

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	enabled = false
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [sampler, pipeline, shader, copy_pipeline, copy_shader]:
			if r.is_valid(): rd.free_rid(r)

func _compile(code: String) -> RID:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = code
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("film lens: " + spirv.compile_error_compute); return RID()
	return rd.shader_create_from_spirv(spirv)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	shader = _compile(FileAccess.get_file_as_string("res://look/film_lens_post.glsl"))
	copy_shader = _compile(WaterlineEffect.COPY_GLSL)
	if not shader.is_valid() or not copy_shader.is_valid(): return
	pipeline = rd.compute_pipeline_create(shader); copy_pipeline = rd.compute_pipeline_create(copy_shader)
	sampler = rd.sampler_create(RDSamplerState.new())

static func _u(type: int, binding: int, ids: Array) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = type; u.binding = binding
	for i in ids: u.add_id(i)
	return u

func _run(pipe: RID, uniforms: RID, push: PackedByteArray, size: Vector2i) -> void:
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipe)
	rd.compute_list_bind_uniform_set(cl, uniforms, 0)
	if not push.is_empty(): rd.compute_list_set_push_constant(cl, push, push.size())
	rd.compute_list_dispatch(cl, (size.x + 7) / 8, (size.y + 7) / 8, 1)
	rd.compute_list_end()

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid() or open_m <= 0.0: return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rsb == null: return
	var size := rsb.get_internal_size()
	if size.x == 0 or size.y == 0: return
	if not rsb.has_texture(SRC, SRC):
		rsb.create_texture(SRC, SRC, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
			RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	for view in rsb.get_view_count():
		var color := rsb.get_color_layer(view); var copy := rsb.get_texture_slice(SRC, SRC, view, 0, 1, 1)
		var img := RenderingDevice.UNIFORM_TYPE_IMAGE; var tex := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		_run(copy_pipeline, UniformSetCacheRD.get_cache(copy_shader, 0, [_u(img, 0, [color]), _u(img, 1, [copy])]), PackedByteArray(), size)
		var m := render_data.get_render_scene_data().get_view_projection(view)
		var push := PackedFloat32Array([m.z.z, m.w.z, m.z.w, m.w.w, open_m * absf(m.y.y) * 0.5 * size.y, focus_m, frame8, NEAR_Z]).to_byte_array()
		_run(pipeline, UniformSetCacheRD.get_cache(shader, 0, [_u(img, 0, [color]), _u(tex, 1, [sampler, copy]), _u(tex, 2, [sampler, rsb.get_depth_layer(view)])]), push, size)
