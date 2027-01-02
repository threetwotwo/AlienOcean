## Touched water 0.1.0 (bubble and splash thread, 28 Dec 2026): a small pool of water worked out on the graphics chip, that lies on the sea where something breaks its surface:
## dents, rings, wakes, foam. Three squares of 256 x 256, wrapped over the world, each for the waves it can hold: 5 m (2 cm a texel)
## for the ripples right where the water is touched, 20 m, and 72 m for the long waves of ships and leaps.
## Every wave runs at its own true speed (look/sea_touch_run.glsl): plain wave steps would let all of them run alike, with no trains of ripples and no V behind a swimmer.
## One step a picture at most, none while it sleeps. adapters/godot/sea_touch.gd feeds it and says when it sleeps.
##   add(place, depth m, volume m3)  whiten(place, radius m, cover)  stir(from, to, radius, how near the top, boil m/s, air 0..1)  step(dt)
## 0.5.0 (2 Jan 2027; Gary: "Girl doesn’t make her own wake yet?"): WAKE, water that is dragged along, boils and carries its foam (look/sea_touch_wake.glsl). AO_SWIM_WAKE=0: as before, rings and short-lived foam only
class_name TouchPool
extends RefCounted

const N := 256
const NL := 3
const SIZE := [5.0, 20.0, 72.0]      # m; waves up to .5 m live in the first, up to 1.9 m in the second (look/sea_touch_run.glsl CUT)
const SRC := 96
const FOAM := 96
const MIPS := 5
const STIR := 32
const UBO := 28 + (SRC + FOAM) * 4 + 8 + STIR * 8 + 4
static var WAKE := OS.get_environment("AO_SWIM_WAKE") != "0"
var wide := 0.6             # m: how wide a wake the body nearest the eye leaves (SeaTouch._follow): its domes, holes and widening are in this size
const LAW := Vector4(0.32, 1.7, 4.0, 0.10)      # how hard it boils (x the speed; SeaTouch uses it), foam's life s, the air's life s, foam a second from the air below: a swimmer's
var law := LAW
var scale := 1.0            # how many times larger the squares are: a ship of 60 m makes waves and foam a swimmer's 72 m cannot hold (SeaTouch._follow; changed only with fresh = true)
var depth := 8.0            # m of water under it
var middle := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]      # island x, y
var top := Texture2DArrayRD.new()               # height m, slope x, y (island), 0
var white := Texture2DArrayRD.new()             # cover, fresh, carried x, y
var ready_ok := false
var steps := 0
var fresh := true           # the next step starts from still water
var _was := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]; var _src := PackedFloat32Array(); var _foam := PackedFloat32Array(); var _stir := PackedFloat32Array(); var _clock := 0.0
var rd: RenderingDevice
var _pipe := {}; var _sh := {}; var _rids := []
var _state: RID; var _work: RID; var _done: RID; var _top: RID; var _fa: RID; var _fb: RID; var _ubo: RID; var _lin: RID
var _s_press: RID; var _s_fft := []; var _s_run: RID; var _s_lay: RID; var _s_mip := []
var _aa: RID; var _ab: RID; var _dome: RID; var _s_wake: RID; var _way: RID
var grains: FoamGrains = null; var runs := false; var lay_now := PackedFloat32Array()      # (render thread: the foam that rides on this water, and where the squares lie in this step)

func _init() -> void: RenderingServer.call_on_render_thread(_init_rd)

func add(p: Vector3, d: float, vol: float) -> void:
	if _src.size() < SRC * 4 and is_finite(vol) and vol != 0.0: _src.append_array([p.x, -p.z, d, vol])
## a drop falls in: a dimple of radius s and depth a (m), no water added; only where the finest square lies
func dimple(p: Vector3, s: float, a: float) -> void:
	if _src.size() < SRC * 4 and maxf(absf(p.x - middle[0].x), absf(-p.z - middle[0].y)) < SIZE[0] * scale * 0.42: _src.append_array([p.x, -p.z, -s, a])
func room() -> int: return SRC - _src.size() / 4
func whiten(p: Vector3, r: float, cover: float) -> void:
	if _foam.size() < FOAM * 4 and cover > 0.0: _foam.append_array([p.x, -p.z, r, cover])
func stir(a: Vector3, b: Vector3, r: float, near: float, boil: float, air: float) -> void:
	if WAKE and _stir.size() < STIR * 8: _stir.append_array([a.x, -a.z, b.x, -b.z, r, near, boil, air])
func busy() -> bool: return not _src.is_empty() or not _foam.is_empty()

func step(dt: float) -> void:
	if not ready_ok: return
	var v := PackedFloat32Array(); v.resize(UBO)
	if fresh: _was = middle.duplicate()
	for l in NL: v[l * 4] = middle[l].x; v[l * 4 + 1] = middle[l].y; v[l * 4 + 2] = SIZE[l] * scale; v[l * 4 + 3] = dt; v[12 + l * 4] = _was[l].x; v[13 + l * 4] = _was[l].y
	v[24] = _src.size() / 4; v[25] = _foam.size() / 4; v[26] = depth; v[27] = 1.0 if fresh else 0.0; _was = middle.duplicate()
	for i in _src.size(): v[28 + i] = _src[i]
	for i in _foam.size(): v[28 + SRC * 4 + i] = _foam[i]
	var k := 28 + (SRC + FOAM) * 4; _clock = fmod(_clock + dt, 1024.0); v[k] = _stir.size() / 8; v[k + 1] = wide; v[k + 2] = _clock; for i in 4: v[k + 4 + i] = law[i]
	for i in _stir.size(): v[k + 8 + i] = _stir[i]
	# (in a storm the sea's own map takes it: adapters/godot/sea_water.gd _rocks. One water has one foam)
	var rw := RockWash.now; if WAKE and rw != null and rw.at.w > 0.5 and rw.top_rd.is_valid(): var e := UBO - 4; v[e] = rw.at.x; v[e + 1] = rw.at.y; v[e + 2] = rw.at.z; v[e + 3] = -1.0 if SeaWater.now != null and SeaWater.now.runs else 1.0
	_src.clear(); _foam.clear(); _stir.clear(); fresh = false; steps += 1
	RenderingServer.call_on_render_thread(_run.bind(v, dt, depth, scale))

func _run(v: PackedFloat32Array, dt: float, deep: float, sc: float) -> void:
	if WAKE and not _bind_wash(): v[UBO - 1] = 0.0
	rd.buffer_update(_ubo, 0, v.size() * 4, v.to_byte_array())
	var g := N / 8; var cl := rd.compute_list_begin()
	_go(cl, "press", _s_press, _pc([0, 0.0]), g, g)
	if WAKE: for st in 2: _go(cl, "wake", _s_wake, _pc([st, 0.0]), g, g)
	for ax in 2: _go(cl, "fft", _s_fft[0], _pc([ax, -1.0]), 1, N)
	var p := PackedFloat32Array([sc, 0.0, dt, deep]).to_byte_array()
	_go(cl, "run", _s_run, p, g, g)
	for ax in 2: _go(cl, "fft", _s_fft[1], _pc([ax, 1.0]), 1, N)
	_go(cl, "lay", _s_lay, _pc([0, sc]), g, g)
	for m in range(1, MIPS): _go(cl, "mip", _s_mip[m - 1], _pc([0, 0.0]), maxi((N >> m) / 8, 1), maxi((N >> m) / 8, 1))
	rd.compute_list_end()
	for l in NL: rd.texture_copy(_fb, _fa, Vector3.ZERO, Vector3.ZERO, Vector3(N, N, 1), 0, 0, l, l)
	if WAKE: for l in NL: rd.texture_copy(_ab, _aa, Vector3.ZERO, Vector3.ZERO, Vector3(N, N, 1), 0, 0, l, l)
	if grains != null: lay_now = v.slice(0, 12); runs = true; grains.with_touch(rd, dt)

## the white water solver's pool, bound anew when it comes or goes (render thread); false: there is none
var _wash: RID; var _wset: RID; var _bare: RID
func _bind_wash() -> bool:
	var r := RockWash.now; var is_ := r != null and r.top_rd.is_valid() and r.flow_rd.is_valid(); var im: RID = r.top_rd if is_ else _bare
	if im != _wash or not _wset.is_valid() or not rd.uniform_set_is_valid(_wset):
		_wash = im; var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; _wset = rd.uniform_set_create([_u(0, [_lin, im], S), _u(1, [_lin, r.flow_rd if is_ else _bare], S)], _sh.wake, 1)
	return is_

func _pc(a: Array) -> PackedByteArray:
	var b := PackedByteArray(); b.resize(16); b.encode_s32(0, a[0]); b.encode_float(4, a[1]); return b

func _go(cl: int, nm: String, us: RID, pc: PackedByteArray, x: int, y: int) -> void:
	rd.compute_list_bind_compute_pipeline(cl, _pipe[nm]); rd.compute_list_bind_uniform_set(cl, us, 0)
	if nm == "wake": rd.compute_list_bind_uniform_set(cl, _wset, 1)
	rd.compute_list_set_push_constant(cl, pc, pc.size())
	rd.compute_list_dispatch(cl, x, y, NL); rd.compute_list_add_barrier(cl)

func _img(fmt: int, mips: int, read: bool) -> RID:
	var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; f.format = fmt; f.width = N; f.height = N; f.array_layers = NL; f.mipmaps = mips
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	if read: f.usage_bits |= RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
	var t := rd.texture_create(f, RDTextureView.new()); _rids.append(t); rd.texture_clear(t, Color(0, 0, 0, 0), 0, mips, 0, NL); return t

func _flat(fmt: int) -> RID:
	var f := RDTextureFormat.new(); f.format = fmt; f.width = 4; f.height = 4; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT; var t := rd.texture_create(f, RDTextureView.new()); _rids.append(t); rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1); return t

func _u(b: int, ids: Array, type := RenderingDevice.UNIFORM_TYPE_IMAGE) -> RDUniform:
	var u := RDUniform.new(); u.uniform_type = type; u.binding = b
	for i in ids: u.add_id(i)
	return u

func _slices(t: RID, m: int) -> Array:
	var o := []
	for l in NL: var s := rd.texture_create_shared_from_slice(RDTextureView.new(), t, l, m, 1, RenderingDevice.TEXTURE_SLICE_2D); _rids.push_front(s); o.append(s)
	return o

func _init_rd() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	for nm: String in ["press", "fft", "run", "lay", "mip"] + (["wake"] if WAKE else []):
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/sea_touch_%s.glsl" % nm).replace("#version 450", "#version 450\n#define SWIM_WAKE" if WAKE else "#version 450")
		var sp := rd.shader_compile_spirv_from_source(src)
		if sp.compile_error_compute != "": push_error("sea_touch_%s.glsl: %s" % [nm, sp.compile_error_compute]); return
		_sh[nm] = rd.shader_create_from_spirv(sp, "sea_touch_" + nm); _pipe[nm] = rd.compute_pipeline_create(_sh[nm]); _rids.append(_pipe[nm]); _rids.append(_sh[nm])
	var f32 := RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; var f16 := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	_state = _img(f32, 1, false); _work = _img(f32, 1, false); _done = _img(f32, 1, false); _top = _img(f16, MIPS, true); _fa = _img(f16, 1, true); _fb = _img(f16, 1, true)
	if WAKE: _aa = _img(f16, 1, true); _ab = _img(f16, 1, true); _dome = _img(f16, 1, false); _way = _img(f16, 1, true); _bare = _flat(f16)
	_ubo = rd.uniform_buffer_create(UBO * 4); _rids.append(_ubo)
	var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(ss); _rids.append(_lin)
	_s_press = rd.uniform_set_create([_u(0, [_state]), _u(1, [_work]), _u(2, [_lin, _fa], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE), _u(3, [_fb]), _u(4, [_ubo], RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER)], _sh.press, 0)
	_s_fft = [rd.uniform_set_create([_u(0, [_work])], _sh.fft, 0), rd.uniform_set_create([_u(0, [_done])], _sh.fft, 0)]
	_s_run = rd.uniform_set_create([_u(0, [_work]), _u(1, [_done])], _sh.run, 0)
	var a := _slices(_top, 0); _s_lay = rd.uniform_set_create([_u(0, [_done]), _u(1, [_state]), _u(2, a)] + ([_u(3, [_dome]), _u(4, [_lin, _ab], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE)] if WAKE else []), _sh.lay, 0)
	for m in range(1, MIPS): var b := _slices(_top, m); _s_mip.append(rd.uniform_set_create([_u(0, a), _u(1, b)], _sh.mip, 0)); a = b
	if WAKE: _s_wake = rd.uniform_set_create([_u(0, [_state]), _u(1, [_work]), _u(2, [_lin, _fa], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE), _u(3, [_fb]), _u(4, [_ubo], RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER), _u(5, [_lin, _aa], RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE), _u(6, [_ab]), _u(7, [_dome]), _u(8, [_way])], _sh.wake, 0)
	top.texture_rd_rid = _top; white.texture_rd_rid = _fa; ready_ok = true

## tests (slow): what lies there now, four numbers a texel
func read(which: String, l: int) -> PackedFloat32Array:
	var d := rd.texture_get_data({"state": _state, "top": _top, "white": _fa, "run": _aa}[which], l)
	if which == "state": return d.to_float32_array()
	var o := PackedFloat32Array(); o.resize(N * N * 4)
	for i in o.size(): o[i] = d.decode_half(i * 2)
	return o

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		for r in _rids: if r.is_valid(): rd.free_rid(r)
