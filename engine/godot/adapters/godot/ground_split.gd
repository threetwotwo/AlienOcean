## The lagoon's sand in smaller programs (60 fps thread, 23 Dec 2026). look/ground_surface.gdshader is one program for sand, rock, turf, crust, rubble, shell
## bits and grains; a piece of plain sand 10 m away draws none of the rest, but a GPU sets its registers aside for all of it. So each piece whose every normal
## stands over 0.80 and whose share is 1 (no rock can show, GroundBlend's "pure sand") is drawn with WS_SAND_ONLY, and with WS_FAR too while every
## pixel of it is wider than the bits and grains (over 4 mm: they are not drawn there). The same text with less in it: the picture is the same.
## Only inside the bake (adapters/godot/sand_bake.gd), so the hashed stand-ins are left out as well (WS_IN_BAKE).
## AO_GROUND_SPLIT=0 or bench lever ground_split = the one program everywhere.
class_name GroundSplit
extends Node

static var ON := OS.get_environment("AO_GROUND_SPLIT") != "0"
const UP := 0.81                # a normal's least height (GroundBlend turns to rock under 0.80)
const FP := 0.0042              # m a pixel: the shell bits are gone at 0.004, the grains at 0.003
const CLOSE_M := 1.6            # the close glints (jewels) end at 1.5 m
const DEFINES := {"near": "#define WS_SAND_ONLY\n#define WS_IN_BAKE\n", "far": "#define WS_SAND_ONLY\n#define WS_IN_BAKE\n#define WS_FAR\n"}

var pieces := []                # [mesh instance, surface, its box in the world, the material it came with, what it is drawn with now]
var _kinds := {}                # that material -> {"near": ..., "far": ...}
var _n := 0

## every piece under root that is plain sand inside the box (SandBake.box: island frame)
func take(root: Node, shader: Shader, box: Vector4) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = mi.global_transform * mi.get_aabb()
		if ab.position.x < box.x + 1.0 or ab.end.x > box.x + box.z - 1.0 or -ab.end.z < box.y + 1.0 or -ab.position.z > box.y + box.w - 1.0: continue
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			if m != null and m.shader == shader and plain(m) and _level(mi, s): pieces.append([mi, s, ab, m, "whole"])

## a material whose sand share is 1 everywhere: the sand is not told by the vertices, no rock record, no morph to another tier
static func plain(m: ShaderMaterial) -> bool:
	var v := func(k: String, d: float) -> float: var x = m.get_shader_parameter(k); return d if x == null else float(x)
	return v.call("sand_on", 0.0) > 0.5 and v.call("share", 1.0) >= 1.0 and v.call("share_vertex", 0.0) < 0.5 and v.call("substrate_on", 0.0) < 0.5 and (m.get_shader_parameter("morph_band") == null or m.get_shader_parameter("morph_band").y <= 0.0)

static func _level(mi: MeshInstance3D, s: int) -> bool:
	var up := mi.global_transform.basis.inverse() * Vector3.UP; up = up.normalized()      # (pieces are only turned and moved)
	for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_NORMAL]:
		if v.dot(up) < UP: return false
	return true

func kind_of(m: ShaderMaterial, k: String) -> ShaderMaterial:
	if not _kinds.has(m): _kinds[m] = {}
	if not _kinds[m].has(k):
		var sh := Shader.new(); sh.code = m.shader.code.replace("shader_type spatial;\n", "shader_type spatial;\n" + DEFINES[k])
		var c := m.duplicate() as ShaderMaterial; c.shader = sh; _kinds[m][k] = c
	return _kinds[m][k]

## what was set on the material since it was split goes to its smaller programs too
func same() -> void:
	for m: ShaderMaterial in _kinds:
		for u in m.shader.get_shader_uniform_list():
			var v = m.get_shader_parameter(u.name)
			for k in _kinds[m]: if _kinds[m][k].get_shader_parameter(u.name) != v: _kinds[m][k].set_shader_parameter(u.name, v)

## the least width of a pixel at d metres, in the corner of the view, where a pixel spans the smallest angle
static func pixel_m(cam: Camera3D, lines: float, wide: float, d: float) -> float:
	var t := tan(deg_to_rad(cam.fov) * 0.5); return d * 2.0 * t / lines / (1.0 + t * t * (1.0 + wide * wide))

func _process(_dt: float) -> void:
	_n += 1
	if _n % 6 == 1: pick()

func pick() -> void:
	var cam := get_viewport().get_camera_3d(); var vp := get_viewport(); var sz := vp.get_visible_rect().size
	if _n % 60 == 1: same()
	for p in pieces:
		if not is_instance_valid(p[0]): continue
		var k := "whole"
		if ON and cam != null and cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
			var e := cam.global_position; var ab: AABB = p[2]; var d := e.distance_to(e.clamp(ab.position, ab.end)) - 0.3      # (0.3 m: the way between two picks)
			k = "far" if d > CLOSE_M and pixel_m(cam, sz.y * vp.scaling_3d_scale, sz.x / sz.y, d) > FP else "near"
		if k != p[4]: p[4] = k; p[0].set_surface_override_material(p[1], p[3] if k == "whole" else kind_of(p[3], k))

func stats() -> Dictionary:
	var o := {"whole": 0, "near": 0, "far": 0}
	for p in pieces: o[p[4]] += 1
	return o
