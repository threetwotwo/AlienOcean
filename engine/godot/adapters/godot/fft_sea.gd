## FFT sea 0.1.0 (adapters/godot; water surface thread, 27 Nov 2026): the Unreal lagoon's FFT sea (lagoonwater v98:
## M_LW_Spectrum -> M_LW_FFT x4 -> M_LW_Assemble, every frame) as Godot compute passes on the main RenderingDevice.
## Four cascades (250, 21.4, 2.56, 0.32 m patches; v98 CASCADES) of 256 x 256, as the layers of two texture arrays:
##   sea_disp  = (Dx, Dy, Dz, dDx/dy) m      sea_deriv = (dDz/dx, dDz/dy, dDx/dx, dDy/dy)
## with full wrap-averaged mip chains. Both are global shader uniforms (sampler2DArray), so the surface, the caustics
## and anything else read the one sea. Texture uv = island (x, y) / patch = Godot (x, -z) / patch.
## The clock: the waves run on their own time (v91: game time in Play), wrapping exactly every T_REPEAT s.
## Use: var sea := FftSea.new(); add_child(sea)   (it declares the globals and updates in _process).
## Test: tests/test_fft_sea.gd (self test wave, Parseval height variance vs SeaSpectrum.moments()).
class_name FftSea
extends Node

const NS := 256
const LAYERS := 4
const MIPS := 9                  # 256 .. 1
var params := SeaSpectrum.LAGOON.duplicate()
var time_s := 0.0
var time_scale := 1.0
var hold := false                # true: the waves stand still (shots that must match frame to frame)
var self_test := false
var disp_tex: Texture2DArrayRD
var deriv_tex: Texture2DArrayRD
var patch := Vector4(250.0, 21.4, 2.56, 0.32)   # the preset's cascades (m), as the shaders read them (sea_patch)
var ring_hi := Vector4(32, 32, 32, 64)
var moments := {}                # SeaSpectrum.moments() of the current params (the shader's MomX / MomY / MomR)
var ready_ok := false

var rd: RenderingDevice
var _spec := []                  # SpecA..D, Depth
var _shaders := {}
var _pipes := {}
var _rids := []                  # everything to free
var _wa: RID; var _wb: RID; var _wa2: RID; var _wb2: RID
var _disp: RID; var _deriv: RID
var _ubo: RID
var _set_spec: RID; var _set_fft := []; var _set_asm: RID; var _set_mip := []
var _dirty := true
# the height read back to the CPU (height_at): cascades 0 and 1 (250 m, 21.4 m: all but a few mm of the lagoon's
# height), mip 0, fetched without a stall every readback_frames frames; a few frames behind the drawn sea
var readback_frames := 4
# the whitecaps (look/sea_foam.glsl, the Unreal tank's foam step): a 1024 x 1024 map over 400 m that follows the eye in
# the still sea's frame, drifting with the wind; globals sea_foam (the map), sea_foam_org (centre island x, y, size m,
# 1 = valid), sea_foam_k (the Jacobian threshold of cascades 0-1, soft width, deep-fold step, 1), sea_wind (wind dir
# island x, y, U10 m/s, storm ramp)
const FOAM_N := 1024
const FOAM_SIZE := 400.0
var foam_on := true
var foam_tex: Texture2DRD
var foam := {}                   # SeaSpectrum.foam_consts() of the current params
const WHITE_RECS := 8              # recorded events (white_water.gd) that can lay their foam into the map
var _white_buf: RID; var white_now := PackedFloat32Array(); var white_new := {}; var _white_on := false      # its events this step; a record's foam, by its number, still to be handed over
var foam_eye := Vector2.ZERO     # island xy of the eye (set each frame from the camera)
var _fa: RID; var _fb: RID; var _foam_ubo: RID; var _set_foam: RID; var _set_white: RID; var riders: Array[Callable] = []
var _foam_c := Vector2(INF, INF); var _foam_acc := Vector2.ZERO; var _foam_run := Vector2.ZERO      # how far the wind has carried the foam, m: all that is drawn on it rides with it (look/sea_foam_shade), on this one clock
var _foam_n := Vector2i.ZERO      # the same in whole texels of the map: run = n texels + acc to the last digit, or what is counted in one and read in the other jumps to the texel beside it for a picture (spray veils that flashed)
const FOAM_LAP := 40960      # texels, 16 km (then it starts anew, or the numbers grow too coarse for a bubble)
var _last_t := -1.0
var _hb := [PackedByteArray(), PackedByteArray()]   # RGBA16F texels, row major (written on the render thread)
var _hn := [PackedByteArray(), PackedByteArray(), PackedByteArray()]; var _ha := [PackedByteArray(), PackedByteArray()]; var _ha_t := -1.0; var _h0 := []; var _h0_t := -1.0; var _hb_at := 0.0; var _ease := Vector2.ZERO      # on their way in; the ones before these, and their moment
## true: the heights are fetched on the spot, at the price of a stall. For pictures that must come out the same every time (tools/waterline_shots.gd with AO_LC): fetched without a stall they
## land a frame sooner or later as the machine pleases, her bubbles meet the surface at another height, and a ring beside her head opens at another moment (LC1 up to 6.6 apart, 28 Dec 2026)
static var wait := false
var _rb_pending := 0                                # downloads asked for and not yet returned (render thread)
var _hb_t := -1.0                                   # the wave clock the bytes were drawn at
var _hb_mutex := Mutex.new()
var _frame := 0
var _prof := int(OS.get_environment("AO_SEA_PROF"))   # profiling switches (sea_prof)

func _init() -> void:
	name = "FftSea"
	declare_globals()
	set_params(params)
	disp_tex = Texture2DArrayRD.new(); deriv_tex = Texture2DArrayRD.new(); foam_tex = Texture2DRD.new()
	RenderingServer.call_on_render_thread(_init_rd)

static var MELT := float(OS.get_environment("AO_HORIZON_MELT")) if OS.get_environment("AO_HORIZON_MELT") != "" else 0.8      # how far the sea's last half degree melts into the sky

static func declare_globals() -> void:
	if Engine.has_meta("sea_globals"): return
	MipRuler.declare_globals(); SeaFreshEffect.declare_globals()
	var rs := RenderingServer
	rs.global_shader_parameter_add("sea_disp", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null)
	rs.global_shader_parameter_add("sea_deriv", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null)
	rs.global_shader_parameter_add("sea_patch", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(250.0, 21.4, 2.56, 0.32))
	rs.global_shader_parameter_add("sea_ring_hi", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(32, 32, 32, 64))
	rs.global_shader_parameter_add("sea_open_gain", rs.GLOBAL_VAR_TYPE_FLOAT, float(OS.get_environment("AO_OPEN_GAIN")) if OS.get_environment("AO_OPEN_GAIN") != "" else 2.0)   # look/sea_top: open water art levers (1, 0 = the physical deep sea; 2, 0.5 = the lifted Abzu blue, 28 Nov)
	rs.global_shader_parameter_add("sea_open_teal", rs.GLOBAL_VAR_TYPE_FLOAT, float(OS.get_environment("AO_OPEN_TEAL")) if OS.get_environment("AO_OPEN_TEAL") != "" else (0.15 if AoStyle.current() == "nemo" else 0.5))
	rs.global_shader_parameter_add("sea_horizon_melt", rs.GLOBAL_VAR_TYPE_FLOAT, MELT)   # look/sea_top + look/sky: art lever, the last ~0.5 deg of sea melts into the sky's horizon (0 = a hard line)
	rs.global_shader_parameter_add("sea_mom_x", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("sea_mom_y", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("sea_mom_r", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("sea_on", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	rs.global_shader_parameter_add("sea_px", rs.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	WaterChecks.from_env()   # checks: parts of the water left out (look/sea_waves.gdshaderinc; 32 here = the FFT not re-run each frame), 0 in play
	rs.global_shader_parameter_add("sea_crest_sd", rs.GLOBAL_VAR_TYPE_FLOAT, 0.35)
	rs.global_shader_parameter_add("sea_top_sd", rs.GLOBAL_VAR_TYPE_FLOAT, 1.0); rs.global_shader_parameter_add("sea_clock", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	rs.global_shader_parameter_add("sea_melt_lift", rs.GLOBAL_VAR_TYPE_VEC2, Vector2(1.0, 0.0))   # WorldRoot, by night under a mood
	rs.global_shader_parameter_add("sea_glint_soft", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)   # WorldRoot, by night
	rs.global_shader_parameter_add("sea_sparkle", rs.GLOBAL_VAR_TYPE_FLOAT, float(OS.get_environment("AO_SPARKLE")) if OS.get_environment("AO_SPARKLE") != "" else 1.0)   # look/sea_top 0.5.0
	rs.global_shader_parameter_add("sea_refract_k", rs.GLOBAL_VAR_TYPE_FLOAT, float(OS.get_environment("AO_REFRACT_K")) if OS.get_environment("AO_REFRACT_K") != "" else 0.5)   # look/sea_top 0.11.2: art lever, the ripples' share of the bend in the view down through the surface (1 = the true bend)
	rs.global_shader_parameter_add("sea_crest_glow", rs.GLOBAL_VAR_TYPE_FLOAT, float(OS.get_environment("AO_CREST_GLOW")) if OS.get_environment("AO_CREST_GLOW") != "" else 1.0)   # art lever, 1 = the tank
	rs.global_shader_parameter_add("sea_foam", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("sea_foam_org", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, FOAM_SIZE, 0))
	rs.global_shader_parameter_add("sea_foam_run", rs.GLOBAL_VAR_TYPE_VEC2, Vector2.ZERO)
	rs.global_shader_parameter_add("sea_foam_k", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(-10.0, 0.04, 0.0, 1.0))
	rs.global_shader_parameter_add("sea_foam_on", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0); ShaderNumbers.start({"sea_foam_on": 0.0}, "res://look/shader_numbers_sea.gdshaderinc")
	rs.global_shader_parameter_add("sea_wind", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0, 2, 0))
	Engine.set_meta("sea_globals", true)

func set_params(p: Dictionary) -> void:
	params = p.duplicate()
	var d := SeaSpectrum.derive(params)
	_spec = SeaSpectrum.spec_vectors(d)
	moments = SeaSpectrum.moments(d)
	var rs := RenderingServer
	rs.global_shader_parameter_set("sea_mom_x", moments.mom_x)
	rs.global_shader_parameter_set("sea_mom_y", moments.mom_y)
	rs.global_shader_parameter_set("sea_mom_r", moments.mom_r)
	rs.global_shader_parameter_set("sea_top_sd", maxf(sqrt(moments.per[0].x + moments.per[1].x + moments.per[2].x), 0.01))   # the same with the longest waves: how high a crest of the whole sea stands
	rs.global_shader_parameter_set("sea_crest_sd", sqrt(moments.per[1].x + moments.per[2].x))   # tank SeaK.x: the crests' height spread, cascades 1-2
	var c: Array = d.cascades; var r: Array = d.ring_hi
	patch = Vector4(c[0], c[1], c[2], c[3]); ring_hi = Vector4(r[0], r[1], r[2], r[3])
	rs.global_shader_parameter_set("sea_patch", patch)
	rs.global_shader_parameter_set("sea_ring_hi", ring_hi)
	foam = SeaSpectrum.foam_consts(d)
	if not foam.on: rs.global_shader_parameter_set("sea_foam_org", Vector4(0, 0, FOAM_SIZE, 0))
	ShaderNumbers.put("sea_foam_on", 1.0 if foam.on else 0.0)
	rs.global_shader_parameter_set("sea_foam_k", Vector4(foam.jt, foam.soft, foam.da, 1.0))
	rs.global_shader_parameter_set("sea_wind", Vector4(foam.wind.x, foam.wind.y, foam.U, foam.storm))
	SplashFlight.wind = Vector3(foam.wind.x, 0.0, -foam.wind.y) * float(foam.U)      # what is thrown up flies in the same wind that raised the sea

func _compile(nm: String) -> RID:
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = FileAccess.get_file_as_string("res://look/%s.glsl" % nm)
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("%s.glsl: %s" % [nm, spirv.compile_error_compute]); return RID()
	var sh := rd.shader_create_from_spirv(spirv, nm)
	_shaders[nm] = sh; _pipes[nm] = rd.compute_pipeline_create(sh)
	_rids.append(_pipes[nm]); _rids.append(sh)
	return sh

func _img(fmt: int, mips: int, sampled: bool) -> RID:
	var tf := RDTextureFormat.new()
	tf.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY
	tf.format = fmt; tf.width = NS; tf.height = NS; tf.array_layers = LAYERS; tf.mipmaps = mips
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	if sampled: tf.usage_bits |= RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var t := rd.texture_create(tf, RDTextureView.new())
	_rids.append(t)
	return t

func _uimg(binding: int, tex) -> RDUniform:
	## tex: one RID, or an Array of RIDs (an image array uniform: one slice per cascade)
	var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = binding
	for t in (tex if tex is Array else [tex]): u.add_id(t)
	return u

func _slices(tex: RID, mip: int) -> Array:
	## one 2D view per cascade of mip level `mip` (Godot slices a 2D array one layer at a time)
	var out := []
	for l in LAYERS:
		var s := rd.texture_create_shared_from_slice(RDTextureView.new(), tex, l, mip, 1, RenderingDevice.TEXTURE_SLICE_2D)
		_rids.push_front(s)   # slices are freed before their owner
		out.append(s)
	return out

func _init_rd() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		push_warning("FftSea: no RenderingDevice (compatibility renderer or headless): the sea stays flat"); return
	for nm in ["sea_spectrum", "sea_fft", "sea_assemble", "sea_mip", "sea_foam", "sea_white"]:
		if not _compile(nm).is_valid(): return
	var F32 := RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT
	var F16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	_wa = _img(F32, 1, false); _wb = _img(F32, 1, false); _wa2 = _img(F32, 1, false); _wb2 = _img(F32, 1, false)
	_disp = _img(F16, MIPS, true); _deriv = _img(F16, MIPS, true)
	_ubo = rd.uniform_buffer_create(128); _rids.append(_ubo)
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 2; ub.add_id(_ubo)
	_set_spec = rd.uniform_set_create([_uimg(0, _wa), _uimg(1, _wb), ub], _shaders.sea_spectrum, 0)
	_set_fft = [rd.uniform_set_create([_uimg(0, _wa), _uimg(1, _wb), _uimg(2, _wa2), _uimg(3, _wb2)], _shaders.sea_fft, 0),
		rd.uniform_set_create([_uimg(0, _wa2), _uimg(1, _wb2), _uimg(2, _wa), _uimg(3, _wb)], _shaders.sea_fft, 0)]
	var d0 := _slices(_disp, 0); var g0 := _slices(_deriv, 0)
	_set_asm = rd.uniform_set_create([_uimg(0, _wa), _uimg(1, _wb), _uimg(2, d0), _uimg(3, g0)], _shaders.sea_assemble, 0)
	var dprev := d0; var gprev := g0
	for m in range(1, MIPS):
		var dm := _slices(_disp, m); var gm := _slices(_deriv, m)
		_set_mip.append(rd.uniform_set_create([_uimg(0, dprev), _uimg(1, dm), _uimg(2, gprev), _uimg(3, gm)], _shaders.sea_mip, 0))
		dprev = dm; gprev = gm
	var tf := RDTextureFormat.new()
	tf.format = F16; tf.width = FOAM_N; tf.height = FOAM_N
	tf.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	_fa = rd.texture_create(tf, RDTextureView.new()); _fb = rd.texture_create(tf, RDTextureView.new())
	_rids.append(_fa); _rids.append(_fb)
	rd.texture_clear(_fa, Color(0, 0, 6.0, 1.0), 0, 1, 0, 1)   # no foam; the break clock quiet (BRK_CAP)
	_foam_ubo = rd.uniform_buffer_create(80); _rids.append(_foam_ubo)
	var fu := RDUniform.new(); fu.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; fu.binding = 4; fu.add_id(_foam_ubo)
	_white_buf = rd.storage_buffer_create(16 + 384 + WHITE_RECS * 8 * 4096 * 4); _rids.append(_white_buf); var wu := RDUniform.new(); wu.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; wu.binding = 5; wu.add_id(_white_buf); rd.buffer_clear(_white_buf, 0, 16)
	_set_foam = rd.uniform_set_create([_uimg(0, d0), _uimg(1, g0), _uimg(2, _fa), _uimg(3, _fb), fu, wu], _shaders.sea_foam, 0); _set_white = rd.uniform_set_create([_uimg(0, d0), _uimg(1, g0), _uimg(2, _fa), _uimg(3, _fb), fu, wu], _shaders.sea_white, 0)
	foam_tex.texture_rd_rid = _fa
	disp_tex.texture_rd_rid = _disp
	deriv_tex.texture_rd_rid = _deriv
	ready_ok = true
	_run.call(time_s)
	FirstPicture.hand_out(_publish)

static var _published: Object = null   # the sea whose maps the globals hold now

func _publish() -> void:
	_published = self
	RenderingServer.global_shader_parameter_set("sea_disp", disp_tex)
	RenderingServer.global_shader_parameter_set("sea_deriv", deriv_tex)
	RenderingServer.global_shader_parameter_set("sea_on", 1.0)
	RenderingServer.global_shader_parameter_set("sea_foam", foam_tex)

func _process(dt: float) -> void:
	if not hold: time_s = fmod(time_s + dt * time_scale, SeaSpectrum.T_REPEAT)
	_frame += 1
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam: foam_eye = Vector2(cam.global_position.x, -cam.global_position.z)
	if ready_ok:
		if _frame < 8 or (_prof & 32) == 0:   # profiling: AO_SEA_PROF 32 = the waves frozen after 8 frames (the FFT's cost)
			RenderingServer.call_on_render_thread(_run.bind(time_s))
		if _frame % maxi(readback_frames, 1) == 0 or _hb_t < 0.0 or params.get("breakers", false):      # (a storm: as often as they come back)
			RenderingServer.call_on_render_thread(_readback.bind(time_s))

func step_now() -> void:
	## run the passes for the current time (for scripts that set time_s and render one frame)
	if ready_ok:
		RenderingServer.call_on_render_thread(_run.bind(time_s))
		RenderingServer.call_on_render_thread(_readback.bind(time_s))

func preroll(seconds: float, step := 1.0 / 30.0) -> void:
	## run the sea (and its foam) for `seconds` at `step` before a shot, so the foam has its history (render thread)
	if not ready_ok: return
	RenderingServer.call_on_render_thread(_preroll_rt.bind(seconds, step))   # a bound method: skipped if the sea is freed first

func _preroll_rt(seconds: float, step: float) -> void:
	var n := int(seconds / step)
	for i in n:
		time_s = fmod(time_s + step, SeaSpectrum.T_REPEAT)
		_run(time_s)

func _foam_prep(t: float) -> void:
	## the foam step's constants for this run (before the compute list: buffers can't change inside one); dt = the wave
	## clock's advance
	var dt := 0.0 if _last_t < 0.0 else clampf(t - _last_t, 0.0, 0.25)
	if t < _last_t: dt = 0.0     # the clock wrapped or was set back
	_last_t = t
	var tx := FOAM_SIZE / FOAM_N
	var drift: Vector2 = foam.get("drift", Vector2.ZERO)
	var ax := _foam_acc + drift * dt; var nx := Vector2i((ax / tx).floor()); _foam_acc = ax - Vector2(nx) * tx
	_foam_n = Vector2i(posmod(_foam_n.x + nx.x, FOAM_LAP), posmod(_foam_n.y + nx.y, FOAM_LAP)); _foam_run = Vector2(_foam_n) * tx + _foam_acc
	var c := ((foam_eye - _foam_acc) / tx).round() * tx + _foam_acc
	var pc := _foam_c if _foam_c.x != INF else c
	_foam_c = c
	var v := PackedFloat32Array([c.x, c.y, FOAM_SIZE, dt, pc.x, pc.y, drift.x, drift.y,
		foam.get("jt2", -10.0), foam.get("soft", 0.04), foam.get("tau", 4.0), float(params.get("chop", SeaSpectrum.CHOP)) if params.get("breakers", false) else 1.0,
		foam.get("da2", 0.0), foam.get("cbreak", 2.0), foam.get("storm", 0.0), foam.get("rows", 0.0),
		patch.x, patch.y, patch.z, patch.w])
	if params.get("breakers", false): var k: Array = params.get("break", [0.50, 0.34, 0.5, 5.0]); for i in 4: v[12 + i] = k[i]
	rd.buffer_update(_foam_ubo, 0, v.size() * 4, v.to_byte_array())
	for k in white_new: var im: PackedFloat32Array = white_new[k]; rd.buffer_update(_white_buf, 400 + int(k) * 8 * 4096 * 4, im.size() * 4, im.to_byte_array())
	white_new = {}; var ev := white_now; if not ev.is_empty() or _white_on: _white_on = not ev.is_empty(); var h := PackedFloat32Array([ev.size() / 8, 0, 0, 0]); h.append_array(ev); rd.buffer_update(_white_buf, 0, h.size() * 4, h.to_byte_array())
	RenderingServer.global_shader_parameter_set.call_deferred("sea_foam_org", Vector4(c.x, c.y, FOAM_SIZE, 1.0))
	RenderingServer.global_shader_parameter_set.call_deferred("sea_foam_run", _foam_run); if params.get("breakers", false): RenderingServer.global_shader_parameter_set.call_deferred("sea_clock", fmod(t, 3840.0))

func _foam_step(cl: int) -> void:
	## one foam step in the compute list, after the cascades are made
	rd.compute_list_add_barrier(cl)
	var own: bool = params.get("breakers", false)      # a gale's waves break by the measured rule (look/sea_white.glsl)
	rd.compute_list_bind_compute_pipeline(cl, _pipes.sea_white if own else _pipes.sea_foam)
	rd.compute_list_bind_uniform_set(cl, _set_white if own else _set_foam, 0)
	rd.compute_list_dispatch(cl, FOAM_N / 8, FOAM_N / 8, 1)

func _readback(t: float) -> void:
	## FIX (perf runner thread, 28 Nov 2026): one readback in flight at a time. Asking again while earlier downloads were
	## still pending let them pile up behind a slow frame (a 1.1 s hitch, or ~10 fps full screen) and Godot 4.7 on Metal then
	## aborted inside texture_get_data_async ("FATAL: Index p_index = 4610 is out of bounds (count = 27)", twice, perf runner
	## 28 Nov 04:13Z). The CPU heights are a few frames behind by design, so a skipped request costs nothing.
	var many := 3 if params.get("breakers", false) else 2      # (a storm's third set, waves of 3 to 21 m, lifts a swimmer by half a metre; the lagoon's by millimetres)
	if wait:
		for c in many: _got(rd.texture_get_data(_disp, c), c, t, many)
		return
	if _rb_pending > 0: return
	_rb_pending = many
	for c in many:
		rd.texture_get_data_async(_disp, c, _got.bind(c, t, many))

func _got(data: PackedByteArray, c: int, t: float, many := 2) -> void:
	_hb_mutex.lock()
	_rb_pending = maxi(_rb_pending - 1, 0)
	_hn[c] = data
	if c == many - 1: _h0 = _ha; _h0_t = _ha_t; _ha = _hb; _ha_t = _hb_t; _hb = _hn.slice(0, many); _hb_t = t; _hb_at = time_s
	_hb_mutex.unlock()

## A storm's water rises and falls 5 m a second and more, and what comes back is a tenth to a third of a second old: whoever swam in it stood up to a metre beside the drawn sea (1 Jan 2027: the girl knelt on the foam). So there the two last
## ones are drawn on to this moment: how many times their distance. (2 Jan: in every sea. What comes back comes every third or fourth picture, and in a calm swell too all that floats went up in steps. And what the last two say of this moment is never quite what the two before them said: from the one to the other it goes over softly, _ease = those two's own distance, their share.) Call it with the lock held
func _on_to_now() -> float:
	_ease = Vector2.ZERO
	if _ha_t < 0.0 or _ha.size() != _hb.size() or _ha[1].size() != _hb[1].size() or _ha[0].size() != _hb[0].size(): return 0.0
	var d := _hb_t - _ha_t; if d <= 0.01 or d >= 0.4: return 0.0
	var d0 := _ha_t - _h0_t; if _h0_t >= 0.0 and d0 > 0.01 and d0 < 0.4 and _h0.size() == _hb.size() and _h0[1].size() == _hb[1].size() and _h0[0].size() == _hb[0].size(): _ease = Vector2(clampf(time_s - _ha_t, 0.0, 0.35) / d0, 1.0 - clampf((time_s - _hb_at) / (0.95 * d), 0.0, 1.0))
	return clampf(time_s - _hb_t, 0.0, 0.35) / d

func has_height() -> bool:
	return _hb_t >= 0.0

func _disp_tap(c: int, X: Vector2, on := 0.0) -> Vector3:
	## cascade c's (Dx, Dy, Dz) at island point X, bilinear with wrap (the GPU's own sampling of mip 0)
	var L: float = patch[c]
	var u := X / L * NS - Vector2(0.5, 0.5)
	var i0 := Vector2i(floori(u.x), floori(u.y)); var f := u - Vector2(i0)
	var b: PackedByteArray = _hb[c]; var was: PackedByteArray = _ha[c] if on > 0.0 else b; var old: PackedByteArray = _h0[c] if on > 0.0 and _ease.y > 0.0 else b
	var out := Vector3.ZERO
	for k in 4:
		var ix := posmod(i0.x + (k & 1), NS); var iy := posmod(i0.y + (k >> 1), NS)
		var w := (f.x if k & 1 else 1.0 - f.x) * (f.y if k >> 1 else 1.0 - f.y)
		var o := (iy * NS + ix) * 8
		var v := Vector3(b.decode_half(o), b.decode_half(o + 2), b.decode_half(o + 4))
		if on > 0.0:
			var q := Vector3(was.decode_half(o), was.decode_half(o + 2), was.decode_half(o + 4)); v += on * (v - q)
			if _ease.y > 0.0: v = v.lerp(q + _ease.x * (q - Vector3(old.decode_half(o), old.decode_half(o + 2), old.decode_half(o + 4))), _ease.y)
		out += w * v
	return out

func lift_at(X: Vector2) -> Vector3:
	## where the waves carry the water that rests at island point X: sideways x, y and up (m), the two long cascades as last read back; 0 before the first
	_hb_mutex.lock(); var o := Vector3.ZERO
	if _hb_t >= 0.0 and _hb[0].size() >= NS * NS * 8 and _hb[1].size() >= NS * NS * 8: var on := _on_to_now(); o = _disp_tap(0, X, on) + _disp_tap(1, X, on)
	_hb_mutex.unlock(); return o

func height_at(gx: float, gz: float) -> float:
	## the sea's height (m, about the still level) at Godot (x, z): the crest or trough that is drawn there, found by
	## undoing the sideways push (three fixed-point steps: X = x - D(X)), as the vertex shader places it. Cascades 2
	## and 3 (2.56 m, 0.32 m: millimetres in the lagoon) are left out. 0 until the first readback lands.
	_hb_mutex.lock()
	if _hb_t < 0.0 or _hb[0].size() < NS * NS * 8 or _hb[1].size() < NS * NS * 8:
		_hb_mutex.unlock(); return 0.0
	var x := Vector2(gx, -gz)              # island xy
	if _hb.size() > 2: var h := _storm_height(x); _hb_mutex.unlock(); return h
	var X := x
	var D := Vector3.ZERO; var on := _on_to_now()
	for it in 3:
		D = _disp_tap(0, X, on) + _disp_tap(1, X, on)
		X = x - Vector2(D.x, D.y)
	D = _disp_tap(0, X, on) + _disp_tap(1, X, on)
	_hb_mutex.unlock()
	return D.z

## The same where waves break: three sets of waves, and the long ones pushed sideways only as far as the drawn ones are (look/sea_waves.gdshaderinc sea_disp_at: a crest gathers no more water than there is; held, most, SEA_PUSH). Called with the lock held
func _storm_height(x: Vector2) -> float:
	var on := _on_to_now(); var q := _storm_rest(x, on); var X := Vector2(q.x, q.y)
	return _disp_tap(0, X, on).z + _disp_tap(1, X, on).z + _disp_tap(2, X, on).z
## the place at rest (xy) of the water that is drawn at island point x, and how much of the two long sets' sideways push is drawn there (zw)
func _storm_rest(x: Vector2, on: float) -> Vector4:
	var a := _disp_tap(0, x, on); var b := _disp_tap(1, x, on); var c := _disp_tap(2, x, on); var X := x - Vector2(a.x + b.x, a.y + b.y) - 0.40 * Vector2(c.x, c.y)
	var held := 0.0; var f := [1.0, 1.0]
	for k in 2:
		var e: float = patch[k] / NS; var o := _disp_tap(k, X, on); var u := (_disp_tap(k, X + Vector2(e, 0), on) - o) / e; var v := (_disp_tap(k, X + Vector2(0, e), on) - o) / e; var z := 0.5 * (u.y + v.x)
		var sq := -0.5 * (u.x + v.y) + sqrt(0.25 * (u.x - v.y) * (u.x - v.y) + z * z); var room := maxf(0.80 - held, 0.04); f[k] = room * (1.0 - exp(-sq / room)) / sq if sq > 1e-3 else 1.0; held += maxf(sq, 0.0) * float(f[k])
	for it in 2:
		a = _disp_tap(0, X, on); b = _disp_tap(1, X, on); c = _disp_tap(2, X, on)
		X = x - Vector2(a.x, a.y) * float(f[0]) - Vector2(b.x, b.y) * float(f[1]) - 0.40 * Vector2(c.x, c.y)
	return Vector4(X.x, X.y, f[0], f[1])
## how fast the water at the surface itself goes at Godot (x, z) where waves break: round in its wave, up the back and down the front, metres a second. What floats goes with it, and only what goes otherwise is washed
## or throws water. 0 where no waves break (a hand a second in the lagoon) and before two pictures of the sea are back
func drift_at(gx: float, gz: float) -> Vector3:
	if not params.get("breakers", false): return Vector3.ZERO
	_hb_mutex.lock(); var o := Vector3.ZERO; var d := _hb_t - _ha_t
	if _hb_t >= 0.0 and _ha_t >= 0.0 and d > 0.01 and d < 0.4 and _hb.size() > 2 and _ha.size() == _hb.size() and _hb[2].size() >= NS * NS * 8 and _ha[2].size() == _hb[2].size() and _ha[1].size() == _hb[1].size() and _ha[0].size() == _hb[0].size():
		var q := _storm_rest(Vector2(gx, -gz), _on_to_now()); var X := Vector2(q.x, q.y); var w := [q.z, q.w, 0.40]; _ease = Vector2.ZERO      # (how fast: from the last two alone. With a share of the two before them the difference below came out too small after every reading)
		for k in 3: var r := (_disp_tap(k, X, 2.0) - _disp_tap(k, X, 1.0)) / d; o += Vector3(r.x * float(w[k]), r.z, -r.y * float(w[k]))
	_hb_mutex.unlock(); return o

## how far the waves have pushed the water that is drawn at Godot (x, z) from where it rests, island m: a wake laid down at rest is carried by the waves like the open sea's own foam (SeaTouch). 0 where no waves break
func push_at(gx: float, gz: float) -> Vector2:
	if not params.get("breakers", false): return Vector2.ZERO
	_hb_mutex.lock(); var o := Vector2.ZERO
	if _hb_t >= 0.0 and _hb.size() > 2 and _hb[2].size() >= NS * NS * 8 and _hb[1].size() >= NS * NS * 8 and _hb[0].size() >= NS * NS * 8: var q := _storm_rest(Vector2(gx, -gz), _on_to_now()); o = Vector2(gx - q.x, -gz - q.y)
	_hb_mutex.unlock(); return o

func _run(t: float) -> void:
	var v := PackedFloat32Array()
	for x in _spec + [patch, ring_hi, Vector4(t, SeaSpectrum.T_REPEAT, float(params.get("heap", 1.0)) - 1.0, 1.0 if self_test else 0.0)]:
		v.append_array([x.x, x.y, x.z, x.w])
	rd.buffer_update(_ubo, 0, v.size() * 4, v.to_byte_array())
	var g := NS / 16
	var foam_now: bool = foam_on and foam.get("on", false)   # no whitecaps (calm lagoon): no foam step, nothing spent
	if foam_now: _foam_prep(t)
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipes.sea_spectrum)
	rd.compute_list_bind_uniform_set(cl, _set_spec, 0)
	rd.compute_list_dispatch(cl, g, g, LAYERS)
	rd.compute_list_add_barrier(cl)
	for ax in 2:   # sea_fft 0.2.0: the whole 256-point FFT of a row (ax 0) or column (ax 1) per workgroup, wa -> wa2 -> wa
		rd.compute_list_bind_compute_pipeline(cl, _pipes.sea_fft)
		rd.compute_list_bind_uniform_set(cl, _set_fft[ax], 0)
		var pc := PackedInt32Array([0, ax, 0, 0]).to_byte_array()
		rd.compute_list_set_push_constant(cl, pc, pc.size())
		rd.compute_list_dispatch(cl, 1, NS, LAYERS)
		rd.compute_list_add_barrier(cl)
	rd.compute_list_bind_compute_pipeline(cl, _pipes.sea_assemble)
	rd.compute_list_bind_uniform_set(cl, _set_asm, 0)
	var ac := PackedFloat32Array([float(params.get("chop", SeaSpectrum.CHOP)), 0, 0, 0]).to_byte_array()
	rd.compute_list_set_push_constant(cl, ac, ac.size())
	rd.compute_list_dispatch(cl, g, g, LAYERS)
	for m in range(1, MIPS):
		rd.compute_list_add_barrier(cl)
		var sz := maxi(NS >> m, 1)
		rd.compute_list_bind_compute_pipeline(cl, _pipes.sea_mip)
		rd.compute_list_bind_uniform_set(cl, _set_mip[m - 1], 0)
		var mc := PackedFloat32Array([0.25, 0, 0, 0]).to_byte_array()
		rd.compute_list_set_push_constant(cl, mc, mc.size())
		rd.compute_list_dispatch(cl, maxi(sz / 8, 1), maxi(sz / 8, 1), LAYERS)
	if foam_now: _foam_step(cl)
	rd.compute_list_end()
	if foam_now: rd.texture_copy(_fb, _fa, Vector3.ZERO, Vector3.ZERO, Vector3(FOAM_N, FOAM_N, 1), 0, 0, 0, 0)
	for r: Callable in riders: r.call(rd, t)      # what goes by the waves of this very moment (SprayParcels)

func read_foam() -> PackedFloat32Array:
	## test helper (slow, render thread sync): the foam map as floats (r foam, g fresh, b break clock, a)
	var data := rd.texture_get_data(_fa, 0)
	var out := PackedFloat32Array(); out.resize(FOAM_N * FOAM_N * 4)
	for i in out.size(): out[i] = data.decode_half(i * 2)
	return out

func read_layer(which: String, layer: int) -> PackedFloat32Array:
	## test helper (slow, render thread sync): one cascade's mip 0 as floats (rgba per texel)
	var tex: RID = {"disp": _disp, "deriv": _deriv, "a": _wa, "b": _wb}[which]
	var data := rd.texture_get_data(tex, layer)
	if which == "disp" or which == "deriv":
		var out := PackedFloat32Array(); out.resize(NS * NS * 4)
		for i in out.size(): out[i] = data.decode_half(i * 2)
		return out
	return data.slice(0, NS * NS * 16).to_float32_array()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		# the sea's maps leave the materials first: a global still pointing at a freed texture makes every material that reads
		# it fail to rebuild its uniform set at quit ("Texture (binding N) is not a valid texture", "us is null"; Metal check 28 Nov)
		# (only while they are still ours: a sea made to replace this one keeps its own)
		var rs := RenderingServer
		if _published == self:
			_published = null
			rs.global_shader_parameter_set("sea_on", 0.0)
			rs.global_shader_parameter_set("sea_disp", PlaceholderTexture2DArray.new())
			rs.global_shader_parameter_set("sea_deriv", PlaceholderTexture2DArray.new())
			rs.global_shader_parameter_set("sea_foam", PlaceholderTexture2D.new())
		for r in _rids:
			if r.is_valid(): rd.free_rid(r)
