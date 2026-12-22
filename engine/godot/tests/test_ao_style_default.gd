extends SceneTree
## Style A is the game default (Gary 18 Dec 17:08Z): unset AO_STYLE = "nemo"; AO_STYLE=off|none|legacy|today = the pre-flip look ("");
## a named candidate passes through. --fault plants the old default (unset = "") and must fail.
const CreatureMesh := preload("res://fish/creature_school_mesh.gd")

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
	print("AO STYLE DEFAULT %s" % ("PASS" if ok else "FAIL"))
	quit(0 if ok else 1)
