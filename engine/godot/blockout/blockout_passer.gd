## Blockout passer 0.1.0 (blockout kit, 2 Jan 2027): carries core/m35_lives/passer.gd with the game's own giant (fish/giant_swimmer.gd): a manta that crosses far out on a long, empty way. A GameRoot plug, and a thing she can film.
## Record "passers": [{species, label, scale, seed: leave it out and no two plays have the same lines, way: [[x, y, z], ...] the stretch of her way where it passes, params}]
extends "res://fish/giant_swimmer.gd"

const Passer := preload("res://core/m35_lives/passer.gd")
var mind = Passer.new(); var rec := {}; var label := "Manta ray"; var tick_ms := 0.0; var ticks := 0; var _y0 := 0.0; var _set := false; var _was := Transform3D(); var _now := Transform3D()
var _ball := SphereShape3D.new(); var _par := PhysicsShapeQueryParameters3D.new()

func setup(rec_: Dictionary, surface_y: float) -> void:
	rec = rec_; _y0 = surface_y; species = rec.species; label = rec.get("label", label); scale_k = float(rec.get("scale", 1.0)); paused = true
func _w(p: Array) -> Vector3: return Vector3(float(p[0]), float(p[2]) + _y0, -float(p[1]))
func _ready() -> void:
	super._ready(); name = "Passer_" + species; set_physics_process(false); add_to_group("observe_subjects"); visible = false; top_level = true; _par.shape = _ball; _par.collision_mask = 1; global_position = Vector3(0, -900, 0)
func _apply() -> void: pass
func _free(a: Vector3, b: Vector3, wide: float) -> bool:
	var sp := get_world_3d().direct_space_state
	if wide < 0.1: return sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1)).is_empty()
	_ball.radius = wide; _par.transform.origin = a; _par.motion = b - a; return sp.cast_motion(_par)[0] >= 1.0

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player()
	if a == null: return
	if not _set: _set = true; mind.setup(PackedVector3Array(rec.way.map(_w)), _free, _y0, int(rec.get("seed", Time.get_ticks_usec() ^ hash(Time.get_unix_time_from_system()))), {"half": 0.5 * float(prof.span) * scale_k}.merged(rec.get("params", {}), true))
	var u := Time.get_ticks_usec(); var cam := get_viewport().get_camera_3d(); var away: bool = mind.state < Passer.PASS
	mind.step(dt, a.pos, a.pace, -cam.global_basis.z if cam != null else a.fwd); _was = _now; _now = _stand()
	if away: _was = _now
	visible = mind.state >= Passer.PASS; velocity = mind.vel; t = mind.beat
	if visible: global_transform = _now; _swim(t)
	elif not away: global_position = Vector3(0, -900, 0)
	tick_ms += (Time.get_ticks_usec() - u) / 1000.0; ticks += 1
func _stand() -> Transform3D:
	var f: Vector3 = mind.fwd; var x := f.cross(Vector3.UP).normalized(); return Transform3D(Basis(x, x.cross(f), -f) * Basis(Vector3.BACK, mind.bank), mind.pos)

func observe_subject(_eye: Vector3, _fwd: Vector3) -> Dictionary:
	if mind.state < Passer.PASS: return {}
	return {"id": name, "species": species, "name": label, "pos": mind.pos, "radius": LENGTH * 0.55, "calm": 1.0, "doing": Passer.DOING[mind.state]}
