## Own shafts 0.1.0 (speed thread, 28 Dec 2026): a small picture from another eye (what Atlas sees, atlas_lens.gd) has to sum the light shafts from its own place, pixel by pixel (look/god_rays.gdshaderinc,
## god_sum_view): hers are laid out for her eye. From 26 to 28 Dec that sum stood in the programs of the water's haze and of the sea from below at all times, though hardly any picture is Atlas's: the haze, which
## covers the whole screen, was 1.75 times as long on an M1 and could work on fewer pixels at once (tools/m1_weight: 7,616 to 4,347 instructions, 231 to 191 registers), the sea from below 1.24 times.
## Now both have two programs: the game's, and one with OWN_SHAFTS written in, worn only while such an eye is open. Same picture. Both are built while the sea comes in (SeaSurface.WARM), none in the middle of a swim.
##   join(material) once; ask(true) before the other eye opens, ask(false) when it is shut
class_name OwnShafts
extends RefCounted

static var on := false
static var _mats := []      # [WeakRef of the material, its program, the same with OWN_SHAFTS]

static func join(m: ShaderMaterial) -> void:
	var own := Shader.new(); own.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;\n#define OWN_SHAFTS")
	own.set_meta("made_from", m.shader.get_meta("made_from", m.shader.resource_path))
	_mats = _mats.filter(func(q): return q[0].get_ref() != null)
	_mats.append([weakref(m), m.shader, own])
	if on: m.shader = own

static func ask(now: bool) -> void:
	if now == on: return
	on = now
	for q in _mats:
		var m: ShaderMaterial = q[0].get_ref()
		if m != null and m.shader == q[1 if now else 2]: m.shader = q[2 if now else 1]      # (one that a check has given a program of its own keeps it)
