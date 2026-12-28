## Far life 0.4.0 (ecosystem thread, 24 Dec 2026; colours of the visible skin alone 28 Dec): groups of one kind of fish that are always somewhere in the distance (sandboxes/grey_far/PASS.md). A GameRoot plug.
## Each group swims one closed round over the ground; each fish keeps its own place in it. When she comes near, the whole group turns and leaves along its round. The script moves a group, not a
## fish: where each is comes from fish/far_fish.gdshader (0.1.0 placed 300 fish of 130 to 316 triangles from here: in a picture that was three thin clumps, and 1,000 would have cost 1 ms).
## Their body is made here from the export's own last level: outline, width and colours of four rings and a tail, about 31 triangles. No shadow, not in the water's mirror, no faces.
## For a school she can be among: FishSchool.
## Record (kit level, "far_life"): [{species, n, at: [x, y] middle of the round, r: [m, m], deg, up: m over the ground, long: m from first to last, wide: m, speed: m/s, seed, start: 0 to 1 of its round, body_m, bed_lux: lux on the sea}]
## or, in place of at, r, deg and up, its round by hand: way: [[x, y, z], ...], closed, z over the sea's level (or over surface_y of setup). Then nothing is felt for: whoever writes it keeps it clear.
extends Node3D

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const SHADER := preload("res://fish/far_fish.gdshader")
const N := 192                     # points on a round
const FREE := 1.5                  # m: a ball this big must fit at every point of a round
const TOP := 1.5                   # m under the sea's still level: no higher
const SHY := Vector2(6.4, 19.0)    # m, and m more for each metre of its length: nearer than this to her and they leave (a damselfish 9 m, a trevally 16; a record's own "shy", m, wins)
const FLEE := 4.5                  # m/s: ... at up to this, if she rushes; a calm swimmer they only keep ahead of
const SEEN := 60.0                 # m: farther off the water has taken them
const TURN_S := 0.9                # s one fish takes to turn about (as in the shader)
static var ON := true              # the switch (shadow_levers.gd "far_life")

class Group:
	extends RefCounted
	var rec: Dictionary; var pts := PackedVector3Array(); var step := 0.1; var length := 0.0; var n := 0; var bl := 0.1; var shy := 10.0; var out_m := 0.0; var row := 0
	var lag := PackedFloat32Array(); var side := PackedFloat32Array(); var up := PackedFloat32Array(); var ph := PackedFloat32Array()
	var s := 0.0; var v := 0.0; var way := 1.0; var cruise := 0.5; var beat := 0.0; var since := 9.0; var node: MultiMeshInstance3D; var tris := 0
	var swim := {}; var src := AABB(); var mid := Vector3.ZERO; var radius := 1.0; var near := 1e6; var out := true

var groups: Array = []
var ms := 0.0; var drawn := 0; var drawn_tris := 0
var _y0 := 0.0; var _height: Callable; var _t := 0.0; var _her: Variant = null; var _her_v := Vector3.ZERO; var _lux := 1e4; var _made := 0; var _mats: Array[ShaderMaterial] = []

func setup(recs: Array, surface_y: float, height: Callable) -> void:
	_y0 = surface_y; _height = height; name = "FarLife"
	for r in recs: var g := Group.new(); g.rec = r; groups.append(g)

func _ready() -> void:
	var bodies := {}
	for g: Group in groups: _dress(g, bodies)
	groups = groups.filter(func(g: Group) -> bool: return g.node != null)
	for i in groups.size(): groups[i].row = i

## ---- what a group is made of ----
func _dress(g: Group, bodies: Dictionary) -> void:
	var id := CreatureMesh.styled_id(String(g.rec.species))
	if not bodies.has(id):
		var a := CreatureMesh.load_species(id)
		if a.is_empty(): push_warning("FarLife: no body for " + String(g.rec.species)); return
		var m := ShaderMaterial.new(); m.shader = SHADER; bodies[id] = {"mesh": body(a.meshes[2]), "swim": a.swim, "bl_m": a.bl_m, "box": a.meshes[2].get_aabb()}; bodies[id].mesh.surface_set_material(0, m); _mats.append(m)
	var b: Dictionary = bodies[id]; g.n = int(g.rec.n); g.swim = b.swim; g.src = b.box; g.bl = float(g.rec.get("body_m", b.bl_m)); g.cruise = float(g.rec.get("speed", 0.5)); g.out_m = 0.6 * float(g.rec.get("wide", 1.2)); g.shy = float(g.rec.get("shy", SHY.x + SHY.y * g.bl))
	g.tris = b.mesh.surface_get_array_index_len(0) / 3; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = b.mesh; mm.instance_count = g.n
	g.node = MultiMeshInstance3D.new(); g.node.multimesh = mm; g.node.top_level = true; g.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.node.visible = false
	g.node.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); add_child(g.node)      # her eye alone sees it: not the mirror, not the shade map
	var r := RandomNumberGenerator.new(); r.seed = int(g.rec.get("seed", 1)) * 31 + int(100.0 * float(g.rec.get("start", 0.0))); var long := float(g.rec.get("long", 5.0)); var wide := float(g.rec.get("wide", 1.2))
	for i in g.n:
		var u := 0.0; var a := 0.0; var q := 0.0
		for tries in 12:                            # nobody swims behind another, seen from the side: a length ahead or half a length up, or a small group is one lump and a few strays
			u = clampf(0.5 + 0.23 * r.randfn(), 0.0, 1.0); a = r.randf() * TAU; q = wide * sqrt(r.randf()) * (0.35 + 0.65 * sin(PI * u))      # a spindle: thickest in the middle
			var free := true
			for k in i: if absf(g.lag[k] - u * long) < 1.1 * g.bl and absf(g.up[k] - sin(a) * q * 0.6) < 0.5 * g.bl: free = false; break
			if free: break
		g.lag.append(u * long); g.side.append(cos(a) * q); g.up.append(sin(a) * q * 0.6); g.ph.append(r.randf() * TAU)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * g.bl * r.randf_range(0.86, 1.12)), Vector3.ZERO)); mm.set_instance_custom_data(i, Color(g.lag[i], g.side[i], g.up[i], g.ph[i]))
	g.radius = long * 0.5 + wide + g.bl

## Blue stripes on yellow mix to brown: a corner keeps the hue and the brightness of the mix, but as strong a colour as the paint it is mixed from.
static var KEEP := true
static func _light(c: Vector3) -> float: return c.dot(Vector3(0.2126, 0.7152, 0.0722))
static func _strength(c: Vector3) -> float: return (c - Vector3.ONE * _light(c)).length()
static func _strengthen(c: Vector3, want: float) -> Vector3:
	var l := _light(c); var d := c - Vector3.ONE * l; var k := clampf(want / maxf(d.length(), 1e-5), 1.0, 3.0); var low := minf(d.x, minf(d.y, d.z))
	return Vector3.ONE * l + d * (minf(k, l / -low) if low < 0.0 else k)

## A fish of four rings, a nose and a tail fin, out of an export's mesh (nose to +x, one body length): as high and as wide as it is there, half of its fins' height with it, in the colours it wears there.
const RINGS := [0.36, 0.12, -0.16, -0.42]
static func body(m: Mesh) -> ArrayMesh:
	var big := 0; var all := []; var cuts := []; var paint := []; var v := PackedVector3Array(); var col := PackedColorArray()
	for k in m.get_surface_count(): if m.surface_get_array_index_len(k) > m.surface_get_array_index_len(big): big = k
	for k in m.get_surface_count():
		var q: ShaderMaterial = m.surface_get_material(k); var a := m.surface_get_arrays(k); var tx = q.get_shader_parameter("albedo_tex"); var im: Image = null
		if tx is Texture2D: im = tx.get_image()
		if im != null: im = im.duplicate(); if im.is_compressed(): im.decompress()
		var flat = q.get_shader_parameter("albedo"); var base := Color(flat) if flat is Color else Color.WHITE
		for i in a[Mesh.ARRAY_VERTEX].size(): all.append([a[Mesh.ARRAY_VERTEX][i], null, k == big])
		var t: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		for i in range(0, t.size(), 3):             # the paint, felt over each face by its size. The dark lining of the mouth and the gill slit wears one single point of the map: it is not to be seen from out here
			var p := [0, 1, 2].map(func(j): return a[Mesh.ARRAY_VERTEX][t[i + j]]); var size: float = (p[1] - p[0]).cross(p[2] - p[0]).length()
			if im == null or uvs.is_empty(): paint.append([(p[0] + p[1] + p[2]) / 3.0, base, size * (1.0 if k == big else 0.4)]); continue
			var q2 := [0, 1, 2].map(func(j): return uvs[t[i + j]])
			if absf((q2[1] - q2[0]).cross(q2[2] - q2[0])) < 1e-7: continue
			var m2 := clampi(ceili(sqrt(size / 0.0015)), 1, 6); var part := size / (m2 * m2) * (1.0 if k == big else 0.4)      # large faces at more places, or a thin stripe is met or missed by luck
			for x2 in m2: for y2 in range(0, 2 * (m2 - x2) - 1):
				var odd := y2 % 2; var u2 := (x2 + (1.0 + odd) / 3.0) / m2; var v2 := (y2 / 2 + (1.0 + odd) / 3.0) / m2; var o2 := 1.0 - u2 - v2
				var uv: Vector2 = q2[0] * o2 + q2[1] * u2 + q2[2] * v2; var c := im.get_pixel(int(fposmod(uv.x, 1.0) * (im.get_width() - 0.01)), int(fposmod(uv.y, 1.0) * (im.get_height() - 0.01))) * base
				paint.append([p[0] * o2 + p[1] * u2 + p[2] * v2, c, part * clampf(c.a, 0.0, 1.0)])
		for i in range(0, t.size(), 3): for j in 3: cuts.append([a[Mesh.ARRAY_VERTEX][t[i + j]], a[Mesh.ARRAY_VERTEX][t[i + (j + 1) % 3]], k == big])
	var hue := func(at: Vector3, near: float) -> Color:
		var sum := Vector3.ZERO; var w := 0.0; var strong := 0.0
		for e in paint: var d: Vector3 = (e[0] - at) * Vector3(1.0, 1.0, 1.5); var k: float = exp(-d.length_squared() / (near * near)) * e[2]; var c: Color = e[1].srgb_to_linear(); sum += Vector3(c.r, c.g, c.b) * k; w += k; strong += _strength(Vector3(c.r, c.g, c.b)) * k
		sum /= maxf(w, 1e-12); if KEEP: sum = _strengthen(sum, strong / maxf(w, 1e-12))
		return Color(sum.x, sum.y, sum.z)
	var nrm := PackedVector3Array(); var ix := PackedInt32Array()
	var put := func(p: Vector3, n: Vector3, c: Vector3) -> void: v.append(p); nrm.append(n.normalized()); col.append(hue.call(c, 0.06))
	var nose := Vector3(0.5, 0, 0)
	for e in all: if e[2] and e[0].x > nose.x - 0.004: nose = Vector3(maxf(nose.x, e[0].x), e[0].y, 0.0)
	put.call(nose, Vector3(1, 0, 0), nose)
	for x: float in RINGS:
		var top := -9.0; var low := 9.0; var ft := -9.0; var fl := 9.0; var wide := 0.0
		for t3 in cuts:                           # where a plane across the fish cuts its edges: a far mesh has too few corners to measure by them alone
			var p0: Vector3 = t3[0]; var p1: Vector3 = t3[1]
			if (p0.x - x) * (p1.x - x) > 0.0 or absf(p0.x - p1.x) < 1e-5: continue
			var q := p0.lerp(p1, (x - p0.x) / (p1.x - p0.x)); ft = maxf(ft, q.y); fl = minf(fl, q.y)
			if t3[2]: top = maxf(top, q.y); low = minf(low, q.y); wide = maxf(wide, absf(q.z))
		var mid := (top + low) * 0.5; var t := top + 0.5 * maxf(ft - top, 0.0); var l := low - 0.5 * maxf(low - fl, 0.0)
		put.call(Vector3(x, t, 0), Vector3(0, 1, 0), Vector3(x, top, 0)); put.call(Vector3(x, mid, -wide), Vector3(0, 0, -1), Vector3(x, mid, -wide)); put.call(Vector3(x, l, 0), Vector3(0, -1, 0), Vector3(x, low, 0)); put.call(Vector3(x, mid, wide), Vector3(0, 0, 1), Vector3(x, mid, wide))
	for j in 4: ix.append_array(PackedInt32Array([0, 1 + j, 1 + (j + 1) % 4]))
	for r in RINGS.size() - 1: for j in 4: var a := 1 + 4 * r + j; var b := 1 + 4 * r + (j + 1) % 4; ix.append_array(PackedInt32Array([a, a + 4, b, b, a + 4, b + 4]))
	var up := Vector3(-0.52, 0.0, 0); var dn := up; var mid_y: float = v[v.size() - 1].y; var notch := -0.5
	for e in all:
		if e[0].x < -0.5:
			if e[0].y > up.y: up = Vector3(e[0].x, e[0].y, 0)
			if e[0].y < dn.y: dn = Vector3(e[0].x, e[0].y, 0)
			if absf(e[0].y - mid_y) < 0.02: notch = minf(notch, e[0].x)
	var o := v.size(); var last := o - 4
	for p: Vector3 in [v[last] * Vector3(1, 0.8, 0), up, Vector3(notch, mid_y, 0), dn, v[last + 2] * Vector3(1, 0.8, 0)]: put.call(p, Vector3(0, 0, 1), p)
	ix.append_array(PackedInt32Array([o, o + 1, o + 2, o + 4, o + 2, o + 3, o, o + 2, o + 4]))
	var out := []; out.resize(Mesh.ARRAY_MAX); out[Mesh.ARRAY_VERTEX] = v; out[Mesh.ARRAY_NORMAL] = nrm; out[Mesh.ARRAY_COLOR] = col; out[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out); return am

## ---- the round: an uneven ring, over the ground and whatever stands on it (felt once, with a ball) ----
func _feel(g: Group) -> void:
	if g.rec.has("way"): _even(g, _drawn(g.rec.way), float(g.rec.get("start", 0.0))); return
	var r := RandomNumberGenerator.new(); r.seed = int(g.rec.get("seed", 1)) + 77; var p1 := r.randf() * TAU; var p2 := r.randf() * TAU; var q := PackedVector3Array(); var c := Basis(Vector3.UP, deg_to_rad(float(g.rec.get("deg", 0.0))))
	var sp := get_world_3d().direct_space_state; var ball := SphereShape3D.new(); ball.radius = FREE; var par := PhysicsShapeQueryParameters3D.new(); par.shape = ball; par.collision_mask = 1
	var wide := float(g.rec.get("wide", 1.2)) + 0.35; var up := float(g.rec.get("up", 2.0)) + wide * 0.6; var low := PackedFloat32Array()
	var about := [Vector3.ZERO]; for j in 8: about.append(Vector3(cos(j * PI / 4.0), 0, sin(j * PI / 4.0)) * wide)
	for k in N:
		var a := TAU * k / N; var m := 1.0 + 0.10 * sin(2.0 * a + p1) + 0.06 * sin(3.0 * a + p2); var o := c * Vector3(cos(a) * float(g.rec.r[0]) * m, 0, sin(a) * float(g.rec.r[1]) * m); var p := Vector3(float(g.rec.at[0]) + o.x, 0, -float(g.rec.at[1]) + o.z)
		var h := -1e3
		for d: Vector3 in about: var y = _height.call(p.x + d.x, p.z + d.z); if not is_nan(y): h = maxf(h, y)
		p.y = h + up
		while p.y < _y0 - TOP:
			var free := true
			for d: Vector3 in about:
				par.transform.origin = p + d
				if not sp.intersect_shape(par, 1).is_empty(): free = false; break
			if free: break
			p.y += 0.4
		q.append(p); low.append(minf(p.y, _y0 - TOP))
	var hi := PackedFloat32Array(); hi.resize(N)      # it climbs before what is in its way, and evenly
	for k in N: var y := -1e3; for j in range(-9, 10): y = maxf(y, low[posmod(k + j, N)]); hi[k] = y
	for k in N: var y := 0.0; for j in range(-9, 10): y += hi[posmod(k + j, N)]; q[k].y = y / 19.0
	_even(g, q, float(g.rec.get("start", r.randf())))

## a closed round by hand: a smooth line through its points
func _drawn(way: Array) -> PackedVector3Array:
	var w: Array = way.map(func(p): return Vector3(float(p[0]), float(p[2]) + _y0, -float(p[1]))); var n := w.size(); var q := PackedVector3Array()
	for k in N: var u := float(k) * n / N; var i := int(u); q.append(w[i].cubic_interpolate(w[(i + 1) % n], w[(i + n - 1) % n], w[(i + 2) % n], u - i))
	return q

func _even(g: Group, q: PackedVector3Array, start: float) -> void:
	var at := PackedFloat32Array(); for k in N: at.append(g.length); g.length += q[k].distance_to(q[(k + 1) % N])
	g.step = g.length / N; var j := 0
	for k in N:                                       # evenly spaced, so that a table look-up is a place in metres
		while j < N - 1 and at[j + 1] <= k * g.step: j += 1
		var b := q[(j + 1) % N]; g.pts.append(q[j].lerp(b, clampf((k * g.step - at[j]) / maxf(q[j].distance_to(b), 1e-4), 0.0, 1.0)))
	g.pts.append(g.pts[0]); g.s = start * g.length; g.v = g.cruise; g.mid = _at(g, g.s - 0.5 * float(g.rec.get("long", 5.0)))

func _at(g: Group, s: float) -> Vector3: var u := fposmod(s, g.length) / g.step; var k := mini(int(u), N - 1); return g.pts[k].lerp(g.pts[k + 1], u - k)

## ---- what they do ----
var _n := 0
func plug_tick(dt: float, services) -> void:   # services null: a stage with nobody in it (tools/keyframe_stage.gd), by day
	if not ON: return
	if _made < groups.size():                 # one a tick: a few ms each
		_feel(groups[_made]); _made += 1
		if _made == groups.size(): _tell()
		return
	var a = services.actors.player() if services != null else null; _her = a.pos if a != null else null; _her_v = a.vel if a != null else Vector3.ZERO
	if services != null: _lux = float(services.world_root.state.get("total", 1e4))
	_n += 1
	for g: Group in groups:
		var half := 0.5 * float(g.rec.get("long", 5.0)); g.mid = _at(g, g.s - half); var want := g.cruise; var due := (_n + g.row) % 4 == 0; if due or _her == null: g.near = 1e6      # (a school of the distance looks round fifteen times a second)
		if _her != null and due: for q in 3: g.near = minf(g.near, (_at(g, g.s - half * q) as Vector3).distance_to(_her) - g.out_m)      # to the outside of the group, not to its middle line
		if g.near < g.shy and _her != null:
			var ahead := 1e6; var back := 1e6; var h: Vector3 = _her + _her_v * 1.5      # off along its round, whichever way leads from where she is going
			for q in 3: ahead = minf(ahead, _at(g, g.s - half * q + 9.0 * g.way).distance_to(h)); back = minf(back, _at(g, g.s - half * q - 9.0 * g.way).distance_to(h))
			if back > ahead + 1.5 and g.since > TURN_S + 0.5: g.way = -g.way; g.since = 0.0
			want = lerpf(lerpf(FLEE, clampf(1.0 + 1.5 * _her_v.length(), 1.2, FLEE), smoothstep(0.5, 0.7, g.near / g.shy)), g.cruise, smoothstep(0.6, 1.0, g.near / g.shy))
		g.v = move_toward(g.v, g.way * want, dt * (4.5 if want > absf(g.v) and want > g.cruise * 1.2 else 0.5))
		g.s = fposmod(g.s + g.v * dt, g.length); g.since = minf(g.since + dt, 9.0)

## By night the day's fish are at rest in the reef: a group goes, or is back, only while nobody can see it.
func _abroad(g: Group, seen: bool) -> bool:
	var want := _lux > float(g.rec.get("bed_lux", 60.0))
	if want != g.out and (not seen or _lux < 1.0): g.out = want
	return g.out

## ---- and what the picture is told: a few numbers a group, once a frame ----
func _tell() -> void:                          # the rounds, a row each
	var b := PackedFloat32Array(); b.resize(groups.size() * (N + 1) * 4); var o := 0
	for g: Group in groups: for p in g.pts: b[o] = p.x; b[o + 1] = p.y; b[o + 2] = p.z; o += 4
	var t := ImageTexture.create_from_image(Image.create_from_data(N + 1, groups.size(), false, Image.FORMAT_RGBAF, b.to_byte_array()))
	for m in _mats: m.set_shader_parameter("rounds", t)

func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec(); drawn = 0; drawn_tris = 0
	var cam := get_viewport().get_camera_3d()
	if not ON or cam == null or groups.is_empty() or _made < groups.size():
		for g: Group in groups: if g.node.visible: g.node.visible = false
		ms = 0.0; return
	_t = fposmod(_t + dt, 3600.0); var eye := cam.global_position; var see := cam.get_frustum()
	for g: Group in groups:
		var d := g.mid.distance_to(eye); var seen := d < SEEN + g.radius
		if seen: for p in see: if p.distance_to(g.mid) > g.radius: seen = false; break
		var on := _abroad(g, seen) and seen
		if g.node.visible != on: g.node.visible = on
		if not on: continue
		var u := maxf(absf(g.v) / g.bl, 0.4); g.beat = fposmod(g.beat + TAU * CreatureMesh.beat_hz(g.swim, u) * dt, TAU)
		g.node.set_instance_shader_parameter("now", Vector4(g.s, g.way, g.since, g.v)); g.node.set_instance_shader_parameter("of", Vector4(g.row, g.length, g.beat, _t))
		g.node.custom_aabb = AABB(g.mid, Vector3.ZERO).grow(g.radius + 0.5); drawn += g.n; drawn_tris += g.n * g.tris
	ms = (Time.get_ticks_usec() - t0) / 1000.0

## Where fish i is and where its nose points: the shader's own sum (fish/far_fish.gdshader vertex), for the checks.
func place(g: Group, i: int) -> Array:
	var s := g.s - g.lag[i]; var p := _at(g, s); var f := (_at(g, s + 0.6) - _at(g, s - 0.6)).normalized(); var side := Vector3(-f.z, 0, f.x).normalized(); var ph := g.ph[i]; var w := 0.35 + 0.05 * ph
	p += side * (g.side[i] + 0.30 * sin(w * _t + ph)); p.y += g.up[i] + 0.12 * sin(0.7 * w * _t + 2.0 * ph)
	var t := clampf((g.since - 0.5 * fposmod(ph * 3.7, 1.0)) / TURN_S, 0.0, 1.0); var r := PI * (1.0 - t if g.way > 0.0 else t)
	return [p, (f * cos(r) + side * sin(r) + side * (0.30 * w * cos(w * _t + ph) / maxf(absf(g.v), 0.2))).normalized(), t >= 1.0 or t <= 0.0]
