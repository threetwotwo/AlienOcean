## Blockout night shift 0.1.0 (blockout kit, ecosystem thread, 22 Dec 2026): draws core/m35_lives/shift.gd in plain shapes: soldierfish that
## hang in the cave by day, gather at its door at dusk and stream out to feed. A GameRoot plug, and a thing she can film.
## Record "shift": {seed, species, label, params, hang: {at: [x, y, z], size: [x, y, z]}, way: [[x, y, z, width], ...], feed: [[x, y, z], ...], hang_share, door_share}
extends Node3D

const Shift := preload("res://core/m35_lives/shift.gd")
const FishSenses := preload("res://core/m31_school/fish_senses.gd")
var shift = Shift.new()
var species := "soldierfish"
var label := "Soldierfish"
var _mm: MultiMesh
var stir = preload("res://blockout/blockout_stir.gd").new()      # the light they and she stir up in the dark water
const DARK := 60.0                       # lux on the sea: above this no eye would see it, so it is not worked out
var _yaw := PackedFloat32Array()
var _pit := PackedFloat32Array()

## How fast the game's water takes the light (1/m): the same number the fish schools are given (GameRoot._fish_kd).
static var _kd := -1.0
static func kd_look() -> float:
	if _kd < 0.0: _kd = FishSenses.kd(WaterOptics.optics(WaterOptics.LOOK_SET.cdom, WaterOptics.LOOK_SET.scat_k))
	return _kd

static func place_of(rec: Dictionary, surface_y: float) -> Dictionary:
	var w := func(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + surface_y, -float(p[1]))
	var s: Array = rec.hang.size
	return {"hang": [w.call(rec.hang.at), Vector3(float(s[0]), float(s[2]), float(s[1]))], "way": rec.way.map(func(q): return [w.call(q), float(q[3])]), "feed": rec.feed.map(w),
		"level": surface_y, "kd": kd_look(), "hang_share": float(rec.get("hang_share", 0.03)), "door_share": float(rec.get("door_share", 0.3))}

func setup(rec: Dictionary, surface_y: float) -> void:
	species = rec.get("species", species); label = rec.get("label", label)
	shift.setup(place_of(rec, surface_y), int(rec.get("seed", 1)), rec.get("params", {}))
	_yaw.resize(shift.n); _pit.resize(shift.n)

func _ready() -> void:
	name = "Shift_" + species; add_to_group("observe_subjects"); SeaFloorMap.mark_mover(self)
	var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader"); mat.set_shader_parameter("base", Color(0.80, 0.30, 0.22))
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.mesh = preload("res://blockout/blockout_colony.gd").new()._fish_mesh(); _mm.instance_count = shift.n
	var mi := MultiMeshInstance3D.new(); mi.multimesh = _mm; mi.material_override = mat; mi.top_level = true
	var box := AABB(shift.pos[0], Vector3.ZERO)
	for q in shift.way: box = box.expand(q)
	for q in shift._feed: box = box.expand(q)
	mi.custom_aabb = box.grow(6.0); add_child(mi); add_child(stir); _draw_all(1.0)

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); var sky := float(services.world_root.state.get("total", 1e4)); stir.tick(dt)
	if sky < DARK:
		for i in shift.n: if shift.state[i] != Shift.HANG: stir.stir(shift.pos[i], shift.vel[i], 0.07, dt)
		if a != null: for k in 5: stir.stir(a.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, a.vel, 0.22, dt)
	shift.step(dt, sky, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0)

func _process(dt: float) -> void: _draw_all(1.0 - exp(-7.0 * dt))

func _draw_all(k: float) -> void:
	for i in shift.n:
		var v: Vector3 = shift.vel[i]; var flat := Vector2(v.x, v.z).length()
		if flat > 0.12: _yaw[i] = lerp_angle(_yaw[i], atan2(-v.x, -v.z), k)
		_pit[i] = lerpf(_pit[i], clampf(atan2(v.y, maxf(flat, 0.3)), -0.8, 0.8), k)
		_mm.set_instance_transform(i, Transform3D((Basis(Vector3.UP, _yaw[i] + 0.10 * sin(shift.t * 10.0 + i) * clampf(flat, 0.2, 1.0)) * Basis(Vector3.RIGHT, _pit[i])).scaled(Vector3.ONE * (1.3 + 0.35 * fmod(i * 0.618, 1.0))), shift.pos[i] + v * shift.lag[i]))

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var f: Dictionary = shift.focus(eye, fwd)
	if f.is_empty() or f.pos.distance_to(eye) > 24.0: return {}
	f.merge({"id": name, "species": species, "name": label}); return f
