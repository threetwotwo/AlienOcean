## Packs what tools/blockout/place_light.py worked out for the game (adapters/godot/place_light.gd). Run: godot --headless --path . --script res://tools/blockout/place_light_out.gd -- <work folder> <light.res>
extends SceneTree
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(u[0].path_join("vol.json"))); var r := Resource.new()
	for k: String in d: r.set_meta(k, d[k])
	r.set_meta("n", [int(d.n[0]), int(d.n[1]), int(d.n[2])]); r.set_meta("facings", FileAccess.get_file_as_bytes(u[0].path_join("vol.f16"))); r.set_meta("glow", FileAccess.get_file_as_bytes(u[0].path_join("glow.f16")))
	print("PLACE LIGHT ", error_string(ResourceSaver.save(r, u[1], ResourceSaver.FLAG_COMPRESS)), " ", FileAccess.get_file_as_bytes(u[1]).size() / 1000, " kB"); quit()
