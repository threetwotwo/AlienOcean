## Far life 0.1.0 (ecosystem thread, 24 Dec 2026): groups of one kind of fish that are always somewhere in the distance (sandboxes/grey_far/PASS.md). A GameRoot plug.
## Each group swims one closed round over the ground; each fish keeps its own place in the group, and its own place in the group's one draw list (so TAA and FSR get true motion). Always the
## simple far fish (fish/far_mesh.gd), no shadow, not in the water's mirror, no faces: when she comes near, the whole group turns and leaves along its round.
## For a school she can be among: FishSchool. Kept apart from it because its senses and steps for each fish cost ten times this.
## Record (kit level, "far_life"): [{species, n, at: [x, y] middle of the round, r: [m, m], deg, up: m over the ground, long: m from first to last, wide: m, speed: m/s, seed, start: 0 to 1 of its round, body_m, bed_lux: lux on the sea}]
extends Node3D

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const FarFish := preload("res://fish/far_mesh.gd")
const N := 192                     # points on a round
const FREE := 1.5                  # m: a ball this big must fit at every point of a round
const TOP := 1.5                   # m under the sea's still level: no higher
const SHY := Vector2(6.0, 19.0)    # m, and m more for each metre of its length: nearer than this to her and they leave (a damselfish 9 m, a trevally 16)
const FLEE := 4.5                  # m/s: ... at up to this
const SEEN := 60.0                 # m: farther off the water has taken them
const TURN_S := 0.9                # s one fish takes to turn about
static var ON := true              # the switch (shadow_levers.gd "far_life")

class Group:
	extends RefCounted
	var rec: Dictionary; var pts := PackedVector3Array(); var dirs := PackedVector3Array(); var step := 0.1; var length := 0.0; var n := 0; var bl := 0.1; var shy := 10.0
	var lag := PackedFloat32Array(); var side := PackedFloat32Array(); var up := PackedFloat32Array(); var ph := PackedFloat32Array(); var size := PackedFloat32Array(); var turned := PackedFloat32Array()
	var s := 0.0; var v := 0.0; var way := 1.0; var cruise := 0.5; var beat := 0.0; var mm: MultiMesh; var node: MultiMeshInstance3D; var fine: Mesh; var plain: Mesh; var tris := [0, 0]
	var buf := PackedFloat32Array(); var swim := {}; var mid := Vector3.ZERO; var radius := 1.0; var near := 1e6; var out := true; var level := -1

var groups: Array = []
var ms := 0.0; var drawn := 0; var drawn_tris := 0
var _y0 := 0.0; var _height: Callable; var _t := 0.0; var _her: Variant = null; var _her_v := Vector3.ZERO; var _lux := 1e4; var _made := 0

func setup(recs: Array, surface_y: float, height: Callable) -> void:
	_y0 = surface_y; _height = height; name = "FarLife"
	for r in recs: var g := Group.new(); g.rec = r; groups.append(g)

func _ready() -> void:
	for g: Group in groups: _dress(g)
	groups = groups.filter(func(g: Group) -> bool: return g.mm != null)

## ---- what a group is made of ----
func _dress(g: Group) -> void:
	var id := CreatureMesh.styled_id(String(g.rec.species)); var a := CreatureMesh.load_species(id)
	if a.is_empty(): push_warning("FarLife: no body for " + String(g.rec.species)); return
	g.n = int(g.rec.n); g.swim = a.swim; g.bl = float(g.rec.get("body_m", a.bl_m)); g.cruise = float(g.rec.get("speed", 0.5)); g.shy = SHY.x + SHY.y * g.bl; var last: Mesh = a.meshes[2]; var sd := int(g.rec.get("seed", 1))
	var whos := PackedInt64Array(); for i in g.n: whos.append(CreatureMesh.Individual.of(sd, i))
	var who := CreatureMesh.who_table(whos) if a.swim.has("head_motion") else null
	g.fine = _plain(last, FishSchool.FAR_BOX, who); g.plain = _plain(last, FarFish.BOX, who); g.tris = [_tris(g.fine), _tris(g.plain)]
	g.mm = MultiMesh.new(); g.mm.transform_format = MultiMesh.TRANSFORM_3D; g.mm.use_custom_data = true; g.mm.mesh = g.plain; g.mm.instance_count = g.n; g.buf.resize(16 * g.n)
	g.node = MultiMeshInstance3D.new(); g.node.multimesh = g.mm; g.node.top_level = true; g.node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.node.visible = false
	g.node.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); add_child(g.node)      # her eye alone sees it: not the mirror, not the shade map
	var r := RandomNumberGenerator.new(); r.seed = sd; var long := float(g.rec.get("long", 5.0)); var wide := float(g.rec.get("wide", 1.2))
	for i in g.n:
		var u := clampf(0.5 + 0.23 * r.randfn(), 0.0, 1.0); var a_ := r.randf() * TAU; var q := wide * sqrt(r.randf()) * (0.35 + 0.65 * sin(PI * u))      # a spindle: thickest in the middle
		g.lag.append(u * long); g.side.append(cos(a_) * q); g.up.append(sin(a_) * q * 0.6); g.ph.append(r.randf() * TAU); g.size.append(g.bl * r.randf_range(0.86, 1.12)); g.turned.append(0.0)
	g.radius = long * 0.5 + wide + g.bl

static func _plain(m: Mesh, box: Vector2, who: Texture2D) -> Mesh:
	var f := FarFish.of(m, box)
	for k in f.get_surface_count():
		var q: ShaderMaterial = f.surface_get_material(k).duplicate(); q.set_shader_parameter("head_on", 0.0); f.surface_set_material(k, q)
		if who != null: q.set_shader_parameter("who_tex", who)
	return f
static func _tris(m: Mesh) -> int:
	var c := 0
	for k in m.get_surface_count(): c += m.surface_get_array_index_len(k) / 3
	return c

## ---- the round: an uneven ring, over the ground and whatever stands on it (felt once, with a ball) ----
func _feel(g: Group) -> void:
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
	var at := PackedFloat32Array(); for k in N: at.append(g.length); g.length += q[k].distance_to(q[(k + 1) % N])
	g.step = g.length / N; var j := 0
	for k in N:                                       # evenly spaced, so that a table look-up is a place in metres
		while j < N - 1 and at[j + 1] <= k * g.step: j += 1
		var b := q[(j + 1) % N]; g.pts.append(q[j].lerp(b, clampf((k * g.step - at[j]) / maxf(q[j].distance_to(b), 1e-4), 0.0, 1.0)))
	for k in N: g.dirs.append((g.pts[(k + 2) % N] - g.pts[posmod(k - 2, N)]).normalized())
	g.pts.append(g.pts[0]); g.dirs.append(g.dirs[0]); g.s = float(g.rec.get("start", r.randf())) * g.length; g.v = g.cruise; g.mid = _at(g, g.s - 0.5 * float(g.rec.get("long", 5.0)))

func _at(g: Group, s: float) -> Vector3: var u := fposmod(s, g.length) / g.step; var k := mini(int(u), N - 1); return g.pts[k].lerp(g.pts[k + 1], u - k)

## ---- what they do ----
func plug_tick(dt: float, services) -> void:
	if not ON: return
	if _made < groups.size(): _feel(groups[_made]); _made += 1; return      # one a tick: a few ms each
	var a = services.actors.player(); _her = a.pos if a != null else null; _her_v = a.vel if a != null else Vector3.ZERO
	_lux = float(services.world_root.state.get("total", 1e4))
	for g: Group in groups:
		var half := 0.5 * float(g.rec.get("long", 5.0)); g.mid = _at(g, g.s - half); var want := g.cruise; g.near = 1e6
		if _her != null: for q in 3: g.near = minf(g.near, (_at(g, g.s - half * q) as Vector3).distance_to(_her))
		if g.near < g.shy and _her != null:
			var ahead := 1e6; var back := 1e6; var h: Vector3 = _her + _her_v * 1.5      # off along its round, whichever way leads from where she is going
			for q in 3: ahead = minf(ahead, _at(g, g.s - half * q + 9.0 * g.way).distance_to(h)); back = minf(back, _at(g, g.s - half * q - 9.0 * g.way).distance_to(h))
			if back > ahead + 1.5: g.way = -g.way
			want = lerpf(FLEE, g.cruise, smoothstep(0.6, 1.0, g.near / g.shy))
		g.v = move_toward(g.v, g.way * want, dt * (4.5 if want > g.cruise * 1.2 else 0.5))
		g.s = fposmod(g.s + g.v * dt, g.length)

## By night the day's fish are at rest in the reef: a group goes, or is back, only while nobody can see it.
func _abroad(g: Group, seen: bool) -> bool:
	var want := _lux > float(g.rec.get("bed_lux", 60.0))
	if want != g.out and (not seen or _lux < 1.0): g.out = want
	return g.out

## ---- and where each is drawn: this runs once a frame for up to 300 fish, so it is plain numbers in one list a group ----
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec(); drawn = 0; drawn_tris = 0
	var cam := get_viewport().get_camera_3d()
	if not ON or cam == null or _made < groups.size():
		for g: Group in groups: if g.node.visible: g.node.visible = false
		ms = 0.0; return
	_t += dt; var eye := cam.global_position; var see := cam.get_frustum(); var px_k := get_viewport().get_visible_rect().size.y * get_viewport().scaling_3d_scale * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)
	for g: Group in groups:
		var d := g.mid.distance_to(eye); var seen := d < SEEN + g.radius
		if seen: for p in see: if p.distance_to(g.mid) > g.radius: seen = false; break
		var on := _abroad(g, seen) and seen
		if g.node.visible != on: g.node.visible = on
		var u := maxf(absf(g.v) / g.bl, 0.4); g.beat = fposmod(g.beat + TAU * CreatureMesh.beat_hz(g.swim, u) * dt, TAU)
		if not on: continue
		var px := g.bl * px_k / maxf(d - g.radius, 0.5); var level := 0 if px > FishSchool.FAR_PX.y * (0.9 if g.level == 0 else 1.0) else 1
		if level != g.level: g.level = level; g.mm.mesh = g.fine if level == 0 else g.plain
		_place(g, dt, u); drawn += g.n; drawn_tris += g.n * int(g.tris[level])
	ms = (Time.get_ticks_usec() - t0) / 1000.0

func _place(g: Group, dt: float, u: float) -> void:
	var b := g.buf; g.buf = PackedFloat32Array(); var pts := g.pts; var dirs := g.dirs; var inv := 1.0 / g.step; var s := g.s; var len := g.length; var amp := CreatureMesh.amp_scale(g.swim, u); var o := 0; var lo := Vector3.ONE * 1e6; var hi := -lo
	var to := 0.0 if g.way > 0.0 else PI; var long := float(g.rec.get("long", 5.0)); var ease := dt * PI / TURN_S; var beat := g.beat; var t := _t; var turned := g.turned; g.turned = PackedFloat32Array(); var spd := maxf(absf(g.v), 0.2)
	for i in g.n:
		var q := fposmod(s - g.lag[i], len) * inv; var k := mini(int(q), N - 1); var p := pts[k].lerp(pts[k + 1], q - k); var f := dirs[k].lerp(dirs[k + 1], q - k); var ph := g.ph[i]; var w := 0.35 + 0.05 * ph
		var a := g.side[i] + 0.30 * sin(w * t + ph); var sway := 0.30 * w * cos(w * t + ph) / spd      # it drifts about its place, and heads where that takes it
		p.x -= f.z * a; p.z += f.x * a; p.y += g.up[i] + 0.12 * sin(0.7 * w * t + 2.0 * ph)
		var r := turned[i]
		if r != to: r = move_toward(r, to, ease * (0.6 + 0.8 * fposmod(ph * 3.7, 1.0))); turned[i] = r
		var hx := f.x; var hz := f.z
		if r > 0.0: var c := cos(r); var n := sin(r); hx = f.x * c - f.z * n; hz = f.z * c + f.x * n
		hx -= f.z * sway; hz += f.x * sway; var hy := f.y * cos(r); var l := g.size[i] / sqrt(hx * hx + hz * hz + 1e-6); var x := hx * l; var z := hz * l; var sz := g.size[i]
		b[o] = x; b[o + 1] = -x * hy; b[o + 2] = -z; b[o + 3] = p.x
		b[o + 4] = hy * sz; b[o + 5] = sz; b[o + 6] = 0.0; b[o + 7] = p.y
		b[o + 8] = z; b[o + 9] = -z * hy; b[o + 10] = x; b[o + 11] = p.z
		b[o + 12] = beat + ph; b[o + 13] = u; b[o + 14] = 0.0; b[o + 15] = amp; o += 16
		lo = lo.min(p); hi = hi.max(p)
	g.mm.buffer = b; g.buf = b; g.turned = turned; g.node.custom_aabb = AABB(lo, hi - lo).grow(g.bl)
