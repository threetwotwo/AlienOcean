## Blockout giant 0.1.0 (kelp thread, 2 Jan 2027): one large animal with its real skin (fish/giant_swimmer.gd) on a quiet round of its own through a place, always the same. A GameRoot plug, and a thing she can film.
## Record "giants": [{species, label, scale, at: [x, y, z] where its first straight begins, toward: compass degrees it swims there (0 = north), loop: {L, R, H, bank} the round (blockout_rider.gd), start_s: how far into it at the start}]
## (An animal that comes by chance and only when unseen: the passer of the ecosystem thread, PR 1117.)
extends "res://fish/giant_swimmer.gd"

var label := ""

func setup(rec: Dictionary, surface_y: float) -> void:
	species = rec.species; label = rec.get("label", species); scale_k = float(rec.get("scale", 1.0)); path_override = rec.get("loop", {}); t = float(rec.get("start_s", 0.0))
	origin = Vector3.ZERO; _seat = Transform3D(Basis(Vector3.UP, -deg_to_rad(float(rec.get("toward", 0.0)))), Vector3(float(rec.at[0]), float(rec.at[2]) + surface_y, -float(rec.at[1])))
var _seat := Transform3D.IDENTITY

func _ready() -> void:
	super._ready(); name = "Giant_" + species; top_level = true; set_physics_process(false); add_to_group("observe_subjects"); _apply()
func _apply() -> void:
	var f := frame_at(t); global_transform = _seat * f.xform; velocity = _seat.basis * f.velocity; _swim(t)
func plug_tick(dt: float, _services) -> void:
	if not paused: t += dt
	_apply()
func observe_subject(_eye: Vector3, _fwd: Vector3) -> Dictionary:
	return {"id": name, "species": species, "name": label, "pos": global_position, "radius": LENGTH * 0.55, "calm": 1.0, "doing": "on its round"}
