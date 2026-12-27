## Blockout bloom 0.2.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/bloom.gd in plain shapes: the eggs and the milk of the coral trees, soldierfish that eat them, and a whale shark.
## A GameRoot plug, and things she can film. The trees are the level's forest (adapters/godot/coral_forest.gd); how ready each one is it shows by its glow.
## Record "bloom": {seed, trees: [a name or the number of a tree in "forest", ...], milk: [those of them that are male], current: [x, y], crown_z, wake: nits of the pink the trees' light wakes in an egg (a third of it falls on the giant's belly), way: [[x, y, z], ...] the giant's round, homes: {at: [x, y, z], n}, params}. Which night it is comes from the level's clock.
extends Node3D

const Bloom := preload("res://core/m35_lives/bloom.gd")
const Silt := preload("res://core/m35_lives/scent.gd")
const Heap := preload("res://blockout/blockout_heap.gd")
const DARK := 60.0
const MOON_LUX := 0.03                    # moonlight on the sea that is enough to hold the corals back: a full big moon low in the east gives this, the small moon at half does not. GUESS
const MOST := 28000
const NAMES := {"grandmother": "The Grandmother", "sisters": "The Sisters", "fallen": "The Fallen One", "tiptoe": "The One on Tiptoe"}
var label := "coral trees"
var bloom = Bloom.new(); var rec := {}; var _y0 := 0.0; var forest: CoralForest = null; var _who := []
var stir = preload("res://blockout/blockout_stir.gd").new()
var milk = Silt.new()
var eggs: MultiMesh; var _mat: ShaderMaterial; var _next := 0; var _fog: MultiMesh; var _fish: MultiMesh; var skin; var _eye := Vector3.ZERO; var _tops := {}; var _wide := {}; var _set := false; var _k := 0; var _mark := 0.0; var _shine := 0.0
var _passed := PackedVector4Array(); var _pushed := PackedVector4Array()

func setup(rec_: Dictionary, surface_y: float, forest_: CoralForest) -> void: rec = rec_; _y0 = surface_y; forest = forest_
func _w(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + _y0, -float(p[1]))

## Hours of real dark tonight: from the end of dusk until a moon is up that is bright enough.
static func dark_hours(hours: float) -> float:
	var h := floorf((hours - 12.0) / 24.0) * 24.0 + 12.0; var n := 0.0; var begun := false
	for i in 200:
		var st := SkyClock.sky_state(h + i * 0.1); var dusk: bool = st.sun.elev > -8.0; var dark: bool = not dusk and float(st.A.horiz) + float(st.B.horiz) < MOON_LUX
		if dark: n += 0.1; begun = true
		elif begun or (not dusk): break
	return n

## The highest solid thing at (x, z), crowns included.
func top_at(x: float, z: float) -> float:
	var k := Vector2i(roundi(x), roundi(z))
	if not _tops.has(k):
		var sp := get_world_3d().direct_space_state; var top := -60.0
		for o in [Vector2.ZERO, Vector2(0.45, 0.45), Vector2(-0.45, 0.45), Vector2(0.45, -0.45), Vector2(-0.45, -0.45)]:      # the highest thing in the square metre: a thin crag counts
			var x_: float = k.x + o.x; var z_: float = k.y + o.y; var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x_, _y0 - 0.1, z_), Vector3(x_, _y0 - 45.0, z_), 1)); if hit: top = maxf(top, hit.position.y)
		_tops[k] = top
	return _tops[k]

## The giant's floor: the highest thing within a metre and a half, since it is two metres wide.
func floor_at(x: float, z: float) -> float:
	var k := Vector2i(roundi(x), roundi(z))
	if not _wide.has(k):
		var top := -60.0
		for i in 9: top = maxf(top, top_at(k.x + i % 3 - 1, k.y + int(i / 3.0) - 1))
		_wide[k] = top
	return _wide[k]

## Where a tree's eggs sit: some of its own growing tips (the ones that glow), below the crowns' top and with free water over them.
func feel_trees(hours: float) -> void:
	_set = true; var sp := get_world_3d().direct_space_state; var rng := RandomNumberGenerator.new(); rng.seed = 77; var list := []; var crown: float = float(rec.crown_z) + _y0
	for who in rec.trees:
		var mi: MeshInstance3D = forest.named[who] if who is String else forest.each[int(who)]; var at := PackedVector3Array(); var paint := PackedColorArray(); var tips := PackedVector3Array()
		for one in forest.meshes(who): var arr := one.surface_get_arrays(0); at.append_array(arr[Mesh.ARRAY_VERTEX]); paint.append_array(arr[Mesh.ARRAY_COLOR])
		for i in 6000:
			if tips.size() >= 70: break
			var k := rng.randi() % at.size()
			if paint[k].a < 0.9: continue
			var p: Vector3 = mi.global_transform * at[k]
			if p.y < crown and sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.3, Vector3(p.x, _y0 - 0.3, p.z), 1)).is_empty(): tips.append(p)
		if tips.size() > 5: _who.append(who); list.append({"foot": mi.global_position, "tips": tips, "milk": who in rec.get("milk", [])})
	var homes := []; var c := _w(rec.homes.at)
	for i in int(rec.homes.n): homes.append(c + Vector3(rng.randfn() * 1.5, rng.randfn() * 0.5, rng.randfn() * 1.3))
	bloom.setup({"trees": list, "current": Vector3(float(rec.current[0]), 0, -float(rec.current[1])), "crown_y": crown, "top_y": _y0 - 0.12, "way": rec.way.map(_w), "homes": homes, "dark_h": dark_hours(hours), "floor": floor_at}, int(rec.get("seed", 1)), rec.get("params", {}))
	milk.current = Vector3.ZERO; milk.life = 45.0; milk.every = 1.0; milk.k = 0.02; milk.s0 = 0.30
	for i in 24: _passed.append(Vector4(0, -900, 0, -99)); _pushed.append(Vector4(0, 0, 0, 0.5))

func _ready() -> void:
	name = "Bloom"; SeaFloorMap.mark_mover(self); add_child(stir); add_to_group("observe_subjects")
	var s := QuadMesh.new(); s.size = Vector2.ONE
	eggs = MultiMesh.new(); eggs.transform_format = MultiMesh.TRANSFORM_3D; eggs.use_custom_data = true; eggs.mesh = s; eggs.instance_count = MOST
	for i in MOST: eggs.set_instance_transform(i, Transform3D(Basis(), Vector3(0, -900, 0))); eggs.set_instance_custom_data(i, Color(1e6, 0.1, 0, 0))
	_mat = ShaderMaterial.new(); _mat.shader = preload("res://blockout/blockout_eggs.gdshader"); _add(eggs, _mat)
	var ball := SphereMesh.new(); ball.radius = 0.5; ball.height = 1.0; ball.radial_segments = 10; ball.rings = 6
	var sm := ShaderMaterial.new(); sm.shader = preload("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2; sm.set_shader_parameter("full", 0.2)
	_fog = MultiMesh.new(); _fog.transform_format = MultiMesh.TRANSFORM_3D; _fog.use_custom_data = true; _fog.mesh = ball; _fog.instance_count = 400; _fog.visible_instance_count = 0; _add(_fog, sm)
	_fish = MultiMesh.new(); _fish.transform_format = MultiMesh.TRANSFORM_3D; _fish.mesh = _fish_mesh(); _fish.instance_count = 60; _fish.visible_instance_count = 0
	var fm := ShaderMaterial.new(); fm.shader = preload("res://blockout/blockout_grey.gdshader"); fm.set_shader_parameter("base", Color(0.75, 0.42, 0.36)); _add(_fish, fm)
func _add(mm: MultiMesh, mat: Material) -> void:
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-600, -80, -600), Vector3(1200, 90, 1200)); add_child(mi)
static func _fish_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := 0.24
	for sd in [1, -1]:
		var rim := [Vector2(-0.5, 0.0), Vector2(-0.3, 0.17), Vector2(0.0, 0.21), Vector2(0.26, 0.06), Vector2(0.5, 0.17), Vector2(0.42, 0.0), Vector2(0.5, -0.17), Vector2(0.26, -0.06), Vector2(0.0, -0.19), Vector2(-0.3, -0.14)]
		for i in rim.size():
			var a: Vector2 = rim[i]; var b: Vector2 = rim[(i + 1) % rim.size()]
			for q in ([Vector3(sd * 0.075, 0, -0.08), Vector3(0, b.y, b.x), Vector3(0, a.y, a.x)] if sd > 0 else [Vector3(sd * 0.075, 0, -0.08), Vector3(0, a.y, a.x), Vector3(0, b.y, b.x)]): st.add_vertex(q * L)
	st.generate_normals(); return st.commit()

func plug_tick(dt: float, services) -> void:
	if not _set:
		feel_trees(float(services.clock.hours)); skin = Giant.new().make({"name": "the giant", "length": 8.5, "body": bloom.giant}, {}, self); add_child(skin); var body_: MeshInstance3D = skin.bones.get_child(0); var wm := ShaderMaterial.new(); wm.shader = preload("res://blockout/blockout_whale.gdshader"); body_.material_override = wm; wm.set_shader_parameter("crowns", 0.35 * float(rec.get("wake", 0.0))); body_.custom_aabb = AABB(Vector3.ONE * -11.0, Vector3.ONE * 22.0)
		_mat.set_shader_parameter("current", bloom.current); _mat.set_shader_parameter("crown_y", bloom.crown_y); _mat.set_shader_parameter("top_y", bloom.top_y); _mat.set_shader_parameter("egg_s", float(bloom.p.egg_s)); _mat.set_shader_parameter("wake", float(rec.get("wake", 0.0)))
	var a = services.actors.player(); var sky := float(services.world_root.state.get("total", 1e4)); stir.tick(dt); _eye = a.pos if a != null else _eye
	bloom.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0)
	draw_new(dt)
	_shine -= dt
	if _shine <= 0.0:
		_shine = 0.2
		for i in _who.size(): forest.mood(_who[i], bloom.glow(i))
	_mark += dt
	if _mark > 0.4:                          # what swims through pushes the eggs aside: the last places of her, and of the giant's mouth and flank
		_mark = 0.0
		if a != null and (a.vel as Vector3).length() > 0.2: _pass(a.pos, a.vel, 0.7)
		if bloom.g_state == Bloom.FEED: _pass(bloom.giant.back(0.8), bloom.giant.vel, 1.1)
	_mat.set_shader_parameter("now", bloom.t)
	if sky < DARK:
		if bloom.giant.pos.distance_to(_eye) < 45.0: for k in 6: stir.stir(bloom.giant.back(1.5 * k), bloom.giant.vel * (1.0 + 0.2 * k), 0.8, dt)
		if a != null: for k in 5: stir.stir(a.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, a.vel, 0.22, dt)
func _pass(p: Vector3, v: Vector3, w: float) -> void:
	_passed[_k] = Vector4(p.x, p.y, p.z, bloom.t); _pushed[_k] = Vector4(v.x, v.y, v.z, w); _k = (_k + 1) % 24; _mat.set_shader_parameter("passed", _passed); _mat.set_shader_parameter("pushed", _pushed)

## New clumps get their eggs drawn, eaten ones lose them; the milk drifts as eggs do.
func draw_new(dt: float) -> void:
	var room := 4                            # a few branches a tick: they have a quarter of a minute to swell
	for c in bloom.clumps:
		if c.new:
			if room == 0: continue
			room -= 1; c.new = false; c.first = _next; c.gone = 0
			for k in int(c.eggs):
				var h := fmod(absf(sin((_next + k) * 12.9898)) * 43758.5, 1.0); var g := fmod(h * 91.7, 1.0); var u := fmod(g * 57.3, 1.0); var at: Vector3 = c.p0 + Vector3(h - 0.5, (g - 0.5) * 0.7, u - 0.5) * 0.7; var i := (_next + k) % MOST
				eggs.set_instance_transform(i, Transform3D(Basis(), at)); eggs.set_instance_custom_data(i, Color(c.birth + g * 8.0, c.rise * (0.85 + 0.3 * u), h, 0.017 + 0.012 * u))
			_next = (_next + int(c.eggs)) % MOST
		elif c.eaten.size() > 0:
			for e in c.eaten:
				for n in int(e[1]):
					if c.gone < int(c.eggs): eggs.set_instance_custom_data((int(c.first) + int(c.gone)) % MOST, Color(1e6, 0.1, 0, 0)); c.gone += 1
			c.eaten.clear()
		if c.milk and bloom.t >= c.birth and bloom.t < c.birth + 5.0 and not c.has("let"): c["let"] = true

func _process(dt: float) -> void:
	if not _set: return
	skin.draw(dt, _eye); var n := 0
	for c in bloom.clumps:
		if not c.milk or bloom.t < c.birth or n >= 396: continue
		var age: float = bloom.t - c.birth
		if age > 60.0: continue
		for k in 3:
			var h := fmod(absf(sin((c.birth + k) * 91.7)) * 437.5, 1.0); var p: Vector3 = bloom.egg_at(c.p0, c.rise * (0.8 + 0.2 * k), age); var s := 0.35 + 0.035 * age
			_fog.set_instance_transform(n, Transform3D(Basis(Vector3.UP, h * TAU).scaled(Vector3(s, s * 0.8, s)), p + Vector3(cos(h * 40.0), 0, sin(h * 40.0)) * s * 0.4)); _fog.set_instance_custom_data(n, Color(smoothstep(0.0, 3.0, age) * pow(1.0 - age / 60.0, 1.4) * 0.9 / (1.0 + 0.03 * age), h, 0, 0)); n += 1
	_fog.visible_instance_count = n
	_fish.visible_instance_count = bloom.fish.size()
	for i in bloom.fish.size():
		var f = bloom.fish[i]; var v: Vector3 = f.vel; var b := Basis.looking_at(Vector3(v.x, v.y * 0.6, v.z), Vector3.UP) if Vector2(v.x, v.z).length() > 0.05 else _fish.get_instance_transform(i).basis
		var was := _fish.get_instance_transform(i).basis; _fish.set_instance_transform(i, Transform3D(was.orthonormalized().slerp(b.orthonormalized(), 1.0 - exp(-6.0 * dt)) if absf(was.determinant()) > 0.5 else b, f.pos))

## The branches with eggs on this side of a tree: the middle of the few nearest to the eye.
func near_beads(a, eye: Vector3) -> Vector3:
	var q: Array = Array(a.tips); q.sort_custom(func(x: Vector3, y: Vector3): return x.distance_squared_to(eye) < y.distance_squared_to(eye)); q = q.slice(0, 5); var m := Vector3.ZERO
	for x in q: m += x / q.size()
	return m

## What she can film: the tree in front of her that is doing something, or the fish that eat.
func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if not _set: return {}
	var best := {}; var bw := 0.75
	for i in bloom.trees.size():
		var a = bloom.trees[i]
		if a.state != Bloom.SWELL and a.state != Bloom.GIVE: continue
		var m := near_beads(a, eye)
		var d := m - eye; var w := d.normalized().dot(fwd)
		if d.length() < 24.0 and w > bw: bw = w; best = {"id": "tree_%d" % i, "species": "coral_tree", "name": NAMES.get(_who[i], "Pink coral tree"), "pos": m, "radius": 1.6, "calm": 1.0, "doing": Bloom.TREE_DOING[a.state]}
	var c := Vector3.ZERO; var n := 0
	for f in bloom.fish: if f.out: c += f.pos; n += 1
	if n >= 4 and (c / n - eye).length() < 14.0 and (c / n - eye).normalized().dot(fwd) > maxf(bw, 0.9): best = {"id": "soldierfish", "species": "soldierfish", "name": "Soldierfish", "pos": c / n, "radius": 1.2, "calm": 1.0, "doing": "picking eggs out of the water"}
	return best

## The whale shark: broad flat head, long fins, a tall tail; the same soft body over bones as the sleeping sharks.
class Giant:
	extends "res://blockout/blockout_shark_skin.gd"
	func _v(st: SurfaceTool, p: Vector3, L: float) -> void: st.set_uv(Vector2(p.x, p.z) / L); st.set_uv2(Vector2(p.y / L, 0.0)); super._v(st, p, L)
	func _mesh(L: float, _torn: bool) -> ArrayMesh:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var rows := []; var n := 30
		for i in n + 1:
			var u := float(i) / n; var wide := 0.095 * pow(clampf(0.35 + u / 0.10, 0.0, 1.0), 0.4) * (1.0 - smoothstep(0.24, 0.88, u) * 0.88); var high := (0.050 + 0.030 * smoothstep(0.0, 0.25, u)) * (1.0 - smoothstep(0.34, 0.9, u) * 0.84)
			if i == 0: wide *= 0.86; high *= 0.55
			if i == n: wide = 0.0; high = 0.0
			var row := []
			for j in 16: var g := TAU * j / 16.0; row.append(Vector3(cos(g) * wide * L, sin(g) * high * (1.0 if sin(g) > 0.0 else 0.85) * L, u * L))
			rows.append(row)
		for i in n:
			for j in 16:
				var q := [rows[i][j], rows[i][(j + 1) % 16], rows[i + 1][j], rows[i + 1][(j + 1) % 16]]
				for k in [0, 2, 1, 1, 2, 3]: _v(st, q[k], L)
		for j in range(1, 15): for q in [rows[0][0], rows[0][j], rows[0][j + 1]]: _v(st, q + Vector3(0, 0, 0.0), L)      # the mouth, wide open at the very front
		st.set_smooth_group(-1)
		_fin(st, L, [Vector2(0.46, 0.05), Vector2(0.54, 0.145), Vector2(0.585, 0.155), Vector2(0.575, 0.10), Vector2(0.60, 0.05)], 0); _fin(st, L, [Vector2(0.70, 0.03), Vector2(0.74, 0.07), Vector2(0.76, 0.07), Vector2(0.76, 0.025)], 0)
		_fin(st, L, [Vector2(0.86, 0.016), Vector2(0.93, 0.09), Vector2(0.985, 0.19), Vector2(1.0, 0.19), Vector2(0.965, 0.05), Vector2(0.99, -0.10), Vector2(0.965, -0.105), Vector2(0.88, -0.014)], 0)
		for sd in [-1, 1]: _fin(st, L, [Vector2(0.23, 0.07), Vector2(0.31, 0.18), Vector2(0.40, 0.27), Vector2(0.41, 0.25), Vector2(0.36, 0.14), Vector2(0.34, 0.07)], sd)
		st.generate_normals(); return st.commit()
	func draw(dt: float, eye: Vector3) -> void:
		var b = a.body; visible = b.pos.distance_to(eye) < 90.0
		if not visible: return
		_ph += dt * (0.5 + 0.9 * b.speed); global_transform = Transform3D(Basis(), b.pos); var L: float = a.length; var end: float = (b.trail.size() - 1) * 0.05
		for i in BONES:
			var u := i / (BONES - 1.0); var f: Vector3 = b.back(maxf(u * L - 0.5, 0.0)) - b.back(minf(u * L + 0.5, end)); f = f.normalized() if f.length() > 0.01 else b.fwd()
			if i == 0: f = (f + b.fwd()).normalized()
			var side := f.cross(Vector3.UP).normalized(); var w := (0.004 + 0.075 * u * u) * L * sin(_ph - u * 3.4); var q: Vector3 = b.back(u * L) + side * w; f = (f - side * (0.15 * u) * cos(_ph - u * 3.4)).normalized(); side = f.cross(Vector3.UP).normalized()
			bones.set_bone_pose_position(i, q - b.pos); bones.set_bone_pose_rotation(i, Basis(side, side.cross(f), -f).get_rotation_quaternion())
	func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
		var m: Vector3 = a.body.back(3.0)
		if m.distance_to(eye) > 26.0: return {}
		return {"id": "whale_shark", "species": "whale_shark", "name": "Whale shark", "pos": m, "radius": 3.6, "calm": 0.1 if owner_.bloom.g_calm > 0.0 else 1.0, "doing": Bloom.GIANT_DOING[owner_.bloom.g_state]}
