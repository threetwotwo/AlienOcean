## v8 default 0.1.0 (key frame lead, 18 Dec 2026): the game lagoon is lagoon_v8 + its grown reef by default (blind pair gv8: beat
## lagoon_keyframe on all 5 views, both runs). Checks, no renderer:
##   D1 TestLevel.DEFAULT_DRESS is lagoon_v8.json and the manifest loads; D2 the default reef folder holds ReefCell scenes;
##   D3 every resource those scenes reference exists (a reef drop is the whole pack: cells + lib meshes/ + reef.tres; 18 Dec the
##   cells came without the lib's meshes/ and the game drew no reef); D4 the lib's reef.tres exists.
## --fault plants a missing mesh reference (D3 must fail).
## Run: godot --headless --path . --script res://tests/test_v8_default.gd [-- --fault]
extends SceneTree

const TL := preload("res://adapters/godot/test_level/test_level.gd")
var fails := 0

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args()
	check("D1 default dress", TL.DEFAULT_DRESS == "res://world_dress/lagoon_v8.json" and FileAccess.file_exists(TL.DEFAULT_DRESS),
		TL.DEFAULT_DRESS)
	var scns := []
	if DirAccess.dir_exists_absolute(TL.DEFAULT_REEF_DIR):
		for f in DirAccess.get_files_at(TL.DEFAULT_REEF_DIR):
			if f.ends_with(".scn"): scns.append(TL.DEFAULT_REEF_DIR.path_join(f))
	check("D2 reef cells", scns.size() > 0, "%d .scn in %s (fetch_assets.py brings them)" % [scns.size(), TL.DEFAULT_REEF_DIR])
	var missing := []; var n := 0
	for s in scns:
		var deps := Array(ResourceLoader.get_dependencies(s))
		if fault and s == scns[0]: deps.append("uid://none::::" + TL.DEFAULT_REEF_LIB.path_join("meshes/planted_fault.res"))
		for d in deps:
			var p: String = d.get_slice("::", 2) if "::" in d else d
			n += 1
			if not ResourceLoader.exists(p) and not FileAccess.file_exists(p): missing.append(p)
	check("D3 cell references resolve", missing.is_empty(), "%d refs, missing %d %s" % [n, missing.size(), str(missing.slice(0, 3))])
	check("D4 lib material", FileAccess.file_exists(TL.DEFAULT_REEF_LIB.path_join("reef.tres")), TL.DEFAULT_REEF_LIB.path_join("reef.tres"))
	# D5: of the bare slice only the floor and the grass stay under the garden (its five test corals stood loose on open sand, 23 Dec)
	var clears: Array = JSON.parse_string(FileAccess.get_file_as_string(TL.DEFAULT_DRESS)).get("clears", []); var loose := []
	for f in DirAccess.get_files_at(TL.DEFAULT_PIECES):
		if f.ends_with(".glb") and not f.begins_with("LG_floor") and not f.begins_with("LG_seagrass") and not clears.any(func(q): return f.begins_with(q)): loose.append(f)
	check("D5 no loose corals of the bare slice", loose.is_empty(), str(loose))
	print("V8 DEFAULT ", "PASS" if fails == 0 else "FAIL (%d)" % fails)
	quit(1 if fails > 0 else 0)
