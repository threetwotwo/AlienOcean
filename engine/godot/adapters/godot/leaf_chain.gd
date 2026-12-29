## Leaf chain 0.2.0 (thread "Rebuild the seagrass", 22 Dec 2026; Gary: "Make sure the grass never clips and reacts to things swimming/moving through
## it"): the memory of leaves that something touches. Each is a bending blade of N stretches, held at its foot; what touches it turns the whole length below the
## touch a little (look/leaf_chain.glsl says how and why), and let go it comes back slowly. One compute pass a frame on the renderer's own device; the
## leaves' shader reads how far each is turned from a small picture. Without a renderer (headless) nothing bends.
## step() is the same sum in GDScript, for the checks (tests/test_leaf_chain.gd holds the two together).
extends RefCounted

const N := 10              # stretches a leaf
const ROW := 128           # leaves a row of the picture
const CAP := 32768         # leaves that can be kept at once: the garden's bed for good, the outer beds' squares while something is in them
const REST := 1.2          # s: how slowly a leaf comes back (after 3.6 s a twentieth is left; 0.9 until 29 Dec 2026)
const HEAD := 68           # rows of the frame's numbers before the bodies
const SOFT_M := 0.10       # m: how far ahead of a body the water it moves already bends a leaf
const SOFT_S := 0.12       # s: how quickly
const ELL := 0.25
const FOOT := 1.0
const MOST := 2.2
const TURN := 0.35
const EVEN_S := 0.1
const ROUNDS := 8
const STEP := 1.0 / 45.0   # s: a longer frame is taken in two or more

var rd: RenderingDevice = null
var now := Texture2DRD.new(); var was := Texture2DRD.new()
var used := 0              # leaves up to the last block in use
var _pipe: RID; var _shader: RID; var _leaves: RID; var _kept: RID; var _frame: RID; var _tex: Array[RID] = []; var _set: RID      # _tex: now, a frame ago
var _blocks := []          # [[first, count, free], ...] in order
var _bad := false
var rest := REST
var sheet = null           # WaterSheet: the water that what swims by moves (opened before start()); null = only a touch bends a leaf
var _none: RID; var _lin: RID

static func source() -> String:
	var g := FileAccess.get_file_as_string("res://look/leaf_chain.glsl"); var c := FileAccess.get_file_as_string("res://look/ribbon_leaf.gdshaderinc")
	var a := c.find("// <the leaf's own curve"); var b := c.find("// </the leaf's own curve>")
	return g.replace("\nCHAIN_CURVE\n", "\n" + c.substr(a, b - a) + "\n")

func start() -> bool:
	if RenderingServer.get_rendering_device() == null: return false
	RenderingServer.call_on_render_thread(_start); return true

func _start() -> void:
	rd = RenderingServer.get_rendering_device(); build(rd); now.texture_rd_rid = _tex[0]; was.texture_rd_rid = _tex[1]

## also for a device of a check's own
func build(device: RenderingDevice, cap := CAP) -> void:
	rd = device; var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = source()
	var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("leaf_chain.glsl: " + sp.compile_error_compute); _bad = true; return
	_shader = rd.shader_create_from_spirv(sp, "leaf_chain"); _pipe = rd.compute_pipeline_create(_shader)
	_leaves = rd.storage_buffer_create(cap * 80); _kept = rd.storage_buffer_create(cap * (N + 1) * 8); _frame = rd.storage_buffer_create((HEAD + 4 * 40) * 16)
	rd.buffer_clear(_leaves, 0, cap * 80); rd.buffer_clear(_kept, 0, cap * (N + 1) * 8)
	for i in 2:
		var f := RDTextureFormat.new(); f.width = N * ROW; f.height = cap / ROW; f.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
		f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
		var t := rd.texture_create(f, RDTextureView.new()); rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1); _tex.append(t)
	if sheet == null or sheet._t.is_empty(): var f := RDTextureFormat.new(); f.width = 4; f.height = 4; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT; _none = rd.texture_create(f, RDTextureView.new()); rd.texture_clear(_none, Color(0, 0, 0, 0), 0, 1, 0, 1)
	var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(ss)
	var us := []; var fl := RDUniform.new(); fl.binding = 4; fl.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; fl.add_id(_lin); fl.add_id(_none if _none.is_valid() else sheet._t[0]); us.append(fl)
	for b in [[0, _leaves], [1, _kept], [2, _frame], [3, _tex[0]]]:
		var u := RDUniform.new(); u.binding = b[0]; u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if b[0] == 3 else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.add_id(b[1]); us.append(u)
	_set = rd.uniform_set_create(us, _shader, 0)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _tex.is_empty(): return
	now.texture_rd_rid = RID(); was.texture_rd_rid = RID()      # a material may outlive its grass (WaterSway keeps them): it must not ask for pictures that are gone
	if rd == RenderingServer.get_rendering_device(): RenderingServer.call_on_render_thread(free_all.bind(rd, [_pipe, _shader, _leaves, _kept, _frame, _lin, _none] + _tex))
static func free_all(device: RenderingDevice, ids: Array) -> void:
	for r: RID in ids: if r.is_valid(): device.free_rid(r)

## Room for a set of leaves; -1 = there is none. rows: as a MultiMesh keeps them (20 numbers a leaf), its leaves numbered in basis z.y.
func take(rows: PackedFloat32Array) -> int:
	var n := rows.size() / 20
	for i in _blocks.size():
		var b: Array = _blocks[i]
		if not b[2] or b[1] < n: continue
		if b[1] > n: _blocks.insert(i + 1, [b[0] + n, b[1] - n, true]); b[1] = n
		b[2] = false; put(b[0], rows); return b[0]
	if used + n > CAP: return -1
	_blocks.append([used, n, false]); used += n; put(used - n, rows); return used - n

func give_back(at: int) -> void:
	for i in _blocks.size():
		if _blocks[i][0] != at: continue
		_blocks[i][2] = true
		for j in [i, i - 1]: if j >= 0 and j + 1 < _blocks.size() and _blocks[j][2] and _blocks[j + 1][2]: _blocks[j][1] += _blocks[j + 1][1]; _blocks.remove_at(j + 1)
		if _blocks[-1][2]: used = _blocks[-1][0]; _blocks.pop_back()
		return

## new leaves in a block (they start at rest)
func put(at: int, rows: PackedFloat32Array) -> void:
	RenderingServer.call_on_render_thread(_put.bind(at, rows.to_byte_array()))
func _put(at: int, rows: PackedByteArray) -> void:
	if _bad or rd == null or rows.is_empty(): return
	var n := rows.size() / 80; rd.buffer_update(_leaves, at * 80, rows.size(), rows); rd.buffer_clear(_kept, at * (N + 1) * 8, n * (N + 1) * 8)

## every leaf at rest at once (after a cut)
func lay_down() -> void:
	RenderingServer.call_on_render_thread(func(): if rd != null and not _bad: rd.buffer_clear(_kept, 0, CAP * (N + 1) * 8); for t in _tex: rd.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1))

## Once a drawn frame. sway: PlantSway.uniforms + [tau], and PlantSway.life; bodies: LeafMovers.
func frame(dt: float, sway: Array, mv, rows: PackedVector4Array) -> void:
	if used == 0: return
	RenderingServer.call_on_render_thread(_run.bind(used, dt, pack(sway, rows, sheet.place() if sheet != null else Vector4.ZERO), rows.size() / 4, mv.bound))

static func pack(sway: Array, rows: PackedVector4Array, sheet_at := Vector4.ZERO) -> PackedByteArray:
	var li: Array = sway[4] if sway.size() > 4 else [_still(), _still()]
	var f := PackedVector4Array(); f.append_array(sway[0]); f.append_array(sway[1]); f.append(Vector4(sway[2].x, sway[2].y, sway[3], 0.0)); f.append_array(li[0]); f.append_array(li[1]); f.append(sheet_at); f.append_array(rows); return f.to_byte_array()

static func _still() -> PackedVector4Array: var o := PackedVector4Array(); o.resize(5); return o

func _run(n: int, dt: float, data: PackedByteArray, bodies: int, bound: Vector4) -> void:
	if _bad or rd == null: return
	rd.texture_copy(_tex[0], _tex[1], Vector3.ZERO, Vector3.ZERO, Vector3(N * ROW, ceili(float(n) / ROW), 1), 0, 0, 0, 0)
	rd.buffer_update(_frame, 0, data.size(), data); var pc := PackedByteArray(); pc.resize(48)
	pc.encode_s32(0, n); pc.encode_s32(4, bodies); pc.encode_s32(8, clampi(ceili(dt / STEP), 1, 6)); pc.encode_s32(12, ROW)
	pc.encode_float(16, dt); pc.encode_float(20, rest); pc.encode_float(24, SOFT_M); pc.encode_float(28, SOFT_S); for i in 4: pc.encode_float(32 + 4 * i, bound[i])
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe); rd.compute_list_bind_uniform_set(l, _set, 0); rd.compute_list_set_push_constant(l, pc, pc.size())
	rd.compute_list_dispatch(l, (n + 63) / 64, 1, 1); rd.compute_list_end()

# ---- the same in GDScript, one leaf at a time -------------------------------------------------------------------------------------------------
## q: GrassField's pose [foot, tip, d0, d1, wall, L]; be: how far each stretch is turned (N, changed in place); cones: LeafMovers.rows(), four a body
static func step(be: PackedVector2Array, root: Vector3, q: Array, W: float, rise: Vector2, rows: PackedVector4Array, bodies: int, dt: float, rounds := ROUNDS) -> void:
	var L: float = q[5]; var seg := L / N; var b0 := PackedVector2Array(); var k2 := (seg / ELL) * (seg / ELL); var cp := PackedFloat64Array(); cp.append(1.0 / (1.0 + FOOT + k2))
	for j in N: b0.append(GrassField.leaf_lean((j + 0.5) / N, q)); if j > 0: cp.append(1.0 / ((1.0 if j == N - 1 else 2.0) + k2 - cp[j - 1]))
	var nb := []
	for i in bodies:
		var A := rows[4 * i]; var B := rows[4 * i + 1]
		if nb.size() < 12 and (root + Vector3(0, 0.4 * L, 0)).distance_to(0.5 * (_v(A) + _v(B))) < 0.5 * _v(A).distance_to(_v(B)) + maxf(A.w, B.w) + SOFT_M + 0.8 * L: nb.append(4 * i)
	var subs := clampi(ceili(dt / STEP), 1, 6); var h := dt / subs; var back := exp(-h / REST); var ease := 1.0 - exp(-h / SOFT_S); var even := 0.25 * (1.0 - exp(-h / EVEN_S))
	for u in subs:
		var f := float(u + 1) / subs
		var pre := be[0]
		for j in N: var e := be[j]; be[j] = _hold((e + even * (pre + (be[j + 1] if j < N - 1 else e) - 2.0 * e)) * back, b0[j], j, q); pre = e
		if nb.is_empty(): continue
		var P := places(be, b0, root, L, rise)
		for r in maxi(rounds, 1):
			var hit := false
			for i: int in nb:
				var a := _v(rows[i + 2]).lerp(_v(rows[i]), f); var b := _v(rows[i + 3]).lerp(_v(rows[i + 1]), f); var deep := -SOFT_M; var k := -1; var sk := 0.0; var way := Vector3.ZERO
				for j in N:
					var st := meet(P[j], P[j + 1], a, b)
					if j == 0 and st.x < 0.3: continue
					var v := P[j].lerp(P[j + 1], st.x) - a.lerp(b, st.y); var m := v.length(); var d := lerpf(rows[i].w, rows[i + 1].w, st.y) + 0.35 * W + 0.004 - m
					if d > deep: deep = d; k = j; sk = st.x; way = v / maxf(m, 1e-5)
				if k < 0 or (deep <= 0.0 and r > 0) or (deep > 0.0 and rounds == 0): continue
				_push(be, b0, cp, q, seg, k, sk, way, deep if deep > 0.0 else ease * (deep + SOFT_M) * (deep + SOFT_M) / (2.0 * SOFT_M)); P = places(be, b0, root, L, rise); hit = hit or deep > 5e-4
			if not hit: break
	var most := 0.0; for j in N: most = maxf(most, be[j].length_squared())
	if most < 1e-7 and nb.is_empty(): be.fill(Vector2.ZERO)

static func _v(a: Vector4) -> Vector3: return Vector3(a.x, a.y, a.z)
static func places(be: PackedVector2Array, b0: PackedVector2Array, root: Vector3, L: float, rise: Vector2) -> PackedVector3Array:
	var c := Vector3.ZERO; var P := PackedVector3Array([root])
	for j in N: c += L / N * GrassField.leaf_dir(b0[j] + be[j]); P.append(root + GrassField.leaf_rest((j + 1.0) / N, c, rise))
	return P
static func _hold(e: Vector2, b0: Vector2, j: int, q: Array) -> Vector2:
	var b := (b0 + e).limit_length(MOST); var w: float = (q[4] as Vector2).length()
	if w > 0.0 and w < 3.5: var n: Vector2 = q[4] / w; b -= n * maxf(b.dot(n) - (w - 1.0) * GrassField.leaf_rise((j + 0.5) / N), 0.0)
	return b - b0
static func meet(p: Vector3, p1: Vector3, a: Vector3, b: Vector3) -> Vector2:
	var u := p1 - p; var v := b - a; var r := p - a; var A := u.dot(u) + 1e-9; var E := v.dot(v) + 1e-9; var F := v.dot(r); var C := u.dot(r); var B := u.dot(v); var den := A * E - B * B
	var s := clampf((B * F - C * E) / den, 0.0, 1.0) if den > 1e-9 * A * E + 1e-12 else 0.5; var t := clampf((B * s + F) / E, 0.0, 1.0); return Vector2(clampf((B * t - C) / A, 0.0, 1.0), t)
static func _push(be: PackedVector2Array, b0: PackedVector2Array, cp: PackedFloat64Array, q: Array, seg: float, k: int, s: float, n: Vector3, d: float) -> void:
	var g := PackedVector2Array(); var x := PackedVector2Array(); g.resize(N); x.resize(N)
	for j in k + 1:
		var b := b0[j] + be[j]; var m := maxf(b.length(), 1e-3); var sn := sin(m) / m; var c := (cos(m) - sn) / (m * m); var nb := n.x * b.x + n.z * b.y
		g[j] = (Vector2(n.x, n.z) * sn + b * (nb * c - n.y * sn)) * (seg * (s if j == k else 1.0))
	x[0] = g[0] * cp[0]
	for j in range(1, N): x[j] = (g[j] + x[j - 1]) * cp[j]
	for j in range(N - 2, -1, -1): x[j] += x[j + 1] * cp[j]
	var gx := 0.0; var most := 1e-9
	for j in N: gx += g[j].dot(x[j]); most = maxf(most, x[j].length())
	var l := minf(d / maxf(gx, 1e-6 * q[5] * q[5]), TURN / most)
	for j in N: be[j] = _hold(be[j] + x[j] * l, b0[j], j, q)
