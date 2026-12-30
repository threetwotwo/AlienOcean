## Sea water 0.1.0 (30 Dec 2026, white water; Gary: "Want to fix the others open sea foams? Coherence"): the water behind a gale's own breakers, by the very law of a ship's wake (look/wake_water.glsl, OPEN_SEA): it boils, runs, tires and carries its foam and the
## air under it. Its map lies on the breakers' own (FftSea, look/sea_white.glsl), texel on texel: 1024 x 1024 over 400 m round the eye. Drawn by the wake's own hand (look/boil_foam.gdshaderinc): one foam from her stern to the horizon.
## It rides on the sea's step (FftSea.riders), only while the sea breaks by the rule. Globals sea_water (foam, air, boil, the roller), sea_water_at (middle x, y, size m, 1 = there is one). AO_SEA_BOIL=1 switches it on.
class_name SeaWater extends RefCounted
const N := FftSea.FOAM_N; const LEVELS := 5; const TAU_S := 1.0 / 30.0
static var on := OS.get_environment("AO_SEA_BOIL") == "1"      # (30 Dec 10:07: a first try, not shown yet; off until it is better than the foam it takes the place of)
static var now: SeaWater = null
var fft: FftSea; var law := Vector4(6.5, 0.24, 4.5, 7.0); var law2 := Vector4(0.10, 0.42, 1.0, 0.10); var rolls := 0.02      # how wide the biggest dome is m, how hard it boils (x the breaker's speed), foam's life s, the air's life s; the rest as WakeWater's; the wind's rolls (x its speed)
var top := Texture2DRD.new(); var _a: Array[RID] = []; var _b: RID; var _ubo: RID; var _sh: RID; var _pipe: RID; var _sets: Array[RID] = []; var _mips: Array = [[], []]; var _own: Array[RID] = []; var _k := 0; var _t := -1.0; var _pc := Vector2(INF, INF); var _run := Vector2.ZERO; var _dead := false

static func declare_globals() -> void:
	if Engine.has_meta("sea_water_globals"): return
	Engine.set_meta("sea_water_globals", true); var rs := RenderingServer; rs.global_shader_parameter_add("sea_water", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null); rs.global_shader_parameter_add("sea_water_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 400, 0))

func _init(of: FftSea) -> void: fft = of; declare_globals(); now = self; fft.riders.push_front(_step)

func _make(rd: RenderingDevice) -> bool:      # (render thread)
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/wake_water.glsl").replace("#version 450", "#version 450\n#define OPEN_SEA"); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("sea_water: " + sp.compile_error_compute); _dead = true; return false
	_sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh); _ubo = rd.uniform_buffer_create(12 * 16)
	var tex := func(n: int, mips: int) -> RID:
		var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.width = n; f.height = n; f.mipmaps = mips; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		var t := rd.texture_create(f, RDTextureView.new()); rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, 1); return t
	_a = [tex.call(N, LEVELS), tex.call(N, LEVELS)]; _b = tex.call(N, 1); var lv: Array = [[], []]
	var u := func(n: int, t: RID) -> RDUniform: var q := RDUniform.new(); q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; q.binding = n; q.add_id(t); return q
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 6; ub.add_id(_ubo); var white: RID = fft.foam_tex.texture_rd_rid
	for k in 2: for m in LEVELS: var s := rd.texture_create_shared_from_slice(RDTextureView.new(), _a[k], 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D); lv[k].append(s); _own.append(s)
	for k in 2: _sets.append(rd.uniform_set_create([u.call(0, lv[k][0]), u.call(1, _b), u.call(2, lv[1 - k][0]), u.call(3, white), ub], _sh, 0))
	for k in 2: for m in range(1, LEVELS): _mips[k].append(rd.uniform_set_create([u.call(0, lv[k][m - 1]), u.call(1, _b), u.call(2, lv[k][m]), u.call(3, white), ub], _sh, 0))
	top.texture_rd_rid = _a[0]; RenderingServer.global_shader_parameter_set.call_deferred("sea_water", top); return true

func _step(rd: RenderingDevice, t: float) -> void:      # (render thread, after the sea's own step and its breakers')
	if _dead or not fft.params.get("breakers", false) or not fft.foam.get("on", false) or fft._foam_c.x == INF or (not _pipe.is_valid() and not _make(rd)): return
	var dt := t - _t; var fresh := _t < 0.0 or dt < 0.0 or dt > 0.5
	if not fresh and dt < TAU_S - 1e-4: _at(fft.foam.get("drift", Vector2.ZERO) * dt); return      # (thirty times a second; in between the map drifts on with the water)
	var c := fft._foam_c; if fresh: dt = minf(maxf(dt, 0.0), 0.1); _pc = c
	_t = t; dt = minf(dt, 0.12); var wd: Vector2 = fft.foam.get("drift", Vector2.ZERO); var pa: Vector4 = fft.patch; var w: Vector2 = (fft.foam.wind as Vector2).normalized(); var run := fft._foam_run
	var moved := c - _pc; var px := FftSea.FOAM_SIZE / N; var dr: Vector2 = run - _run if not fresh else Vector2.ZERO; if dr.length() > 50.0: dr = wd * dt      # (its lap)
	moved -= dr; moved = (moved / px).round() * px      # (whole texels, by the breakers' own clock)
	var p := PackedFloat32Array([fmod(t, 3840.0), dt, 1.0 if fresh else 0.0, 0]); for i in 12: p.append(0.0)
	p.append_array([run.x, run.y, 0, 0, w.x, w.y, fft.foam.U, rolls, c.x, c.y, FftSea.FOAM_SIZE, N, c.x - moved.x, c.y - moved.y, 0, 0, pa.x, pa.y, pa.z, pa.w, 0, 0, 0, 0, law.x, law.y, law.z, law.w, law2.x, law2.y, law2.z, law2.w]); _pc = c; _run = run
	rd.buffer_update(_ubo, 0, p.size() * 4, p.to_byte_array()); var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _sets[_k], 0)
	for s in 2: rd.compute_list_set_push_constant(cl, PackedInt32Array([s, 0, 0, 0]).to_byte_array(), 16); rd.compute_list_dispatch(cl, N / 8, N / 8, 1); rd.compute_list_add_barrier(cl)
	_k = 1 - _k
	for m in LEVELS - 1: rd.compute_list_bind_uniform_set(cl, _mips[_k][m], 0); rd.compute_list_set_push_constant(cl, PackedInt32Array([2, 0, 0, 0]).to_byte_array(), 16); var n := maxi((N >> (m + 1)) / 8, 1); rd.compute_list_dispatch(cl, n, n, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end(); top.texture_rd_rid = _a[_k]; _at(Vector2.ZERO)

func again() -> void: _pipe = RID(); _t = -1.0; _dead = false      # (its program read anew: tools/storm_lab.gd)
func _at(on_: Vector2) -> void: RenderingServer.global_shader_parameter_set.call_deferred("sea_water_at", Vector4(_pc.x + on_.x, _pc.y + on_.y, FftSea.FOAM_SIZE, 1.0))

func leave() -> void:
	if now == self: now = null
	if is_instance_valid(fft): fft.riders.erase(_step)
	RenderingServer.global_shader_parameter_set("sea_water_at", Vector4(0, 0, 400, 0)); top.texture_rd_rid = RID(); var o: Array[RID] = []; o.append_array(_own); o.append_array(_a); o.append_array([_b, _ubo, _pipe, _sh])
	RenderingServer.call_on_render_thread(func() -> void: var rd := RenderingServer.get_rendering_device(); for r in o: if r.is_valid(): rd.free_rid(r))
