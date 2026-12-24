## Shader numbers 1.0.0 (24 Dec 2026, 60 fps thread): in the game the settings of the look that stand still are written into the programs as numbers before these are built, so that what a
## setting switches off is not in them (which settings, and why: look/shader_numbers.gdshaderinc).
##   start  WorldRoot.declare_globals: the values the game starts with
##   put    WorldRoot, wherever a level sets one: the uniform, and the number. Another level's numbers build the programs anew, while it loads
##   settle WorldRoot, when a level's settings are in: writes them at once, before the level's things ask for programs. Else a change is written at the end of its frame
## A setting that changes in three frames of a second is no number: it is a uniform again from then on.
## Tools and tests (Godot started with --script) turn settings while they run, so there they stay uniforms; tools/perf_runner times the game as it is played, so not there.
## AO_SHADER_NUMBERS=1 = numbers in any tool, 0 = uniforms in the game.
class_name ShaderNumbers
extends RefCounted

const FILE := "res://look/shader_numbers.gdshaderinc"
static var ON := OS.get_environment("AO_SHADER_NUMBERS") == "1" or (OS.get_environment("AO_SHADER_NUMBERS") != "0" and not _tool())
static var builds := 0       # how often the programs were given other numbers
static var _own := ""        # the file's own text
static var _type := {}       # setting -> its type in the shader language
static var _now := {}        # setting -> its value
static var _seen := {}       # setting -> [the frame it last changed in, how many changes in a row]
static var _free := {}       # settings that move after all
static var _due := false

static func _tool() -> bool:
	var a := OS.get_cmdline_args(); var i := maxi(a.find("--script"), a.find("-s"))
	return i >= 0 and i + 1 < a.size() and not "/perf_runner/" in a[i + 1]

static func start(values: Dictionary) -> void:
	if not ON or _own != "": return
	_own = (load(FILE) as ShaderInclude).code
	for m in RegEx.create_from_string("(?m)^global uniform (\\w+) (\\w+);").search_all(_own):
		if values.has(m.get_string(2)): _type[m.get_string(2)] = m.get_string(1); _now[m.get_string(2)] = values[m.get_string(2)]
	_due = true; settle.call_deferred()

static func put(what: String, v: Variant) -> void:
	RenderingServer.global_shader_parameter_set(what, v)
	if not ON or not _type.has(what) or _free.has(what) or _now[what] == v: return
	var f := Engine.get_process_frames(); var s: Array = _seen.get(what, [-100, 0])
	_now[what] = v; _seen[what] = [f, s[1] + 1 if f - s[0] < 60 else 1] if f != s[0] else s
	if _seen[what][1] >= 3: _free[what] = true; print("SHADER NUMBERS: %s moves, so it stays a uniform" % what)
	if not _due: _due = true; settle.call_deferred()

static func settle() -> void:
	if _due: _due = false; _write()

static func _write() -> void:
	var c := _own
	for what: String in _type:
		if not _free.has(what): c = RegEx.create_from_string("(?m)^global uniform \\w+ %s;" % what).sub(c, "const %s %s = %s;" % [_type[what], what, text(_now[what])])
	builds += 1; (load(FILE) as ShaderInclude).code = c

## a value as the shader language writes it
static func text(v: Variant) -> String:
	if v is Vector2: return "vec2(%s, %s)" % [text(v.x), text(v.y)]
	if v is Vector3: return "vec3(%s, %s, %s)" % [text(v.x), text(v.y), text(v.z)]
	if v is Vector4: return "vec4(%s, %s, %s, %s)" % [text(v.x), text(v.y), text(v.z), text(v.w)]
	var s := String.num_scientific(float(v)); return s if "." in s or "e" in s else s + ".0"
