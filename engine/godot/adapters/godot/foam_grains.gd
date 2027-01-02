## Foam grains 0.1.0 (2 Jan 2027, white water; Gary: "Improve white water. Any ready made solutions online ?"): foam as many thousand small rafts of bubbles that the water carries, look/foam_grains.glsl (after Ihmsen and others 2012 and Houdini's white water).
## It belongs to the white water solver (RockWash), whose water carries it and whose white it is born from. Asleep it costs nothing. AO_FOAM_GRAINS=0: as before, a pattern laid on the water
## 0.2.0 (2 Jan 2027, her own foam the same way): born from the touched water too (TouchPool: what swims, dives, drifts), in one square with the solver's. AO_HER_GRAINS=0: only round a rock or a ship, as in 0.1.0
##   FoamGrains.new()  step(rd, time, solver)  with_touch(rd, dt)  sleep()  leave()
## Globals: grain_map (layers / 8, how young), grain_at (middle island x, y; size m; 0 = there is none, 1 .. 2 = there is one, and where its bubbles are in their turn), grain_ride (how far the water there has come, twice)
class_name FoamGrains extends RefCounted
const M := 2048; const H := 1024; const F := 256; const MIPS := 6; const TURN := 0.7; const COUNT := (M * M + M * M / 64) * 4
static var on := OS.get_environment("AO_FOAM_GRAINS") != "0"; static var hers := OS.get_environment("AO_HER_GRAINS") != "0"
## what a swimmer's foam is, where no rock and no ship is washed: its life s, its largest holes as a share of how wide a wake she leaves, how many layers thick where it is beaten, how fast its holes open m/s, how large one raft is beside a rock's; how many rafts at work, how large the square m. (AO_HER_FOAM=life,holes,layers,open,raft: for trying)
static var HER := Array(OS.get_environment("AO_HER_FOAM").split_floats(",", false)) if OS.get_environment("AO_HER_FOAM") != "" else [3.5, 0.7, 1.7, 0.2, 0.25]
const HER_MANY := 98304; const HER_WIDE := 19.2
static var now: FoamGrains = null      # the one that her pool and a rock's share
var touch: TouchPool = null; var _hole := -1.0; var _life := -1.0; var _lay := -1.0; var _open := -1.0; var _raft := 1.0; var _had := 0
var many := 262144; var life := 9.0; var layers := 3.2; var hole := 0.7; var push := Vector4(0.13, 0.20, 0.02, 0.22)
var map := Texture2DRD.new(); var rode := Texture2DRD.new(); var at := Vector4.ZERO; var steps := 0
var _rd: RenderingDevice; var _pipe := {}; var _sh := {}; var _set := {}; var _own: Array[RID] = []; var _ubo: RID; var _grains: RID; var _count: RID; var _holes: RID; var _im := {}; var _lin: RID; var _was := Vector4.ZERO; var _t := -1.0; var _clock := 0.0; var _dead := false; var _from := RID(); var _fell := RID(); var _bare: RID; var _full: RID; var _none: RID; var _no_way: RID; var _by := RID(); var _round: RID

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
	if rd == null: _dead = true; return false      # (no graphics chip: --headless, every check that swims)
	_rd = rd; var text := FileAccess.get_file_as_string("res://look/foam_grains.glsl")
	for nm: String in ["FIELD", "RIDE", "GRAINS", "LAY", "MIP"]:
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = text.replace("#version 450", "#version 450\n#define " + nm); var sp := rd.shader_compile_spirv_from_source(src)
		if sp.compile_error_compute != "": push_error("foam_grains %s: %s" % [nm, sp.compile_error_compute]); _dead = true; return false
		_sh[nm] = rd.shader_create_from_spirv(sp, "foam_grains_" + nm); _pipe[nm] = rd.compute_pipeline_create(_sh[nm]); _own.append(_sh[nm])
	_ubo = rd.uniform_buffer_create(144); _own.append(_ubo); _grains = rd.storage_buffer_create(many * 16); _count = rd.storage_buffer_create(COUNT); _holes = rd.storage_buffer_create(H * H * 4); _bare = rd.storage_buffer_create(F * F * 4); _own.append(_bare); _full = rd.storage_buffer_create(M * M / 16); _own.append(_full); rd.buffer_clear(_full, 0, M * M / 16); rd.buffer_clear(_bare, 0, F * F * 4); for b: RID in [_grains, _count, _holes]: _own.append(b); rd.buffer_clear(b, 0, many * 16 if b == _grains else (COUNT if b == _count else H * H * 4))
	var ss := RDSamplerState.new(); ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE; _lin = rd.sampler_create(ss); _own.append(_lin)
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _round = rd.sampler_create(ss); _own.append(_round)
	var fl := RDTextureFormat.new(); fl.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; fl.array_layers = 3; fl.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; fl.width = 4; fl.height = 4; fl.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT; _no_way = rd.texture_create(fl, RDTextureView.new()); _own.append(_no_way); rd.texture_clear(_no_way, Color(0, 0, 0, 0), 0, 1, 0, 3); _none = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, 4, 1)
	_im.field = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.ride = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.rode = _tex(RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, F, 1); _im.map = _tex(RenderingDevice.DATA_FORMAT_R16G16_SFLOAT, M, MIPS); _im.holes = _tex(RenderingDevice.DATA_FORMAT_R16_SFLOAT, H, 1)
	var I := RenderingDevice.UNIFORM_TYPE_IMAGE; var B := RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var ub := _u(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_ubo]); var sl: Array[RID] = []
	for m in MIPS: var v := rd.texture_create_shared_from_slice(RDTextureView.new(), _im.map, 0, m); _own.push_front(v); sl.append(v)
	_set.GRAINS = rd.uniform_set_create([ub, _u(1, S, [_lin, _im.field]), _u(2, S, [_lin, _im.map]), _u(3, S, [_lin, _im.holes]), _u(4, B, [_grains]), _u(5, B, [_count]), _u(6, B, [_holes])], _sh.GRAINS, 0)
	_set.RIDE = rd.uniform_set_create([ub, _u(1, S, [_lin, _im.field]), _u(2, S, [_lin, _im.rode]), _u(3, I, [_im.ride])], _sh.RIDE, 0)
	_set.LAY = rd.uniform_set_create([ub, _u(1, B, [_count]), _u(2, B, [_holes]), _u(3, I, [sl[0]]), _u(4, I, [_im.holes]), _u(5, B, [_full])], _sh.LAY, 0)
	for m in range(1, MIPS): _set["MIP%d" % m] = rd.uniform_set_create([ub, _u(1, I, [sl[m - 1]]), _u(2, I, [sl[m]])], _sh.MIP, 0)
	map.texture_rd_rid = _im.map; RenderingServer.global_shader_parameter_set.call_deferred("grain_map", map); rode.texture_rd_rid = _im.ride; RenderingServer.global_shader_parameter_set.call_deferred("grain_ride", rode); return true

func step(rd: RenderingDevice, t: float, w: RockWash) -> void:      # (render thread, after the solver's own step)
	if w.at.w < 0.5 or not w.top_rd.is_valid(): return
	var dt := t - _t; var fresh := _t < 0.0 or dt < 0.0 or dt > 0.5 or (touch == null and absf(w.at.z - at.z) > 1e-3); if fresh: dt = 1.0 / 60.0
	if dt < 1e-4: return
	_t = t; _step(rd, dt, fresh and (touch == null or at.w < 0.5), w)
## (render thread, after her pool's own step) where no rock's pool runs, hers alone leads
func with_touch(rd: RenderingDevice, dt: float) -> void:
	var w := RockWash.now; if w != null and w.at.w > 0.5 and w.grains == self and w.top_rd.is_valid(): return
	_t = -1.0; if SeaWater.now != null and SeaWater.now.runs: sleep(); return      # (in a storm the sea's own map carries what she beats white)
	_step(rd, dt, at.w < 0.5, null)
func prepare() -> void: if not _dead and not _pipe.has("MIP"): _make(RenderingServer.get_rendering_device())      # (render thread: built while the place loads, not at her first splash)

func _step(rd: RenderingDevice, dt: float, fresh: bool, w: RockWash) -> void:
	if _dead or (not _pipe.has("MIP") and not _make(rd)): return
	var hers_: bool = touch != null and touch.runs and touch.lay_now.size() == 12 and not (SeaWater.now != null and SeaWater.now.runs)
	if w == null and not hers_: return
	_clock = fmod(_clock + dt, 1024.0); var to := Vector4.ZERO
	if w != null: to = Vector4(w.at.x, w.at.y, w.at.z, 1.0)
	if hers_ and touch.lay_now[2] < 1.5 * TouchPool.SIZE[0]:      # (one square for both: a rock's or ship's pool lies whole in it, and as much as can be of the water she leaves behind her)
		var c := Vector2(touch.lay_now[4], touch.lay_now[5]); var wide := HER_WIDE
		if w != null: wide = maxf(HER_WIDE, w.at.z); var lim := 0.5 * (wide - w.at.z); c = Vector2(w.at.x + clampf(c.x - w.at.x, -lim, lim), w.at.y + clampf(c.y - w.at.y, -lim, lim))
		to = Vector4(c.x, c.y, wide, 1.0)
	elif w == null: sleep(); return
	at = to; var px := at.z / M; at.x = snappedf(at.x, px); at.y = snappedf(at.y, px); if Vector2(at.x - _was.x, at.y - _was.y).length() > 0.5 * at.z: fresh = true
	if fresh: _was = at
	var hole_ := hole; var life_ := life; var lay_ := layers; var open_ := push.x; var n := many
	if w == null: hole_ = clampf(float(HER[1]) * touch.wide, 0.14, hole); life_ = HER[0]; lay_ = HER[2]; open_ = HER[3]; n = mini(HER_MANY, many)
	_hole = hole_ if fresh or _hole < 0.0 else move_toward(_hole, hole_, 0.3 * dt); _life = life_ if fresh or _life < 0.0 else move_toward(_life, life_, 2.0 * dt); _lay = lay_ if fresh or _lay < 0.0 else move_toward(_lay, lay_, dt); _open = open_ if fresh or _open < 0.0 else move_toward(_open, open_, 0.1 * dt)
	_raft = 1.0 if w != null else float(HER[4])
	if n < _had: rd.buffer_clear(_grains, n * 16, (_had - n) * 16)      # (those that rest now would lie there years later)
	_had = n
	var top: RID = w.top_rd if w != null else _none; var flow: RID = w.flow_rd if w != null else _none; var way: RID = touch._way if hers_ else _no_way
	var land: RID = SprayParcels.now.land if SprayParcels.now != null and SprayParcels.now.land.is_valid() else _bare
	if _from != top or _fell != land or _by != way or not rd.uniform_set_is_valid(_set.get("FIELD", RID())):
		_from = top; _fell = land; _by = way; var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
		_set.FIELD = rd.uniform_set_create([_u(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_ubo]), _u(1, S, [_lin, top]), _u(2, S, [_lin, flow]), _u(3, RenderingDevice.UNIFORM_TYPE_IMAGE, [_im.field]), _u(4, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [land]), _u(5, S, [_round, way])], _sh.FIELD, 0)
	var wa := w.at if w != null else Vector4(0, 0, 1, 0)
	var v := PackedFloat32Array([at.x, at.y, at.z, dt, _was.x, _was.y, _was.z, 1.0 if fresh else 0.0, wa.x, wa.y, maxf(wa.z, 1e-3), _clock, n, _life, _lay, _hole, _open, push.y, push.z, push.w])
	for l in 3: v.append_array([touch.lay_now[l * 4], touch.lay_now[l * 4 + 1], touch.lay_now[l * 4 + 2], 1.0] if hers_ else [0.0, 0.0, 1.0, 0.0])
	v.append_array([1.0 if w != null else 0.0, _raft, 0.0, 0.0]); rd.buffer_update(_ubo, 0, v.size() * 4, v.to_byte_array()); _was = at
	rd.buffer_clear(_count, 0, COUNT); rd.buffer_clear(_holes, 0, H * H * 4); var cl := rd.compute_list_begin()
	_go(cl, "FIELD", "FIELD", 0, F / 8, F / 8); rd.compute_list_end(); if land != _bare: rd.buffer_clear(land, 0, F * F * 4)
	cl = rd.compute_list_begin(); _go(cl, "RIDE", "RIDE", 0, F / 8, F / 8); _go(cl, "GRAINS", "GRAINS", 0, n / 64, 1); _go(cl, "LAY", "LAY", 0, M / 8, M / 8, false); _go(cl, "LAY", "LAY", 1, H / 8, H / 8)
	for m in range(1, MIPS): _go(cl, "MIP", "MIP%d" % m, 0, (M >> m) / 8, (M >> m) / 8)
	rd.compute_list_end(); rd.texture_copy(_im.ride, _im.rode, Vector3.ZERO, Vector3.ZERO, Vector3(F, F, 1), 0, 0, 0, 0); steps += 1; RenderingServer.global_shader_parameter_set.call_deferred("grain_at", Vector4(at.x, at.y, at.z, 1.0 + fmod(_clock / TURN, 1.0)))
func _go(cl: int, nm: String, st: String, a: int, x: int, y: int, wait := true) -> void:
	_rd.compute_list_bind_compute_pipeline(cl, _pipe[nm]); _rd.compute_list_bind_uniform_set(cl, _set[st], 0); _rd.compute_list_set_push_constant(cl, PackedInt32Array([a, 0, 0, 0]).to_byte_array(), 16); _rd.compute_list_dispatch(cl, x, y, 1); if wait: _rd.compute_list_add_barrier(cl)

func sleep() -> void: at.w = 0.0; _t = -1.0; RenderingServer.global_shader_parameter_set("grain_at", Vector4(0, 0, 1, 0))
func leave() -> void:
	if now == self: now = null
	touch = null
	sleep(); map.texture_rd_rid = RID(); rode.texture_rd_rid = RID(); _dead = true
	var o := _own.duplicate(); _own.clear(); _pipe = {}; _im = {}; RenderingServer.call_on_render_thread(_free.bind(o))
static func _free(o: Array[RID]) -> void:
	var rd := RenderingServer.get_rendering_device(); for r in o: if r.is_valid(): rd.free_rid(r)
