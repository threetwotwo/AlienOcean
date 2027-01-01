## Kelp rope 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): keeps the stems of a kelp forest, a rope of K points each (look/kelp_rope.glsl says how and why). One compute pass a frame
## on the renderer's own device; the plants' shader reads the points from a small picture, and last frame's from another (the engine wants to know how far a thing moved).
##   build(device, stems)      stems: 12 numbers each (foot xyz, length | rise m/s, own phase, how freely it goes, thickness m | out x, out z, 0, 0)
##   step(dt, t, water, rows)  water: {waves: LagoonCurrent.comps, surf, depth, current: Vector2 m/s, bed: share of it at the bed, eddy: m/s}; rows: LeafMovers.rows()
extends RefCounted

const K := 40
const WAVES := 16
const STEP := 1.0 / 60.0
const BODIES := 40
var rd: RenderingDevice
var n := 0
var now := Texture2DRD.new(); var was := Texture2DRD.new()
var sheet = null             # WaterSheet
var leaves = null; var sight := PackedVector4Array(); var eye := Vector4(0, -1e6, 0, 5.0)      # kelp_leaf.gd: the leaves near her; what only they make way for; where they live
var her_y := 0.0; var her_reach := 0.7
var _bad := false; var _sh: RID; var _pipe: RID; var _stems: RID; var _state: RID; var _frame: RID; var _tex: Array[RID] = []; var _set: RID; var _none: RID; var _lin: RID

static func pack_waves(comps: Array, surf: float, depth: float, t: float, most := 1.0) -> PackedVector4Array:
	## the waves that move the water most over the upper half (a short ripple is gone a metre down)
	var by := comps.duplicate(); var z := minf(depth * 0.25, 4.0); by.sort_custom(func(x, y): return x[4] * x[3] * exp(-x[2] * z) > y[4] * y[3] * exp(-y[2] * z))
	var a := PackedVector4Array(); var b := PackedVector4Array()
	for i in WAVES:
		if i >= by.size(): a.append(Vector4(1, 0, 1, 1)); b.append(Vector4.ZERO); continue
		var c: Array = by[i]; a.append(Vector4(c[0], c[1], c[2], c[3])); b.append(Vector4(c[4] * c[3] * most, fposmod(c[5] - c[3] * t, TAU), c[4], 0.0))
	a.append_array(b); return a

func start(stems: PackedFloat32Array) -> bool:
	if RenderingServer.get_rendering_device() == null: return false
	RenderingServer.call_on_render_thread(_begin.bind(stems)); return true
func _begin(stems: PackedFloat32Array) -> void:
	build(RenderingServer.get_rendering_device(), stems)
	if _bad: return
	if leaves != null: leaves.build(self)
	now.texture_rd_rid = _tex[0]; was.texture_rd_rid = _tex[1]

func build(device: RenderingDevice, stems: PackedFloat32Array) -> void:
	rd = device; n = stems.size() / 12; var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/kelp_rope.glsl").replace("//FORM", FileAccess.get_file_as_string("res://look/kelp_form.gdshaderinc"))
	var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("kelp_rope.glsl: " + sp.compile_error_compute); _bad = true; return
	_sh = rd.shader_create_from_spirv(sp, "kelp_rope"); _pipe = rd.compute_pipeline_create(_sh); var b := stems.to_byte_array(); _stems = rd.storage_buffer_create(b.size(), b)
	var st := PackedVector4Array(); st.resize(n * 2 * K)
	for i in n: for k in K: st[i * 2 * K + k] = Vector4(stems[12 * i] + 0.01 * k * sin(float(i)), stems[12 * i + 1] + stems[12 * i + 3] * k / (K - 1.0), stems[12 * i + 2] + 0.01 * k * cos(float(i)), 0.0)
	var sb := st.to_byte_array(); _state = rd.storage_buffer_create(sb.size(), sb); _frame = rd.storage_buffer_create((2 * WAVES + 2 + 4 * BODIES) * 16)
	for i in 2:
		var f := RDTextureFormat.new(); f.width = K; f.height = 2 * n; f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		_tex.append(rd.texture_create(f, RDTextureView.new()))
	var e := RDTextureFormat.new(); e.width = 4; e.height = 4; e.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; e.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT; _none = rd.texture_create(e, RDTextureView.new()); rd.texture_clear(_none, Color(0, 0, 0, 0), 0, 1, 0, 1)
	var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(ss)
	var us := []; var fl := RDUniform.new(); fl.binding = 4; fl.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; fl.add_id(_lin); fl.add_id(sheet._t[0] if sheet != null and not sheet._t.is_empty() else _none); us.append(fl)
	for q in [[0, _stems], [1, _state], [2, _frame], [3, _tex[0]]]: var u := RDUniform.new(); u.binding = q[0]; u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if q[0] == 3 else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.add_id(q[1]); us.append(u)
	_set = rd.uniform_set_create(us, _sh, 0)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _tex.is_empty(): return
	now.texture_rd_rid = RID(); was.texture_rd_rid = RID(); var ids := [_pipe, _sh, _stems, _state, _frame, _none, _lin] + _tex; var d := rd
	var go := func(): for r: RID in ids: if r.is_valid(): d.free_rid(r)
	if d == RenderingServer.get_rendering_device(): RenderingServer.call_on_render_thread(go)
	else: go.call()

## once a drawn frame; steps > 1: so many steps of dt at once (the forest finds its place before the first picture)
func step(dt: float, t: float, water: Dictionary, rows := PackedVector4Array(), bound := Vector4(0, -1e6, 0, 0), steps := 1) -> void:
	if n == 0 and rd != null: return
	var go := func():
		if _bad or rd == null: return
		for i in steps: run(dt, t - (steps - 1 - i) * dt, water, rows, bound)
	if rd != null and rd != RenderingServer.get_rendering_device(): go.call()
	else: RenderingServer.call_on_render_thread(go)

func run(dt: float, t: float, w: Dictionary, rows: PackedVector4Array, bound: Vector4) -> void:
	rd.texture_copy(_tex[0], _tex[1], Vector3.ZERO, Vector3.ZERO, Vector3(K, 2 * n, 1), 0, 0, 0, 0)
	var f := pack_waves(w.waves, w.surf, w.depth, t); f.append(sheet.place() if sheet != null else Vector4.ZERO); f.append(Vector4(her_y, her_reach, 0, 0)); f.append_array(rows); f.append_array(sight); var fb := f.to_byte_array(); rd.buffer_update(_frame, 0, fb.size(), fb)
	var pc := PackedByteArray(); pc.resize(64); pc.encode_s32(0, n); pc.encode_s32(4, rows.size() / 4); pc.encode_s32(8, clampi(ceili(dt / 0.034), 1, 4)); pc.encode_float(12, dt); pc.encode_float(16, fposmod(t, 3600.0)); pc.encode_float(20, w.surf); pc.encode_float(24, w.depth); pc.encode_float(28, w.eddy)
	pc.encode_float(32, w.current.x); pc.encode_float(36, w.current.y); pc.encode_float(40, w.bed); for i in 4: pc.encode_float(48 + 4 * i, bound[i])
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe); rd.compute_list_bind_uniform_set(l, _set, 0); rd.compute_list_set_push_constant(l, pc, 64); rd.compute_list_dispatch(l, (n + 7) / 8, 1, 1); rd.compute_list_end()
	if leaves != null: leaves.run(self, dt, t, w, rows.size() / 4, sight.size() / 4)
	if rd != RenderingServer.get_rendering_device(): rd.submit(); rd.sync()

## the points as they stand (a check's own device): [stem][point] -> Vector3 in a row
func points() -> PackedVector3Array:
	var d := rd.buffer_get_data(_state).to_float32_array(); var o := PackedVector3Array()
	for i in n: for k in K: var j := (i * 2 * K + k) * 4; o.append(Vector3(d[j], d[j + 1], d[j + 2]))
	return o
## the same points where the stems are drawn, twined and bowed (kelp_twine in look/kelp_form.gdshaderinc: change both). For checks
static func drawn(P: PackedVector3Array, stems_: PackedFloat32Array, only := -1) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i in (range(stems_.size() / 12) if only < 0 else [only]):
		var L := stems_[12 * i + 3]; var ph := stems_[12 * i + 5]; var w0 := 0.05 + 0.10 * fposmod(ph * 3.1, 1.0); var k1 := 1.1 + 0.7 * fposmod(ph * 5.7, 1.0); var b0 := 0.09 + 0.09 * fposmod(ph * 7.9, 1.0); var k2 := 0.50 + 0.20 * fposmod(ph * 2.3, 1.0)
		for k in K:
			var s := L * k / (K - 1.0); var T := (P[i * K + mini(k + 1, K - 1)] - P[i * K + maxi(k - 1, 0)]).normalized(); var e := T.cross(Vector3(0.3, 0.1, 1.0)).normalized(); var w := smoothstep(0.2, 2.5, s) * w0; var b := smoothstep(0.2, 3.0, s) * b0
			o.append(P[i * K + k] + w * (e * sin(s * k1 + ph * 3.0) + T.cross(e) * cos(s * k1 * 0.83 + ph * 5.0)) + b * (e * sin(s * k2 + ph) + T.cross(e) * sin(s * k2 * 1.31 + ph * 4.0)))
	return o
