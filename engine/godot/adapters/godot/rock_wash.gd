## Rock wash 0.1.0 (2 Jan 2027, white water): the water that climbs a rock in the surf and runs back, look/rock_wash.glsl. One pool at a time, round the stone nearest to the eye (SeaTouch.stone).
## It rides on the sea's own step (FftSea.riders), so it eases into the very waves that are drawn. Asleep it costs nothing.
##   RockWash.new(fft); rest_on(node, middle, size m)   the rock's shape from above is read on another core; then it runs     leave()
## Globals: wash_top (how much higher than the sea's own waves m, depth m, white 0..1, the height the sea's net has there m over the still sea), wash_at (middle island x, y; size m; 1 = there is one), wash_flow (how high the run-off hangs on the stone m over the still sea, how it runs x, y m/s), wash_skin (foam from close by, the sea's own tile), wash_more (a clock s, the still sea's height in the world m)
class_name RockWash extends RefCounted
const N := 256
static var on := OS.get_environment("AO_ROCK_WASH") != "0"; static var now: RockWash = null      # the one in the picture: the spray looks at it (adapters/godot/spray_parcels.gd)
var grains: FoamGrains; var fft: FftSea; var top := Texture2DRD.new(); var flow := Texture2DRD.new(); var at := Vector4.ZERO; var depth := 6.0; var test := Vector4.ZERO; var way := Vector2.RIGHT; var steps := 0; var still := 0.0
var _rd: RenderingDevice; var _sh: RID; var _pipe: RID; var _set: RID; var _ubo: RID; var _im := {}; var _lin: RID; var _own: Array[RID] = []; var _t := -1.0; var _fresh := true; var _bed := PackedFloat32Array(); var _task := -1; var _dead := false; var _clock := 0.0; var _none: RID; var n_ := N      # (texels across)

## for other programs on the graphics chip (the wet film: adapters/godot/wet_body.gd): wash_top and wash_flow themselves, always the newest; an empty RID while it sleeps
var top_rd: RID: get = _top_rd
var flow_rd: RID: get = _flow_rd
func _top_rd() -> RID: return _im.get("top", RID())
func _flow_rd() -> RID: return _im.get("flow", RID())

static func declare_globals() -> void:
	if Engine.has_meta("rock_wash_globals"): return
	Engine.set_meta("rock_wash_globals", true); FoamGrains.declare_globals(); var rs := RenderingServer; rs.global_shader_parameter_add("wash_top", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null); rs.global_shader_parameter_add("wash_flow", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null); rs.global_shader_parameter_add("wash_skin", rs.GLOBAL_VAR_TYPE_SAMPLER2D, load("res://assets/sea/white/foam_near.png")); rs.global_shader_parameter_add("wash_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 1, 0)); rs.global_shader_parameter_add("wash_more", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

func _init(of: FftSea = null) -> void:
	fft = of; declare_globals(); if FoamGrains.on: grains = FoamGrains.now if FoamGrains.now != null else FoamGrains.new()
	if fft != null: fft.riders.append(_step)

## the rock: its triangles in the world, looked at from above, water_y the still sea's height
func rest_on(n: Node3D, middle: Vector3, size: float, water_y: float) -> void:
	var f := PackedVector3Array(); var own: Array = n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: own.append(n)
	for m: MeshInstance3D in own:
		if m.mesh == null or not m.visible: continue
		var g: PackedVector3Array = m.global_transform * m.mesh.get_faces(); if m.global_transform.basis.determinant() < 0.0: g.reverse()      # (mirrored, its outside would be its inside)
		f.append_array(g)
	_finish(); now = self; still = water_y; _bed = PackedFloat32Array(); at = Vector4(middle.x, -middle.z, size, 1.0); _task = WorkerThreadPool.add_task(_look.bind(f, Vector2(middle.x, -middle.z), size, water_y, depth))

## a body that moves (a ship; 2 Jan 2027, Gary: "Climbing surfaces"): its top is read once in its own frame, then looked up as it lies at every step. move() each tick
var _form := PackedFloat32Array(); var _rides := false; var _x := Transform3D.IDENTITY; var _v := Vector3.ZERO; var _was := Vector3.ZERO; var _mid := Vector4.ZERO; var _lock := Mutex.new(); var stream := 0.35
func ride(n: Node3D, size: float, water_y: float) -> void:
	var f := PackedVector3Array(); var x := n.global_transform.orthonormalized(); var back := x.affine_inverse(); var own: Array = n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: own.append(n)
	for m: MeshInstance3D in own: if m.mesh != null and m.visible: f.append_array((back * m.global_transform) * m.mesh.get_faces())
	_finish(); now = self; still = water_y; _form = PackedFloat32Array(); _rides = true; _x = x; if f.is_empty(): return
	var box := AABB(f[0], Vector3.ZERO); for q in f: box = box.expand(q)
	var c := box.get_center(); var wide := 1.06 * maxf(box.size.x, box.size.z); _mid = Vector4(c.x, c.z, wide, stream); at = Vector4(x.origin.x, -x.origin.z, size, 1.0); _task = WorkerThreadPool.add_task(_outline.bind(f, Vector2(c.x, -c.z), wide))
## the same, its shape told as balls [x, y, z, radius] in its own frame: no mesh has to be read back from the graphics chip (the small sub: 107 ms, a stop one sees)
func ride_balls(balls: Array, x: Transform3D, size: float, water_y: float) -> void:
	_finish(); now = self; still = water_y; _form = PackedFloat32Array(); _rides = true; _x = x.orthonormalized(); var q := PackedFloat32Array(); var lo := Vector2(1e9, 1e9); var hi := -lo
	for b: Array in balls: q.append_array([b[0], b[1], b[2], b[3]]); lo = lo.min(Vector2(b[0] - b[3], b[2] - b[3])); hi = hi.max(Vector2(b[0] + b[3], b[2] + b[3]))
	var c := (lo + hi) * 0.5; var wide := 1.06 * maxf(hi.x - lo.x, hi.y - lo.y); _mid = Vector4(c.x, c.y, wide, stream); at = Vector4(x.origin.x, -x.origin.z, size, 1.0); _task = WorkerThreadPool.add_task(_heaps.bind(q, Vector2(c.x, -c.y), wide))
func _heaps(q: PackedFloat32Array, c: Vector2, wide: float) -> void:
	var b := PackedFloat32Array(); b.resize(N * N); b.fill(-99.0); var k: float = float(N) / wide; var half: float = 0.5 * float(N) - 0.5; var n: int = q.size(); var i: int = 0
	while i < n:
		var r: float = 0.88 * q[i + 3]; var cx: float = (q[i] - c.x) * k + half; var cy: float = (-q[i + 2] - c.y) * k + half; var y: float = q[i + 1]; var rk: float = r * k; i += 4
		for iy: int in range(maxi(ceili(cy - rk), 0), mini(floori(cy + rk), N - 1) + 1):
			for ix: int in range(maxi(ceili(cx - rk), 0), mini(floori(cx + rk), N - 1) + 1):
				var dx: float = (float(ix) - cx) / k; var dy: float = (float(iy) - cy) / k; var s: float = r * r - dx * dx - dy * dy; if s < 0.0: continue
				var h: float = y + sqrt(s); var j: int = iy * N + ix; if h > b[j]: b[j] = h
	_formed(_drained(b), wide)
## a hull sheds water: between balls lie hollows she does not have, and the puddle in each stood through her skin as a patch of sea (2 Jan 2027, found by the rain thread on the sub's engine). Each hollow is filled to where it runs over (Planchon and Darboux 2001).
## (And the balls a little smaller than she is told, or the sea stands off her by what they stick out)
func _drained(b: PackedFloat32Array) -> PackedFloat32Array:
	var w_: PackedFloat32Array = b.duplicate(); for iy: int in range(1, N - 1): for ix: int in range(1, N - 1): w_[iy * N + ix] = 1e6      # (the sea comes in from the rim: a gap between balls that it cannot reach is hull too)
	for turn: int in 12:
		var moved := false
		for a: int in range(1, N - 1):
			var iy: int = a if (turn & 1) == 0 else N - 1 - a
			for c: int in range(1, N - 1):
				var j: int = iy * N + (c if (turn & 2) == 0 else N - 1 - c); var h: float = w_[j]; var g: float = b[j]; if h <= g: continue
				var m: float = maxf(minf(minf(w_[j - 1], w_[j + 1]), minf(w_[j - N], w_[j + N])), g); if m < h: w_[j] = m; moved = true
		if not moved: break
	return w_
## a body that bends (a swimmer): told as up to 16 balls in the world at every step; middle = where the pool stands, moved on at speed v. Small, so its pool is half as fine
var _balls := PackedFloat32Array()
func wade(p: PackedVector3Array, r: PackedFloat32Array, middle: Vector3, v: Vector3, size := 0.0, water_y := 0.0) -> void:
	var b := PackedFloat32Array(); b.resize(64); for i in mini(p.size(), 16): b[i * 4] = p[i].x; b[i * 4 + 1] = -p[i].z; b[i * 4 + 2] = p[i].y; b[i * 4 + 3] = r[i]
	_lock.lock(); _balls = b; _x = Transform3D(Basis(), middle); _v = v; _lock.unlock()
	if size > 0.0: now = self; n_ = 128; still = water_y; _rides = true; _mid = Vector4(0, 0, 1, stream); at = Vector4(middle.x, -middle.z, size, 1.0); _form = b; _fresh = true
func move(x: Transform3D, v: Vector3) -> void: _lock.lock(); _x = x.orthonormalized(); _v = v; _lock.unlock()
func _outline(f: PackedVector3Array, c: Vector2, wide: float) -> void:
	var b := PackedFloat32Array(); b.resize(N * N); b.fill(-99.0); _above(b, f, c, wide, 0.0, 98.0); _formed(b, wide)
func _formed(b: PackedFloat32Array, wide: float) -> void:
	var far := _off(b, -98.0); var k: float = wide / float(N); var out := PackedFloat32Array(); out.resize(N * N * 4)
	for j: int in N * N: out[j * 4] = b[j]; out[j * 4 + 1] = far[j] * k
	_form = out; _fresh = true

func _look(f: PackedVector3Array, c: Vector2, size: float, water_y: float, deep: float) -> void:
	bed_from(solid(f, c, size, water_y, deep), size, deep)

## what the water stands on or against in every column (2 Jan 2027): a rock that leans out over the sea, or has a hole in it, is not solid from its top down. Read from above only, the sea had no place under the overhang: a flat white band stood there, and a white plug in the hole.
## All the skins a column passes, from the top down: in by one that looks up, out by one that looks down. What lets the water through under it (its underside above the still sea) is a roof and does not count; the top of the next stone below does
static func solid(f: PackedVector3Array, c: Vector2, size: float, water_y: float, deep: float) -> PackedFloat32Array:
	var k: float = float(N) / size; var half: float = 0.5 * float(N) - 0.5 + 0.0137; var hy: float = half + 0.0171; var n: int = f.size(); var i: int = 0; var s := PackedInt64Array()      # (the small shifts: no column runs exactly along an edge, where it would count twice)
	while i < n:
		var p: Vector3 = f[i]; var q: Vector3 = f[i + 1]; var r: Vector3 = f[i + 2]; i += 3
		var ax: float = (p.x - c.x) * k + half; var ay: float = (-p.z - c.y) * k + hy; var bx: float = (q.x - c.x) * k + half; var by: float = (-q.z - c.y) * k + hy; var cx: float = (r.x - c.x) * k + half; var cy: float = (-r.z - c.y) * k + hy
		var ah: float = p.y - water_y; var bh: float = q.y - water_y; var ch: float = r.y - water_y; if maxf(ah, maxf(bh, ch)) < -deep: continue
		var x0: int = maxi(ceili(minf(ax, minf(bx, cx))), 0); var x1: int = mini(floori(maxf(ax, maxf(bx, cx))), N - 1); var y0: int = maxi(ceili(minf(ay, minf(by, cy))), 0); var y1: int = mini(floori(maxf(ay, maxf(by, cy))), N - 1)
		var det: float = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy); if absf(det) < 1e-9: continue
		var up: int = 1 if det < 0.0 else 0      # (an outside runs clockwise in this engine)
		for y: int in range(y0, y1 + 1):
			for x: int in range(x0, x1 + 1):
				var fx: float = float(x) - cx; var fy: float = float(y) - cy; var u: float = ((by - cy) * fx + (cx - bx) * fy) / det; var v: float = ((cy - ay) * fx + (ax - cx) * fy) / det
				if u < 0.0 or v < 0.0 or u + v > 1.0: continue
				var h: float = u * ah + v * bh + (1.0 - u - v) * ch; var j: int = y * N + x; s.append((j << 32) | (int((h + 1000.0) * 1000.0) << 1) | up)
	s.sort(); var b := PackedFloat32Array(); b.resize(N * N); b.fill(-deep); i = s.size() - 1
	while i >= 0:
		var j: int = s[i] >> 32; var inside: int = 0; var top: float = -deep; var done := false
		while i >= 0 and (s[i] >> 32) == j:
			var h: float = float((s[i] & 0xffffffff) >> 1) * 0.001 - 1000.0
			if not done:
				if (s[i] & 1) == 1:
					if inside == 0: top = h
					inside += 1
				elif inside > 0:
					inside -= 1
					if inside == 0:
						if h > 0.0: top = -deep
						else: done = true
			i -= 1
		b[j] = maxf(top, -deep)
	return b

func _above(b: PackedFloat32Array, f: PackedVector3Array, c: Vector2, size: float, water_y: float, deep: float) -> void:
	var k: float = float(N) / size; var half: float = 0.5 * float(N) - 0.5; var n: int = f.size()
	var i: int = 0
	while i < n:
		var p: Vector3 = f[i]; var q: Vector3 = f[i + 1]; var r: Vector3 = f[i + 2]; i += 3
		var ax: float = (p.x - c.x) * k + half; var ay: float = (-p.z - c.y) * k + half; var bx: float = (q.x - c.x) * k + half; var by: float = (-q.z - c.y) * k + half; var cx: float = (r.x - c.x) * k + half; var cy: float = (-r.z - c.y) * k + half
		var ah: float = p.y - water_y; var bh: float = q.y - water_y; var ch: float = r.y - water_y; if maxf(ah, maxf(bh, ch)) < -deep: continue
		var x0: int = maxi(ceili(minf(ax, minf(bx, cx))), 0); var x1: int = mini(floori(maxf(ax, maxf(bx, cx))), N - 1); var y0: int = maxi(ceili(minf(ay, minf(by, cy))), 0); var y1: int = mini(floori(maxf(ay, maxf(by, cy))), N - 1)
		var det: float = (by - cy) * (ax - cx) + (cx - bx) * (ay - cy); if absf(det) < 1e-9: continue
		for y: int in range(y0, y1 + 1):
			for x: int in range(x0, x1 + 1):
				var fx: float = float(x) - cx; var fy: float = float(y) - cy; var u: float = ((by - cy) * fx + (cx - bx) * fy) / det; var v: float = ((cy - ay) * fx + (ax - cx) * fy) / det
				if u < -0.001 or v < -0.001 or u + v > 1.001: continue
				var h: float = u * ah + v * bh + (1.0 - u - v) * ch; var j: int = y * N + x; if h > b[j]: b[j] = h

## heights over the still sea, N x N; how free the water is: wholly near the rock, eased into the sea farther off
func bed_from(b: PackedFloat32Array, size: float, deep: float) -> void:
	var far := _off(b, -minf(0.35 * deep, 2.0)); var out := PackedFloat32Array(); out.resize(N * N * 4)
	for y: int in N:
		for x: int in N:
			var j: int = y * N + x; var rim: float = minf(minf(float(x), float(N - 1 - x)), minf(float(y), float(N - 1 - y))) / float(N)
			var s_: float = far[j] / (far[j] + maxf(rim * float(N) - 2.0, 0.0) + 1e-3); out[j * 4] = b[j]; out[j * 4 + 1] = 1.0 - s_
	_bed = out; _fresh = true

func _off(b: PackedFloat32Array, near: float) -> PackedFloat32Array:      # how far it is from each texel to the nearest that stands higher than near, in texels
	var far := PackedFloat32Array(); far.resize(N * N); far.fill(1e6)
	for j: int in N * N: if b[j] > near: far[j] = 0.0
	for pass_: int in 2:      # (distance to the rock, there and back)
		for s: int in N * N:
			var j: int = s if pass_ == 0 else N * N - 1 - s; var x: int = posmod(j, N); var y: int = (j - x) >> 8; var d: float = far[j]; var o: int = -1 if pass_ == 0 else 1
			if x + o >= 0 and x + o < N: d = minf(d, far[j + o] + 1.0)
			if y + o >= 0 and y + o < N:
				d = minf(d, far[j + o * N] + 1.0)
				if x > 0: d = minf(d, far[j + o * N - 1] + 1.414)
				if x < N - 1: d = minf(d, far[j + o * N + 1] + 1.414)
			far[j] = d
	return far

func _finish() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _make(rd: RenderingDevice) -> bool:
	var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/rock_wash.glsl").replace("const int N = 256;", "const int N = %d;" % n_); var sp := rd.shader_compile_spirv_from_source(src)
	if sp.compile_error_compute != "": push_error("rock_wash: " + sp.compile_error_compute); _dead = true; return false
	_rd = rd; _sh = rd.shader_create_from_spirv(sp); _pipe = rd.compute_pipeline_create(_sh); _ubo = rd.uniform_buffer_create(27 * 16); var us: Array[RDUniform] = []
	for q: Array in [[0, "bed", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT], [1, "now", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT], [2, "next", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT], [3, "orbit", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT], [4, "sea", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT], [5, "top", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT], [8, "flow", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT], [9, "form", RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT]]:
		var f := RDTextureFormat.new(); f.format = q[2]; f.width = n_; f.height = n_; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT
		_im[q[1]] = rd.texture_create(f, RDTextureView.new()); rd.texture_clear(_im[q[1]], Color(0, 0, 0, 0), 0, 1, 0, 1); var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; u.binding = q[0]; u.add_id(_im[q[1]]); us.append(u)
	var ss := RDSamplerState.new(); ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mip_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(ss)
	if fft == null: var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; f.array_layers = 4; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.width = 4; f.height = 4; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT; _none = rd.texture_create(f, RDTextureView.new())
	var d := RDUniform.new(); d.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; d.binding = 6; d.add_id(_lin); d.add_id(fft._disp if fft != null else _none); us.append(d)
	var ub := RDUniform.new(); ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.binding = 7; ub.add_id(_ubo); us.append(ub); _set = rd.uniform_set_create(us, _sh, 0)
	top.texture_rd_rid = _im.top; RenderingServer.global_shader_parameter_set.call_deferred("wash_top", top); flow.texture_rd_rid = _im.flow; RenderingServer.global_shader_parameter_set.call_deferred("wash_flow", flow); return true

func _step(rd: RenderingDevice, t: float) -> void:      # (render thread, after the sea's own step)
	if _dead or at.w < 0.5 or (_form if _rides else _bed).is_empty() or (not _pipe.is_valid() and not _make(rd)): return
	var dt := t - _t; if _t < 0.0 or dt < 0.0 or dt > 0.5: _fresh = true; dt = 1.0 / 60.0
	if dt < 1e-4: return
	_lock.lock(); var x := _x; var vel := _v; var balls := _balls.duplicate(); _lock.unlock();
	_t = t; var fresh := _fresh; _fresh = false; _clock = 0.0 if fresh else _clock + dt; if fresh and balls.is_empty(): rd.texture_update(_im.form if _rides else _im.bed, 0, (_form if _rides else _bed).to_byte_array())
	if fresh: rd.texture_clear(_im.orbit, Color(0, 0, 0, 0), 0, 1, 0, 1)
	if _rides: at.x = x.origin.x; at.y = -x.origin.z
	if fresh: _was = vel
	var gain := (vel - _was).limit_length(20.0 * dt); _was += gain      # (two g at most: a ship that is set down elsewhere throws nothing)
	var dx := at.z / n_; var most := 0.55 * dx / (sqrt(9.81 * depth) + 2.5 + vel.length()); var many := clampi(ceili(dt / most), 1, 48); var pa := fft.patch if fft != null else Vector4.ONE; var sets := 2.0; if pa.z > 10.0: sets = 3.0
	var v := PackedFloat32Array([at.x, at.y, at.z, dt, minf(dt / many, most), depth, 1.0 if fresh else 0.0, _clock, pa.x, pa.y, pa.z, pa.w, test.x, test.y, test.z, test.w, way.x, way.y, sets, 1.5, x.basis.x.x, x.basis.x.y, x.basis.x.z, 0, x.basis.y.x, x.basis.y.y, x.basis.y.z, 0, x.basis.z.x, x.basis.z.y, x.basis.z.z, 0, x.origin.x, x.origin.y - still, x.origin.z, (1.0 if balls.is_empty() else 2.0) if _rides else 0.0, vel.x, -vel.z, gain.x, -gain.z, _mid.x, _mid.y, maxf(_mid.z, 1.0), _mid.w * smoothstep(0.0, 3.0, _clock)]); if balls.is_empty(): balls.resize(64)
	for i in range(2, 64, 4): balls[i] -= still
	v.append_array(balls); rd.buffer_update(_ubo, 0, v.size() * 4, v.to_byte_array())      # (its stream is eased in: begun at once it was a wall pushed into the sea, and threw a surge)
	var cl := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(cl, _pipe); rd.compute_list_bind_uniform_set(cl, _set, 0); var what: Array[int] = [0, 1]; if _rides: what.push_front(6)
	for i in many: what.append_array([2, 3])
	what.append_array([4, 5])
	for s: int in what: rd.compute_list_set_push_constant(cl, PackedInt32Array([s, 0, 0, 0]).to_byte_array(), 16); rd.compute_list_dispatch(cl, n_ / 8, n_ / 8, 1); rd.compute_list_add_barrier(cl)
	rd.compute_list_end(); steps += 1; if grains != null: grains.step(rd, t, self)
	RenderingServer.global_shader_parameter_set.call_deferred("wash_at", at); RenderingServer.global_shader_parameter_set.call_deferred("wash_more", Vector4(fmod(t, 600.0), still, x.origin.y if _rides else 0.0, 0))

## (a lab's question; slow) the pool as it is now, one file: bed, what is drawn (top), the sea it eases into, how it runs (flow)
func dump(path: String) -> void:
	if not _pipe.is_valid(): return
	var rd := RenderingServer.get_rendering_device(); var f := FileAccess.open(path, FileAccess.WRITE); for q: String in ["bed", "sea", "top", "flow"]: f.store_buffer(rd.texture_get_data(_im[q], 0))
	f.close()
func sleep() -> void:
	at.w = 0.0; RenderingServer.global_shader_parameter_set("wash_at", Vector4(0, 0, 1, 0)); if grains != null and grains.touch == null: grains.sleep()
func leave() -> void:
	if now == self: now = null
	_finish(); sleep(); if grains != null and grains.touch == null: grains.leave()
	grains = null
	top.texture_rd_rid = RID(); flow.texture_rd_rid = RID()
	if is_instance_valid(fft): fft.riders.erase(_step)
	var o: Array[RID] = [_lin, _ubo, _sh, _none]; for q: RID in _im.values(): o.append(q)
	_pipe = RID(); _im = {}; RenderingServer.call_on_render_thread(_free.bind(o))
static func _free(o: Array[RID]) -> void:
	var rd := RenderingServer.get_rendering_device(); for r in o: if r.is_valid(): rd.free_rid(r)
