## Program fit (look/program_fit.gd): a fish's material gets a program without what this fish has not got, and nothing else about it changes.
##   PF1 every switch the shader names is a uniform of it       PF2 switches at 0 or 1 are written in, one at 0.4 stays, all other values are as they were
##   PF3 two materials with the same answers share one program  PF4 a switch turned on afterwards with set_value comes back into the program
##   PF5 in a school every surface drawn has its fitted program, and none has lost its colour map
##   PF6 the corals' shader as well, and a fan's copy of a fitted coral gets the fan's skin back
##   PF7 none of these programs is refused by the compiler (2 Jan 2027: a second include of creature_light in a shared text was, in every fitted fish, while all the above passed)
## --fault switch: PF2's 0.4 is written in too (must fail)
##   godot --headless --path . -s res://tests/test_program_fit.gd
extends SceneTree
class Ear extends Logger:      # Godot says it in its log alone
	var refused := 0; var first := ""
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _e: bool, kind: int, _b: Array[ScriptBacktrace]) -> void:
		if kind == Logger.ERROR_TYPE_SHADER: refused += 1; first = first if first != "" else code + " " + why
var bad := 0; var ear := Ear.new()
func _ok(id: String, yes: bool, what: String) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

func _init() -> void: _go.call_deferred()
func _go() -> void:
	OS.add_logger(ear); WorldRoot.declare_globals()
	var sh: Shader = load("res://fish/creature_school.gdshader"); var said := PackedStringArray()
	for m in RegEx.create_from_string("(?m)^//! fit:(.*)$").search_all(sh.code): said.append_array(m.get_string(1).split(" ", false))
	var names: Dictionary = ProgramFit._text(sh).names; var missing := Array(said).filter(func(n): return not names.has(n))
	_ok("PF1", said.size() > 40 and missing.is_empty(), "%d switches, not uniforms of the shader: %s" % [said.size(), missing])
	var make := func() -> ShaderMaterial:
		var m := ShaderMaterial.new(); m.shader = sh
		for kv in [["albedo", Color(.2, .3, .4)], ["silver", 1.0], ["mucus", 1.0 if "--fault" in OS.get_cmdline_user_args() else 0.4], ["tex_bias", 0.7], ["eye_dome", Vector3(0.0, 0.3, 0.1)]]: m.set_shader_parameter(kv[0], kv[1])
		ProgramFit.fit(m); return m
	var a: ShaderMaterial = make.call(); var c := a.shader.code
	_ok("PF2", a.shader != sh and "const float silver = float(1.0)" in c and "const float fin_see = float(0.0)" in c and "const vec3 organ_glow" in c and "\nuniform float mucus" in c and "\nuniform vec3 eye_dome" in c
		and a.get_shader_parameter("tex_bias") == 0.7 and a.get_shader_parameter("albedo") == Color(.2, .3, .4) and a.get_shader_parameter("mucus") == 0.4, "%d of %d switches written in" % [RegEx.create_from_string("(?m)^const \\w+ \\w+ = \\w+\\([01](\\.0)?\\);").search_all(c).size(), names.size()])
	var b: ShaderMaterial = make.call(); _ok("PF3", b.shader == a.shader and b != a, "the same program for the same answers")
	ProgramFit.set_value(b, "fin_see", 0.5); ProgramFit.set_value(b, "mucus", 0.0)
	_ok("PF4", b.shader != a.shader and "\nuniform float fin_see" in b.shader.code and "const float mucus" in b.shader.code and b.get_shader_parameter("fin_see") == 0.5 and b.get_shader_parameter("tex_bias") == 0.7, "a switch turned on later is back in the program")
	var school = load("res://adapters/godot/school_node.gd").new(); var plain := 0; var all := 0; var bare := 0; var kinds := {}
	school.set("asset", load("res://fish/creature_school_mesh.gd").load_species("caranx_melampygus_nemo")); root.add_child(school); await process_frame
	for g in school.get_children():
		if not g is MultiMeshInstance3D or g.multimesh.mesh == null: continue
		for k in g.multimesh.mesh.get_surface_count():
			var m := g.multimesh.mesh.surface_get_material(k) as ShaderMaterial; if m == null: continue
			all += 1; plain += int(not m.has_meta("fit_from")); bare += int(m.get_shader_parameter("albedo_tex") == null); kinds[m.shader] = 1
	_ok("PF5", all > 8 and plain == 0 and bare == 0, "%d surfaces of a school, %d programs, %d not fitted, %d without a colour map" % [all, kinds.size(), plain, bare])
	var sea: Shader = load("res://look/seabed_surface.gdshader"); var coral := ShaderMaterial.new(); coral.shader = sea; coral.set_shader_parameter("skirt_k", 0.55); ProgramFit.fit(coral)
	var fan := coral.duplicate() as ShaderMaterial; ProgramFit.set_value(fan, "sheet_k", 1.0); var had: Dictionary = ProgramFit._text(sea).names
	_ok("PF6", had.size() == 14 and "const float hide_k = float(0.0)" in coral.shader.code and "const float velvet_k = float(0.0)" in coral.shader.code and "const float own_k = float(0.0)" in coral.shader.code and "const float life_k = float(0.0)" in coral.shader.code and "const float sheet_k = float(0.0)" in coral.shader.code and "\nuniform float skirt_k" in coral.shader.code and "const float sheet_k = float(1.0)" in fan.shader.code and coral.shader != fan.shader and fan.get_shader_parameter("skirt_k") == 0.55
		and String(coral.shader.get_meta("made_from")).ends_with("seabed_surface.gdshader"), "a coral's program has no sea fan's skin, its copy for a fan has it")
	_ok("PF7", ear.refused == 0, "%d programs refused by the compiler %s" % [ear.refused, ear.first])
	print("PROGRAM_FIT %s" % ("OK" if bad == 0 else "FAIL")); quit(mini(bad, 1))
