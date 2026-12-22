## World Maker stamp in the game (level design thread, 11 Dec 2026; tools/worldmaker, T6).
## WS1 the exported atoll (res://assets/world/island, written by `node tools/worldmaker/worldmaker.js build`) carries a stamp and loads;
## WS2 a copy with one byte of the height grid changed is refused (planted fault, always run);
## WS3 a descriptor without a stamp still loads (hand-made worlds).
## Run: godot --headless --path . --script res://tests/test_world_stamp.gd
extends SceneTree

func _copy(src: String, dst: String, poke: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	for f in ["island.json", "island_1m_cm.i16", "flank_8m_dm.i16", "substrate_1m.rgba"]:
		var b := FileAccess.get_file_as_bytes(src.path_join(f))
		if f == poke: b[1000] = (b[1000] + 1) % 256
		var w := FileAccess.open(dst.path_join(f), FileAccess.WRITE); w.store_buffer(b); w.close()

func _init() -> void:
	var fails := []
	var src := "res://assets/world/island"
	var w := WorldHeight.new()
	var ok := w.load_dir(src)
	var has := not w.stamp.is_empty()
	print("WS1 stamped atoll loads: %s (stamp %s, world %s)" % [ok, has, w.stamp.get("world", "-")])
	if not (ok and has): fails.append("WS1")
	var tmp := OS.get_user_data_dir().path_join("ws_stale")
	_copy(src, tmp, "island_1m_cm.i16")
	var w2 := WorldHeight.new()
	var ok2 := w2.load_dir(tmp)
	print("WS2 one changed byte refused: %s" % [not ok2])
	if ok2: fails.append("WS2")
	var tmp3 := OS.get_user_data_dir().path_join("ws_plain")
	_copy(src, tmp3, "")
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(tmp3.path_join("island.json")))
	meta.erase("worldmaker")
	var f := FileAccess.open(tmp3.path_join("island.json"), FileAccess.WRITE); f.store_string(JSON.stringify(meta)); f.close()
	var w3 := WorldHeight.new()
	var ok3 := w3.load_dir(tmp3)
	print("WS3 unstamped world loads: %s" % ok3)
	if not ok3: fails.append("WS3")
	print("RESULT %s" % ("PASS" if fails.is_empty() else "FAIL " + ", ".join(fails)))
	quit(0 if fails.is_empty() else 1)
