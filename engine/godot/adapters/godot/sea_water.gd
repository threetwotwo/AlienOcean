## Sea water 0.1.0 (30 Dec 2026, white water; Gary: "Want to fix the others open sea foams? Coherence"): the water behind a gale's own breakers, by the very law of a ship's wake (look/wake_water.glsl, OPEN_SEA): it boils, runs, tires and carries its foam and the
## air under it. Its map lies on the breakers' own (FftSea, look/sea_white.glsl), texel on texel: 1024 x 1024 over 400 m round the eye. Drawn by the wake's own hand (look/boil_foam.gdshaderinc): one foam from her stern to the horizon.
## It rides on the sea's step (FftSea.riders), only while the sea breaks by the rule. Globals sea_water (foam, air, boil, the roller), sea_water_at (middle x, y, size m, 1 = there is one). AO_SEA_BOIL=1 switches it on.
## 0.2.0 (1 Jan 2027): the far sea has a memory too. Beyond the near map the squeeze of this very moment said where it is white: blobs with cut edges, gone as soon as the crest had passed, and up to eight reads in every far pixel. Now the breakers' own law
## (look/sea_white.glsl) also runs on a WIDE map, 1600 m round the eye with texels of 1.6 m, fifteen times a second: globals sea_wide (foam, roller, seconds since it broke, the breaker's speed), sea_wide_at (middle x, y, size m, seconds since its last step; size 0 = none).
class_name SeaWater extends RefCounted
const N := FftSea.FOAM_N; const LEVELS := 5; const TAU_S := 1.0 / 30.0
static var on := OS.get_environment("AO_SEA_BOIL") != "0"      # (on since 1 Jan 2027; 0 = the foam before it)
static var now: SeaWater = null
var fft: FftSea; var law := Vector4(6.5, 0.24, 4.0, 14.0); var law2 := Vector4(0.10, 0.30, 1.0, 0.16); var rolls := 0.027      # how wide the biggest dome is m, how hard it boils (x the breaker's speed), foam's life s, the air's life s; the rest as WakeWater's; the wind's rolls (x its speed)
var top := Texture2DRD.new(); var _a: Array[RID] = []; var _b: RID; var _ubo: RID; var _sh: RID; var _pipe: RID; var _sets: Array[RID] = []; var _mips: Array = [[], []]; var _own: Array[RID] = []; var _k := 0; var _t := -1.0; var _pc := Vector2(INF, INF); var _run := Vector2.ZERO; var _dead := false
var runs := false; var _none: RID; var _rock: RID; var _rset: RID; var _waves := []      # the white of a rock in the surf comes from its pool (adapters/godot/rock_wash.gd)

const WIDE := 1600.0; const TAU_W := 1.0 / 15.0
var wide := Texture2DRD.new(); var _w: Array[RID] = []; var _wubo: RID; var _wsets: Array[RID] = []; var _wmips: Array = [[], []]; var _wk := 0; var _wt := -1.0; var _wc := Vector2(INF, INF); var _wacc := Vector2.ZERO

static func declare_globals() -> void:
	if Engine.has_meta("sea_water_globals"): return
	Engine.set_meta("sea_water_globals", true); var rs := RenderingServer; rs.global_shader_parameter_add("sea_water", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null); rs.global_shader_parameter_add("sea_water_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 400, 0)); rs.global_shader_parameter_add("sea_wide", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null); rs.global_shader_parameter_add("sea_wide_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

func _init(of: FftSea) -> void: fft = of; declare_globals(); now = self; fft.riders.push_front(_step)

func _make(rd: RenderingDevice) -> bool:      # (render thread)
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/wake_water.glsl").replace("#version 450", "#version 450\n#define OPEN_SEA"); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("sea_water: " + sp.compile_error_compute); _dead = true; return false
	_sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh); _ubo = rd.uniform_buffer_create(12 * 16)
	var tex := func(n: int, mips: int) -> RID:
		var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.width = n; f.height = n; f.mipmaps = mips; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		var t := rd.texture_create(f, RDTextureView.new()); rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, 1); return t
	_a = [tex.call(N, LEVELS), tex.call(N, LEVELS)]; _b = tex.call(N, 1); _none = tex.call(8, 1); var lv: Array = [[], []]
	var u := func(n: int, t: RID) -> RDUniform: var q := RDUniform.new(); q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; q.binding = n; q.add_id(t); return q
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 6; ub.add_id(_ubo); var white: RID = fft.foam_tex.texture_rd_rid
	for k in 2: for m in LEVELS: var s := rd.texture_create_shared_from_slice(RDTextureView.new(), _a[k], 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D); lv[k].append(s); _own.append(s)
	for k in 2: _sets.append(rd.uniform_set_create([u.call(0, lv[k][0]), u.call(1, _b), u.call(2, lv[1 - k][0]), u.call(3, white), ub], _sh, 0))
	for k in 2: for m in range(1, LEVELS): _mips[k].append(rd.uniform_set_create([u.call(0, lv[k][m - 1]), u.call(1, _b), u.call(2, lv[k][m]), u.call(3, white), ub], _sh, 0))
	# the far sea: the breakers' law itself, its sums drawn from the same waves
	_w = [tex.call(N, LEVELS), tex.call(N, LEVELS)]; _wubo = rd.uniform_buffer_create(80); var wl: Array = [[], []]; var wu := RDUniform.new(); wu.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; wu.binding = 4; wu.add_id(_wubo)
	var wb := RDUniform.new(); wb.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; wb.binding = 5; wb.add_id(fft._white_buf); var d0: Array = fft._slices(fft._disp, 0); var g0: Array = fft._slices(fft._deriv, 0)
	for k in 2: for m in LEVELS: var s := rd.texture_create_shared_from_slice(RDTextureView.new(), _w[k], 0, m, 1, RenderingDevice.TEXTURE_SLICE_2D); wl[k].append(s); _own.append(s)
	for k in 2: _wsets.append(rd.uniform_set_create([fft._uimg(0, d0), fft._uimg(1, g0), u.call(2, wl[k][0]), u.call(3, wl[1 - k][0]), wu, wb], fft._shaders.sea_white, 0))
	for k in 2: for m in range(1, LEVELS): _wmips[k].append(rd.uniform_set_create([u.call(0, wl[k][m - 1]), u.call(1, _b), u.call(2, wl[k][m]), u.call(3, white), ub], _sh, 0))
	wide.texture_rd_rid = _w[0]; RenderingServer.global_shader_parameter_set.call_deferred("sea_wide", wide)
	top.texture_rd_rid = _a[0]; RenderingServer.global_shader_parameter_set.call_deferred("sea_water", top); return true

## the pool round a rock in the surf, its middle and size (0 = none); bound anew when it comes or goes (render thread)
func _rocks(rd: RenderingDevice) -> Vector3:
	var r := RockWash.now; var is_ := r != null and r.at.w > 0.5 and r.top_rd.is_valid(); var im: RID = r.top_rd if is_ else _none
	if im != _rock or not _rset.is_valid() or not rd.uniform_set_is_valid(_rset):
		_rock = im; if _waves.is_empty(): _waves = fft._slices(fft._disp, 0)
		var q := RDUniform.new(); q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; q.binding = 0; q.add_id(im); _rset = rd.uniform_set_create([q, fft._uimg(1, _waves)], _sh, 1)
	return Vector3(r.at.x, r.at.y, -r.at.z if r.grains != null else r.at.z) if is_ else Vector3.ZERO
func _far(rd: RenderingDevice, t: float) -> void:      # (render thread) the far sea's step
	var dt := t - _wt; var fresh := _wt < 0.0 or dt < 0.0 or dt > 0.5; var wd: Vector2 = fft.foam.get("drift", Vector2.ZERO)
	if not fresh and dt < TAU_W - 1e-4: RenderingServer.global_shader_parameter_set.call_deferred("sea_wide_at", Vector4(_wc.x + wd.x * dt, _wc.y + wd.y * dt, WIDE, dt)); return
	if fresh: dt = 0.0
	_wt = t; var tx := WIDE / N; _wacc += wd * dt; _wacc -= (_wacc / tx).floor() * tx; var c := ((fft.foam_eye - _wacc) / tx).round() * tx + _wacc; var pc := _wc if _wc.x != INF and not fresh else c; _wc = c; var pa: Vector4 = fft.patch; var br: Array = fft.params.get("break", [0.50, 0.34, 0.5, 5.0])
	var v := PackedFloat32Array([c.x, c.y, WIDE, dt, pc.x, pc.y, wd.x, wd.y, 0, 0, fft.foam.get("tau", 4.0), float(fft.params.get("chop", SeaSpectrum.CHOP)), br[0], br[1], br[2], br[3], pa.x, pa.y, pa.z, pa.w]); rd.buffer_update(_wubo, 0, v.size() * 4, v.to_byte_array())
	if fresh: rd.texture_clear(_w[_wk], Color(0, 0, 6, 0), 0, LEVELS, 0, 1)
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, fft._pipes.sea_white); rd.compute_list_bind_uniform_set(cl, _wsets[_wk], 0); rd.compute_list_dispatch(cl, N / 8, N / 8, 1); rd.compute_list_add_barrier(cl); _wk = 1 - _wk; rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _rset, 1)
	for m in LEVELS - 1: rd.compute_list_bind_uniform_set(cl, _wmips[_wk][m], 0); rd.compute_list_set_push_constant(cl, PackedInt32Array([2, 0, 0, 0]).to_byte_array(), 16); var n := maxi((N >> (m + 1)) / 8, 1); rd.compute_list_dispatch(cl, n, n, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end(); wide.texture_rd_rid = _w[_wk]; RenderingServer.global_shader_parameter_set.call_deferred("sea_wide_at", Vector4(c.x, c.y, WIDE, 0.0))

func _step(rd: RenderingDevice, t: float) -> void:      # (render thread, after the sea's own step and its breakers')
	if _dead or not fft.params.get("breakers", false) or not fft.foam.get("on", false) or fft._foam_c.x == INF or (not _pipe.is_valid() and not _make(rd)): return
	var rock := _rocks(rd); _far(rd, t)
	var dt := t - _t; var fresh := _t < 0.0 or dt < 0.0 or dt > 0.5
	if not fresh and dt < TAU_S - 1e-4: _at(fft.foam.get("drift", Vector2.ZERO) * dt); return      # (thirty times a second; in between the map drifts on with the water)
	var c := fft._foam_c; if fresh: dt = minf(maxf(dt, 0.0), 0.1); _pc = c
	_t = t; dt = minf(dt, 0.12); var wd: Vector2 = fft.foam.get("drift", Vector2.ZERO); var pa: Vector4 = fft.patch; var w: Vector2 = (fft.foam.wind as Vector2).normalized(); var run := fft._foam_run
	var moved := c - _pc; var px := FftSea.FOAM_SIZE / N; var dr: Vector2 = run - _run if not fresh else Vector2.ZERO; if dr.length() > 50.0: dr = wd * dt      # (its lap)
	moved -= dr; moved = (moved / px).round() * px      # (whole texels, by the breakers' own clock)
	var p := PackedFloat32Array([fmod(t, 3840.0), dt, 1.0 if fresh else 0.0, 0]); for i in 12: p.append(0.0)
	p.append_array([run.x, run.y, 0, 0, w.x, w.y, fft.foam.U, rolls, c.x, c.y, FftSea.FOAM_SIZE, N, c.x - moved.x, c.y - moved.y, 0, 0, pa.x, pa.y, pa.z, pa.w, 0, 0, 0, 0, law.x, law.y, law.z, law.w, law2.x, law2.y, law2.z, law2.w]); _pc = c; _run = run
	rd.buffer_update(_ubo, 0, p.size() * 4, p.to_byte_array()); var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _sets[_k], 0); rd.compute_list_bind_uniform_set(cl, _rset, 1); var pool := PackedFloat32Array([rock.x, rock.y, rock.z]).to_byte_array()
	for s in 2: var say := PackedInt32Array([s]).to_byte_array(); say.append_array(pool); rd.compute_list_set_push_constant(cl, say, 16); rd.compute_list_dispatch(cl, N / 8, N / 8, 1); rd.compute_list_add_barrier(cl)
	_k = 1 - _k; runs = true
	for m in LEVELS - 1: rd.compute_list_bind_uniform_set(cl, _mips[_k][m], 0); rd.compute_list_set_push_constant(cl, PackedInt32Array([2, 0, 0, 0]).to_byte_array(), 16); var n := maxi((N >> (m + 1)) / 8, 1); rd.compute_list_dispatch(cl, n, n, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end(); top.texture_rd_rid = _a[_k]; _at(Vector2.ZERO)

func again() -> void: _pipe = RID(); _t = -1.0; _dead = false      # (its program read anew: tools/storm_lab.gd)
func _at(on_: Vector2) -> void: RenderingServer.global_shader_parameter_set.call_deferred("sea_water_at", Vector4(_pc.x + on_.x, _pc.y + on_.y, FftSea.FOAM_SIZE, 1.0))

func leave() -> void:
	if now == self: now = null
	if is_instance_valid(fft): fft.riders.erase(_step)
	RenderingServer.global_shader_parameter_set("sea_water_at", Vector4(0, 0, 400, 0)); RenderingServer.global_shader_parameter_set("sea_wide_at", Vector4.ZERO); top.texture_rd_rid = RID(); wide.texture_rd_rid = RID(); var o: Array[RID] = []; o.append_array(_own); o.append_array(_a); o.append_array(_w); o.append_array([_b, _none, _ubo, _wubo, _pipe, _sh])
	RenderingServer.call_on_render_thread(func() -> void: var rd := RenderingServer.get_rendering_device(); for r in o: if r.is_valid(): rd.free_rid(r))
