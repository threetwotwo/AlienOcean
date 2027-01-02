## Hull wave 0.1.0 (30 Dec 2026, white water): the water a ship's hull shoves aside, one joined sheet along its waterline (look/hull_wave.glsl works it out on the graphics chip, look/hull_wave.gdshader draws it; drops and mist come off it in SprayParcels).
## Use: var w := HullWave.new(sea.fft, HullWave.table(mesh)); add_child(w); each tick w.move(ship.global_transform, velocity, spin). Any hull will do: table() reads its form off the mesh (bow toward -z, keel down).
class_name HullWave extends MeshInstance3D
const S := 96; const AGES := 96; const TAU_S := 1.0 / 30.0; const SHELLS := 5; const W := 4 * S      # columns: two sides' bow wave, two rails
static var _net: ArrayMesh
static var now: HullWave = null
static var WAKE := OS.get_environment("AO_WAKE") != "0"
var wake: WakeWater = null      # the water she leaves behind her
var fft: FftSea; var hull := {}; var mat := ShaderMaterial.new(); var level := LagoonWaterField.SURFACE_Y
var jet := Vector4(2.3, 0.27, 1.2, 4.2); var more := Vector4(0.22, 0.34, 0, 0); var on := true
var _x := Transform3D.IDENTITY; var _v := Vector3.ZERO; var _w := Vector3.ZERO; var _lock := Mutex.new(); var _clock := 0.0; var _t := -1.0; var _first := true; var k := 0
var ta: RID; var tb: RID; var _r: RID; var _h: RID; var _ubo: RID; var _sh: RID; var _pipe: RID; var _set: RID; var _own: Array[RID] = []; var _pa := Texture2DRD.new(); var _pb := Texture2DRD.new(); var _pr := Texture2DRD.new()

func _init(of: FftSea, table_: Dictionary) -> void:
	name = "HullWave"; fft = of; hull = table_; mesh = net(); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; custom_aabb = AABB(Vector3(-1e4, -1e3, -1e4), Vector3(2e4, 2e3, 2e4)); layers = 1 << (SeaFloorMap.HERS_LAYER - 1)
	mat.shader = load("res://look/hull_wave.gdshader"); mat.render_priority = 3; mat.set_shader_parameter("place", _pa); mat.set_shader_parameter("speed", _pb); mat.set_shader_parameter("roots", _pr); mat.set_shader_parameter("grain", WhiteWater.skin("foam_cloud")); material_override = mat
	if WAKE: wake = WakeWater.new(self)
	fft.riders.push_front(_step); now = self      # (before the parcels: they are taken off this step's sheet)

## the hull's half width at every height and place along it, read off its mesh: {"img": Image, "z": Vector2(stern, bow), "y": Vector2(low, high)}
static func table(m: Mesh, nz := 256, ny := 48) -> Dictionary:
	var f := m.get_faces(); var box := m.get_aabb(); var y0 := box.position.y; var y1 := box.end.y; var zs := box.end.z; var zb := box.position.z; var g := PackedFloat32Array(); g.resize(nz * ny); g.fill(-1.0)
	for j in ny:
		var y := lerpf(y0 + 0.01, y1 - 0.01, float(j) / (ny - 1))
		for i in range(0, f.size(), 3):
			var c: Array = []
			for e in 3:
				var a := f[i + e]; var b := f[i + (e + 1) % 3]; if (a.y > y) != (b.y > y): c.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
			if c.size() < 2: continue
			var p: Vector3 = c[0]; var q: Vector3 = c[1]; var ip := (p.z - zs) / (zb - zs) * (nz - 1); var iq := (q.z - zs) / (zb - zs) * (nz - 1)
			for n in range(maxi(ceili(minf(ip, iq) - 0.5), 0), mini(floori(maxf(ip, iq) + 0.5), nz - 1) + 1): var h := clampf((n - ip) / (iq - ip), 0.0, 1.0) if absf(iq - ip) > 1e-4 else 0.0; var w := absf(lerpf(p.x, q.x, h)); if w > g[j * nz + n]: g[j * nz + n] = w
	var deck := PackedFloat32Array(); for n in nz:
		var top := 0; for j in ny: if g[j * nz + n] >= 0.0: top = j
		deck.append(lerpf(y0 + 0.01, y1 - 0.01, float(top) / (ny - 1)))
	for n in nz: for j in ny: if g[j * nz + n] < 0.0: g[j * nz + n] = g[(j - 1) * nz + n] if j > 0 else 0.0      # (over the deck: as wide as its edge; under the keel: nothing)
	var both := PackedFloat32Array(); for j in ny: for n in nz: both.append_array([g[j * nz + n], deck[n], 0.0, 0.0])
	var im := Image.create_from_data(nz, ny, false, Image.FORMAT_RGBAF, both.to_byte_array()); return {"img": im, "z": Vector2(zs, zb), "y": Vector2(y0, y1)}

static func net() -> ArrayMesh:      # both sides, all rows, a few skins one over the other
	if _net: return _net
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for c in SHELLS: for sd in (4 if c % 2 == 0 else 2):      # (what pours off the deck is thin: fewer skins)
		var o := v.size(); for j in AGES: for i in S: v.append(Vector3(sd * S + i, j, c)); uv.append(Vector2(i, j))
		for j in AGES - 1: for i in S - 1: var q := o + j * S + i; for e in [q, q + 1, q + S + 1, q, q + S + 1, q + S]: ix.append(e)
	var m := []; m.resize(Mesh.ARRAY_MAX); m[Mesh.ARRAY_VERTEX] = v; m[Mesh.ARRAY_TEX_UV] = uv; m[Mesh.ARRAY_INDEX] = ix; _net = ArrayMesh.new(); _net.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m); return _net

func _process(_d: float) -> void: var c := get_viewport().get_camera_3d(); visible = c == null or SprayParcels.dry(c, fft)      # (from below one sees its white and its air, not what flies over the sea)
func move(x: Transform3D, v: Vector3, w: Vector3) -> void: _lock.lock(); _x = x; _v = v; _w = w; _lock.unlock()

func _make(rd: RenderingDevice) -> bool:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/hull_wave.glsl"); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("hull_wave: " + sp.compile_error_compute); on = false; return false
	_sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh)
	var tex := func(w: int, h: int, data: Array) -> RID:
		var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; f.width = w; f.height = h; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
		var t := rd.texture_create(f, RDTextureView.new(), data); if data.is_empty(): rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1)
		return t
	var im: Image = hull.img; ta = tex.call(W, AGES, []); tb = tex.call(W, AGES, []); _r = tex.call(W, 7, []); _h = tex.call(im.get_width(), im.get_height(), [im.get_data()]); _ubo = rd.uniform_buffer_create(13 * 16)
	var u := func(n: int, t: Array) -> RDUniform:
		var q := RDUniform.new(); q.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; q.binding = n; return SprayParcels._ids(q, t)
	var d := []; for l in 4: d.append(rd.texture_create_shared_from_slice(RDTextureView.new(), fft.disp_tex.texture_rd_rid, l, 0, 1, RenderingDevice.TEXTURE_SLICE_2D)); _own.append(d[-1])
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 6; ub.add_id(_ubo)
	if wake: wake.make(rd, _h, d); if not wake.on: wake = null
	var spare: RID = wake.add if wake else RID(); if not spare.is_valid(): var f := RDTextureFormat.new(); f.format = RenderingDevice.DATA_FORMAT_R32_UINT; f.width = 8; f.height = 8; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT; spare = rd.texture_create(f, RDTextureView.new()); _own.append(spare)
	_set = rd.uniform_set_create([u.call(7, [spare]), u.call(0, [ta]), u.call(1, [tb]), u.call(2, [_r]), u.call(3, [_h]), u.call(4, d), u.call(5, [fft.foam_tex.texture_rd_rid]), ub], _sh, 0); _pa.texture_rd_rid = ta; _pb.texture_rd_rid = tb; _pr.texture_rd_rid = _r; return true

func _step(rd: RenderingDevice, t: float) -> void:
	if not on or not _pipe.is_valid() and not _make(rd): return
	var dt := t - _t if _t >= 0.0 else 0.0; _t = t; if dt <= 0.0 or dt > 0.5: _first = true; dt = 1.0 / 60.0
	_lock.lock(); var x := _x; var v := _v; var w := _w; _lock.unlock(); if x == Transform3D.IDENTITY: return
	var k0 := floori(_clock / TAU_S); _clock += dt; k = floori(_clock / TAU_S); var wd: Vector2 = fft.foam.wind; var m: Vector2 = fft._foam_c; var b := x.basis
	var p := PackedFloat32Array([k % AGES, _clock / TAU_S - k, dt, k - k0, b.x.x, b.x.y, b.x.z, TAU_S, b.y.x, b.y.y, b.y.z, fmod(_clock, 4096.0), b.z.x, b.z.y, b.z.z, 1.0 if _first else 0.0, x.origin.x, x.origin.y - level, x.origin.z, 0, v.x, v.y, v.z, 0, w.x, w.y, w.z, 0, wd.x, wd.y, fft.foam.U, wake.size if wake and wake.c.x != INF else 0.0, m.x, m.y, FftSea.FOAM_SIZE, 0,
		fft.patch.x, fft.patch.y, fft.patch.z, fft.patch.w, hull.z.x, hull.z.y, hull.y.x, hull.y.y, jet.x, jet.y, jet.z, jet.w, more.x, more.y, wake.c.x if wake and wake.c.x != INF else 0.0, wake.c.y if wake and wake.c.x != INF else 0.0]); _first = false; rd.buffer_update(_ubo, 0, p.size() * 4, p.to_byte_array())
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _set, 0)
	for s in 2: rd.compute_list_set_push_constant(cl, PackedInt32Array([s, 0, 0, 0]).to_byte_array(), 16); rd.compute_list_dispatch(cl, W / 8, 1 if s == 0 else AGES, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end(); if wake: wake.step(rd, x, v, dt)
	mat.set_shader_parameter.call_deferred("row", Vector4(k % AGES, _clock / TAU_S - k, k % 3840, TAU_S))

func _exit_tree() -> void:
	if now == self: now = null
	fft.riders.erase(_step); for q in [_pa, _pb, _pr]: q.texture_rd_rid = RID()
	var w_: Array[RID] = wake.gone() if wake else ([] as Array[RID]); var all_ := w_ + _own + [ta, tb, _r, _h, _ubo, _pipe, _sh]; RenderingServer.call_on_render_thread(func() -> void: var rd := RenderingServer.get_rendering_device(); for r in all_: if r.is_valid(): rd.free_rid(r))
func dump(path: String) -> void:      # (for a look from outside: the sheet's places, speeds, roots, raw)
	var rd := RenderingServer.get_rendering_device(); for q in [["a", ta], ["b", tb], ["r", _r]]: FileAccess.open(path + "_" + q[0] + ".bin", FileAccess.WRITE).store_buffer(rd.texture_get_data(q[1], 0))
	print("LIVE dump row %d + %.2f of %s" % [k % AGES, _clock / TAU_S - k, _x])
func told() -> String:      # (a test's question; slow)
	if not _r.is_valid(): return "HULL never started"
	var rd := RenderingServer.get_rendering_device(); var r := rd.texture_get_data(_r, 0).to_float32_array(); var a := rd.texture_get_data(ta, 0).to_float32_array(); var hi := -99.0; var n := 0; var w := -99.0; var j := 0.0; var where := 0; var i6 := 6 * W * 4; var wet := 0.0
	for i in 2 * S: if r[(W + i) * 4 + 3] > w: w = r[(W + i) * 4 + 3]; where = i
	for i in range(2 * S, W): wet = maxf(wet, r[(4 * W + i) * 4 + 3])
	for i in 2 * S: j = maxf(j, r[i6 + i * 4 + 3])
	for i in range(0, a.size(), 4): if a[i + 3] > 1e-5: n += 1; hi = maxf(hi, a[i + 2])
	return "HULL push at most %.1f m/s at station %d, jet %.1f m/s, %d bits in the air, highest %.1f m over the still level, %.2f m of water on deck" % [w, where, j, n, hi, wet]
