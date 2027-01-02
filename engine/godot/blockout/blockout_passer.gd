## Blockout passer 0.1.0 (blockout kit, 2 Jan 2027): carries core/m35_lives/passer.gd with the game's own giant (fish/giant_swimmer.gd): a manta that crosses far out on a long, empty way. A GameRoot plug, and a thing she can film.
## Record "passers": [{species, label, scale, skin: shader values where a place's light asks for others than the Canyons' (over pale, shallow sand the veiled light from below turns its white belly green), seed: leave it out and no two plays have the same lines, way: [[x, y, z], ...] the stretch of her way where it passes, params}]
extends "res://fish/giant_swimmer.gd"

const Passer := preload("res://core/m35_lives/passer.gd")
var mind = Passer.new(); var rec := {}; var label := "Manta ray"; var tick_ms := 0.0; var ticks := 0; var _y0 := 0.0; var _set := false; var _was := Transform3D(); var _now := Transform3D()
var _rest := 0.0; var _beat0 := 0.0; var _skins: Array = []; var _ball := SphereShape3D.new(); var _par := PhysicsShapeQueryParameters3D.new()

func setup(rec_: Dictionary, surface_y: float) -> void:
	rec = rec_; _y0 = surface_y; species = rec.species; label = rec.get("label", label); scale_k = float(rec.get("scale", 1.0)); paused = true
func _w(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + _y0, -float(p[1]))
func _ready() -> void:
	super._ready()
	for k: String in (rec.get("skin", {}) if skin != null else {}):
		var v = rec.skin[k]; skin.set_shader_parameter(k, Vector3(v[0], v[1], v[2]) if v is Array else v)
	name = "Passer_" + species; set_physics_process(false); add_to_group("observe_subjects"); visible = false; top_level = true; _skins = find_children("skin*", "MeshInstance3D", true, false); _par.shape = _ball; _par.collision_mask = 1; global_position = Vector3(0, -900, 0)
func _apply() -> void: pass
func _free(a: Vector3, b: Vector3, wide: float) -> bool:
	var sp := get_world_3d().direct_space_state
	if wide < 0.1: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
	_ball.radius = wide; _par.transform.origin = a; _par.motion = b - a; return sp.cast_motion(_par)[0] >= 1.0

## Would the camera show any of it there: its middle, its wings, its head or tail.
func _shown(q: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(q) > float(mind.p.gone_m): return false
	var w := 0.5 * float(prof.span) * scale_k
	for o: Vector3 in [Vector3.ZERO, Vector3.RIGHT * w, Vector3.LEFT * w, Vector3.FORWARD * w, Vector3.BACK * w, Vector3.UP * 1.5, Vector3.DOWN * 1.5]:
		if cam.is_position_in_frustum(q + o) and _free(cam.global_position, q + o, 0.05): return true
	return false

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player()
	if a == null: return
	if not _set: _set = true; mind.shown = _shown; mind.setup(PackedVector3Array(rec.way.map(_w)), _free, _y0, int(rec.get("seed", Time.get_ticks_usec() ^ hash(Time.get_unix_time_from_system()))), {"half": 0.5 * float(prof.span) * scale_k}.merged(rec.get("params", {}), true))
	if mind.state == Passer.AWAY:                # nobody there: four looks a second are enough
		_rest += dt
		if _rest < 0.25: ticks += 1; return
		dt = _rest; _rest = 0.0
	var u := Time.get_ticks_usec(); var cam := get_viewport().get_camera_3d(); var away: bool = mind.state < Passer.PASS
	mind.step(dt, a.pos, a.pace, -cam.global_basis.z if cam != null else a.fwd); _was = _now; _now = _stand()
	if away: _was = _now
	visible = mind.state >= Passer.PASS; velocity = mind.vel; _beat0 = t; t = mind.beat
	if visible: global_transform = _now; _swim(t)
	elif not away: global_position = Vector3(0, -900, 0)
	tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1
## Drawn where it is at the moment of the picture, not where the last tick left it: the same for body and wings (no jitter on a screen that is faster or slower than the ticks).
func _process(_d: float) -> void:
	if not visible or skin == null: return
	var k := Engine.get_physics_interpolation_fraction(); var at := _was.interpolate_with(_now, k)
	for s in _skins: s.global_transform = at * Transform3D(Basis.from_scale(Vector3.ONE * scale_k), Vector3.ZERO)
	skin.set_shader_parameter("phase", fposmod(omega * lerpf(_beat0, t, k), 2.0 * TAU))
func _stand() -> Transform3D:
	var f: Vector3 = mind.fwd; var x := f.cross(Vector3.UP).normalized(); return Transform3D(Basis(x, x.cross(f), -f) * Basis(Vector3.BACK, mind.bank), mind.pos)

func observe_subject(_eye: Vector3, _fwd: Vector3) -> Dictionary:
	if mind.state < Passer.PASS: return {}
	return {"id": name, "species": species, "name": label, "pos": mind.pos, "radius": LENGTH * 0.55, "calm": 1.0, "doing": Passer.DOING[mind.state]}
