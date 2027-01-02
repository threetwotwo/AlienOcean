## Shader slots 0.1.0 (speed thread, 27 Dec 2026): a shader may hand over 31 values from corner to pixel on an Apple chip and 32 on the cloud's renderer, 16 of them Godot's own. The corals' shader had filled the 32nd:
## every cloud test was green, and on the Mac the garden crashed within a minute.
##   VS1 every lit shader of the game still compiles here with ONE varying more, which is the Mac's own limit. Godot counts them itself, so an include or a condition is counted right.
##   VS2 the check can see: a plain shader filled to the last slot is refused with one more, one with a slot free is not.
## Needs a renderer (lavapipe will do), half a minute. Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_shader_slots.gd
extends SceneTree

class Ear extends Logger:      # Godot says it in its log alone
	var full := 0
	var other := ""
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _e: bool, kind: int, _b: Array[ScriptBacktrace]) -> void:
		var t := code + " " + why
		if "Too many varyings" in t: full += 1
		elif kind == Logger.ERROR_TYPE_SHADER and other == "": other = t

var ear := Ear.new(); var box := MeshInstance3D.new(); var kept := []; var fails := 0

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void: _run.call_deferred()

func _list(d: String, to: Array) -> void:
	for f in DirAccess.get_files_at(d): if f.ends_with(".gdshader"): to.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d): if not s.begins_with(".") and s != "assets": _list(d.path_join(s), to)

func _opened(name: String) -> RegEx: return RegEx.create_from_string("void\\s+%s\\s*\\(\\s*\\)\\s*\\{" % name)

## The shader with one varying more, or "" when it draws no pixels of its own (a shadow's)
func _one_more(code: String) -> String:
	var v := _opened("vertex"); var f := _opened("fragment"); const NEW := "varying float slot_spare;\n"
	if not f.search(code): return ""
	var x := v.sub(code, NEW + "void vertex() { slot_spare = 1.0;") if v.search(code) else code
	return f.sub(x, ("" if v.search(code) else NEW + "void vertex() { slot_spare = 1.0; }\n") + "void fragment() { if (slot_spare < 0.0) { discard; }")

func _full(code: String) -> bool:
	var was := ear.full; ear.other = ""; var s := Shader.new(); s.code = code; var m := ShaderMaterial.new(); m.shader = s; box.material_override = m; kept.append(m); return ear.full > was

func _made(n: int) -> String:
	var d := ""; var w := ""; var r := ""
	for i in n: d += "varying float a%d;\n" % i; w += "a%d = 1.0; " % i; r += "ALBEDO.r += a%d; " % i
	return "shader_type spatial;\n%svoid vertex() { %s }\nvoid fragment() { %s }\n" % [d, w, r]

const MADE := {"res://look/girl_hair.gdshader": ["#define WET\n"], "res://look/girl_light.gdshader": ["#define WET\n"], "res://look/painted_shell.gdshader": ["#define WET\n"], "res://look/ship_ball.gdshader": ["#define WET\n"], "res://look/ship_ball_within.gdshader": ["#define WET\n"], "res://look/soft_life.gdshader": ["#define CROWN\n", "#define CROWN\n#define SITS\n", "#define SITS\n", "#define CROWN\n#define CARPET\n", "#define CROWN\n#define CARPET\n#define SITS\n"], "res://look/seabed_surface.gdshader": ["#define CORAL_FAR\n", "#define CORAL_KNOBS\n", "#define CORAL_KNOBS\n#define CORAL_FAR\n"], "res://look/underwater_view.gdshader": ["#define HAZE_BELOW\n#define HAZE_SHALLOW\n#define PLACE_OPEN\n#define HAZE_BALL\n"], "res://look/ground_surface.gdshader": ["#define WS_SAND_ONLY\n#define WS_IN_BAKE\n"], "res://look/rock_surface.gdshader": ["#define CRUST\n", "#define WIDE_HOLES\n", "#define MOSS\n", "#define WET\n", "#define CRUST\n#define WET\n", "#define MOSS\n#define WET\n"]}
func _run() -> void:
	OS.add_logger(ear); box.mesh = BoxMesh.new(); root.add_child(box); var all := []; _list("res://", all); var n := 0; var over := []; var broken := []
	var texts := []      # and what the game makes of them by a define
	for p: String in all:
		for d in [""] + MADE.get(p, []): texts.append([p.get_file() + (" with " + d.strip_edges().replace("#define ", "").replace("\n", " ") if d != "" else ""), (load(p) as Shader).code.replace("shader_type spatial;\n", "shader_type spatial;\n" + d) if d != "" else (load(p) as Shader).code])
	const Fish := preload("res://fish/creature_school_mesh.gd")      # a close fish's clear fins: the same skin in two passes
	texts.append(["creature_school.gdshader with FIN_THROUGH FIN_DIM", Fish._shader_with("FIN_THROUGH\n#define FIN_DIM", "render_mode cull_disabled, unshaded, fog_disabled, blend_mul, depth_draw_always;").code])
	texts.append(["creature_school.gdshader with FIN_THROUGH", Fish._shader_with("FIN_THROUGH", "render_mode cull_disabled, blend_premul_alpha, depth_draw_never;").code])
	for t in texts:
		var p: String = t[0]; var code: String = t[1]
		for q in RegEx.create_from_string("#include \"(res://[^\"]+)\"").search_all(code): var part := FileAccess.get_file_as_string(q.get_string(1)); if _opened("vertex").search(part): code = code.replace(q.get_string(), part)      # (two shaders may share where their points lie)
		if not RegEx.create_from_string("shader_type\\s+spatial").search(code): continue
		var x := _one_more(code); if x == "": continue
		n += 1
		if _full(x): over.append(p)
		elif ear.other != "": broken.append("%s: %s" % [p, ear.other.left(80)])
	check("VS1 every shader fits the Mac's 31 slots", n > 40 and over.is_empty() and broken.is_empty(), "%d shaders, too full: %s, not tried: %s" % [n, over, broken])
	var most := 0
	while most < 40 and not _full(_made(most + 1)): most += 1
	check("VS2 the check sees a full shader and no other", most > 8 and most < 40 and _full(_one_more(_made(most))) and not _full(_one_more(_made(most - 1))), "%d of its own fill this one here" % most)
	OS.remove_logger(ear); print("SHADER SLOTS %s in %d s" % ["GREEN" if fails == 0 else "RED", Time.get_ticks_msec() / 1000]); quit(1 if fails else 0)
