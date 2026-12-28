## Fish skin 0.1.0 (ecosystem thread, 28 Dec 2026): where the skin of a swimming fish is now, for what lives on it: a cleaner shrimp's feet. The graphics card bends the fish (fish/creature_school.gdshader), so nothing in the scene stands where one sees its skin.
## Read once from the finest mesh, any species of a FishSchool: the skin and eyes all round the front of the body, as points out from a line through its middle, with the gill covers shut and wide open. A place on it is q = (x: body lengths ahead of its
## middle, the snout at .5; a: how far round, 0 = the ridge of its back, + = its +z side, a quarter turn = the flank). Then, for each frame, the slice of the body it lies on as the swim's wave, the turn's bend, the breath and the fish's own build have it.
##   var skin := FishSkin.new(school); var f := skin.frame(i, x)      f = the slice at x as it was last drawn, scaled so that a body length is 1
##   skin.on(i, q)  -> {p, n, x, a}: the point, the way out, the way ahead and the way round, in that frame's own axes;   f * p is where it is in the world
##   skin.find(i, p) -> q: the place on the skin under p (a point in the frame)
class_name FishSkin
extends RefCounted

const X0 := 0.0; const X1 := 0.48; const NX := 49; const NA := 72      # a hundredth of its length ahead, five degrees round
var school: FishSchool
var _shut := PackedVector3Array(); var _open := PackedVector3Array(); var _mid := PackedFloat32Array(); var _mat: ShaderMaterial; var _spine := Vector4(0.42, 0.32, 0.62, 0.92); var _wave: Array = []; var _u := Vector3.ONE; var _who: Array = []

func _init(of: FishSchool) -> void:
	school = of; var mesh: Mesh = null
	for m in school.asset.meshes: if mesh == null or m.get_faces().size() > mesh.get_faces().size(): mesh = m
	_mat = mesh.surface_get_material(0); var sp = _mat.get_shader_parameter("spine_at"); if sp != null: _spine = sp
	for j in 3: _wave.append(_mat.get_shader_parameter("wave_p%d" % j))
	_u = _mat.get_shader_parameter("env_u"); var t = _mat.get_shader_parameter("who_tex")
	if t is Texture2D: var im: Image = t.get_image(); for i in im.get_width(): _who.append(im.get_pixel(i, 0))
	_mid.resize(NX); var shut := _faces(mesh, 0.0); var top := PackedFloat32Array(); var low := PackedFloat32Array(); top.resize(NX); low.resize(NX); top.fill(-INF); low.fill(INF)
	for v in shut: var k := roundi((v.x - X0) / (X1 - X0) * (NX - 1)); if k >= 0 and k < NX: top[k] = maxf(top[k], v.y); low[k] = minf(low[k], v.y)
	for k in NX: if top[k] == -INF: top[k] = top[k - 1]; low[k] = low[k - 1]
	for k in NX: _mid[k] = 0.0
	for k in NX: for o in range(-3, 4): var j := clampi(k + o, 0, NX - 1); _mid[k] += 0.5 * (top[j] + low[j]) / 7.0
	_shut = _table(shut); _open = _table(_faces(mesh, 1.0))

## The skin's and the eyes' triangles, the gill covers turned out by `cover` of their reach as the shader turns them.
func _faces(mesh: Mesh, cover: float) -> PackedVector3Array:
	var out := PackedVector3Array(); var pv = _mat.get_shader_parameter("cov_pv"); var far = _mat.get_shader_parameter("head_far")
	for k in mesh.get_surface_count():
		var lining = (mesh.surface_get_material(k) as ShaderMaterial).get_shader_parameter("enclosed"); var a := mesh.surface_get_arrays(k); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		if a[Mesh.ARRAY_CUSTOM2] != null or lining != null and lining > 0.0: continue      # (fins and the mouth's lining)
		if cover > 0.0 and pv != null and far != null and a[Mesh.ARRAY_CUSTOM1] != null:
			var w: PackedByteArray = a[Mesh.ARRAY_CUSTOM1] if a[Mesh.ARRAY_CUSTOM1] is PackedByteArray else PackedByteArray(); var ax: Vector3 = _mat.get_shader_parameter("cov_ax"); var fx: Vector3 = _mat.get_shader_parameter("fan_ax"); v = v.duplicate()
			if not w.is_empty(): for i in v.size():
				var w1 := w[4 * i + 1] / 255.0; var w2 := w[4 * i + 2] / 255.0; if w1 + w2 <= 0.0: continue
				var m := Vector3(1, 1, -1.0 if v[i].z * pv.z < 0.0 else 1.0); var e: float = cover * far.z * m.z; var p: Vector3 = pv * m; v[i] = v[i] * (1.0 - w1 - w2) + w1 * (p + (v[i] - p).rotated((ax * m).normalized(), e)) + w2 * (p + (v[i] - p).rotated((fx * m).normalized(), e))
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var n := v.size()
		for i in ix: if i < n: out.append(v[i])
	return out

func _table(f: PackedVector3Array) -> PackedVector3Array:
	const BIG := 200.0      # the engine takes a triangle under a hundred-thousandth of a square unit for none, and a face is made of thousands of those
	for i in f.size(): f[i] *= BIG
	var tm := TriangleMesh.new(); tm.create_from_faces(f); var o := PackedVector3Array(); o.resize(NX * NA)
	for k in NX:
		var x := lerpf(X0, X1, float(k) / (NX - 1)); var c := Vector3(x, _mid[k], 0)
		for j in NA:
			var a := TAU * j / NA; var d := Vector3(0, cos(a), sin(a)); var h := tm.intersect_segment((c + d * 0.6) * BIG, c * BIG); o[k * NA + j] = h.position / BIG if h else (o[(k - 1) * NA + j] + Vector3(x - o[(k - 1) * NA + j].x, 0, 0) if k > 0 else c + d * 0.05)
	return o

func _at(t: PackedVector3Array, q: Vector2) -> Vector3:
	var x := clampf((q.x - X0) / (X1 - X0) * (NX - 1), 0.0, NX - 1.001); var a := fposmod(q.y / TAU, 1.0) * NA; var i := int(x); var j := int(a) % NA; var j1 := (j + 1) % NA; x -= i; a -= int(a)
	return t[i * NA + j].lerp(t[i * NA + j1], a).lerp(t[(i + 1) * NA + j].lerp(t[(i + 1) * NA + j1], a), x)

## The place q of fish i, with its breath and its build, in the axes of a slice.
func point(i: int, q: Vector2) -> Vector3:
	var cover: float = school.head.now(i).b if school.head != null else 0.0; if school.head != null: cover = maxf(cover, 0.0)
	var v := _at(_shut, q).lerp(_at(_open, q), clampf(cover, 0.0, 1.0))
	return v * _build(i, v)

## How much deeper and wider than its kind this very fish is there (creature_school.gdshader who_build).
func _build(i: int, v: Vector3) -> Vector3:
	if i >= _who.size(): return Vector3.ONE
	var b: Color = _who[i]; var s := 0.5 - v.x; var k := smoothstep(0.12, 0.38, s) * (1.0 - 0.75 * smoothstep(0.55, 0.9, s)) * (b.r + b.g * smoothstep(0.03, -0.10, v.y)); return Vector3(1.0, 1.0 + k, 1.0 + 0.7 * k)

## wide: over how much of the skin its slope is taken (body lengths): a foot's own, or a body's.
func on(i: int, q: Vector2, wide := 0.02) -> Dictionary:
	var r := maxf(Vector2(point(i, q).y - _axis(q.x), point(i, q).z).length(), 0.02); var da := wide / r; var x := (point(i, q + Vector2(wide, 0)) - point(i, q - Vector2(wide, 0))).normalized(); var a := (point(i, q + Vector2(0, da)) - point(i, q - Vector2(0, da))).normalized()
	return {"p": point(i, q), "n": a.cross(x).normalized() * -1.0 if a.cross(x).dot(Vector3(0, cos(q.y), sin(q.y))) < 0.0 else a.cross(x).normalized(), "x": x, "a": a, "r": r}
func _axis(x: float) -> float: var k := clampf((x - X0) / (X1 - X0) * (NX - 1), 0.0, NX - 1.001); return lerpf(_mid[int(k)], _mid[int(k) + 1], k - int(k))
func find(i: int, p: Vector3) -> Vector2:
	var q := _find(i, p); var d := q - _find(i, point(i, q)); d.y = wrapf(d.y, -PI, PI); return Vector2(clampf(q.x + d.x, X0, X1), q.y + d.y)      # (once more, for what an open cover and its own build have moved)
func _find(i: int, p: Vector3) -> Vector2: p /= _build(i, p); return Vector2(clampf(p.x, X0, X1), atan2(p.z, p.y - _axis(p.x)))

## The slice of fish i at x, as it was last drawn: its axes are the fish's (ahead, up, its +z side), turned and moved with the body there.
func frame(i: int, x: float) -> Transform3D:
	var d: Array = school.drawn(i); var s := 0.5 - x; var w := _lateral(s, d[1], d[2]) * float(d[4]); var line := _line(s, d[3]); var ang := line.z + asin(clampf(w.y, -0.9, 0.9)); var c := cos(ang); var sn := sin(ang)
	var b := Basis(Vector3(c, 0, -sn), Vector3.UP, Vector3(sn, 0, c)); var o := Vector3(0.5 - _spine.x - line.x + w.x * sin(line.z), 0, line.y + w.x * cos(line.z)); return (d[0] as Transform3D) * Transform3D(b, o - b.x * x)

## creature_school.gdshader lateral(): how far aside the wave has the body at station s, and its slope.
func _lateral(s: float, ph: float, u: float) -> Vector2:
	var hi := u > _u.y; var k := clampf((u - _u.y) / maxf(_u.z - _u.y, 1e-5), 0.0, 1.0) if hi else clampf((u - _u.x) / maxf(_u.y - _u.x, 1e-5), 0.0, 1.0); var t := clampf(s, 0.0, 1.0) * 15.0; var i := mini(int(t), 14); var f := t - i; var g := 1.0 - f; var beat := Vector2(sin(ph), -cos(ph)); var c := []
	for j in 4: c.append(beat.dot((_wave[1 if hi else 0][i + j] as Vector2).lerp(_wave[2 if hi else 1][i + j], k)))
	return Vector2((c[0] * g * g * g + c[1] * (3 * f * f * f - 6 * f * f + 4) + c[2] * (3 * g * g * g - 6 * g * g + 4) + c[3] * f * f * f) / 6.0, (-c[0] * g * g + c[1] * (3 * f * f - 4 * f) + c[2] * (-3 * g * g + 4 * g) + c[3] * f * f) * 7.5)

## ... and spine_line() ahead of the rear bend: (back, aside, rad) from where the fish hangs.
func _line(s: float, k: float) -> Vector3:
	var run := (maxf(s, _spine.y) if s < _spine.x else minf(s, _spine.z)) - _spine.x; var h := 0.5 * k * run; var c := 1.0 if absf(h) < 1e-3 else sin(h) / h; var a := Vector3(cos(h) * c * run, sin(h) * c * run, k * run)
	var d := minf(s - _spine.y, 0.0); return a + Vector3(cos(a.z) * d, sin(a.z) * d, 0.0)
