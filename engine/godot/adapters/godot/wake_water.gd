## Wake water 0.1.0 (30 Dec 2026, white water; Gary: "The wake trails need upgrades", "Check for solutions online"): what a hull leaves behind it, as water that boils, runs and carries its foam (look/wake_water.glsl has the law; look/wake_water.gdshaderinc draws it on the sea).
## HullWave makes one for its hull and steps it. A map of SPAN ship's lengths goes along with the ship, most of it behind her; a texel is as much finer as the ship is smaller.
## Read by the sea's programs only while something touches the water (SEA_TOUCH): globals wake_top (foam, air, boil, fresh), wake_form (lift m, running m/s), wake_at (middle x, y, size m, 1 = there is one).
class_name WakeWater extends RefCounted
const N := 1024; const SPAN := 4.1; const TAU_S := 1.0 / 30.0; const LEVELS := 5
static var now: WakeWater = null
var hull: HullWave; var size := 200.0; var c := Vector2(INF, INF)      # its middle, island m: always whole texels from the origin
var law := Vector4(13.0, 0.32, 10.0, 30.0); var law2 := Vector4(0.10, 0.42, 2.0, 0.0); var past := 0.0      # past: seconds she has been under way before she is first seen, made up at the first step
var add: RID; var form := Texture2DRD.new(); var top := Texture2DRD.new()
var _a: Array[RID] = []; var _b: RID; var _ubo: RID; var _sh: RID; var _pipe: RID; var _sets: Array[RID] = []; var _own: Array[RID] = []; var _mips: Array = [[], []]; var _k := 0; var _acc := 0.0; var _t := 0.0; var _first := true; var on := true

static func declare_globals() -> void:
	if Engine.has_meta("wake_globals"): return
	Engine.set_meta("wake_globals", true); var rs := RenderingServer; for n in ["wake_top", "wake_form"]: rs.global_shader_parameter_add(n, rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("wake_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

func _init(of: HullWave) -> void:
	hull = of; var h: Dictionary = of.hull; size = SPAN * (h.z.x - h.z.y); declare_globals(); now = self; var im: Image = h.img; var w := 0.0
	for i in im.get_width(): w = maxf(w, im.get_pixel(i, im.get_height() / 2).r)
	law.x = 2.0 * w

func make(rd: RenderingDevice, half_: RID, d: Array) -> void:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/wake_water.glsl"); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("wake_water: " + sp.compile_error_compute); on = false; return
	_sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh); _ubo = rd.uniform_buffer_create(12 * 16)
	var tex := func(n: int, fmt: int, mips: int) -> RID:
		var f := RDTextureFormat.new(); f.format = fmt; f.width = n; f.height = n; f.mipmaps = mips; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | (RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT if fmt != RenderingDevice.DATA_FORMAT_R32_UINT else 0)
		var t := rd.texture_create(f, RDTextureView.new()); rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, 1); return t
	var F := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; _a = [tex.call(N, F, LEVELS), tex.call(N, F, LEVELS)]; _b = tex.call(N / 2, F, 1); add = tex.call(N, RenderingDevice.DATA_FORMAT_R32_UINT, 1)
	var u := func(n: int, t: Array) -> RDUniform:
		var q := RDUniform.new(); q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; q.binding = n; return SprayParcels._ids(q, t)
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 6; ub.add_id(_ubo); var lv: Array = [[], []]
	for k in 2: for m in LEVELS: var s := rd.texture_create_shared_from_slice(RDTextureView.new(), _a[k], 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D); lv[k].append(s); _own.append(s)
	for k in 2: _sets.append(rd.uniform_set_create([u.call(0, [lv[k][0]]), u.call(1, [_b]), u.call(2, [lv[1 - k][0]]), u.call(3, [half_]), u.call(4, d), u.call(5, [add]), ub], _sh, 0))
	for k in 2: for m in range(1, LEVELS): _mips[k].append(rd.uniform_set_create([u.call(0, [lv[k][m - 1]]), u.call(1, [_b]), u.call(2, [lv[k][m]]), u.call(3, [half_]), u.call(4, d), u.call(5, [add]), ub], _sh, 0))
	form.texture_rd_rid = _b; top.texture_rd_rid = _a[0]; var rs := RenderingServer; rs.global_shader_parameter_set.call_deferred("wake_top", top); rs.global_shader_parameter_set.call_deferred("wake_form", form)

## after the hull's own step (what fell from it lies in `add`, laid out by the middle `c` as it was): the ship's frame, her speed, s gone by
func step(rd: RenderingDevice, x: Transform3D, v: Vector3, dt: float) -> void:
	if not on or not _pipe.is_valid(): return
	if _first and past > 0.0:      # she was under way before: the wake of a straight course on a flat sea
		var us := Time.get_ticks_msec(); var n := int(past * 10.0); for i in n: var s := (n - i) / 10.0; _one(rd, Transform3D(Basis(x.basis.y.cross(x.basis.z).normalized(), Vector3.UP, x.basis.z.normalized()).orthonormalized(), Vector3(x.origin.x, hull.level, x.origin.z) - Vector3(v.x, 0, v.z) * s), v, 0.1, true)
		print("WAKE a past of %.0f s in %d ms" % [past, Time.get_ticks_msec() - us])
	_acc += dt; if _acc < TAU_S - 1e-4: return
	_one(rd, x, v, minf(_acc, 0.1), false); _acc = 0.0; top.texture_rd_rid = _a[_k]; RenderingServer.global_shader_parameter_set.call_deferred("wake_at", Vector4(c.x, c.y, size, 1.0))

func _one(rd: RenderingDevice, x: Transform3D, v: Vector3, dt: float, flat: bool) -> void:
	var px := size / N; var at := Vector2(x.origin.x, -x.origin.z); var way := Vector2(v.x, -v.z); at -= way.normalized() * minf(way.length() / 2.0, 1.0) * 0.34 * size; at = (at / px).round() * px; var pc := c if c.x != INF else at; if pc.distance_to(at) > 0.4 * size: _first = true; pc = at
	if not _first and pc.distance_to(at) < 6.0 * px: at = pc      # (it goes on in leaps: every shift is one more reading)
	c = at; _t = fmod(_t + dt, 3840.0); var b := x.basis; var h: Dictionary = hull.hull; var wd: Vector2 = hull.fft.foam.get("drift", Vector2.ZERO); var pa: Vector4 = hull.fft.patch
	var p := PackedFloat32Array([_t, dt, 1.0 if _first else 0.0, 1.0 if flat else 0.0, b.x.x, b.x.y, b.x.z, 0, b.y.x, b.y.y, b.y.z, 0, b.z.x, b.z.y, b.z.z, 0, x.origin.x, x.origin.y - hull.level, x.origin.z, 0, v.x, v.y, v.z, 0, c.x, c.y, size, N, pc.x, pc.y, wd.x, wd.y, pa.x, pa.y, pa.z, pa.w, h.z.x, h.z.y, h.y.x, h.y.y, law.x, law.y, law.z, law.w, law2.x, law2.y, law2.z, law2.w])
	_first = false; rd.buffer_update(_ubo, 0, p.size() * 4, p.to_byte_array()); var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _sets[_k], 0)
	for s in 2: rd.compute_list_set_push_constant(cl, PackedInt32Array([s, 0, 0, 0]).to_byte_array(), 16); var n := N / 16 if s == 0 else N / 8; rd.compute_list_dispatch(cl, n, n, 1); rd.compute_list_add_barrier(cl)
	_k = 1 - _k
	if not flat: for m in LEVELS - 1: rd.compute_list_bind_uniform_set(cl, _mips[_k][m], 0); rd.compute_list_set_push_constant(cl, PackedInt32Array([2, 0, 0, 0]).to_byte_array(), 16); var n := maxi((N >> (m + 1)) / 8, 1); rd.compute_list_dispatch(cl, n, n, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end()

func gone() -> Array[RID]:      # what is to be freed, in order
	if now == self: now = null
	RenderingServer.global_shader_parameter_set("wake_at", Vector4.ZERO); top.texture_rd_rid = RID(); form.texture_rd_rid = RID(); var o: Array[RID] = []; o.append_array(_own); o.append_array(_a); o.append_array([_b, add, _ubo, _pipe, _sh]); return o
