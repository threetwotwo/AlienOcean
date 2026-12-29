## Water sheet 0.1.0 (thread "Make the grass react to her", 29 Dec 2026; after the video Gary shared that day, "How I Made Ocarina of Time-ish Ground Fog in Godot"):
## a flat sheet of moving water, N x N cells, that follows what swims in it. Bodies push it, the push goes round them, curls behind them and calms down
## (look/water_sheet.glsl). It knows of no plant: whoever opens one says at which height it lies, by giving each body its weight there, and reads the picture `flow`.
##   open(n, cell)            n a power of two; cell in metres. The square is wrapped over the world: a cell is one place for good
##   push(a, b, r, reach, v, weight, give)   a body between a and b (world), r thick, that moves the water up to `reach` beyond it to the speed v (v.y > 0 presses it down: it has to leave sideways, as water welling up under a splash does)
##   step(dt, middle)         once a drawn frame; it does nothing while the water is calm
##   flow                     Texture2DRD: speed x, speed z, pressed down (m/s), a carried amount. Read at world xz / (n * cell), repeating
extends RefCounted

const ROUNDS := 12          # of the pressure (it starts from the last frame's)
const BODIES := 40
const LONGEST := 1.0 / 30.0
var n := 128; var cell := 0.08
var calm := 1.1             # s: how slowly the water comes to rest
var press_calm := 0.35      # s: the same for what is pressed down
var spread := 0.55          # how much of what is pressed down leaves sideways (1/m)
var curl := 5.0             # how lively the small curls are kept
var grip := 14.0            # 1/s: how fast a body takes the water beside it along
var fade := 4.0             # s: how long the carried amount lasts (give, in push: how much of it a body makes in a second)
var sharp := false          # carry it through 4 x 4 cells, for something with edges, as foam
var awake := 0.0            # s until it is calm
var middle := Vector2.ZERO
var flow := Texture2DRD.new()
var rd: RenderingDevice = null
var _b := PackedVector4Array(); var _t: Array[RID] = []; var _all: Array[RID] = []; var _pipe: RID; var _sh: RID; var _buf: RID; var _sets := {}; var _side := 0; var _bad := false

func open(cells := 128, size := 0.08) -> bool:
	n = cells; cell = size
	if RenderingServer.get_rendering_device() == null: return false
	RenderingServer.call_on_render_thread(func(): build(RenderingServer.get_rendering_device()); flow.texture_rd_rid = _t[0] if not _bad else RID()); return true

func build(device: RenderingDevice) -> void:
	rd = device; var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/water_sheet.glsl")
	var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("water_sheet.glsl: " + sp.compile_error_compute); _bad = true; return
	_sh = rd.shader_create_from_spirv(sp, "water_sheet"); _pipe = rd.compute_pipeline_create(_sh); _buf = rd.storage_buffer_create(BODIES * 48)
	for i in 5:      # water now, water half way, pressure, pressure, piling up
		var f := RDTextureFormat.new(); f.width = n; f.height = n; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT if i < 2 else RenderingDevice.DATA_FORMAT_R32_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		var t := rd.texture_create(f, RDTextureView.new()); rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1); _t.append(t)
	var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT
	var lin := rd.sampler_create(ss); _all.assign([_pipe, _sh, _buf, lin] + _t)
	for s: Array in [["push", 0, 1, 2, 4, 3], ["piled", 1, 0, 2, 4, 3], ["press0", 1, 0, 2, 3, 4], ["press1", 1, 0, 3, 2, 4], ["turn", 1, 0, 2, 3, 4]]:      # name, was, now, press_was, one, piled
		var us := []
		for k in 5: var u := RDUniform.new(); u.binding = k; u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if k in [1, 3] else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; (u.add_id(lin) if not k in [1, 3] else null); u.add_id(_t[s[k + 1]]); us.append(u)
		var bu := RDUniform.new(); bu.binding = 5; bu.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; bu.add_id(_buf); us.append(bu); _sets[s[0]] = rd.uniform_set_create(us, _sh, 0)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _all.is_empty(): return
	flow.texture_rd_rid = RID(); var ids := _all; var d := rd      # (a material may outlive the sheet)
	var go := func(): for r in ids: if r.is_valid(): d.free_rid(r)
	if d == RenderingServer.get_rendering_device(): RenderingServer.call_on_render_thread(go)
	else: go.call()

func push(a: Vector3, b: Vector3, r: float, reach: float, v: Vector3, weight := 1.0, give := 0.0) -> void:
	if _b.size() >= BODIES * 3 or weight < 0.01: return
	_b.append(Vector4(a.x, a.z, b.x, b.z)); _b.append(Vector4(r, reach, weight, give)); _b.append(Vector4(v.x, v.y, v.z, 0.0))
	if v.length() * weight > 0.05: awake = maxf(awake, calm * 5.0)
	if give > 0.0: awake = maxf(awake, fade * 5.0)

## where it lies, for whoever reads it: middle x z, one cell (m), cells a side (0 = it is calm, nothing to read)
func place() -> Vector4: return Vector4(middle.x, middle.y, cell, float(n) if awake > 0.0 and not _bad else 0.0)

## all still at once (after a cut)
func settle() -> void:
	awake = 0.0; RenderingServer.call_on_render_thread(func(): for t in _t: rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1))

func step(dt: float, mid: Vector2) -> void:
	middle = mid; awake -= dt
	if awake > 0.0 and dt > 0.0:
		if rd != null and rd != RenderingServer.get_rendering_device(): run(_b, dt, mid)      # (a check's own device)
		else: RenderingServer.call_on_render_thread(run.bind(_b, dt, mid))
	_b = PackedVector4Array()

func run(b: PackedVector4Array, dt: float, mid: Vector2) -> void:
	if _bad or rd == null: return
	if not b.is_empty(): var d := b.to_byte_array(); rd.buffer_update(_buf, 0, d.size(), d)
	var pc := PackedByteArray(); pc.resize(64); pc.encode_s32(4, b.size() / 3); pc.encode_s32(8, n); pc.encode_float(12, cell); pc.encode_float(16, mid.x); pc.encode_float(20, mid.y); pc.encode_float(24, minf(dt, LONGEST))
	pc.encode_float(28, calm); pc.encode_float(32, press_calm); pc.encode_float(36, spread); pc.encode_float(40, curl); pc.encode_float(44, grip); pc.encode_float(48, fade); pc.encode_float(52, 1.0 if sharp else 0.0)
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe)
	var go := func(k: int, s: String): pc.encode_s32(0, k); rd.compute_list_bind_uniform_set(l, _sets[s], 0); rd.compute_list_set_push_constant(l, pc, 64); rd.compute_list_dispatch(l, n / 8, n / 8, 1); rd.compute_list_add_barrier(l)
	go.call(0, "push"); go.call(1, "piled")
	for i in ROUNDS: go.call(2, "press%d" % (i % 2))
	go.call(3, "turn"); rd.compute_list_end()
