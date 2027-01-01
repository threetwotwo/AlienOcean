## Program of 0.1.0 (speed thread, 30 Dec 2026): one text, one program. Where a script writes a variant of a shader (a #define more, a part less), two materials with the same text must share one Shader: Godot builds every
## variant of every Shader object it is given, also of ten with the same text, and on the Mac that is most of what a first start waits for. The corals' knob pictures made one for each picture (29 Dec), and the light of our own
## doubled that (30 Dec): 45 programs, 90 with our light, where a handful of texts was meant.
##   ProgramOf.text(code, from)     the Shader with this text; from = the shader it was made from (its name goes along: "made_from")
## A Shader from here is shared: never write its code, ask for another text instead. Test: tests/test_place_speed.gd PS20
class_name ProgramOf
extends RefCounted

static var on := OS.get_environment("AO_ONE_PROGRAM") != "0"      # =0: one for each who asks, as before (to time it)
static var _by := {}; static var asked := 0

static func text(code: String, from: Shader) -> Shader:
	asked += 1; var key: Variant = [String(from.get_meta("made_from", from.resource_path)), code]
	if on and _by.has(key): return _by[key]
	var s := Shader.new(); s.code = code; s.set_meta("made_from", key[0]); if not on: key = asked
	_by[key] = s; return s
