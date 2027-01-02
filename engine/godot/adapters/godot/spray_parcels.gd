## Spray parcels 0.1.0 (29 Dec 2026, white water): the drops a gale tears off breaking crests, 65,536 parcels thrown and flown one by one on the graphics chip (look/spray_parcels.glsl), drawn in one go (look/spray_parcels.gdshader).
## It rides on the sea's own step (FftSea.riders): it knows the waves and the breakers of that very moment. Only for a sea whose waves break by the rule (params "breakers"); any other sea has none of this.
class_name SprayParcels extends MeshInstance3D
const SIDE := 256
static var _mesh: ArrayMesh
static var now: SprayParcels = null      # the one in the picture: SeaTouch gives it what a ship throws up
const ROWS := 24
var fft: FftSea; var much := 3.0; var reach := 190.0; var mat := ShaderMaterial.new(); var eye := Vector2.ZERO; var _life := 0.0; var _until := -INF
var land: RID      # what fell back into the pool round a rock (FoamGrains takes it)
var _a: RID; var _b: RID; var _c: RID; var _tc := Texture2DRD.new(); var _sh: RID; var _pipe: RID; var _ubo: RID; var _set: RID; var _own: Array[RID] = []; var _t := -1.0; var _ta := Texture2DRD.new(); var _tb := Texture2DRD.new()

func _init(of: FftSea) -> void:
	name = "SprayParcels"; fft = of; mesh = quads(); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-400, -100, -400), Vector3(800, 200, 800)); layers = 1 << (SeaFloorMap.HERS_LAYER - 1)
	mat.shader = load("res://look/spray_parcels.gdshader"); mat.render_priority = 4; mat.set_shader_parameter("place", _ta); mat.set_shader_parameter("speed", _tb); mat.set_shader_parameter("under", _tc); mat.set_shader_parameter("grain", WhiteWater.skin("foam_cloud")); material_override = mat
	fft.riders.append(_step); now = self

static func quads() -> ArrayMesh:
	if _mesh: return _mesh
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array(); var c := [Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)]
	for i in SIDE * SIDE:
		var u := Vector2((i % SIDE + 0.5) / SIDE, (i / SIDE + 0.5) / SIDE); for k in 4: v.append(c[k]); uv.append(u)
		for k in [0, 1, 2, 0, 2, 3]: ix.append(4 * i + k)
	var m := []; m.resize(Mesh.ARRAY_MAX); m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_TEX_UV] = uv; m[Mesh.ARRAY_INDEX] = ix; _mesh = ArrayMesh.new(); _mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m); return _mesh

var _was := Vector3.INF      # where the eye was a picture ago
## Is this eye over the water? From below one sees a splash's white and its air, not what flies over the sea (as look/splash_drops.gdshader): 13 m down a ship's spray hung behind her like shreds of paper
static func dry(c: Camera3D, fft: FftSea) -> bool: return c.global_position.y > LagoonWaterField.SURFACE_Y + fft.height_at(c.global_position.x, c.global_position.z) - 0.1
func _process(d_: float) -> void:
	visible = not SeaFreshEffect.under      # what flies over the sea is not seen by an eye under it, as for SeaSpray: it was drawn through the whole water, white streaks beside her in a storm (2 Jan 2027)
	var c := get_viewport().get_camera_3d(); if c: eye = Vector2(c.global_position.x, -c.global_position.z); global_position = c.global_position
	if c: visible = dry(c, fft)
	if c and d_ > 0.0:      # (a drop's streak lies along the way the EYE sees it go: beside a ship under way, with the camera going along, streaks of the drops' own speed lay level while the drops fell)
		var v_ := (c.global_position - _was) / d_; mat.set_shader_parameter("eye_v", v_ if _was != Vector3.INF and v_.length() < 60.0 else Vector3.ZERO); _was = c.global_position
	var life := float(fft.params.get("mist_s", 7.0 if fft.params.get("breakers", false) else 2.0)); if life != _life: _life = life; mat.set_shader_parameter("mist_s", life)

func _make(rd: RenderingDevice) -> bool:      # (render thread)
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/spray_parcels.glsl")
	var sp := rd.shader_compile_spirv_from_source(src); if sp.compile_error_compute != "": push_error("spray_parcels: " + sp.compile_error_compute); return false
	_sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh)
	var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.width = SIDE; f.height = SIDE; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_a = rd.texture_create(f, RDTextureView.new()); _b = rd.texture_create(f, RDTextureView.new()); rd.texture_clear(_a, Color(0, 0, 0, -1), 0, 1, 0, 1); f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; _c = rd.texture_create(f, RDTextureView.new()); f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; _ubo = rd.uniform_buffer_create(112 + ROWS * 48)
	var im := func(n: int, t: Array) -> RDUniform: var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = n; u = _ids(u, t); return u
	var d := []; for l in 4: d.append(rd.texture_create_shared_from_slice(RDTextureView.new(), fft.disp_tex.texture_rd_rid, l, 0, 1, RenderingDevice.TEXTURE_SLICE_2D)); _own.append(d[-1])
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 4; ub.add_id(_ubo)
	f.width = 1; f.height = 1; var none := rd.texture_create(f, RDTextureView.new()); _own.append(none); f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; var thin := rd.texture_create(f, RDTextureView.new()); _own.append(thin)
	land = rd.storage_buffer_create(256 * 256 * 4); rd.buffer_clear(land, 0, 256 * 256 * 4); var lb := RDUniform.new(); lb.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; lb.binding = 9; lb.add_id(land)
	_sets = func(p: RID, q: RID, w: RID) -> RID: return rd.uniform_set_create([im.call(8, [w if w.is_valid() else thin]), im.call(0, [_a]), im.call(1, [_b]), im.call(2, d), im.call(3, [fft.foam_tex.texture_rd_rid]), ub, im.call(5, [p if p.is_valid() else none]), im.call(6, [q if q.is_valid() else none]), im.call(7, [_c]), lb], _sh, 0)
	_set = _sets.call(RID(), RID(), RID())
	_ta.texture_rd_rid = _a; _tb.texture_rd_rid = _b; _tc.texture_rd_rid = _c; return true

func _step(rd: RenderingDevice, t: float) -> void:      # (render thread, after the sea's own step)
	var storm: bool = fft.params.get("breakers", false) and much > 0.0; if not storm and t > _until: return      # (a sea that does not break: awake only while a body's water is in the air)
	if not _pipe.is_valid() and not _make(rd): return
	var hull: HullWave = HullWave.now if HullWave.now and HullWave.now.on and HullWave.now.ta.is_valid() else null; var of: RID = hull.ta if hull else RID()      # (a ship's sheet of water, or none)
	var rock: RockWash = RockWash.now if RockWash.now and RockWash.now.at.w > 0.5 and RockWash.now._im.has("flow") else null; var stone: RID = rock._im.flow if rock else RID()      # (the pool round a rock in the surf, or none)
	if of != _of or stone != _stone or not rd.uniform_set_is_valid(_set): _of = of; _stone = stone; _set = _sets.call(of, hull.tb if hull else RID(), stone)
	var dt := clampf(t - _t, 0.0, 0.1) if _t >= 0.0 else 0.0; _t = t; if dt <= 0.0: return
	var m: Vector2 = fft._foam_c; var w: Vector2 = fft.foam.wind
	var v := PackedFloat32Array([m.x, m.y, FftSea.FOAM_SIZE, dt, w.x, w.y, fft.foam.U, fmod(t, 4096.0), eye.x, eye.y, reach, much * float(fft.params.get("spray_much", 1.0)) if storm else 0.0, fft.patch.x, fft.patch.y, fft.patch.z, fft.patch.w]); _lock.lock(); var q := _thrown; _thrown = PackedFloat32Array(); var ask := _asked; _asked = 0.0; _lock.unlock(); 
	# how many of those at rest look at the ship's sheet, how many at the sea. (30 Dec: with a long step all of them went to the ship, and beside her no crest smoked any more: how much spray there was hung on the pictures a second)
	var pool := maxf(3.0 * ask, 0.55 * SIDE * SIDE); var want := FRAYS * dt / pool if hull else 0.0; var share := minf(want, 0.5)
	v.append_array([q.size() / 12, ask, pool, want / maxf(share, 1e-6) if hull else 1.0, float(hull.k % HullWave.AGES) if hull else 0.0, (1.0 - FRAYS / 60.0 / pool) / (1.0 - share) if hull else 1.0, share * pool, HullWave.TAU_S]); v.append_array([rock.at.x, rock.at.y, rock.at.z, minf(STRIKES / 8.0 * dt, 0.6 * pool)] if rock else [0.0, 0.0, 1.0, 0.0]); v.append_array(q); rd.buffer_update(_ubo, 0, v.size() * 4, v.to_byte_array())
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _set, 0); rd.compute_list_dispatch(cl, SIDE / 8, SIDE / 8, 1); rd.compute_list_end()

## a row of SeaTouch's (a body broke the surface: where, how wide a ring, how fast, how steep): the wider and the harder, the more parcels
const FRAYS := 700000.0      # bits of a ship's sheet looked at a second
const STRIKES := 1600000.0      # spots of a rock's pool looked at a second
## a rock in the surf keeps it awake (SeaTouch, every step)
func awake() -> void: _until = maxf(_until, fft.time_s + 8.0)
var _stone := RID(); var _of := RID(); var _sets := Callable()
var _thrown := PackedFloat32Array(); var _asked := 0.0; var _lock := Mutex.new()
func throw_(q: Dictionary, level: float) -> void:
	if q.r > 1.0 and HullWave.now and HullWave.now.on: return      # (a hull's water leaves it as one sheet, and its drops leave the sheet: look/hull_wave.glsl)
	var n := minf(500.0 * pow(q.u / 19.0, 2.0) * pow(q.r / 3.5, 2.0), 600.0) if q.r > 1.0 else minf(16.0 * pow(maxf(q.u - 0.8, 0.0) / 3.0, 1.6) * sqrt(q.r / 0.15), 70.0); if n < 1.0 or _thrown.size() >= ROWS * 12: return      # (a small body: most of its water stays whole, a glassy sheet and drops, look/splash_*. This is the breath of fine spray in it)
	_until = maxf(_until, fft.time_s + 8.0)
	_lock.lock(); _thrown.append_array([q.at.x, -q.at.z, q.at.y - level, q.r, q.v.x, -q.v.z, q.v.y, q.u, q.rise, -q.lean, q.bias, n]); _asked += n; _lock.unlock()
func _exit_tree() -> void:
	if now == self: now = null
	fft.riders.erase(_step); _ta.texture_rd_rid = RID(); _tb.texture_rd_rid = RID(); _tc.texture_rd_rid = RID(); var all_ := _own + [_a, _b, _c, _ubo, land, _pipe, _sh]; RenderingServer.call_on_render_thread(func() -> void: var rd := RenderingServer.get_rendering_device(); for r in all_: if r.is_valid(): rd.free_rid(r))
static func _ids(u: RDUniform, t: Array) -> RDUniform:
	for q in t: u.add_id(q)
	return u
func count() -> String:      # (a test's question; slow) how many are in the air, how high, how fast
	if not _a.is_valid(): return "PARCELS never started"
	var rd := RenderingServer.get_rendering_device(); var p := rd.texture_get_data(_a, 0).to_float32_array(); var q := rd.texture_get_data(_b, 0).to_float32_array(); var n := 0; var h := 0.0; var v := 0.0; var e := [1e9, -1e9]
	for i in range(0, p.size(), 4): if p[i + 3] >= 0.0: n += 1; h += p[i + 2]; v += Vector3(q[i], q[i + 1], q[i + 2]).length(); e = [minf(e[0], p[i]), maxf(e[1], p[i])]
	return "PARCELS %d in the air, mean height %.2f m, mean speed %.1f m/s, x %s, eye %s, amount %.3f" % [n, h / maxf(n, 1), v / maxf(n, 1), e, eye, much]
