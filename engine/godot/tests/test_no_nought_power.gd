## Nought to the power nought is no number on the Mac's chip, and one here in the cloud: no picture from here shows it (1 Jan 2027: a mint coral with corners of no red burned white in Gary's night garden). So the source is read:
##   NP1 in the corals' and stones' programs no power with a number that can be set has a base that may be nought
##   NP2 a coral's paint is lifted off nought before anything is made of it, in the near program and in the far one
##   godot --headless --path . --script res://tests/test_no_nought_power.gd [-- --fault]      --fault: one guard taken out: both must fail
extends SceneTree
func _init() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args(); var bare := RegEx.create_from_string("pow\\((max\\([^;]*?vec3\\(0\\.0\\)\\)|clamp\\([^,;]+, 0\\.0, 1\\.0\\)|abs\\([^()]*\\)|COLOR\\.rgb), (vec3\\()?[a-z_]+"); var found := []; var files := ["seabed_surface.gdshader", "rock_surface.gdshader", "plankton_water.glsl"]
	for f in DirAccess.get_files_at("res://look/"): if f.begins_with("coral_") and f.get_extension() in ["gdshaderinc", "gdshader"]: files.append(f)
	var n := 0
	for f: String in files:
		var s := FileAccess.get_file_as_string("res://look/" + f); if fault: s = s.replace("vec3(1e-4)", "vec3(0.0)").replace("vec3(PAINT_LEAST)", "vec3(0.0)")
		for l in s.split("\n"):
			n += 1; for m in bare.search_all(l.get_slice("//", 0)): found.append("%s: %s" % [f, m.get_string().left(70)])
		if f == "seabed_surface.gdshader": _say("NP2", s.count("own_p = max(COLOR.rgb, vec3(PAINT_LEAST))") == 2, "the paint is lifted off nought in %d of 2 programs" % s.count("own_p = max(COLOR.rgb, vec3(PAINT_LEAST))"))
	_say("NP1", found.is_empty(), "%d lines read; powers of what may be nought: %s" % [n, found]); quit(mini(bad, 1))
var bad := 0
func _say(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
