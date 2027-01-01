## Kelp leaf 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): the leaves near her, moved one by one (look/kelp_leaf.glsl says how). Runs right after the stems, on their points.
extends RefCounted
const POOL := 640; const LEAVES := 9; const N := 6; const ROWS := 16
var now := Texture2DRD.new(); var was := Texture2DRD.new(); var slots := Texture2DRD.new()
var rd: RenderingDevice; var _ids: Array[RID] = []; var _pipe: RID; var _set: RID; var _t: Array[RID] = []; var _leaf: RID; var _pool: RID; var bad := false; var _k := 0; var seg := 3.0; var n := 0

static func source() -> String:
	var rope := FileAccess.get_file_as_string("res://look/kelp_rope.glsl"); var a := rope.find("//>>WATER"); var w := rope.substr(a, rope.find("//<<WATER") - a)
	return FileAccess.get_file_as_string("res://look/kelp_leaf.glsl").replace("//FORM", FileAccess.get_file_as_string("res://look/kelp_form.gdshaderinc")).replace("//WATER", w).replace("#define TOUCH 5", "#define TOUCH " + (OS.get_environment("AO_KELP_TOUCH") if OS.get_environment("AO_KELP_TOUCH") != "" else "5"))

func build(rope) -> void:
	rd = rope.rd; n = rope.n; var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = source(); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("kelp_leaf.glsl: " + sp.compile_error_compute); bad = true; return
	var sh := rd.shader_create_from_spirv(sp, "kelp_leaf"); _pipe = rd.compute_pipeline_create(sh); _ids = [_pipe, sh]
	var tex := func(w: int, h: int, f: int) -> RID:
		var q := RDTextureFormat.new(); q.width = w; q.height = h; q.format = f; q.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		var r := rd.texture_create(q, RDTextureView.new()); rd.texture_clear(r, Color(0, 0, 0, 0), 0, 1, 0, 1); _ids.append(r); return r
	_t = [tex.call(2 * N, POOL * LEAVES, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT), tex.call(2 * N, POOL * LEAVES, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT), tex.call(ROWS, n, RenderingDevice.DATA_FORMAT_R32G32_SFLOAT)]
	var s := PackedInt32Array(); s.resize(n * ROWS); s.fill(-1); var sb := s.to_byte_array(); var slot := rd.storage_buffer_create(sb.size(), sb)
	var p := PackedInt32Array([POOL, POOL, 0, 0]); for i in POOL: p.append_array([POOL - 1 - i, -1, -1, 0])
	var pb := p.to_byte_array(); _pool = rd.storage_buffer_create(pb.size(), pb); var l := PackedByteArray(); l.resize(POOL * LEAVES * 3 * N * 16); _leaf = rd.storage_buffer_create(l.size(), l); _ids.append_array([slot, _pool, _leaf])
	var us := []; var fl := RDUniform.new(); fl.binding = 4; fl.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; fl.add_id(rope._lin); fl.add_id(rope.sheet._t[0] if rope.sheet != null and not rope.sheet._t.is_empty() else rope._none); us.append(fl)
	for q in [[0, rope._stems], [1, rope._state], [2, rope._frame], [3, _t[0]], [5, slot], [6, _pool], [7, _leaf], [8, _t[2]]]: var u := RDUniform.new(); u.binding = q[0]; u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if q[0] in [3, 8] else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.add_id(q[1]); us.append(u)
	_set = rd.uniform_set_create(us, sh, 0)
	if rd == RenderingServer.get_rendering_device(): now.texture_rd_rid = _t[0]; was.texture_rd_rid = _t[1]; slots.texture_rd_rid = _t[2]

func run(rope, dt: float, t: float, w: Dictionary, bodies: int, sight: int) -> void:
	if bad or _t.is_empty(): return
	_k += 1; rd.texture_copy(_t[0], _t[1], Vector3.ZERO, Vector3.ZERO, Vector3(2 * N, POOL * LEAVES, 1), 0, 0, 0, 0)
	var pc := PackedByteArray(); pc.resize(80); pc.encode_s32(0, n); pc.encode_s32(4, bodies + sight); pc.encode_float(12, minf(dt, 0.05)); pc.encode_float(16, fposmod(t, 3600.0)); pc.encode_float(20, w.surf); pc.encode_float(24, w.depth); pc.encode_float(28, w.eddy); pc.encode_float(32, w.current.x); pc.encode_float(36, w.current.y); pc.encode_float(40, w.bed)
	for i in 3: pc.encode_float(48 + 4 * i, rope.eye[i])
	pc.encode_s32(64, _k); pc.encode_float(68, seg); pc.encode_float(72, rope.eye.w); pc.encode_s32(76, bodies)
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe); rd.compute_list_bind_uniform_set(l, _set, 0)
	for m in [[0, n * ROWS], [1, n * ROWS], [3, 1], [2, POOL * LEAVES]]: pc.encode_s32(8, m[0]); rd.compute_list_set_push_constant(l, pc, 80); rd.compute_list_dispatch(l, (m[1] + 7) / 8, 1, 1); rd.compute_list_add_barrier(l)
	rd.compute_list_end()
	if rd != RenderingServer.get_rendering_device(): rd.submit(); rd.sync()

func places() -> Vector2i:      # free, in use
	var o := rd.buffer_get_data(_pool).to_int32_array(); var u := 0
	for s in POOL: u += int(o[4 + 4 * s + 1] >= 0)
	return Vector2i(o[0], u)
## for a check on its own device: [in use, points of every leaf in use: [who, leaf, [6 points], [6 speeds]]]
func read() -> Array:
	var o := rd.buffer_get_data(_pool).to_int32_array(); var d := rd.buffer_get_data(_leaf).to_float32_array(); var out := []
	for s in POOL:
		if o[4 + 4 * s + 1] < 0: continue
		for j in LEAVES:
			var a := (s * LEAVES + j) * 3 * N * 4; var ps := []; var vs := []; for i in N: ps.append(Vector3(d[a + 4 * i], d[a + 4 * i + 1], d[a + 4 * i + 2])); vs.append(Vector3(d[a + 4 * (N + i)], d[a + 4 * (N + i) + 1], d[a + 4 * (N + i) + 2]))
			out.append([o[4 + 4 * s + 1], j, ps, vs, d[a + 3]])
	return out

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _ids.is_empty(): return
	now.texture_rd_rid = RID(); was.texture_rd_rid = RID(); slots.texture_rd_rid = RID(); var ids := _ids; var d := rd; var go := func(): for r: RID in ids: if r.is_valid(): d.free_rid(r)
	if d == RenderingServer.get_rendering_device(): RenderingServer.call_on_render_thread(go)
	else: go.call()
