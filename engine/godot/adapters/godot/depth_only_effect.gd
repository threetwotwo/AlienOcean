## Depth only effect 1.0.0 (60 fps thread, 24 Dec 2026): for a camera whose picture is read for its depths alone (what stands between the sun and a place: MoverShade,
## RockShade; how high the floor is: SeaFloorMap). Godot draws every such picture twice: the depths first, then each thing again with its whole material, and that
## second picture was thrown away. Fish are painted by heavy programs: in the key view of 24 Dec their shade map cost more than their own picture.
## Between the two passes the depths are put aside and the depth picture is set to "something stands right at the lens": every pixel of the second pass fails its test before
## its program runs. After that pass the depths are put back, so whoever reads them (the camera's own full-screen quad) finds what it always found.
##   DepthOnlyEffect.on(cam)     before the camera's first picture; the camera's compositor becomes this one
## Needs Godot's depth pre-pass (rendering/driver/depth_prepass/enable, on). Test: tests/test_depth_only.gd
class_name DepthOnlyEffect
extends CompositorEffect

static var ON := OS.get_environment("AO_DEPTH_ONLY") != "0"      # off: painted as before (checks); may change while the game runs
const ASIDE := "#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth;
layout(set = 0, binding = 1, r32f) uniform restrict writeonly image2D keep;
void main() { ivec2 p = ivec2(gl_GlobalInvocationID.xy); if (all(lessThan(p, imageSize(keep)))) imageStore(keep, p, vec4(texelFetch(depth, p, 0).r)); }"
const FULL := "#version 450
void main() { gl_Position = vec4(gl_VertexIndex == 1 ? 3.0 : -1.0, gl_VertexIndex == 2 ? 3.0 : -1.0, 0.0, 1.0); }"
const BACK := "#version 450
layout(set = 0, binding = 0) uniform sampler2D keep;
void main() { gl_FragDepth = texelFetch(keep, ivec2(gl_FragCoord.xy), 0).r; }"

var before: DepthOnlyEffect      # the one that puts back knows the one that put aside
var rd: RenderingDevice
var _aside := RID(); var _back := RID(); var _near := RID(); var _pipe := RID(); var _back_pipe := {}      # framebuffer format -> pipeline
var _keep := RID(); var _size := Vector2i.ZERO
var held := false                # the depths are aside

static func on(cam: Camera3D) -> void:
	var a := DepthOnlyEffect.new(); a.effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
	var b := DepthOnlyEffect.new(); b.effect_callback_type = EFFECT_CALLBACK_TYPE_POST_OPAQUE; b.before = a
	if cam.compositor == null: cam.compositor = Compositor.new()
	cam.compositor.compositor_effects = [a, b]

func _init() -> void: RenderingServer.call_on_render_thread(_make)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [_pipe, _keep, _near] + _back_pipe.values() + [_aside, _back]: if r.is_valid(): rd.free_rid(r)

func _make() -> void:
	rd = RenderingServer.get_rendering_device(); if rd == null: return
	_near = rd.sampler_create(RDSamplerState.new())

func _shader(parts: Dictionary) -> RID:
	var s := RDShaderSource.new(); s.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	for k: String in parts: s.set(k, parts[k])
	var v := rd.shader_compile_spirv_from_source(s); var e := v.compile_error_compute + v.compile_error_vertex + v.compile_error_fragment
	if e != "": push_error("SHADER ERROR depth_only: " + e); return RID()
	return rd.shader_create_from_spirv(v)

func _tex(b: int, t: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(_near); u.add_id(t); return u

func _render_callback(_type: int, data: RenderData) -> void:
	if rd == null: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; if b == null: return
	var depth := b.get_depth_layer(0); var size := b.get_internal_size(); if size.x == 0 or size.y == 0 or not depth.is_valid(): return
	if before == null:
		if ON: _put_aside(depth, size)
	elif before.held: before.held = false; _put_back(depth, before._keep, size)

func _put_aside(depth: RID, size: Vector2i) -> void:
	if not _pipe.is_valid():
		_aside = _shader({"source_compute": ASIDE}); if not _aside.is_valid(): return
		_pipe = rd.compute_pipeline_create(_aside)
	if _size != size:
		if _keep.is_valid(): rd.free_rid(_keep)
		var f := RDTextureFormat.new(); f.width = size.x; f.height = size.y; f.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
		_keep = rd.texture_create(f, RDTextureView.new()); _size = size
	var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; o.binding = 1; o.add_id(_keep)
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_aside, 0, [_tex(0, depth), o]), 0)
	rd.compute_list_dispatch(cl, (size.x + 7) / 8, (size.y + 7) / 8, 1); rd.compute_list_end()
	var fb := FramebufferCacheRD.get_cache_multipass([depth], [], 1)
	rd.draw_list_begin(fb, RenderingDevice.DRAW_CLEAR_DEPTH, PackedColorArray(), 1.0); rd.draw_list_end(); held = true      # Godot's depths run the other way: 1 = at the lens

func _put_back(depth: RID, keep: RID, size: Vector2i) -> void:
	var fb := FramebufferCacheRD.get_cache_multipass([depth], [], 1); var form := rd.framebuffer_get_format(fb)
	if not _back.is_valid(): _back = _shader({"source_vertex": FULL, "source_fragment": BACK}); if not _back.is_valid(): return
	if not _back_pipe.has(form):
		var ds := RDPipelineDepthStencilState.new(); ds.enable_depth_test = true; ds.enable_depth_write = true; ds.depth_compare_operator = RenderingDevice.COMPARE_OP_ALWAYS
		_back_pipe[form] = rd.render_pipeline_create(_back, form, RenderingDevice.INVALID_FORMAT_ID, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES, RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), ds, RDPipelineColorBlendState.new())
	var dl := rd.draw_list_begin(fb, RenderingDevice.DRAW_DEFAULT_ALL)
	rd.draw_list_bind_render_pipeline(dl, _back_pipe[form]); rd.draw_list_bind_uniform_set(dl, UniformSetCacheRD.get_cache(_back, 0, [_tex(0, keep)]), 0)
	rd.draw_list_draw(dl, false, 1, 3); rd.draw_list_end()
