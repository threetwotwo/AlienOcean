## A place's drawing programs are built once: it draws while it loads (FirstPicture), so the level's own settings must be in the programs before its first thing is there (WorldRoot.take_level).
##   PN1 from the moment the calm garden's place begins to load until she can play, the numbers in the programs stay as they are
## Without it (27 Dec) the garden's programs were built with the lagoon's numbers and again with its own: 3,972 parts instead of 2,028, 7 GB more in the cloud.
## --fault sets one of the level's numbers late: must fail
##   godot --headless --path . --script res://tests/test_place_numbers.gd      (about a minute)
extends SceneTree
const PLACE := preload("res://adapters/godot/scene_place.gd")
var early := {}; var n := -1

func _initialize() -> void:
	ShaderNumbers.ON = true; var m := KitPlay.new(); m.g = KitPlay.make_game("res://sandboxes/calm_garden/profile.json")
	node_added.connect(func(q: Node) -> void:
		if q.get_script() == PLACE and early.is_empty(): early = _numbers())
	m.ready.connect(func() -> void: n = 0; if "--fault" in OS.get_cmdline_user_args(): ShaderNumbers.put("water_sand_pale", 0.123))
	root.add_child(m)

func _process(_d: float) -> bool:
	if n < 0: return false
	n += 1
	if n < 5: return false
	var now := _numbers(); var other := now.keys().filter(func(k: String) -> bool: return early.get(k) != now[k]); var ok := early.size() > 30 and early.size() == now.size() and other.is_empty()
	print("PASS " if ok else "FAIL ", "PN1 %d numbers, changed after the place began to load: %s" % [now.size(), other]); quit(0 if ok else 1); return true

func _numbers() -> Dictionary:
	var out := {}
	for hit in RegEx.create_from_string("(?m)^const \\w+ (\\w+) = (.*);").search_all((load(ShaderNumbers.FILE) as ShaderInclude).code + (load(ShaderNumbers.UNDER) as ShaderInclude).code): out[hit.get_string(1)] = hit.get_string(2)
	return out
