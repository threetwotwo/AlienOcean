## Own shafts 0.1.0 (speed thread, 28 Dec 2026): a small picture from another eye (what Atlas sees, atlas_lens.gd) has to sum the light shafts from its own place, pixel by pixel (look/god_rays.gdshaderinc,
## god_sum_view): hers are laid out for her eye. From 26 to 28 Dec that sum stood in the programs of the water's haze and of the sea from below at all times, though hardly any picture is Atlas's: the haze, which
## covers the whole screen, was 1.75 times as long on an M1 and could work on fewer pixels at once (tools/m1_weight: 7,616 to 4,347 instructions, 231 to 191 registers), the sea from below 1.24 times.
## Now both have two programs: the game's, and one with OWN_SHAFTS written in, worn only while such an eye is open. Same picture. Both are built while the sea comes in (SeaSurface.WARM), none in the middle of a swim.
## The same wardrobe holds the sea's third program (28 Dec, splash thread): with SEA_TOUCH written in, worn while a body breaks the surface (adapters/godot/sea_touch.gd). While an eye of another is
## open its own program shows the touched water too, so there is no fourth.
##   join(material) once; ask(true) before the other eye opens, ask(false) when it is shut; touch(true) while the pool is awake
class_name OwnShafts
extends RefCounted

static var on := false
static var touched := false
static var _mats := []      # [WeakRef of the material, its program, the same with OWN_SHAFTS (null: it has none), the same with SEA_TOUCH (null: not the sea)]

static func join(m: ShaderMaterial, sea := false, own := true) -> void:
	_mats = _mats.filter(func(q): return q[0].get_ref() != null)
	var q := [weakref(m), m.shader, _with(m, ("\n#define OWN_SHAFTS" + ("\n#define SEA_TOUCH" if sea else "")) if own else ""), _with(m, "\n#define SEA_TOUCH" if sea else "")]
	_mats.append(q); _wear(q)

static func _with(m: ShaderMaterial, words: String) -> Shader:
	if words == "": return null
	var s := Shader.new(); s.code = m.shader.code.replace("shader_type spatial;", "shader_type spatial;" + words)
	s.set_meta("made_from", m.shader.get_meta("made_from", m.shader.resource_path)); return s

static func ask(now: bool) -> void:
	if now != on: on = now; _dress()
static func touch(now: bool) -> void:
	if now != touched: touched = now; _dress()
static func _dress() -> void:
	for q in _mats: _wear(q)
static func _wear(q: Array) -> void:
	var m: ShaderMaterial = q[0].get_ref(); if m == null or not m.shader in q: return      # (one that a check has given a program of its own keeps it)
	var want = q[2] if on and q[2] != null else q[3] if touched and q[3] != null else q[1]
	if m.shader != want: m.shader = want
