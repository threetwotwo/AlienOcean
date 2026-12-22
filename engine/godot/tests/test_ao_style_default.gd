extends SceneTree
## Style A is the game default (Gary 18 Dec 17:08Z): unset AO_STYLE = "nemo"; AO_STYLE=off|none|legacy|today = the pre-flip look ("");
## a named candidate passes through. --fault plants the old default (unset = "") and must fail.
## Nobody else reads the variable: AoStyle is the only reader in the game's code (the fish read it themselves and drew the old brown trevally
## by default for four days, 18-22 Dec). --fault2 plants a second reader and must fail.
const CreatureMesh := preload("res://fish/creature_school_mesh.gd")

static func _readers(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and not f in ["ao_style.gd", "test_ao_style_default.gd"] and FileAccess.get_file_as_string(dir.path_join(f)).contains("get_environment(\"AO_STYLE\")"): out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and d != "assets": _readers(dir.path_join(d), out)

func _init() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args()
	var ok := true
	var cases := {"": "nemo", "nemo": "nemo", "Nemo ": "nemo", "off": "", "none": "", "legacy": "", "today": "", "abzu": "abzu"}
	for v in cases:
		OS.set_environment("AO_STYLE", v)
		var got := AoStyle.current()
		if fault and v == "": got = ""
		if got != cases[v]: ok = false; print("FAIL AO_STYLE='%s' -> '%s' (want '%s')" % [v, got, cases[v]])
		var fish: String = CreatureMesh.style()          # every reader takes the switch from AoStyle (the fish read it themselves until 22 Dec)
		if fish != got: ok = false; print("FAIL AO_STYLE='%s': the fish draw '%s', the game '%s'" % [v, fish, got])
	OS.unset_environment("AO_STYLE")
	var second := []; _readers("res://", second)
	if "--fault2" in OS.get_cmdline_user_args(): second.append("planted.gd")
	for f in second: ok = false; print("FAIL %s reads AO_STYLE itself: use AoStyle.current()" % f)
	print("AO STYLE DEFAULT %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
