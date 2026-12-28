## Sand that answers, in the game 0.1.0 (28 Dec 2026, sand thread). A GameRoot plug, there only with AO_SAND_MARKS=1: gives the sand of the place that stands to the marks (adapters/godot/sand_marks.gd) as soon as it
## is laid (every GroundSplit's pieces: lagoon, garden, grey places), and tells them who touches it: her, and the crabs and shrimps near the eye.
class_name SandPlug
extends Node

const LIFE_M := 6.0          # m from the eye: nobody sees a crab's pits farther off
var marks := SandMarks.new(); var touch: SandTouch = null; var us := 0.0
var _splits: Array[GroundSplit] = []; var _legs: Array[ShellAnimal] = []; var _had := {}; var _look_in := 0

func _init() -> void: name = "SandPlug"
func _ready() -> void:
	add_child(marks); get_tree().node_added.connect(_came)      # (a place that is loaded later comes the same way)
	for n in get_tree().root.find_children("*", "Node", true, false): _came(n)

func _came(n: Node) -> void:
	if n is GroundSplit: _splits.append(n); _look_in = 0
	elif n is ShellAnimal: _legs.append(n)

func plug_tick(dt: float, s) -> void:
	var t0 := Time.get_ticks_usec(); _look_in -= 1
	if _look_in < 0: _look_in = 30; _join()
	if touch == null: touch = SandTouch.new(marks, get_parent().get("bubbles"))
	if not marks.grounds.is_empty():
		var girl = get_parent().get("girl"); var cam := get_viewport().get_camera_3d()
		if girl is ActorRig: touch.girl(girl, dt, s.clock.t)
		for a in _legs: if a.is_visible_in_tree() and cam != null and a.global_position.distance_squared_to(cam.global_position) < LIFE_M * LIFE_M: touch.animal(a, dt, s.clock.t)
	marks.tick(dt); us = Time.get_ticks_usec() - t0

func _join() -> void:
	_splits.assign(_splits.filter(func(g): return is_instance_valid(g) and g.is_inside_tree())); _legs.assign(_legs.filter(func(a): return is_instance_valid(a) and a.is_inside_tree()))
	for g in _splits:
		if _had.get(g.get_instance_id(), 0) == g.pieces.size(): continue
		var first := marks.grounds.is_empty(); _had[g.get_instance_id()] = g.pieces.size()
		for p in g.pieces: if is_instance_valid(p[0]): marks.join(p[0], p[3])
		print("SAND MARKS on %d pieces of sand" % marks.grounds.size())
		if first and not marks.grounds.is_empty(): marks.prepare((g.pieces[0][2] as AABB).get_center(), FirstPicture.rest.bind(get_tree()))
