## Blockout lamps 0.2.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws core/m35_lives/lamps.gd in plain shapes: small dark fish, each with a
## light under the eye that opens and shuts, and the light they throw on the rock and on her. A GameRoot plug, and a thing she can film.
## Record "lamps": {seed, species, label, params, rooms: [[x, y, z, radius], ...] free water, way: [[x, y, z], ...] how the water goes through}
## "throw": how much light one fish throws on things (THROW).
## With "body" (a school species, core/m31_school/school_species.json) the game's own fish carry the lights (told_sim.gd); "long": m from nose to tail.
extends Node3D

const Lamps := preload("res://core/m35_lives/lamps.gd")
const Told := preload("res://blockout/told_sim.gd")
const POOLS := 6                         # lights that fall on things: each follows the lit fish round it, and does not blink with them
const THROW := 5.0                       # light one fish throws on things, against the eye's exposure in the dark (as blockout_glow.gdshader): looks, not measured
const FAR := 30.0                        # m: farther from the room than this nothing is worked out: rock lies between
var lamps = Lamps.new()
var species := "flashlight_fish"
var label := "Flashlight fish"
var _fish: MultiMesh
var _dots: MultiMesh
var _pool: Array = []
var _heart := PackedVector3Array()       # what each pool follows
var _full := PackedFloat32Array()
var _yaw := PackedFloat32Array(); var _pit := PackedFloat32Array(); var _on := PackedFloat32Array()
var _mid := Vector3.ZERO; var _wide := 0.0; var awake := true
var school: FishSchool; var _long := 0.11; var _body := ""; var throw := THROW; var _halo: MultiMesh; var _organ := Vector3.ZERO

func setup(rec: Dictionary, surface_y: float) -> void:
	var w := func(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + surface_y, -float(p[1]))
	species = rec.get("species", species); label = rec.get("label", label); _body = String(rec.get("body", "")); _long = float(rec.get("long", _long)); throw = float(rec.get("throw", throw))
	lamps.setup({"rooms": rec.rooms.map(func(q): return [w.call(q), float(q[3])]), "way": PackedVector3Array(rec.way.map(w))}, int(rec.get("seed", 1)), rec.get("params", {}))
	for r in lamps.rooms: _mid += r[0] / lamps.rooms.size()
	for r in lamps.rooms: _wide = maxf(_wide, _mid.distance_to(r[0]) + r[1])
	for a in [_yaw, _pit, _on]: a.resize(lamps.n)

func _ready() -> void:
	name = "Lamps_" + species; add_to_group("observe_subjects"); SeaFloorMap.mark_mover(self)
	if _body != "": school = Told.school(_body, lamps.n, 1, _mid); add_child(school); _glow()
	else: _plain()
	for i in POOLS:
		var l := RoundLamp.new(); l.light_color = Color(0.35, 0.85, 1.0); l.omni_range = 5.0; l.light_specular = 0.2; l.light_intensity_lumens = 0.0; l.top_level = true; if school != null: l.light_cull_mask = 0xFFFFF & ~(1 << (SeaFloorMap.FINE_MOVER_LAYER - 1))      # it falls on rock and on her; the fish itself stays a dark shape behind its light
		add_child(l); _pool.append(l); _heart.append(lamps.pos[i * lamps.n / POOLS]); _full.append(0.0)
	_draw_all(1.0)

const NEAR := 8.0                        # m from the edge of their room: farther off they live at half the beat and glide on between, as blockout_hang.gd
var _beat := 0.0
var _held := 0.0      # s since it last thought

## The water round each light glows a little. Drawn after the underwater view, which repaints the whole screen: before 28 Dec the glow was gone whenever the eye stood outside the room's box.
func _glow() -> void:
	var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_halo.gdshader"); m.render_priority = 2; var q := QuadMesh.new(); q.size = Vector2.ONE; _halo = _many(q, m, lamps.n * 2, true)
func _halos() -> void:
	if _organ == Vector3.ZERO:
		for mm: MeshInstance3D in school.find_children("*", "MeshInstance3D", true, false): mm.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)
		for mm: MultiMeshInstance3D in school.find_children("*", "MultiMeshInstance3D", true, false): mm.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)
		var ms: Mesh = school.asset.meshes[0]
		for k in ms.get_surface_count(): var at: Variant = (ms.surface_get_material(k) as ShaderMaterial).get_shader_parameter("organ_at"); if at is Vector3 and at != Vector3.ZERO: _organ = at
		if _organ == Vector3.ZERO: push_error("this body has no light"); return
	var cam := get_viewport().get_camera_3d(); var eye: Vector3 = cam.global_position if cam != null else _mid
	for i in lamps.n:
		var xf: Transform3D = school.drawn(i)[0]; var on: float = school.head.light(i)
		for sd in 2:
			var z := 1.0 if sd == 0 else -1.0; var at := xf * (_organ * Vector3(1, 1, z)); var side := (xf.basis.z * z).normalized(); var seen := smoothstep(-0.15, 0.5, side.dot((eye - at).normalized()))      # it shines sideways: from behind the head one sees none of it
			_halo.set_instance_transform(i * 2 + sd, Transform3D(Basis.from_scale(Vector3.ONE * _long * 0.6), at + side * 0.004)); _halo.set_instance_custom_data(i * 2 + sd, Color(on * seen, 0, 0, 0))

func _plain() -> void:
	var kit = preload("res://blockout/blockout_colony.gd").new()
	var skin := ShaderMaterial.new(); skin.shader = preload("res://blockout/blockout_grey.gdshader"); skin.set_shader_parameter("base", Color(0.10, 0.11, 0.13))
	var glow := ShaderMaterial.new(); glow.shader = preload("res://blockout/blockout_glow.gdshader"); glow.set_shader_parameter("cool", Color(0.55, 0.90, 1.0))      # whiter than the lights on the roof
	_fish = _many(kit._fish_mesh(), skin, lamps.n, false); _dots = _many(kit._dot_mesh(), glow, lamps.n * 2, true); kit.free()

func _many(mesh: Mesh, mat: Material, count: int, custom: bool) -> MultiMesh:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = custom; m.mesh = mesh; m.instance_count = count
	var mi := MultiMeshInstance3D.new(); mi.multimesh = m; mi.material_override = mat; mi.top_level = true; mi.custom_aabb = AABB(_mid, Vector3.ZERO).grow(_wide + 1.0); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi); return m

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); awake = a == null or a.pos.distance_to(_mid) < _wide + FAR
	if awake and school != null and school.sim != null:      # it thinks at the beat of what draws it, no oftener (as blockout_hang.gd)
		if _beat == 0.0: _beat = school._beat_s
		school._beat_s = _beat * (2.0 if a != null and a.pos.distance_to(_mid) > _wide + NEAR and not lamps.state.has(Lamps.DARK) else 1.0)
		_held += dt; if _held < school._beat_s - 1e-4 and not school.sim.pos.is_empty(): return
		dt = _held; _held = 0.0
	if awake: lamps.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), a.pace if a != null else 0.0)
	if school != null and school.sim != null and awake: _tell(); school.advance(dt, false)
	if school != null: school.visible = awake

## Where each one is, how it goes and whether its light is open.
func _tell() -> void:
	var s = school.sim
	if s.pos.is_empty():
		s.pos.resize(lamps.n); s.flees.resize(lamps.n)
		for i in lamps.n: s.L[i] = _long * (0.85 + 0.3 * fmod(i * 0.618, 1.0)) / (s.bl * school._p_size[i])
	for i in lamps.n: s.pos[i] = lamps.pos[i] + lamps.vel[i] * lamps.lag[i]; s.flees[i] = int(lamps._hurry[i] > 0.0)
	s.vel = lamps.vel; school.head.told = lamps.lit

func _process(dt: float) -> void: if awake: _draw_all(1.0 - exp(-7.0 * dt)); _light(dt)

func _draw_all(k: float) -> void:
	if school != null and school.sim != null and not school.sim.pos.is_empty(): school.draw_now(_held + Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second, get_process_delta_time()); _halos()
	if school != null: return
	for i in lamps.n:
		var v: Vector3 = lamps.vel[i]; var flat := Vector2(v.x, v.z).length()
		if flat > 0.05: _yaw[i] = lerp_angle(_yaw[i], atan2(-v.x, -v.z), k)
		_pit[i] = lerpf(_pit[i], clampf(atan2(v.y, maxf(flat, 0.2)), -0.7, 0.7), k); _on[i] = move_toward(_on[i], float(lamps.lit[i]), k * 3.0)
		var size := 1.15 + 0.4 * fmod(i * 0.618, 1.0); var at: Vector3 = lamps.pos[i] + v * lamps.lag[i]
		var b := Basis(Vector3.UP, _yaw[i] + 0.10 * sin(lamps.t * 9.0 + i) * clampf(flat * 3.0, 0.2, 1.0)) * Basis(Vector3.RIGHT, _pit[i])
		_fish.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * size), at))
		for s in 2:                                      # a bean of light under each eye
			_dots.set_instance_transform(i * 2 + s, Transform3D(b.scaled_local(Vector3(0.018, 0.026, 0.044) * size), at + b * (Vector3((-1.0 if s == 0 else 1.0) * 0.018, -0.010, -0.048) * size)))
			_dots.set_instance_custom_data(i * 2 + s, Color(_on[i] * 1.5, 0.0, 0, 0))

## The light that falls on things: six pools shared out among the fish that are not dark. Each goes to the middle of those nearest to it.
func _light(dt: float) -> void:
	var sum := PackedVector3Array(); var cnt := PackedFloat32Array(); sum.resize(POOLS); cnt.resize(POOLS)
	for i in lamps.n:
		if lamps.state[i] == Lamps.DARK: continue
		var best := INF; var k := 0
		for j in POOLS:
			var d: float = lamps.pos[i].distance_squared_to(_heart[j]) * (1.0 + 0.15 * cnt[j])
			if d < best: best = d; k = j
		sum[k] += lamps.pos[i]; cnt[k] += 1.0
	for j in POOLS:
		if cnt[j] > 0.0: _heart[j] = _heart[j].lerp(sum[j] / cnt[j], 1.0 - exp(-3.0 * dt))
		elif _full[j] < 0.02: _heart[j] = lamps.pos[randi() % lamps.n]
		_full[j] = lerpf(_full[j], cnt[j], 1.0 - exp(-(6.0 if cnt[j] < _full[j] else 2.5) * dt))
		_pool[j].global_position = _heart[j]; _pool[j].light_intensity_lumens = throw * _full[j] / maxf(WorldRoot.live_exposure, 1e-9); _pool[j].visible = _full[j] > 0.02

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var f: Dictionary = lamps.focus(eye, fwd)
	if f.is_empty() or f.pos.distance_to(eye) > 16.0: return {}
	f.merge({"id": name, "species": species, "name": label}); return f

## One fish of it, for Atlas's scan (see blockout_hang.gd)
func atlas_one(id: String, near: Vector3) -> Dictionary: return preload("res://blockout/blockout_hang.gd").one_of(self, lamps, species, label, id, near)
