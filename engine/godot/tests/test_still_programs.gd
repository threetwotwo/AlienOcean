## What stands still is drawn as standing still (28 Dec 2026, speed thread). Godot takes every material whose vertex() names TIME for a moving thing, whether that line ever runs or not: each corner is then worked out
## twice, now and a picture ago, in the depth pass and again in a colour pass of its own ("Render Motion Pass"). The corals and lagoon stones carried a sea fan's swaying, switched off, and cost that from 22 to 28 Dec.
##   ST1 the drawing programs with TIME in vertex() are the ones that are known to move (MOVES); a new one is named there with what it moves, or loses its TIME
##   ST2 look/seabed_surface.gdshader has none, the copy WaterSway.join makes of it for a sea fan has it, and keeps what was set on the material; ProgramFit after it or before it changes nothing in that
##   ST3 look/soft_life.gdshader: only the program of the kinds that pulse has it
##   godot --headless --path . --script res://tests/test_still_programs.gd [-- --fault]      --fault: every program asked as if SWAYS were written in: ST1 must fail
extends SceneTree

const MOVES := {"blockout_animal": "grey animals", "blockout_fall": "falling water", "suction": "a fish's gulp", "giant_polyps": "polyps", "plankton_skin": "points of glowing plankton that ride on a swimmer's skin", "marine_snow_quads": "drifting snow", "snow_far": "drifting snow", "lamp_specks": "specks in the light of the ship's lamps",
	"reef_cast": "a shadow alone: no colour pass draws it", "reef_cast_solid": "a shadow alone", "ribbon_grass": "seagrass", "ribbon_shade": "its shadow", "seagrass": "seagrass"}
var bad := 0
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)

func _initialize() -> void: _go.call_deferred()

static func whole(code: String) -> String:      # with its includes, without its comments
	var out := PackedStringArray()
	for l in code.split("\n"):
		var m := RegEx.create_from_string("^\\s*#include \"(.*)\"").search(l); var inc := load(m.get_string(1)) as ShaderInclude if m else null
		if inc: out.append(whole(inc.code))
		else: var c := l.find("//"); out.append(l if c < 0 else l.substr(0, c))
	return "\n".join(out)

static func _chosen(t: String, names: Array) -> String:      # what is left of #ifdef, #ifndef, #else for this program (an #if with a sum in it stays whole)
	var had := {}; var open := []; var out := PackedStringArray()      # open: for each #if we stand in, whether its lines count
	for n in names: had[n] = true
	for l in t.split("\n"):
		var w := l.strip_edges().split(" ", false); var k := w[0] if not w.is_empty() else ""
		if k == "#ifdef": open.append(had.has(w[1]))
		elif k == "#ifndef": open.append(not had.has(w[1]))
		elif k == "#if": open.append(null)
		elif k in ["#else", "#elif"]: open[-1] = null if open[-1] == null else not open[-1]
		elif k == "#endif": open.pop_back()
		elif not false in open:
			if k == "#define": had[w[1].get_slice("(", 0)] = true
			out.append(l)
	return "\n".join(out)

static func names_time(code: String, sways := false) -> bool:
	var t := whole(code)
	t = _chosen(t, ["SWAYS"] if sways else [])
	var v := RegEx.create_from_string("void\\s+vertex\\s*\\(\\s*\\)\\s*\\{").search(t)
	if v == null or not "shader_type spatial" in t: return false
	var i := v.get_end(); var d := 1
	while d > 0 and i < t.length(): d += int(t[i] == "{") - int(t[i] == "}"); i += 1
	return RegEx.create_from_string("\\bTIME\\b").search(t.substr(v.get_end(), i - v.get_end())) != null

func _files(dir: String, out: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir): if f.ends_with(".gdshader"): out.append(dir.path_join(f))
	for q in DirAccess.get_directories_at(dir): if not q.begins_with("."): _files(dir.path_join(q), out)

func _go() -> void:
	var files := PackedStringArray(); _files("res://", files); var new := []; var gone := MOVES.duplicate()
	for f in files:
		if not names_time(FileAccess.get_file_as_string(f), "--fault" in OS.get_cmdline_user_args()): continue
		var n := f.get_file().get_basename()
		if not MOVES.has(n): new.append(f)
		gone.erase(n)
	_ok("ST1", new.is_empty() and gone.is_empty(), "%d drawing programs; moving but not named here: %s; named here but still: %s" % [files.size(), new, gone.keys()])
	var said := []
	for first in ["join", "fit"]:
		var m := ShaderMaterial.new(); m.shader = load("res://look/seabed_surface.gdshader"); m.set_shader_parameter("life_k", 1.0); m.set_shader_parameter("roughness_base", 0.37)
		if first == "fit": ProgramFit.fit(m); said.append(not names_time(m.shader.code))
		WaterSway.join(m, 0.4)
		if first == "join": ProgramFit.fit(m)
		said.append(names_time(m.shader.code)); ProgramFit.set_value(m, "sheet_k", 1.0); said.append(names_time(m.shader.code) and m.get_shader_parameter("roughness_base") == 0.37 and String(m.shader.get_meta("made_from")).ends_with("seabed_surface.gdshader"))
	_ok("ST2", not names_time((load("res://look/seabed_surface.gdshader") as Shader).code) and not false in said, "still without joining, swaying with it: %s" % [said])
	_ok("ST3", not names_time(SoftLife.program(false).code) and names_time(SoftLife.program(true).code), "anemones and feather stars are drawn as standing still, a kind that pulses as moving")
	print("STILL_PROGRAMS %s" % ("ok" if bad == 0 else "%d FAILED" % bad)); quit(mini(bad, 1))
