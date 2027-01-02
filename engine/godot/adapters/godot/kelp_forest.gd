## Kelp forest 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026; Gary: "And kelp. That's a big one."): plants grown by tools/kelp/grow_kelp.py, drawn with look/kelp.gdshader on ropes the
## water carries (adapters/godot/kelp_rope.gd). A level names it: "kelp": {"file": ...}. What swims through is LeafMovers' list, her water a WaterSheet that lies at her depth.
## File: {"current": [east, north] m/s, "bed", "eddy", "depth", "plants": [{"at": [x, y, z], "r": holdfast m, "stems": [[dx, dy, length, phase, leaf size, age, rise, open], ...]}]} (record coordinates: x east, y north, z up from the surface)
class_name KelpForest
extends Node3D

const Rope := preload("res://adapters/godot/kelp_rope.gd")
const Leaf := preload("res://adapters/godot/kelp_leaf.gd")
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const WaterSheet := preload("res://adapters/godot/water_sheet.gd")
const SEG := 3.0              # m of stem a piece
const LEAVES := 9            # on a piece
const ENDS := [3.6, 6.0, 9.5, 16.0, 0.0]     # m: where the finest piece ends, and each coarser one; the last goes on
const BAND := 6.0             # m of height that is one drawn node
static var on := OS.get_environment("AO_KELP") != "0"
var rec := {}; var surf := 0.0; var game = null
var rope: Rope; var movers: LeafMovers = null; var sheet: WaterSheet = null
var mat: ShaderMaterial; var near_mat: ShaderMaterial; var stats := {}; var _water := {}; var _frac := Callable(); var _ready_ := false
var stems: PackedFloat32Array

static func leaf_piece(rows: int, cols: int, sides: int, bulb_rows: int, kite := false, leaves := LEAVES) -> ArrayMesh:
	## a stretch of stem with its leaves, laid out by numbers (the shader puts it in place)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var v := 0
	var put := func(u: Vector2, w: Vector2, c: Color): st.set_uv(u); st.set_uv2(w); c.a = float(leaves) / LEAVES; st.set_color(c); st.set_normal(Vector3.UP); st.add_vertex(Vector3(u.x, u.y, w.x))
	var quads := func(first: int, a: int, b: int): for j in a - 1: for i in b - 1: for q in [0, b, 1, 1, b, b + 1]: st.add_index(first + j * b + i + q)
	var sr := 12 if rows > 9 else 6 if rows > 5 else (3 if bulb_rows > 1 else 2)
	for j in sr: for i in sides + 1: put.call(Vector2(0, float(j) / (sr - 1)), Vector2.ZERO, Color(0, 0, float(i) / sides))
	quads.call(v, sr, sides + 1); v += sr * (sides + 1)
	for k in leaves:
		var at := Vector2((k + 0.5) / leaves, fposmod(k * 0.618034 + 0.11, 1.0))
		if bulb_rows > 1:
			var prof := [0.0, 0.03, 0.07, 0.14, 0.24, 0.36, 0.48, 0.6, 0.72, 0.82, 0.9, 0.96, 1.0, 1.02] if bulb_rows > 4 else [0.0, 0.3, 0.5, 0.68, 0.86, 1.0] if bulb_rows > 3 else [0.0, 0.4, 0.68, 1.0]
			for q in prof: for i in sides + 1: put.call(Vector2(0, q), at, Color(0.5, 1.0, float(i) / sides))
			quads.call(v, prof.size(), sides + 1); v += prof.size() * (sides + 1)
		for j in rows: for i in cols: var h := float(j) / (rows - 1); put.call(Vector2(2.0 * i / (cols - 1) - 1.0, pow(h, 1.1)), at, Color(1, clampf((rows - 9) / 9.0, 0.0, 1.0), 0))
		if kite and rows == 4: for q in [0, 2, 3, 2, 4, 3, 3, 4, 5, 4, 6, 5]: st.add_index(v + q)      # far off, but seen: a strap with two points (as one diamond it was a spike, 2 Jan)
		elif kite: for q in [0, 2, 3, 3, 2, 4]: st.add_index(v + q)      # a leaf far off or in a shadow: its two ends are points
		else: quads.call(v, rows, cols)
		v += rows * cols
	return st.commit()

## one value of how kelp looks, for what is near and what is far
func look(what: String, v: Variant) -> void: for q in [mat, near_mat]: q.set_shader_parameter(what, v)
## both programs again from their files, for a tool that is tuning them
func reload() -> void:
	for q in [[mat, "kelp"], [near_mat, "kelp_near"]]: var sh := Shader.new(); sh.code = FileAccess.get_file_as_string("res://look/%s.gdshader" % q[1]).replace("#include \"res://look/kelp_body.gdshaderinc\"", FileAccess.get_file_as_string("res://look/kelp_body.gdshaderinc")); q[0].shader = sh

## how large the leaves are, x and m across: the forest's file says it ("leaf", "leaf_wide"), left out = 1 and .28, as first built. AO_KELP_LEAF=.5,.16 tries another without touching the file
static func leaf_of(r: Dictionary) -> Vector2:
	var e := OS.get_environment("AO_KELP_LEAF").split_floats(","); return Vector2(e[0], e[1]) if e.size() == 2 else Vector2(r.get("leaf", 1.0), r.get("leaf_wide", 0.28))
func setup(r: Dictionary, surface_y: float) -> void:
	rec = r; surf = surface_y; name = "Kelp"

func _ready() -> void:
	if not on: return
	var tab := []; stems = PackedFloat32Array(); mat = ShaderMaterial.new(); mat.shader = load("res://look/kelp.gdshader"); near_mat = ShaderMaterial.new(); near_mat.shader = load("res://look/kelp_near.gdshader"); var skin: Image = (load("res://look/kelp_leaf.png") as Texture2D).get_image(); skin.generate_mipmaps(); look("leaf_skin", ImageTexture.create_from_image(skin)); var inner: Image = (load("res://look/kelp_leaf_in.png") as Texture2D).get_image(); inner.generate_mipmaps(); look("leaf_in", ImageTexture.create_from_image(inner))
	var pieces := [leaf_piece(19, 5, 14, 6), leaf_piece(15, 3, 5, 4), leaf_piece(11, 3, 3, 3), leaf_piece(8, 2, 2, 0), leaf_piece(4, 2, 2, 0, true), leaf_piece(3, 2, 1, 0, true), leaf_piece(3, 2, 1, 0, true, 4)];      # (the last holds 4 leaves for 9, each wider: for whole blocks of forest far off, and their shade)
	var cells := {}; var bands := {}; var n := 0
	var big := leaf_of(rec); look("leaf_wide", big.y); for q: String in rec.get("look", {}): look(q, rec.look[q])      # (what a place asks of its leaves, e.g. "floor_far")
	for pi in (rec.plants as Array).size():
		var p: Dictionary = rec.plants[pi]
		for s: Array in p.stems:
			var foot := Vector3(p.at[0] + s[0], p.at[2] + surf, -(p.at[1] + s[1])); var L: float = s[2]
			stems.append_array([foot.x, foot.y, foot.z, L, s[6], s[3], 1.0, 0.03, s[0] * 0.5, -s[1] * 0.5, s[4] * big.x, s[5]]); tab.append_array([L, s[3], s[4] * big.x, s[5]])
			for k in ceili(L / SEG): var b := band_of(k * SEG, -p.at[2]); var q := [n, k * SEG, fposmod(s[3] * 3.7 + k * 0.37, 1.0), exp(-float(s[7]) * clampf(1.0 - k * SEG / maxf(-p.at[2], 1.0), 0.0, 1.0))]; (bands.get_or_add([pi, b], []) as Array).append(q); (cells.get_or_add(_cell(p), []) as Array).append(q)
			n += 1
	tab.resize(ceili(n / 1024.0) * 4096); for i in tab.size(): if tab[i] == null: tab[i] = 0.0
	look("stems", ImageTexture.create_from_image(Image.create_from_data(1024, tab.size() / 4096, false, Image.FORMAT_RGBAF, PackedFloat32Array(tab).to_byte_array()))); look("seg_m", SEG)
	var c: Array = rec.current; _water = {"waves": [], "surf": surf, "depth": float(rec.depth), "current": Vector2(c[0], -c[1]), "bed": float(rec.get("bed", 0.35)), "eddy": float(rec.get("eddy", 0.05))}
	var cur: Vector2 = _water.current
	var far := {}
	for c2: Vector2i in cells:      # a block of forest far off is one thing to draw; its plants are drawn one by one only while it is not (visibility_parent)
		var box := AABB(); for p in rec.plants: if _cell(p) == c2: for b in [0, 1, 2, LYING]: var q := box_of(p, b, cur.normalized(), surf); box = q if box.size == Vector3.ZERO else box.merge(q)
		far[c2] = [_put(pieces[6], cells[c2], box, FAR, 0.0, false), _put(pieces[6], cells[c2], box, SHADE_FAR, 70.0, true)]
	for key: Array in bands:
		var p: Dictionary = rec.plants[key[0]]; var list: Array = bands[key]; var box := box_of(p, key[1], cur.normalized(), surf); var f: Array = far[_cell(p)]
		for l in 6:      # the sixth throws the shade of all: a shadow needs no bulbs
			var m := _put(pieces[l], list, box, ENDS[l - 1] if l in [1, 2, 3, 4] else 0.0, ENDS[l] if l < 5 else 0.0, l == 5); if l == 0: m.material_override = near_mat
			var up_: Node = f[1 if l == 5 else 0]; m.visibility_parent = m.get_path_to(up_)
	_holdfasts()
	stats = {"plants": rec.plants.size(), "stems": n, "metres": tab.reduce(func(a, b): return a + b, 0.0), "nodes": bands.size() * 6 + cells.size() * 2, "piece_tris": pieces.map(func(q): return q.surface_get_array_index_len(0) / 3)}
	process_priority = 5

const CELL := 12.0; const FAR := 42.0; const SHADE_FAR := 26.0
## The water a stretch of a plant can be in: what lies along the surface wanders 17 m down the current and 12 m to its sides (measured, tests/test_kelp_rope.gd K8). A box too small and the
## graphics chip leaves it out where it still shows or shades: whole tops may go missing at the picture's edge.
const LYING := 9
static func band_of(s: float, depth: float) -> int: return int(s / BAND) if s < depth - 0.5 else LYING
static func box_of(p: Dictionary, band: int, dir: Vector2, surf_: float) -> AABB:
	var foot := Vector3(p.at[0], p.at[2] + surf_, -p.at[1]); var d: float = -p.at[2]; var along := Vector3(dir.x, 0, dir.y); var side := Vector3(-dir.y, 0, dir.x); var lo := 0.0; var hi := 0.0; var wide := 0.0; var y0 := 0.0; var y1 := d
	if band == LYING: var out := 0.0; for s: Array in p.stems: out = maxf(out, s[2] - d); lo = -5.0 if out > 3.0 else 0.0; hi = 8.8 + 0.65 * out; wide = 4.8 + 0.6 * out; y0 = d - 2.0
	else: var s1 := (band + 1) * BAND + SEG; hi = 0.4 * s1; wide = 0.2 * s1; y0 = band * BAND - 2.0; y1 = minf(s1, d)
	var b := AABB(foot + along * lo + Vector3.UP * y0, Vector3.ZERO); for q in [along * lo - side * wide, along * lo + side * wide, along * hi - side * wide, along * hi + side * wide]: b = b.expand(foot + q + Vector3.UP * y0).expand(foot + q + Vector3.UP * y1)
	return b.grow(2.4)      # (a leaf's length)
func _cell(p: Dictionary) -> Vector2i: return Vector2i(floori(p.at[0] / CELL), floori(p.at[1] / CELL))
func _put(mesh: Mesh, list: Array, box: AABB, from: float, to: float, shade: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = mesh; mm.instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, Transform3D(Basis(), Vector3.ZERO)); var q: Array = list[i]; mm.set_instance_custom_data(i, Color(q[0], q[1], q[2], q[3]))
	var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.material_override = mat; m.position = box.get_center(); m.custom_aabb = AABB(-box.size * 0.5, box.size); add_child(m)
	m.visibility_range_begin = from; m.visibility_range_end = to; m.layers = 1 << (SeaFloorMap.PLANT_LAYER - 1); m.cast_shadow = 3 if shade else 0; if shade: m.add_to_group(KeptShade.TALL)
	return m

## A holdfast: fingers that leave the foot of the stems, fork, creep out and down over the rock and end in it. Three shapes, turned.
func _holdfasts() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.34, 0.215, 0.085)); m.set_shader_parameter("roughness_base", 0.75)
	# in blocks of HOLD_CELL m, each with its own distance: one list for the whole forest counted as near as soon as she was in its middle, and every root of it was drawn at its finest (12 of a maze's 20 million triangles)
	var blocks := {}; for i in (rec.plants as Array).size(): var p: Dictionary = rec.plants[i]; (blocks.get_or_add(Vector3i(floori(p.at[0] / HOLD_CELL), floori(p.at[1] / HOLD_CELL), i % 3), []) as Array).append(i)
	var forms := []; for v in 3: forms.append([holdfast(v + 5), holdfast(v + 5, 22, 3, 5), holdfast(v + 5, 12, 3, 3)])
	for b: Vector3i in blocks:
		var mine: Array = blocks[b]; var mid := Vector3.ZERO; for i: int in mine: var at: Array = rec.plants[i].at; mid += Vector3(at[0], at[2] + surf, -at[1]) / mine.size()
		for q in [[0, 0.0, 6.0, 0], [1, 6.0, 16.0, 0], [2, 16.0, 45.0, 0], [2, 0.0, 16.0, 3]]:      # (the last only throws the shade)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = forms[b.z][q[0]]; mm.instance_count = mine.size()
			for i in mine.size(): var p: Dictionary = rec.plants[mine[i]]; mm.set_instance_transform(i, Transform3D(_lie(p.get("tilt", [0.0, 0.0])) * Basis(Vector3.UP, mine[i] * 2.4).scaled(Vector3(1, 0.9, 1) * float(p.r) * 2.5), Vector3(p.at[0], p.at[2] + surf, -p.at[1]) - mid))
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.position = mid; n.visibility_range_begin = q[1]; n.visibility_range_end = q[2]; n.cast_shadow = q[3]; add_child(n)
const HOLD_CELL := 4.0
## how the rock leans under a plant (rise to the east, rise to the north)
static func _lie(t: Array) -> Basis: var up := Vector3(-t[0], 1.0, t[1]).normalized(); return Basis(Quaternion(Vector3.UP, up))
static func holdfast(seed_: int, n := 64, sides := 5, rows := 8) -> ArrayMesh:
	## a mound of many thin fingers: each leaves the crown, runs down over the ones that were there before it, wanders, forks and ends in the rock. Later ones lie outside and reach further
	var r := RandomNumberGenerator.new(); r.seed = seed_; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var v := 0; var thick := 0.036 * sqrt(64.0 / n)
	for i in n:
		var age := (i + 0.5) / n; var a := i * 2.399963 + r.randf_range(-.3, .3); var top := lerpf(0.30, 0.62, age); var reach := lerpf(0.22, 0.62, sqrt(age)) * r.randf_range(0.8, 1.2); var bend := r.randf_range(-.9, .9); var wob := r.randf_range(0, 6.28)
		for fork in 2:
			var ps := PackedVector3Array(); var from := 0.0 if fork == 0 else 0.5
			for j in rows:
				var t := lerpf(from, 1.0, float(j) / (rows - 1)); var aa := a + bend * t * t + 0.10 * sin(t * 9.0 + wob) + (0.0 if fork == 0 else (t - 0.5) * (1.3 if i % 2 == 0 else -1.3)); var rr := 0.07 + (reach - 0.07) * pow(t, 0.8)
				ps.append(Vector3(cos(aa) * rr, top * (1.0 - pow(t, 1.7)) - 0.07 * t + 0.02 * sin(t * 13.0 + wob * 2.0), sin(aa) * rr))
			for j in rows:
				var t := lerpf(from, 1.0, float(j) / (rows - 1)); var d := (ps[mini(j + 1, rows - 1)] - ps[maxi(j - 1, 0)]).normalized(); var s := (d.cross(Vector3.UP) + Vector3(1e-3, 0, 0)).normalized(); var u := s.cross(d); var tone := lerpf(0.45, 1.0, t) * r.randf_range(0.9, 1.0)
				for k in sides + 1: var c := TAU * k / sides; var o := s * cos(c) + u * sin(c); st.set_normal(o); st.set_color(Color(tone, tone, tone)); st.set_uv(Vector2(float(k) / sides, t)); st.add_vertex(ps[j] + o * thick * (1.0 - 0.5 * t))
				if j > 0: for k in sides: for e in [0, 1, sides + 1, sides + 1, 1, sides + 2]: st.add_index(v - sides - 1 + k + e)
				v += sides + 1
	return st.commit()

func join(g) -> void:
	## GameRoot's: the waves, the clock, who swims here
	game = g; _water.waves = g.world_root.water.flow.comps; for q in [mat, near_mat]: WaterSway.join(q, 1.0)
	# the sun's shadow camera backs off as far as the roof stands over her, as under a cave's roof (sky_share.gd). At the open reef's 1 m the near map lost most of the roof's shade: a hard line on the sand that swam along with her (29 Dec)
	_sun = g.world_root.light; _run_up = _sun.directional_shadow_pancake_size; _sun.directional_shadow_pancake_size = float(rec.depth) + 5.0
	movers = LeafMovers.new(); movers.actors = g.actors; movers.schools = g.school_nodes; movers.parts_fn["girl"] = _her; movers.parts_fn["lens"] = func(): return [] if g.cam == null else [[g.cam.global_position, g.cam.global_position, 0.22]]
	sheet = WaterSheet.new(); sheet.spread = 0.3
	if not sheet.open(128, 0.08): sheet = null
	rope = Rope.new(); rope.sheet = sheet; rope.leaves = Leaf.new(); rope.leaves.seg = SEG
	if not rope.start(stems): rope = null; return
	look("leaf_now", rope.leaves.now); look("leaf_was", rope.leaves.was); look("slots", rope.leaves.slots); look("pose_now", rope.now); look("pose_was", rope.was); rope.step(0.1, time(), _water, PackedVector4Array(), Vector4(0, -1e6, 0, 0), 260); _ready_ = true

## her body as soft things know it, with all of her hair: the camera stands right behind it in a wall. Measured on her hair (girl_hair_0.res): up to .22 m round the middle of her head, and a tuft of 12 cm on top
func _her() -> Array:
	var l: Array = game.girl.parts(); if l.is_empty() or preload("res://core/m04_body/body_lengths.gd").girl_bind().is_empty(): return l
	var o := l.duplicate(); var h: Transform3D = game.girl.pose.headMat; o[0] = [l[0][0], l[0][1], 0.235]; o.append([h * Vector3(-0.02, HAIR_TOP - 0.05, 0.058), h * Vector3(-0.02, HAIR_TOP + 0.09, 0.058), 0.06]); return o
const HAIR_TOP := 0.265      # m from her head's joint to where the tuft leaves the hair

var _sun: DirectionalLight3D = null; var _run_up := 1.0
func _exit_tree() -> void:
	if is_instance_valid(_sun): _sun.directional_shadow_pancake_size = _run_up
	if _in > 0.0 and game != null: game.world_root.murk = 0.0; if g_cam != null: g_cam.close = 0.0
func time() -> float: return game.clock.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
var _wall := -1
func _physics_process(d: float) -> void:
	if movers != null: movers.tick()
	if game == null or not rec.has("walls"): return
	if _wall < 0: _wall = KelpWall.mode_of(rec)
	var her = game.girl; if her.body != null and her.body.motor.swimmer != null:
		var sw = her.body.motor.swimmer
		var at: Vector3 = her.centre(); sw.vel = KelpWall.hold(at, sw.vel, rec.walls, _wall, d); if _wall != KelpWall.SQUEEZE: return
		_in = lerpf(_in, KelpWall.within(at, rec.walls), 1.0 - exp(-2.5 * d)); game.world_root.murk = 0.3 * _in      # (eased, and slower to leave her than she is to leave it)
		if torn.tick(at, KelpWall.within(at, rec.walls)):
			torn.tear(at, sw.vel, game.clock.t, 2)
			if game.bubbles != null: game.bubbles.emit_burst(at, 0.25, 9, sw.vel * 0.3, 0.12, 0.9, 4.5, game.clock.t - d, game.clock.t, "kelp")
		if g_cam == null and game.cam != null: g_cam = game.cam
		if g_cam != null:
			g_cam.yaw = wrapf(g_cam.yaw + KelpWall.turn(at) * _in * d, -PI, PI)
			var back := at + Vector3(sin(g_cam.yaw), 0, cos(g_cam.yaw)) * 1.5; _lens_in = lerpf(_lens_in, maxf(KelpWall.within(at, rec.walls), KelpWall.within(back, rec.walls)), 1.0 - exp(-2.5 * d)); g_cam.close = _lens_in      # (the lens stays at her head until the place it would fall back to is clear of leaves too)
var _in := 0.0; var _lens_in := 0.0; var g_cam = null; var torn := KelpTorn.new()

const LEAD := 0.45
func _process(dt: float) -> void:
	if game == null and get_parent() != null:
		var p := get_parent()
		while p != null and not p.has_method("adopt_grass"): p = p.get_parent()
		if p != null and p.ready_done: join(p)
	if not _ready_ or rope == null: return
	var eye := get_viewport().get_camera_3d(); var h: float = -rec.depth + surf
	movers.frame(dt, Engine.get_physics_interpolation_fraction(), eye.global_position if eye != null else Vector3.ZERO, [_box()], _box()); var rows := movers.rows()
	if sheet != null: _stir(dt, rows)
	torn.draw(self, time(), Vector3(_water.current.x, 0, _water.current.y) * 0.5)
	rope.sight = PackedVector4Array(); if eye != null:      # leaves part before her: nothing hangs between the lens and her face. Only leaves know of it, no stem is pushed
		var her: Vector3 = game.girl.centre(); var e := eye.global_position; var way := her - e; var far_ := way.length(); var mid := her if far_ > 8.0 else (e + her) * 0.5; rope.eye = Vector4(mid.x, mid.y, mid.z, LIVE)
		if far_ > 0.6 and far_ < 6.0 and rows.size() / 4 < 39:
			var face: Vector3 = her + (game.girl.parts()[0][0] - her) * 0.7 if game.girl.parts().size() > 0 else her; var stop := e + (face - e) * (1.0 - 0.3 / far_); var a := Vector4(e.x, e.y, e.z, 0.16); var b := Vector4(stop.x, stop.y, stop.z, 0.26); rope.sight = PackedVector4Array([a, b, _sight[0] if _sight.size() else a, _sight[1] if _sight.size() else b]); _sight = [a, b]
	rope.step(dt, time(), _water, rows, movers.bound); look("clock", fposmod(time(), 3600.0))

const LIVE := 5.0            # m round her and the lens: there each leaf has its own movement
var _sight := []
var _bx := AABB()
func _box() -> AABB:
	if _bx.size == Vector3.ZERO:
		for p in rec.plants: var q := Vector3(p.at[0], surf + p.at[2], -p.at[1]); _bx = AABB(q, Vector3.ONE * 0.1) if _bx.size == Vector3.ZERO else _bx.expand(q)
		_bx = _bx.expand(Vector3(_bx.position.x, surf, _bx.position.z)).grow(9.0)
	return _bx

## the water every swimmer sets going, at her depth (sizes as the grass thread's smaller push of 29 Dec)
func _stir(dt: float, rows: PackedVector4Array) -> void:
	var her: Vector3 = game.girl.centre(); rope.her_y = lerpf(rope.her_y, her.y, 1.0 - exp(-dt / 0.15)) if rope.her_y != 0.0 else her.y
	for i in movers.ids.size():
		var id = movers.ids[i][0]
		if id is String and id == "lens": continue
		var p := rows[4 * i]; var q := rows[4 * i + 1]; var p0 := rows[4 * i + 2]; var q0 := rows[4 * i + 3]; var A := Vector3(p.x, p.y, p.z); var B := Vector3(q.x, q.y, q.z); var r := maxf(p.w, q.w)
		var v := (A + B - Vector3(p0.x + q0.x, p0.y + q0.y, p0.z + q0.z)) * 0.5 / maxf(dt, 1e-4); var gap := (0.5 * (A.y + B.y) - rope.her_y) / 0.8
		if id is String and id == "girl" and movers.ids[i][1] == 0: A += (v * LEAD).limit_length(0.4)
		sheet.push(A, B, r, clampf(r * 2.4, 0.12, 0.45), Vector3(v.x, 0.35 * absf(v.y), v.z), exp(-gap * gap) * smoothstep(0.02, 0.14, r + 0.02))
	sheet.step(dt, Vector2(her.x, her.z))
