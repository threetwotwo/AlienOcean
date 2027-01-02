## Sun screen effect 0.4.0 (60 fps thread, 24 Dec 2026): the sun under water worked out once a pixel, after the depth pre-pass and before the
## things are lit (look/sun_screen.glsl; why and what is in it: look/sun_screen.gdshaderinc). The maths is pasted in from the .gdshaderinc files the
## materials use, so there is one copy; what a material finds here is what it would have worked out itself.
## WorldRoot owns it and feeds it each frame (WorldRoot._sun_screen_step).
## 0.3.0: the water's mirror (SeaMirror) asks it too. Its small picture is drawn before the eye's in the same frame, so it borrows a corner of the same texture.
class_name SunScreenEffect
extends CompositorEffect

static var ON := OS.get_environment("AO_SUN_ONCE") != "0":      # off: the materials work the sun out themselves
	set(v): ON = v; if not v: own()
## The full maths of the light net and the movers' shade back into every material's program (all of them are built anew): for the few cases the pass can't serve
static func own() -> void:
	var inc := load("res://look/sun_own.gdshaderinc") as ShaderInclude
	if not "#define SUN_OWN" in inc.code.get_slice("//", 0): inc.code = "#define SUN_OWN\n"
var active := false
var water_y := 0.0
var sun_w := Vector3.UP          # toward the sun under water (water_sun_w)
var scatter := Vector4.ZERO      # water_b, water_neutral_z
var caus_k := Vector4.ZERO       # water_caus_k
var sun_org := Vector4.ZERO      # water_sun_org
var shade_vp := Projection.IDENTITY; var shade_o := Vector4.ZERO; var shade_t := Vector4.ZERO; var shade_a := Vector4.ZERO   # MoverShade's
var kept: KeptShade              # the kept sun shadows, if there are any (its .now and .tex)
var kept_seen := Texture2DRD.new()      # the global sun_kept_tex
var _kept_out := RID(); var _kept_old := RID(); var _white := RID()
var net_hue := 0.0               # water_net_hue
var style := 0.0                 # water_style
var time_s := 0.0
var frame8 := 0.0                 # WorldRoot.noise_frame, each frame
var bent := false                # sea_view: from the air, things under the sea are drawn where its bent light shows them
var caus_tex := RID(); var deep_tex := RID(); var sun_tex := RID(); var shade_tex := RID()      # RD textures
var tex := Texture2DRD.new()     # the global sun_screen_tex
var size_now := Vector2i.ZERO    # what tex holds (0 = nothing yet), read by WorldRoot for sun_screen_k
var mirror_size := Vector2i.ZERO # the mirror's picture, if it is drawn this frame
var mirror_on := true            # false: not for the mirror (WorldRoot.MIRROR_SUN)
var fault := ""                  # checks only (tests/test_sun_screen.gd): "late" = from where the eye was a frame ago, "shift" = 6 pixels aside, "straight" = as if nothing were bent
var _cam_was := Transform3D.IDENTITY
var drawn_at := -10              # Engine.get_frames_drawn() when it last drew
var rd: RenderingDevice
var shader: RID; var pipeline: RID; var near_s: RID; var lin_s: RID; var rep_s: RID; var near_rep: RID; var ubo: RID; var blank: RID
var out_rid := RID(); var _retired := RID(); var _size := Vector2i.ZERO
static var GPU_MARKS := OS.get_environment("AO_GPU_MARKS") == "1"

func _init() -> void:
	if not ON: own()
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
	RenderingServer.call_on_render_thread(_init_compute)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [ubo, blank, near_s, lin_s, rep_s, pipeline, shader, out_rid, _retired, _kept_out, _kept_old, _white, near_rep]:
			if r.is_valid(): rd.free_rid(r)

## look/sun_screen.glsl with the shared functions in it: each .gdshaderinc without its includes, its global uniforms (the pass's buffer has them)
static func source() -> String:
	var body := RegEx.create_from_string("(?m)^float w_direct_share\\(.*$").search(FileAccess.get_file_as_string("res://look/water_physics.gdshaderinc")).get_string() + "\n"
	for f in ["caustic_waves", "caus_deep", "caustics", "mover_shade", "kept_shade"]:
		body += RegEx.create_from_string("(?m)^(global uniform|#include).*$").sub(FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % f), "", true) + "\n"
	body += FileAccess.get_file_as_string("res://look/port_view.gdshaderinc").get_slice("#ifdef AO_WATER_BOX", 0).replace("global uniform float sea_view;", "").replace("global uniform vec4 sea_here;", "").replace("global uniform vec4 sea_here_tilt;", "") + "\n"
	return FileAccess.get_file_as_string("res://look/sun_screen.glsl").replace("//@SUN", body)

func _init_compute() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = source()
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("sun_screen: " + spirv.compile_error_compute); return
	shader = rd.shader_create_from_spirv(spirv); pipeline = rd.compute_pipeline_create(shader)
	near_s = rd.sampler_create(RDSamplerState.new())
	var l := RDSamplerState.new(); l.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; l.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	lin_s = rd.sampler_create(l)
	l.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; l.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	rep_s = rd.sampler_create(l)
	var w := RDSamplerState.new(); w.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; w.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; near_rep = rd.sampler_create(w)
	ubo = rd.uniform_buffer_create(3 * 64 + 19 * 16)
	var bf := RDTextureFormat.new(); bf.width = 1; bf.height = 1; bf.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM; bf.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	blank = rd.texture_create(bf, RDTextureView.new(), [PackedByteArray([0, 0, 0, 0])])

func _ok(t: RID) -> bool: return t.is_valid() and rd.texture_is_valid(t)

func _publish(r: RID, s: Vector2i) -> void:
	tex.texture_rd_rid = r; kept_seen.texture_rd_rid = _kept_out; size_now = s; RenderingServer.global_shader_parameter_set(&"sun_kept_tex", kept_seen)

func _tex(b: int, s: RID, t: RID) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(s); u.add_id(t if _ok(t) else blank)
	return u

const KEPT_NONE := [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
func _array(b: int, t: RID) -> RDUniform:
	if not _ok(t):
		if not _white.is_valid():
			var f := RDTextureFormat.new(); f.width = 1; f.height = 1; f.array_layers = 5; f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; f.format = RenderingDevice.DATA_FORMAT_R8_UNORM; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
			var one := PackedByteArray([255]); _white = rd.texture_create(f, RDTextureView.new(), [one, one, one, one, one])
		t = _white
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = b; u.add_id(near_rep); u.add_id(t); return u

func _make(sz: Vector2i) -> void:
	var fmt := RDTextureFormat.new(); fmt.width = sz.x; fmt.height = sz.y; fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT      # (LightFreshEffect keeps last frame's)
	if _retired.is_valid(): rd.free_rid(_retired)      # (the materials have let go of it since the resize before this one)
	_retired = out_rid; out_rid = rd.texture_create(fmt, RDTextureView.new()); _size = sz
	if _kept_old.is_valid(): rd.free_rid(_kept_old)
	_kept_old = _kept_out; fmt.format = RenderingDevice.DATA_FORMAT_R8_UNORM; _kept_out = rd.texture_create(fmt, RDTextureView.new())

## As CortaoEffect.prepare: the screen's size before there is a place
func prepare(sz: Vector2i) -> void: RenderingServer.call_on_render_thread(_prepare.bind(sz))
func _prepare(sz: Vector2i) -> void:
	if rd != null and pipeline.is_valid() and sz != _size and sz.x > 0 and sz.y > 0: _make(sz); _publish(out_rid, sz)

func _render_callback(_type: int, render_data: RenderData) -> void:
	if rd == null or not pipeline.is_valid() or not active or not _ok(caus_tex) or FirstPicture.small: return
	if GPU_MARKS: rd.capture_timestamp("AO sun once a pixel")
	var rsb := render_data.get_render_scene_buffers() as RenderSceneBuffersRD; var rsd := render_data.get_render_scene_data()
	if rsb == null or rsd == null or rsb.get_view_count() != 1: return
	var sz := rsb.get_internal_size()
	if sz.x == 0 or sz.y == 0: return
	var mir := sz == mirror_size and sz != _size
	if mir and (not mirror_on or not out_rid.is_valid() or sz.x > _size.x or sz.y > _size.y): return      # (its first frame: the texture comes with the eye's own picture)
	if not mir and (sz != _size or not out_rid.is_valid()):
		_make(sz); _publish.call_deferred(out_rid, sz)
	var pr := rsd.get_view_projection(0); var f := PackedFloat32Array(); var at := rsd.get_cam_transform(); var inv := pr.inverse()
	if fault == "late" and not mir: var was := _cam_was; _cam_was = at; at = was
	if fault == "shift": inv = inv * Projection(Transform3D(Basis.IDENTITY, Vector3(12.0 / sz.x, 0.0, 0.0)))
	GodRaysEffect._pack_mat(inv, f); GodRaysEffect._pack_mat(Projection(at), f); GodRaysEffect._pack_mat(shade_vp, f)
	for v: Vector4 in [Vector4(water_y, sun_w.x, sun_w.y, sun_w.z), scatter, caus_k if _ok(deep_tex) else Vector4(minf(caus_k.x, 1.0), caus_k.y, caus_k.z, caus_k.w), sun_org if _ok(sun_tex) else Vector4.ZERO, shade_o if _ok(shade_tex) else Vector4.ZERO, shade_t, shade_a,
			Vector4(net_hue, frame8, 0.0, 0.0), Vector4(time_s, style, 2.0 / (absf(pr[1][1]) * sz.y), 1.0 if bent and fault != "straight" else 0.0)] + (kept.now if kept != null and kept.now.size() == 8 else KEPT_NONE) + [SeaTouch.here, SeaTouch.tilt]: f.append_array([v.x, v.y, v.z, v.w])
	rd.buffer_update(ubo, 0, f.size() * 4, f.to_byte_array())
	var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; o.binding = 4; o.add_id(out_rid)
	var k := RDUniform.new(); k.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; k.binding = 9; k.add_id(_kept_out)
	var b := RDUniform.new(); b.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; b.binding = 5; b.add_id(ubo)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipeline)
	rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(shader, 0, [_tex(0, near_s, rsb.get_depth_layer(0)), _tex(1, rep_s, caus_tex), _tex(6, rep_s, deep_tex), _tex(2, lin_s, sun_tex), _tex(3, near_s, shade_tex), _array(7, kept.tex if kept != null else RID()), k, o, b]), 0)
	rd.compute_list_dispatch(cl, (sz.x + 7) / 8, (sz.y + 7) / 8, 1)
	rd.compute_list_end()
	if not mir: drawn_at = Engine.get_frames_drawn()
