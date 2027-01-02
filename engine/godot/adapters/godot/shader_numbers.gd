## Shader numbers 1.0.0 (24 Dec 2026, 60 fps thread): in the game the settings of the look that stand still are written into the programs as numbers before these are built, so that what a
## setting switches off is not in them (which settings, and why: look/shader_numbers.gdshaderinc; look/shader_numbers_sea.gdshaderinc for the sea's surface alone,
## look/shader_numbers_under.gdshaderinc for its underside: these change with the hour, so nightfall builds that one anew and not every program under water).
##   start  WorldRoot.declare_globals, FftSea.declare_globals: the values the game starts with
##   put    wherever a level sets one: the uniform, and the number. Another level's numbers build the programs that read that file anew, while it loads
##   settle WorldRoot, when a level's settings are in: writes them at once, before the level's things ask for programs. Else a change is written at the end of its frame
## A setting that changes in three frames of a second is no number: it is a uniform again from then on.
##   moves  WorldRoot.set_rooms: what a cave or another room of a level says otherwise turns with her as she swims, so it is a uniform from the start. Until 2 Jan 2027 each step built every
##          program anew: the calm garden stood still for minutes on a Mac when she swam out towards the Canyons
## Tools and tests (Godot started with --script) turn settings while they run, so there they stay uniforms; tools/perf_runner times the game as it is played, so not there.
## AO_SHADER_NUMBERS=1 = numbers in any tool, 0 = uniforms in the game.
class_name ShaderNumbers
extends RefCounted

const FILE := "res://look/shader_numbers.gdshaderinc"
const UNDER := "res://look/shader_numbers_under.gdshaderinc"
static var ON := OS.get_environment("AO_SHADER_NUMBERS") == "1" or (OS.get_environment("AO_SHADER_NUMBERS") != "0" and not _tool())
static var builds := {}      # file -> how often its programs were given other numbers
static var _file := {}       # file -> the include itself: let go of, it would be read from the disk again, without its numbers
static var _own := {}        # file -> its own text
static var _in := {}         # setting -> the file it stands in
static var _type := {}       # setting -> its type in the shader language
static var _now := {}        # setting -> its value
static var _seen := {}       # setting -> [the frame it last changed in, how many changes in a row]
static var _free := {}       # settings that move after all
static var _due := {}        # files to be written

static func _tool() -> bool:
	var a := OS.get_cmdline_args(); var i := maxi(a.find("--script"), a.find("-s"))
	return i >= 0 and i + 1 < a.size() and not "/perf_runner/" in a[i + 1]

static func start(values: Dictionary, file := FILE) -> void:
	if not ON or _own.has(file): return
	_file[file] = load(file); _own[file] = _file[file].code
	for m in RegEx.create_from_string("(?m)^global uniform (\\w+) (\\w+);").search_all(_own[file]):
		var what := m.get_string(2)
		if values.has(what): _in[what] = file; _type[what] = m.get_string(1); _now[what] = values[what]
	_write_soon(file)

static func put(what: String, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, v)
	if not ON or not _in.has(what) or _free.has(what) or _now[what] == v: return
	var f := Engine.get_process_frames(); var s: Array = _seen.get(what, [-100, 0])
	if f != s[0]: s = [f, s[1] + 1 if f - s[0] < 60 else 1]
	if f > 600: print("SHADER NUMBERS: %s from %s to %s in picture %d: every program that reads it is built anew" % [what, _now[what], v, f])
	_now[what] = v; _seen[what] = s
	if s[1] >= 3: _free[what] = true; print("SHADER NUMBERS: %s moves, so it stays a uniform" % what)
	_write_soon(_in[what])

const ROOM_NAMES := {"sand": "water_sand_k", "own": "reef_ao_own"}      # level settings (WorldRoot.LEVEL_WATER) whose number is called otherwise than water_ or reef_ and the setting
static func moves(setting: String, from: float, to: float) -> void:
	if not ON or from == to or setting == "clear" and (from > 0.0) == (to > 0.0): return      # ("clear": the number only says whether there is any)
	for what: String in [ROOM_NAMES.get(setting, ""), "water_" + setting, "reef_" + setting, "water_neutral_z" if setting == "neutral" else ""]:
		if _in.has(what) and not _free.has(what): _free[what] = true; _write_soon(_in[what])

static func settle() -> void:
	var files := _due.keys(); _due.clear()
	for f in files: _write(f)

static func _write_soon(file: String) -> void:
	if _due.is_empty(): settle.call_deferred()
	_due[file] = true

static func _write(file: String) -> void:
	var c: String = _own[file]
	for what: String in _in:
		if _in[what] == file and not _free.has(what): c = RegEx.create_from_string("(?m)^global uniform \\w+ %s;" % what).sub(c, "const %s %s = %s;" % [_type[what], what, text(_now[what])])
	builds[file] = builds.get(file, 0) + 1; _file[file].code = c

## uniforms in the game as it runs, and numbers again (tests, tools/perf_runner/program_bench.gd)
static func uniforms(yes: bool) -> void:
	for f: String in _own:
		if yes: _file[f].code = _own[f]
		else: _write(f)

## a value as the shader language writes it
static func text(v: Variant) -> String:
	if v is Vector2: return "vec2(%s, %s)" % [text(v.x), text(v.y)]
	if v is Vector3: return "vec3(%s, %s, %s)" % [text(v.x), text(v.y), text(v.z)]
	if v is Vector4: return "vec4(%s, %s, %s, %s)" % [text(v.x), text(v.y), text(v.z), text(v.w)]
	var s := String.num_scientific(float(v)); return s if "." in s or "e" in s else s + ".0"
