## Foam grains 0.1.0 (2 Jan 2027, white water; Gary: "Improve white water. Any ready made solutions online ?"): foam as many thousand small rafts of bubbles that the water carries, look/foam_grains.glsl (after Ihmsen and others 2012 and Houdini's white water).
## It belongs to the white water solver (RockWash), whose water carries it and whose white it is born from. Asleep it costs nothing. AO_FOAM_GRAINS=0: as before, a pattern laid on the water
##   FoamGrains.new()  step(rd, time, solver)  sleep()  leave()
## Globals: grain_map (layers / 8, how young), grain_at (middle island x, y; size m; 0 = there is none, 1 .. 2 = there is one, and where its bubbles are in their turn), grain_ride (how far the water there has come, twice)
class_name FoamGrains extends RefCounted
const M := 2048; const H := 1024; const F := 256; const MIPS := 6; const TURN := 0.85; const COUNT := (M * M + M * M / 64) * 4
static var on := OS.get_environment("AO_FOAM_GRAINS") != "0";
var many := 262144; var life := 9.0; var layers := 3.2; var hole := 0.7; var push := Vector4(0.13, 0.20, 0.02, 0.22)
var map := Texture2DRD.new(); var rode := Texture2DRD.new(); var at := Vector4.ZERO; var steps := 0
var _rd: RenderingDevice; var _pipe := {}; var _sh := {}; var _set := {}; var _own: Array[RID] = []; var _ubo: RID; var _grains: RID; var _count: RID; var _holes: RID; var _im := {}; var _lin: RID; var _was := Vector4.ZERO; var _t := -1.0; var _clock := 0.0; var _dead := false; var _from := RID(); var _fell := RID(); var _bare: RID; var _full: RID

static func declare_globals() -> void:
	if Engine.has_meta("foam_grain_globals"): return
	Engine.set_meta("foam_grain_globals", true); RenderingServer.global_shader_parameter_add("grain_map", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null); RenderingServer.global_shader_parameter_add("grain_ride", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, null); RenderingServer.global_shader_parameter_add("grain_at", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 1, 0))
func _init() -> void: declare_globals()

func _tex(fmt: int, n: int, mips: int) -> RID:
	var f := RDTextureFormat.new(); f.format = fmt; f.width = n; f.height = n; f.mipmaps = mips; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t := _rd.texture_create(f, RDTextureView.new()); _own.append(t); _rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, 1); return t
func _u(b: int, kind: int, ids: Array) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = kind; u.binding = b
	for i: RID in ids: u.add_id(i)
	return u
func _make(rd: RenderingDevice) -> bool:
	_rd = rd; var text := FileAccess.get_file_as_string("res://look/foam_grains.glsl")
	for nm: String in ["FIELD", "RIDE", "GRAINS", "LAY", "MIP"]:
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = text.replace("#version 450", "#version 450\n#define " + nm); var sp := rd.shader_compile_spirv_from_source(src)
		if sp.compile_error_compute != "": push_error("foam_grains %s: %s" % [nm, sp.compile_error_compute]); _dead = true; return false
		_sh[nm] = rd.shader_create_from_spirv(sp, "foam_grains_" + nm); _pipe[nm] = rd.compute_pipeline_create(_sh[nm]); _own.append(_sh[nm])
	_ubo = rd.uniform_buffer_create(80); _own.append(_ubo); _grains = rd.storage_buffer_create(many * 16); _count = rd.storage_buffer_create(COUNT); _holes = rd.storage_buffer_create(H * H * 4); _bare = rd.storage_buffer_create(F * F * 4); _own.append(_bare); _full = rd.storage_buffer_create(M * M / 16); _own.append(_full); rd.buffer_clear(_full, 0, M * M / 16); rd.buffer_clear(_bare, 0, F * F * 4); for b: RID in [_grains, _count, _holes]: _own.append(b); rd.buffer_clear(b, 0, many * 16 if b == _grains else (COUNT if b == _count else H * H * 4))
	var ss := RDSamplerState.new(); ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE; _lin = rd.sampler_create(ss); _own.append(_lin)
	_im.field = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.ride = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.rode = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.map = _tex(RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, M, MIPS); _im.holes = _tex(RenderingDevice.DATA_FORMAT_R16_SFLOAT, H, 1)
	var I := RenderingDevice.UNIFORM_TYPE_IMAGE; var B := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var ub := _u(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_ubo]); var sl: Array[RID] = []
	for m in MIPS: var v := rd.texture_create_shared_from_slice(RDTextureView.new(), _im.map, 0, m); _own.push_front(v); sl.append(v)
	_set.GRAINS = rd.uniform_set_create([ub, _u(1, S, [_lin, _im.field]), _u(2, S, [_lin, _im.map]), _u(3, S, [_lin, _im.holes]), _u(4, B, [_grains]), _u(5, B, [_count]), _u(6, B, [_holes])], _sh.GRAINS, 0)
	_set.RIDE = rd.uniform_set_create([ub, _u(1, S, [_lin, _im.field]), _u(2, S, [_lin, _im.rode]), _u(3, I, [_im.ride])], _sh.RIDE, 0)
	_set.LAY = rd.uniform_set_create([ub, _u(1, B, [_count]), _u(2, B, [_holes]), _u(3, I, [sl[0]]), _u(4, I, [_im.holes]), _u(5, B, [_full])], _sh.LAY, 0)
	for m in range(1, MIPS): _set["MIP%d" % m] = rd.uniform_set_create([ub, _u(1, I, [sl[m - 1]]), _u(2, I, [sl[m]])], _sh.MIP, 0)
	map.texture_rd_rid = _im.map; RenderingServer.global_shader_parameter_set.call_deferred("grain_map", map); rode.texture_rd_rid = _im.ride; RenderingServer.global_shader_parameter_set.call_deferred("grain_ride", rode); return true

func step(rd: RenderingDevice, t: float, w: RockWash) -> void:      # (render thread, after the solver's own step)
	if _dead or w.at.w < 0.5 or not w.top_rd.is_valid() or (not _pipe.has("MIP") and not _make(rd)): return
	var dt := t - _t; var fresh := _t < 0.0 or dt < 0.0 or dt > 0.5 or absf(w.at.z - at.z) > 1e-3; if fresh: dt = 1.0 / 60.0
	if dt < 1e-4: return
	_t = t; _clock = fmod(_clock + dt, 1024.0); at = Vector4(w.at.x, w.at.y, w.at.z, 1.0); var px := at.z / M; at.x = snappedf(at.x, px); at.y = snappedf(at.y, px); if fresh: _was = at
	var land: RID = SprayParcels.now.land if SprayParcels.now != null and SprayParcels.now.land.is_valid() else _bare
	if _from != w.top_rd or _fell != land or not rd.uniform_set_is_valid(_set.get("FIELD", RID())): _from = w.top_rd; _fell = land; var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; _set.FIELD = rd.uniform_set_create([_u(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_ubo]), _u(1, S, [_lin, w.top_rd]), _u(2, S, [_lin, w.flow_rd]), _u(3, RenderingDevice.UNIFORM_TYPE_IMAGE, [_im.field]), _u(4, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [land])], _sh.FIELD, 0)
	var v := PackedFloat32Array([at.x, at.y, at.z, dt, _was.x, _was.y, _was.z, 1.0 if fresh else 0.0, w.at.x, w.at.y, w.at.z, _clock, many, life, layers, hole, push.x, push.y, push.z, push.w]); rd.buffer_update(_ubo, 0, 80, v.to_byte_array()); _was = at
	rd.buffer_clear(_count, 0, COUNT); rd.buffer_clear(_holes, 0, H * H * 4); var cl := rd.compute_list_begin()
	_go(cl, "FIELD", "FIELD", 0, F / 8, F / 8); rd.compute_list_end(); if land != _bare: rd.buffer_clear(land, 0, F * F * 4)
	cl = rd.compute_list_begin(); _go(cl, "RIDE", "RIDE", 0, F / 8, F / 8); _go(cl, "GRAINS", "GRAINS", 0, many / 64, 1); _go(cl, "LAY", "LAY", 0, M / 8, M / 8, false); _go(cl, "LAY", "LAY", 1, H / 8, H / 8)
	for m in range(1, MIPS): _go(cl, "MIP", "MIP%d" % m, 0, (M >> m) / 8, (M >> m) / 8)
	rd.compute_list_end(); rd.texture_copy(_im.ride, _im.rode, Vector3.ZERO, Vector3.ZERO, Vector3(F, F, 1), 0, 0, 0, 0); steps += 1; RenderingServer.global_shader_parameter_set.call_deferred("grain_at", Vector4(at.x, at.y, at.z, 1.0 + fmod(_clock / TURN, 1.0)))
func _go(cl: int, nm: String, st: String, a: int, x: int, y: int, wait := true) -> void:
	_rd.compute_list_bind_compute_pipeline(cl, _pipe[nm]); _rd.compute_list_bind_uniform_set(cl, _set[st], 0); _rd.compute_list_set_push_constant(cl, PackedInt32Array([a, 0, 0, 0]).to_byte_array(), 16); _rd.compute_list_dispatch(cl, x, y, 1); if wait: _rd.compute_list_add_barrier(cl)

func sleep() -> void: at.w = 0.0; _t = -1.0; RenderingServer.global_shader_parameter_set("grain_at", Vector4(0, 0, 1, 0))
func leave() -> void:
	sleep(); map.texture_rd_rid = RID(); rode.texture_rd_rid = RID(); _dead = true
	var o := _own.duplicate(); _own.clear(); _pipe = {}; _im = {}; RenderingServer.call_on_render_thread(_free.bind(o))
static func _free(o: Array[RID]) -> void:
	var rd := RenderingServer.get_rendering_device(); for r in o: if r.is_valid(): rd.free_rid(r)
