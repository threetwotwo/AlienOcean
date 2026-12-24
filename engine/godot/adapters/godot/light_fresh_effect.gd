class_name LightFreshEffect
extends CompositorEffect
## Moving light keeps its newest frame under FSR 2 (look/light_fresh.glsl, where the why stands). Runs after AgxEffect, which writes the alpha FSR 2 reads, and before SeaFreshEffect.
## Needs the sun worked out once a pixel (SunScreenEffect); without it only the rim is done. Does nothing without FSR 2. AO_LIGHT_FRESH=0 = off.
static var ON := OS.get_environment("AO_LIGHT_FRESH") != "0"
## A change of the light by 1 / GAIN from one frame to the next takes all of the newest frame (1 = the sun's mean)
static var GAIN := float(OS.get_environment("AO_LIGHT_FRESH_GAIN")) if OS.get_environment("AO_LIGHT_FRESH_GAIN") != "" else 10.0
const RIM := 2.0      # drawn pixels
var sun: SunScreenEffect
var rd: RenderingDevice
var shader: RID; var pipeline: RID; var near_s: RID
var before := RID(); var _size := Vector2i.ZERO; var _at := -10; var _clip := Projection.IDENTITY      # the light a frame ago, when that was, and the eye's clip space then

func _init(sun_: SunScreenEffect) -> void:
	sun = sun_
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r: RID in [pipeline, shader, near_s, before]: if r.is_valid(): rd.free_rid(r)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/light_fresh.glsl")
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("light_fresh: " + spirv.compile_error_compute); return
	shader = rd.shader_create_from_spirv(spirv); pipeline = rd.compute_pipeline_create(shader); near_s = rd.sampler_create(RDSamplerState.new())

func _tex(b: int, s: RID, t: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(s); u.add_id(t); return u

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid() or not ON: return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD; var rsd := render_data.get_render_scene_data()
	if rsb == null or rsd == null or rsb.get_view_count() != 1 or rsb.get_scaling_3d_mode() != RenderingServer.VIEWPORT_SCALING_3D_MODE_FSR2: return
	var sz := rsb.get_internal_size(); var frame := Engine.get_frames_drawn()
	var lit := sun != null and sun.out_rid.is_valid() and sun._size == sz and frame - sun.drawn_at <= 1
	if not before.is_valid() or _size != sz:
		if before.is_valid(): rd.free_rid(before)
		var fmt := RDTextureFormat.new(); fmt.width = sz.x; fmt.height = sz.y; fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
		fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		before = rd.texture_create(fmt, RDTextureView.new()); _size = sz; _at = -10
	var known := lit and frame - _at <= 1      # else there is no frame before this one to compare with
	var clip := rsd.get_view_projection(0) * Projection(rsd.get_cam_transform().affine_inverse())
	var depth := rsb.get_texture(&"render_buffers", &"back_depth") if rsb.has_texture(&"render_buffers", &"back_depth") else rsb.get_depth_layer(0)
	var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; o.binding = 3; o.add_id(rsb.get_color_layer(0))
	var k := PackedFloat32Array(); GodRaysEffect._pack_mat(_clip * clip.inverse(), k); k.append_array([sz.x, sz.y, GAIN if known else 0.0, RIM])
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipeline)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(shader, 0, [_tex(0, near_s, depth), _tex(1, near_s, sun.out_rid if lit else before), _tex(2, near_s, before), o]), 0)
	rd.compute_list_set_push_constant(cl, k.to_byte_array(), 80)
	rd.compute_list_dispatch(cl, (sz.x + 7) / 8, (sz.y + 7) / 8, 1)
	rd.compute_list_end()
	if lit: rd.texture_copy(sun.out_rid, before, Vector3.ZERO, Vector3.ZERO, Vector3(sz.x, sz.y, 1), 0, 0, 0, 0); _at = frame; _clip = clip
