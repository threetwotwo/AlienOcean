class_name SeaFreshEffect
extends CompositorEffect
## Water keeps its newest frame (look/sea_fresh.glsl): takes the water's surface out of the smoothing over time, TAA's or FSR 2's. Runs after AgxEffect, which writes the alpha FSR 2 reads.
## With TAA the surface must also be drawn with a still lens (look/still_lens.gdshaderinc); settings() says so to the shaders. AO_SEA_FRESH=0 = off, the look before.
static var ON := OS.get_environment("AO_SEA_FRESH") != "0"
## FSR 2 takes the water's drawn points a little beside each other every frame, so a surface that is all newest frame trembles: how much of the newest frame it keeps there (its reactive value)
static var FSR2_SHARE := float(OS.get_environment("AO_SEA_FRESH_SHARE")) if OS.get_environment("AO_SEA_FRESH_SHARE") != "" else 0.6
## How much of a drawn pixel one read of the waves covers (look/sea_waves.gdshaderinc sea_px); finer waves are averaged in the shader, not broken into dashes. Drawn at 0.42 of 2704 x 1696 and
## enlarged (24 Dec): 0.42 = hard little steps, 0.7 = busy thin lines, 1.5 = the broad calm ripples of the picture Gary picked, clean and without TAA's smear; 2.2 loses the far ones. AO_SEA_PX = another
static var FINEST := float(OS.get_environment("AO_SEA_PX")) if OS.get_environment("AO_SEA_PX") != "" else 1.5
## how far over and under the still level a wave still is a wave (x Hs, and m): a crest hardly ever passes 1.1 Hs. (It was the 2 Hs + 1 m the surface keeps the eye clear of: in a lagoon every clear fin
## in the upper metre was taken for water, and its edge stood in steps, 1 Jan)
const WAVE_HS := 1.5; const WAVE_PAD := 0.05
## Only with the eye under water: from the air the surface keeps the smoothing it was approved with (the lagoon's two waterline views, tests/run_look_check.sh)
static var under := false
static var _said := Vector2(-1.0, -1.0)
var rd: RenderingDevice
var shader: RID
var pipeline: RID
var near_s: RID

static func declare_globals() -> void:
	if Engine.has_meta("sea_fresh_globals"): return
	RenderingServer.global_shader_parameter_add("lens_still", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	Engine.set_meta("sea_fresh_globals", true)

## Every frame, for the viewport the eye looks through: does TAA move the lens, and how fine are the waves drawn
static func settings(vp: Viewport, eye_under: bool) -> void:
	under = eye_under
	var now := Vector2(1.0 if still(vp) else 0.0, FINEST if ON else 1.0)
	if now == _said: return
	_said = now
	RenderingServer.global_shader_parameter_set(&"lens_still", now.x); RenderingServer.global_shader_parameter_set(&"sea_px", now.y)

## The water of this viewport is this frame's alone, drawn with a lens that TAA doesn't move: nothing in it may change from frame to frame by itself (a noise that steps on, as the sun shafts')
static func still(vp: Viewport) -> bool:
	var m := vp.scaling_3d_mode
	var up := vp.scaling_3d_scale < 0.999 and (m == Viewport.SCALING_3D_MODE_FSR2 or m == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL)
	return ON and under and vp.use_taa and not up

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r: RID in [pipeline, shader, near_s]: if r.is_valid(): rd.free_rid(r)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/sea_fresh.glsl")
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("sea_fresh: " + spirv.compile_error_compute); return
	shader = rd.shader_create_from_spirv(spirv); pipeline = rd.compute_pipeline_create(shader); near_s = rd.sampler_create(RDSamplerState.new())

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid() or not ON or not under: return
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if rsb == null or rsb.get_view_count() != 1 or not rsb.has_texture(&"render_buffers", &"back_depth"): return
	var fsr2 := rsb.get_scaling_3d_mode() == RenderingServer.VIEWPORT_SCALING_3D_MODE_FSR2
	if not fsr2 and not rsb.get_use_taa() or not rsb.has_texture(&"render_buffers", &"velocity"): return
	var sz := rsb.get_internal_size()
	var us: Array[RDUniform] = []
	for q in [[0, rsb.get_depth_layer(0)], [1, rsb.get_texture(&"render_buffers", &"back_depth")]]:
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = q[0]; u.add_id(near_s); u.add_id(q[1]); us.append(u)
	for q in [[2, rsb.get_velocity_layer(0)], [3, rsb.get_color_layer(0)]]:
		var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = q[0]; u.add_id(q[1]); us.append(u)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipeline)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(shader, 0, us), 0)
	var rsd := render_data.get_render_scene_data(); var b := (rsd.get_view_projection(0) * Projection(rsd.get_cam_transform().affine_inverse())).inverse()
	rd.compute_list_set_push_constant(cl, PackedFloat32Array([sz.x, sz.y, 2.0 if fsr2 else 1.0, FSR2_SHARE, b.x.y, b.y.y, b.z.y, b.w.y, b.x.w, b.y.w, b.z.w, b.w.w, SeaSurface.level if is_finite(SeaSurface.level) else 0.0, WAVE_HS * WaterlineEffect.hs + WAVE_PAD if is_finite(SeaSurface.level) else 1e9, 0.0, 0.0]).to_byte_array(), 64)
	rd.compute_list_dispatch(cl, (sz.x + 7) / 8, (sz.y + 7) / 8, 1)
	rd.compute_list_end()
