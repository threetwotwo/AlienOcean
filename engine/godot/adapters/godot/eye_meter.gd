## Eye meter 0.1.0 (light thread, 1 Jan 2027, Gary 30 Dec: "Maybe both ways (auto exposure) would be better"): how bright is what she sees? 32 x 18 points of the picture, read before any finish,
## as nits; a few pictures late, which no eye can tell. WorldRoot.meter_stops turns them into how far her eye opens or closes. Gary's pick, 1 Jan 2027 18:29Z. AO_EYE_METER=0 = off (WorldRoot.METER).
## It looks only when asked (want: ten times a second, and only where an eye could open), and the sum is made once for each look.
class_name EyeMeter
extends CompositorEffect

const W := 32; const H := 18
const GLSL := """#version 450
layout(local_size_x = 8, local_size_y = 6, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(std430, set = 0, binding = 1) restrict writeonly buffer O { float lum[]; } o;
void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy); vec2 cell = 1.0 / vec2(32.0, 18.0); float s = 0.0;
	for (int k = 0; k < 4; k++) { vec3 c = textureLod(src, (vec2(p) + 0.25 + 0.5 * vec2(k & 1, k >> 1)) * cell, 0.0).rgb; float l = dot(c, vec3(0.2126, 0.7152, 0.0722)); s += (l >= 0.0 && l < 1e6) ? l : 0.0; }
	o.lum[p.y * 32 + p.x] = s * 0.25;
}
"""
var buf_scale := 1.0           # what the picture's buffer holds for each nit, as it is drawn now (WorldRoot)
var lum := PackedFloat32Array()      # nits, the newest picture read
var now := -1.0      # ... and the light her eye sets itself by in it (seen), below 0 = none yet
var want := false      # look at the next picture
var rd: RenderingDevice; var shader: RID; var pipe: RID; var sampler: RID; var out_: RID; var _busy := false

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	RenderingServer.call_on_render_thread(_start)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in [out_, sampler, pipe, shader]: if r.is_valid(): rd.free_rid(r)
func _start() -> void:
	rd = RenderingServer.get_rendering_device(); if rd == null: return
	var s := RDShaderSource.new(); s.language = RenderingDevice.SHADER_LANGUAGE_GLSL; s.source_compute = GLSL
	var v := rd.shader_compile_spirv_from_source(s); if v.compile_error_compute != "": push_error("eye_meter: " + v.compile_error_compute); return
	shader = rd.shader_create_from_spirv(v); pipe = rd.compute_pipeline_create(shader); sampler = rd.sampler_create(RDSamplerState.new()); out_ = rd.storage_buffer_create(W * H * 4)
func _render_callback(_t: int, data: RenderData) -> void:
	if rd == null or not pipe.is_valid() or _busy or not want: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD; if b == null or b.get_internal_size().x == 0: return
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.binding = 0; u.add_id(sampler); u.add_id(b.get_color_layer(0))
	var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; o.binding = 1; o.add_id(out_)
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, pipe); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(shader, 0, [u, o]), 0); rd.compute_list_dispatch(l, 4, 3, 1); rd.compute_list_end()
	want = false; _busy = true; rd.buffer_get_data_async(out_, _came.bind(maxf(buf_scale, 1e-30)))
func _came(d: PackedByteArray, by: float) -> void: _busy = false; _take.call_deferred(d.to_float32_array(), by)
func _take(l: PackedFloat32Array, by: float) -> void:
	for i in l.size(): l[i] /= by
	lum = l; now = seen(l)

## the light an eye sets itself by, nits: the mean of the middle of what it sees in stops, the middle of the view counting more. The darkest and the brightest fifth say nothing: a lamp, the sun's disc or a black
## corner does not set an eye
static func seen(l: PackedFloat32Array) -> float:
	if l.size() != W * H: return -1.0
	var at := []
	for y in H: for x in W:
		var d := Vector2((x + 0.5) / W - 0.5, (y + 0.5) / H - 0.5) * 2.0; at.append(Vector2(log(maxf(l[y * W + x], 1e-9)) / log(2.0), 0.35 + 0.65 * exp(-2.0 * d.length_squared())))
	at.sort(); var all := 0.0; for q: Vector2 in at: all += q.y
	var run := 0.0; var s := 0.0; var n := 0.0
	for q: Vector2 in at: 
		run += q.y; if run < 0.2 * all or run > 0.8 * all: continue
		s += q.x * q.y; n += q.y
	return pow(2.0, s / maxf(n, 1e-6))
