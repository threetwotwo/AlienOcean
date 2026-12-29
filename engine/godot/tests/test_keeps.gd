## Keeps test 0.1.0 (29 Dec 2026): every play starts fresh while the game is being tested, and the switch brings the saving back. Run: godot --headless --path . --script res://tests/test_keeps.gd
extends SceneTree
const Keeps := preload("res://blockout/keeps.gd")
func _initialize() -> void:
	var bad := 0; OS.unset_environment("AO_KEEP"); var off := Keeps.path("a.json"); OS.set_environment("AO_KEEP", "1"); var back := Keeps.path("a.json"); var none := Keeps.path("")
	var ok := off == "" and back == "user://a.json" and none == ""; bad += int(not ok); print("PASS" if ok else "FAIL", " K1  off: '", off, "', switched on: '", back, "'")
	var own := []
	for f in DirAccess.get_files_at("res://blockout"):
		if not f.ends_with(".gd") or f == "keeps.gd": continue
		for l in FileAccess.get_file_as_string("res://blockout/" + f).split("\n"): if "\"user://" in l and not l.strip_edges().begins_with("#"): own.append(f)
	bad += int(not own.is_empty()); print("PASS" if own.is_empty() else "FAIL", " K2  no place keeps anything past the switch ", own); quit(bad)
