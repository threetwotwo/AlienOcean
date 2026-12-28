## Screen AO gate 0.2.1 (ao thread, 28 Nov 2026). CORTAO is the default AO (Gary, 28 Nov), so Godot's SSAO is off and only
## materials that apply AO = min(AO, screen_ao(SCREEN_UV)) (look/screen_ao.gdshaderinc) get ambient occlusion. A lit shader
## without it silently gets none. Checks:
##   G1 every lit spatial shader (.gdshader, not unshaded) in the game folders calls screen_ao(, except blended surfaces that
##      write no depth (render_mode blend_* + depth_draw_never: the screen AO there is the occlusion of what is behind them). A
##      material that works out its own shade says so with own_shade(<what it worked out>): grass counts the leaves over each point,
##      and the screen AO on top counted them twice (seagrass thread, 23 Dec). A fixed number in it is no answer, and what stands in
##      a comment does not count, for either. Shaders that share one skin (look/giant_coral.gdshaderinc) are read with the included file that
##      holds their fragment(); every other include stays out, or the mere definition of screen_ao( would pass for a call (28 Dec).
##   G2 no game script builds a StandardMaterial3D / ORMMaterial3D unless it is unshaded (those can't read the screen AO)
## Game folders: adapters, blockout, fish, look, world_dress, scenes, core (tools/ and tests/ set up their own environments).
## Planted faults: --fault noinc adds a lit shader without screen_ao to the scan, which must fail G1; --fault nodepth the same with
## depth_draw_never but no blend (the glass exemption must not cover it); --fault fixed one with own_shade(1.0); --fault comment one
## that calls neither but has both in a comment; --fault shared one whose fragment() lies in an included file and calls neither, beside the include that defines both.
## Run: godot --headless --path . --script res://tests/test_screen_ao_gate.gd [-- --fault noinc]     exit 0 = all green
extends SceneTree

const DIRS := ["res://adapters", "res://blockout", "res://fish", "res://look", "res://world_dress", "res://scenes", "res://core"]
const OWN_ENV := ["res://scenes/probe_shot.gd"]   # standalone probe scene with its own default environment, not the game's
const PLANTED := "shader_type spatial;\nrender_mode cull_back;\nvoid fragment() { ALBEDO = vec3(0.5); }\n"
const PLANTED_NODEPTH := "shader_type spatial;\nrender_mode cull_back, depth_draw_never;\nvoid fragment() { ALBEDO = vec3(0.5); }\n"   # depth_draw_never without a blend mode: still needs screen AO
const PLANTED_FIXED := "shader_type spatial;\nvoid fragment() { ALBEDO = vec3(0.5); AO = own_shade( 1.0 ); }\n"
const PLANTED_COMMENT := "shader_type spatial;\n// AO = min(AO, screen_ao(SCREEN_UV));\n/* own_shade(open) */\nvoid fragment() { ALBEDO = vec3(0.5); AO = 0.7; }\n"

const PLANTED_SHARED := "shader_type spatial;\n#include \"res://planted_skin.gdshaderinc\"\n"
const PLANTED_SKIN := "#include \"res://look/screen_ao.gdshaderinc\"\nvoid fragment() { ALBEDO = vec3(0.5); }\n"      # the file it includes

func _walk(dir: String, ext: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null: return
	for f in d.get_files():
		if f.get_extension() == ext: out.append(dir.path_join(f))
	for sub in d.get_directories():
		_walk(dir.path_join(sub), ext, out)

static func _bare(src: String) -> String:      # without its comments
	var rc := RegEx.new(); rc.compile("(?s)/\\*.*?\\*/|//[^\\n]*"); return rc.sub(src, "", true)

## The code that paints: the shader's own, and that of an included file where its fragment() lies.
static func _painting(src: String, seen := {}) -> String:
	var out := _bare(src); var ri := RegEx.new(); ri.compile("(?m)^[ \\t]*#include[ \\t]+\"([^\"]+)\"")
	for m in ri.search_all(src):
		var f := m.get_string(1)
		if seen.has(f): continue
		seen[f] = true; var inc := PLANTED_SKIN if f == "res://planted_skin.gdshaderinc" else FileAccess.get_file_as_string(f)
		var more := _painting(inc, seen)
		if more.contains("void fragment("): out += "\n" + more
	return out

static func lit_without_ao(src: String) -> bool:
	if not src.contains("shader_type spatial"): return false
	var rm := RegEx.new(); rm.compile("render_mode[^;]*unshaded")
	if rm.search(src) != null: return false
	# (look thread 18 Dec, nightly red on the aquarium glass): screen AO is computed from the opaque depth buffer, so at a blended
	# surface that writes no depth (glass_pane, tube_glass: reflection-only skins) it is the occlusion of what lies BEHIND it.
	# Such a surface can't take it; the gate covers lit surfaces that are in the depth buffer.
	var rt := RegEx.new(); rt.compile("render_mode[^;]*depth_draw_never")
	var rb := RegEx.new(); rb.compile("render_mode[^;]*blend_")
	if rt.search(src) != null and rb.search(src) != null: return false
	var code := _painting(src)
	var ro := RegEx.new(); ro.compile("own_shade\\(\\s*[^\\s\\d.)]")      # own_shade( with something worked out in it
	return not code.contains("screen_ao(") and ro.search(code) == null

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var fault := a[a.find("--fault") + 1] if "--fault" in a else ""
	var shaders: Array = []
	var scripts: Array = []
	for d in DIRS:
		_walk(d, "gdshader", shaders)
		_walk(d, "gd", scripts)
	var bad_sh: Array = []
	for p in shaders:
		if lit_without_ao(FileAccess.get_file_as_string(p)): bad_sh.append(p)
	if fault == "noinc" and lit_without_ao(PLANTED): bad_sh.append("<planted>")
	if fault == "nodepth" and lit_without_ao(PLANTED_NODEPTH): bad_sh.append("<planted nodepth>")
	if fault == "fixed" and lit_without_ao(PLANTED_FIXED): bad_sh.append("<planted fixed>")
	if fault == "comment" and lit_without_ao(PLANTED_COMMENT): bad_sh.append("<planted comment>")
	if fault == "shared" and lit_without_ao(PLANTED_SHARED): bad_sh.append("<planted shared>")
	var bad_gd: Array = []
	var re := RegEx.new(); re.compile("(StandardMaterial3D|ORMMaterial3D)\\.new\\(\\)")
	for p in scripts:
		if p in OWN_ENV: continue
		var lines := FileAccess.get_file_as_string(p).split("\n")
		for i in lines.size():
			if re.search(lines[i]) == null: continue
			var near := "\n".join(lines.slice(i, mini(i + 4, lines.size())))
			if not near.contains("SHADING_MODE_UNSHADED"): bad_gd.append("%s:%d" % [p, i + 1])
	print("%s G1 lit shaders call screen_ao or own_shade (%d scanned)%s" % ["PASS" if bad_sh.is_empty() else "FAIL", shaders.size(), "" if bad_sh.is_empty() else ": " + ", ".join(bad_sh)])
	print("%s G2 no lit StandardMaterial3D in game scripts%s" % ["PASS" if bad_gd.is_empty() else "FAIL", "" if bad_gd.is_empty() else ": " + ", ".join(bad_gd)])
	var ok := bad_sh.is_empty() and bad_gd.is_empty()
	print("SCREEN_AO_GATE ", "ALL GREEN" if ok else "FAILURES", " fault=", fault)
	quit(0 if ok else 1)
