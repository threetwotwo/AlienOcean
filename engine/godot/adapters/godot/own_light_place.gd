## Own light for a place's rock and sand 0.1.0 (speed thread, 29 Dec 2026): what look/own_light.gd does for the corals (ReefCell wears it there), for every material of its stones and its ground. While one sun with a kept shade is all that
## shines, each wears its own program without Godot's light; the moment a lamp reaches the place, or the kept shade stops, all of them wear the whole one again. The picture is the same (tests/test_own_light.gd OL2).
## AO_OWN_LIGHT=0 = off.
extends Node3D
const OwnLight := preload("res://look/own_light.gd")
const SKINS := ["rock_surface.gdshader", "ground_surface.gdshader"]      # the programs it knows; everything else keeps Godot's light
static var on := OS.get_environment("AO_OWN_LIGHT") != "0"
static var _own := {}      # a shader -> the one without Godot's light (null = it can't be made), one for all its materials
var mats := {}             # material -> the whole shader it came with
var ours := false
var _box := AABB()

static func follow(place: Node3D) -> Node3D:
	var n: Node3D = load("res://adapters/godot/own_light_place.gd").new(); n.name = "OwnLight"; place.add_child(n); n.gather(); return n

static func _skin(s: Shader) -> bool:
	if s == null: return false
	var from := String(s.get_meta("made_from", s.resource_path)); return SKINS.any(func(k): return from.ends_with(k))

func gather() -> void:
	var all := []; _box = AABB()
	for g: GeometryInstance3D in get_parent().find_children("*", "GeometryInstance3D", true, false):
		var had := all.size(); all.append(g.material_override)
		if g is MeshInstance3D: for s in g.get_surface_override_material_count(): all.append(g.get_surface_override_material(s))
		if all.slice(had).any(func(m): return m is ShaderMaterial and _skin(m.shader)): var b := g.global_transform * g.get_aabb(); _box = b if _box.size == Vector3.ZERO else _box.merge(b)
	for s: GroundSplit in get_parent().find_children("*", "GroundSplit", true, false): for m in s._kinds: all.append(m); all.append_array(s._kinds[m].values())      # (near and far sand change places as she swims)
	for m in all: if m is ShaderMaterial and not mats.has(m) and _skin(m.shader): mats[m] = m.shader

func reach_box() -> AABB: return _box

func _process(_dt: float) -> void:
	var want := on and OwnLight.may(self)
	if want != ours: wear(want)

func wear(want: bool) -> void:
	ours = want
	for m: ShaderMaterial in mats:
		if m.shader != mats[m] and m.shader != _own.get(mats[m]): mats[m] = m.shader      # (someone gave it another program meanwhile: that one counts)
		var o: Shader = own_of(mats[m]) if want else null; var s: Shader = o if o != null else mats[m]
		if m.shader != s: m.shader = s

static func own_of(s: Shader) -> Shader:
	if not _own.has(s):
		var code := OwnLight.of(s.code); var o: Shader = null
		if code != "": o = Shader.new(); o.code = code; o.set_meta("made_from", s.get_meta("made_from", s.resource_path))
		_own[s] = o
	return _own[s]
