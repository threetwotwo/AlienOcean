## Blockout young tree 0.1.0 (ecosystem thread, 23 Dec 2026): keeps core/m37_days/young.gd between visits and shows it: the sapling of the forest (adapters/godot/coral_forest.gd), as tall as it is by now.
## A GameRoot plug, and a thing she can film. Every level with a forest that has a "sapling" gets one; the night of the eggs (blockout_bloom.gd) tells it what she sees.
## Only with keeping switched on (keeps.gd; off while the game is tested): kept in user:// under the record's "family" (coral_family.json). Tests and films keep nothing unless they say so: --family <file>.
extends Node3D

const Young := preload("res://core/m37_days/young.gd")
var young = Young.new()
var forest: CoralForest; var eggs = null; var keep := ""; var foot := Vector3.ZERO; var _saved := 0.0

func setup(rec: Dictionary, forest_: CoralForest, surface_y: float) -> void:
	forest = forest_; var q: Array = rec.forest.sapling[1]; foot = Vector3(float(q[0]), float(q[2]) + surface_y, -float(q[1])); var a := OS.get_cmdline_user_args()
	keep = preload("res://blockout/keeps.gd").path(String(rec.get("family", "coral_family.json")))
	if a.has("--family"): keep = a[a.find("--family") + 1]
	elif DisplayServer.get_name() == "headless" or not a.is_empty(): keep = ""
	if keep != "" and FileAccess.file_exists(keep):
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(keep)) == OK: young.load_from(j.data)
	young.arrive(); forest.sapling(young.tall())

## The small fish that live in it by day, as a colony of the level's record.
func colony(rec: Dictionary) -> Array:
	var h := fposmod(float(rec.get("hour", 11.0)), 24.0); var n: int = young.tenants(); var t: float = young.tall(); var q: Array = rec.forest.sapling[1]; var at := []
	if n == 0 or h < 6.5 or h > 17.5: return []
	for i in n: at.append([float(q[0]) + 0.22 * t * cos(i * 2.4), float(q[1]) + 0.22 * t * sin(i * 2.4), t * (1.05 + 0.12 * i)])
	return [{"kind": "fish", "species": "humbug", "label": "Humbug damselfish", "doing": "living in the young tree", "size": 0.3, "flow_deg": 90, "seed": 77, "params": {"fid_m": 0.9, "still_k": 0.4}, "coral": [q[0], q[1], 0.0, t], "at": at}]

func _ready() -> void: name = "YoungTree"; add_to_group("observe_subjects")
func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); var near := INF
	if eggs != null and a != null:
		for q in eggs.trees: if q.state == 2 and not q.milk: near = minf(near, q.foot.distance_to(a.pos))
	young.step(dt, near); _saved += dt
	if _saved > 20.0: _saved = 0.0; save()
func save() -> void:
	if keep == "": return
	var f := FileAccess.open(keep, FileAccess.WRITE)
	if f != null: f.store_string(JSON.stringify(young.save())); f.close()
func _exit_tree() -> void: save()

func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	var t: float = young.tall(); var m := foot + Vector3.UP * t * 0.6
	if t <= 0.0 or m.distance_to(eye) > 2.5 + 5.0 * t: return {}
	return {"id": "young_tree", "species": "coral_tree_young", "name": "Young coral tree", "pos": m, "radius": maxf(0.16, 0.5 * t), "calm": 1.0, "doing": "a hand high" if t < 0.3 else "growing" if t < 1.0 else "a tree now, with fish of its own"}
