## Program fit 0.1.0 (60 fps thread, 24 Dec 2026): a material gets a program without the parts it never uses. A shader that can do much (fish/creature_school: skin,
## fins, eyes, silver, mucus, glow, ...) switches them with uniforms, and the chip carries every part in every pixel, used or not: 20,000 instructions for a snapper's
## flank, 10,000 once what it has not got is out. Such switches are named in the shader itself, in comment lines that begin with "//! fit:".
## fit(material), once its values stand: each named uniform that is 0 or 1 (every part of it) is written into the text as that number; the others stay uniforms.
## Materials with the same answers share one program. From then on a named uniform that was written in no longer listens to set_shader_parameter: use set_value().
class_name ProgramFit
extends RefCounted

static var on := OS.get_environment("AO_FIT") != "0"      # 0 = every material keeps the whole program (checks)
static var _made := {}      # the shader's id and its answers -> Shader
static var _texts := {}     # the shader's id -> its text with the includes that hold a switch written out, and the switches

static func fit(m: ShaderMaterial) -> void:
	if not on or m == null or m.shader == null or m.has_meta("fit_from"): return
	_fit(m, m.shader)

## a value of a material that may have been fitted: the program is made anew when the value is one of those written into it
static func set_value(m: ShaderMaterial, name: StringName, value: Variant) -> void:
	m.set_shader_parameter(name, value)
	if m.has_meta("fit_from") and name in _text(m.get_meta("fit_from")).names: _fit(m, m.get_meta("fit_from"))

static func _fit(m: ShaderMaterial, from: Shader) -> void:
	var t := _text(from)
	if t.names.is_empty(): return
	var key := str(from.get_instance_id()); var put := {}
	for n: String in t.names:
		var v := _number(m.get_shader_parameter(n), t.names[n])
		if v >= 0: put[n] = v; key += " %s%d" % [n, v]
	if not _made.has(key):
		var code: String = t.code
		for n: String in put:
			var u: Array = t.names[n]      # its line, its type
			code = code.replace(u[0], "const %s %s = %s;" % [u[1], n, ("%s(%d)" if u[1] == "int" else "%s(%d.0)") % [u[1], put[n]]])
		var sh := Shader.new(); sh.code = code; sh.set_meta("made_from", from.get_meta("made_from", from.resource_path)); _made[key] = sh
	m.set_meta("fit_from", from)
	if m.shader != _made[key]:
		var had := {}      # (handed over by name: nothing hangs on what a material keeps when its shader changes)
		for u in from.get_shader_uniform_list(): had[u.name] = m.get_shader_parameter(u.name)
		m.shader = _made[key]
		for n in had: if had[n] != null and not put.has(n): m.set_shader_parameter(n, had[n])

## 0 or 1 when every part of the value is that number, else -1. A value never set is the one in the shader's text
static func _number(v: Variant, u: Array) -> int:
	if v == null: v = u[2]
	if v is String:
		var had := PackedFloat32Array()
		for p in RegEx.create_from_string("[-+0-9.e]+(?![\\w(])").search_all(v.substr(v.find("(") + 1)): had.append(p.get_string().to_float())
		if had.is_empty(): return -1
		for x in had: if x != had[0]: return -1
		return int(had[0]) if had[0] in [0.0, 1.0] else -1
	if v is bool: return int(v)
	if v is int or v is float: return int(v) if float(v) in [0.0, 1.0] else -1
	if v is Vector2 or v is Vector3 or v is Vector4: return 0 if v == v * 0.0 else 1 if v == v * 0.0 + v / v else -1
	return -1

static func _text(from: Shader) -> Dictionary:
	var id := from.get_instance_id()
	if _texts.has(id): return _texts[id]
	var said := PackedStringArray(); var names := {}
	for m in RegEx.create_from_string("(?m)^//! fit:(.*)$").search_all(from.code): said.append_array(m.get_string(1).split(" ", false))
	var code := _open(from.code, "|".join(said)) if not said.is_empty() else from.code
	for n in said:
		var u := RegEx.create_from_string(UNIFORM % [n, "\\s*(?::[^=;]*)?(?:=\\s*([^;]*))?;"]).search(code)
		assert(u != null, "program_fit: no uniform %s" % n)
		if u: names[n] = [u.get_string(0), u.get_string(1), u.get_string(2) if u.get_string(2) != "" else "0"]
	_texts[id] = {"code": code, "names": names}
	return _texts[id]

const UNIFORM := "(?m)^uniform (?:lowp |mediump |highp )?(float|int|vec2|vec3|vec4) (?:%s)\\b%s"
## The includes that hold a named switch, written out in their place. The others stay includes: some are written while the game runs (WaterVolume, CausticsMap)
static func _open(c: String, said: String) -> String:
	var out := PackedStringArray(); var re := RegEx.create_from_string("^\\s*#include \"(.*)\""); var has := RegEx.create_from_string(UNIFORM % [said, ""])
	for l in c.split("\n"):
		var m := re.search(l); var inc := (load(m.get_string(1)) as ShaderInclude).code if m else ""
		out.append(_open(inc, said) if inc != "" and has.search(inc) else l)
	return "\n".join(out)
