## The lagoon's sand in smaller programs (60 fps thread, 23 Dec 2026). look/ground_surface.gdshader is one program for sand, rock, turf, crust, rubble, shell
## bits and grains; a piece of plain sand 10 m away draws none of the rest, but a GPU sets its registers aside for all of it. So each piece whose every normal
## stands over 0.78 and whose share is 1 (no rock can show, GroundBlend: its sand mask is 1 from there on) is drawn with WS_SAND_ONLY, and with WS_FAR too while every
## pixel of it is wider than the bits and grains (over 4 mm: they are not drawn there). The same text with less in it: the picture is the same.
## 24 Dec: a piece with a few steeper spots (one corner in 500: a third of the lagoon's sand, all of it round the reef, was drawn whole for them) is parted:
## the triangles that touch such a corner become a surface of their own, drawn whole, at every level of detail. The corners stay the very same, so nothing opens.
## Only inside the bake (adapters/godot/sand_bake.gd), so the hashed stand-ins are left out as well (WS_IN_BAKE).
## 28 Dec: a place built from a record (ScenePlace: the calm garden) gives its sand here too; what lies outside the bake is drawn as sand alone, but hashed (WS_IN_BAKE left out).
## AO_GROUND_SPLIT=0 or bench lever ground_split = the one program everywhere.
class_name GroundSplit
extends Node

static var ON := OS.get_environment("AO_GROUND_SPLIT") != "0"
const UP := 0.785               # a normal's least height (GroundBlend lets rock through under 0.78)
const STEEP_MOST := 0.25        # a piece with more steep triangles than this stays whole (a place's one great ground, lay(): four fifths)
const FP := 0.0042              # m a pixel: the shell bits are gone at 0.004, the grains at 0.003
const CLOSE_M := 1.6            # the close glints (jewels) end at 1.5 m
const DEFINES := {"near": "#define WS_SAND_ONLY\n#define WS_IN_BAKE\n", "far": "#define WS_SAND_ONLY\n#define WS_IN_BAKE\n#define WS_FAR\n",
	"near outside": "#define WS_SAND_ONLY\n", "far outside": "#define WS_SAND_ONLY\n#define WS_FAR\n"}

var steep_most := STEEP_MOST
var pieces := []                # [mesh instance, surface, its box in the world, the material it came with, what it is drawn with now]
var _kinds := {}                # that material -> {"near": ..., "far": ...}
var _shaders := {}              # the shader it came with and the kind -> the smaller one: one for all its materials, or each would have its programs built again
var _n := 0

## every piece under root that is plain sand inside the box (SandBake.box: island frame)
## outside: a piece that reaches out of the box is taken as well (else it stays whole). A piece that wears its material as an override of all is given it by surface
func take(root: Node, shader: Shader, box: Vector4, outside := false) -> void:
	var t0 := Time.get_ticks_usec()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var out := ab.position.x < box.x + 1.0 or ab.end.x > box.x + box.z - 1.0 or -ab.end.z < box.y + 1.0 or -ab.position.z > box.y + box.w - 1.0
		if out and not outside: continue
		var all := mi.material_override as ShaderMaterial
		if all != null and all.shader == shader:
			for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, all)
			mi.material_override = null
		for s in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(s) as ShaderMaterial
			if m != null and m.shader == shader and plain(m) and (_level(mi, s) or _part(mi, s, m)): pieces.append([mi, s, ab, m, "whole", " outside" if out else ""])
	ms = (Time.get_ticks_usec() - t0) / 1000.0

## a material whose sand share is 1 everywhere: the sand is not told by the vertices, no rock record, no morph to another tier
static func plain(m: ShaderMaterial) -> bool:
	var v := func(k: String, d: float) -> float: var x = m.get_shader_parameter(k); return d if x == null else float(x)
	return v.call("sand_on", 0.0) > 0.5 and v.call("share", 1.0) >= 1.0 and v.call("share_vertex", 0.0) < 0.5 and v.call("substrate_on", 0.0) < 0.5 and (m.get_shader_parameter("morph_band") == null or m.get_shader_parameter("morph_band").y <= 0.0)

static func _level(mi: MeshInstance3D, s: int) -> bool:
	var up := _up(mi)
	for v: Vector3 in mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_NORMAL]:
		if v.dot(up) < UP: return false
	return true

static func _up(mi: MeshInstance3D) -> Vector3: return (mi.global_transform.basis.inverse() * Vector3.UP).normalized()      # (pieces are only turned and moved)

## The piece's steep triangles into a surface of their own, which keeps the whole program m. false = left as it was
static var parting := true
func _part(mi: MeshInstance3D, s: int, m: ShaderMaterial) -> bool:
	if not parting or s != 0 or not mi.mesh is ArrayMesh or mi.mesh.get_surface_count() != 1 or mi.mesh.get_blend_shape_count() > 0: return false
	var had: Dictionary = mi.mesh.get("_surfaces")[0]; var steep := PackedByteArray(); var up := _up(mi)
	if not had.has("index_data") or had.primitive != Mesh.PRIMITIVE_TRIANGLES: return false
	for v: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]: steep.append(int(v.dot(up) < UP))
	var a := had.duplicate(); var b := had.duplicate(); var two := _two(had.index_data, had.vertex_count, steep)
	if two[1].size() > steep_most * had.index_data.size(): return false
	var wide := 2 if had.vertex_count <= 65536 else 4; a.index_data = two[0]; a.index_count = two[0].size() / wide; b.index_data = two[1]; b.index_count = two[1].size() / wide
	if had.has("lods"):      # [the longest edge, its triangles, ...]: the same edges in both, so both always stand at the same level
		a.lods = had.lods.duplicate(); b.lods = had.lods.duplicate()
		for i in range(1, had.lods.size(), 2): two = _two(had.lods[i], had.vertex_count, steep); a.lods[i] = two[0]; b.lods[i] = two[1]
	if SandMarks.FACES: mi.set_meta("whole", mi.mesh)      # (its collider still counts the triangles as they were)
	var mesh := ArrayMesh.new(); mesh.set("_surfaces", [a, b]); mi.mesh = mesh
	mi.set_surface_override_material(0, m); mi.set_surface_override_material(1, m); parted += 1; return true
var parted := 0; var ms := 0.0      # pieces parted, and how long taking them all took

## a list of triangles in two: [without a steep corner, with one]. Neither is ever empty (a triangle without a size stands in)
static func _two(list: PackedByteArray, corners: int, steep: PackedByteArray) -> Array:
	var wide := 2 if corners <= 65536 else 4; var tri := 3 * wide; var a := PackedByteArray(); var b := PackedByteArray(); var from := 0
	for i in range(0, list.size(), tri):
		if wide == 2 and not (steep[list.decode_u16(i)] or steep[list.decode_u16(i + 2)] or steep[list.decode_u16(i + 4)]): continue
		if wide == 4 and not (steep[list.decode_u32(i)] or steep[list.decode_u32(i + 4)] or steep[list.decode_u32(i + 8)]): continue
		a.append_array(list.slice(from, i)); b.append_array(list.slice(i, i + tri)); from = i + tri
	a.append_array(list.slice(from)); var none := PackedByteArray(); none.resize(tri)
	return [a if not a.is_empty() else none, b if not b.is_empty() else none]

## Everything a place's own sand needs to be drawn cheaply, at once, while it loads: its noise baked (SandBake), its pieces in their smaller programs, all of those built. sands: its sand, the one she swims closest
## to first; the bake lies over that one and each other that leaves it under BAKE_M a side, the rest is hashed as before. For the lagoon GameRoot._bake_sand does the same without holding up the start.
## round: where she starts (island frame). A place of one great ground gets its bake only there: BAKE_M a side is 65 MB on the graphics card; the Coral Trees' whole ground, 822 x 730 m, took 1,536 until 28 Dec evening
## (thread "Audit the caves and Canyons" found it).
const BAKE_M := 100.0
static func bake_rect(all: Rect2, round: Vector2) -> Rect2:
	if maxf(all.size.x, all.size.y) <= BAKE_M: return all
	return Rect2(round - Vector2.ONE * BAKE_M * 0.5, Vector2.ONE * BAKE_M).intersection(all) if round.is_finite() else Rect2()
var bake: SandBake = null
static func lay(root: Node3D, sands: Array, round := Vector2.INF) -> GroundSplit:
	var near := []; for mi in sands: var r := SandBake.island_rect(near + [mi]); if near.is_empty() or maxf(r.size.x, r.size.y) < BAKE_M: near.append(mi)
	var b := SandBake.new(); var shader: Shader = (sands[0].material_override as ShaderMaterial).shader; var box := Vector4(1e9, 1e9, 0.0, 0.0); var s := GroundSplit.new(); s.name = "SandSplit"; s.steep_most = 0.8
	var over := bake_rect(SandBake.island_rect(near), round)
	if over.has_area() and b.bake_now(root.get_tree(), over):
		s.bake = b; box = b.box
		for m in SandBake.grounds(root, shader): b.apply(m)
	root.add_child(s); s.take(root, shader, box, true); s.all_kinds(FirstPicture.rest.bind(root.get_tree()))
	print("PLACE SAND: %d pieces drawn as sand alone, %d parted from their steep spots, in %.0f ms; its noise baked over %.0f x %.0f m, %.0f MB, in %.0f ms%s" % [s.pieces.size(), s.parted, s.ms, box.z, box.w, b.bytes() / 1048576.0, b.ms, " (kept)" if b.cached else ""])
	return s

func kind_of(m: ShaderMaterial, k: String) -> ShaderMaterial:
	if not _kinds.has(m): _kinds[m] = {}
	if not _kinds[m].has(k):
		var of := [m.shader, k]
		if not _shaders.has(of): var sh := Shader.new(); sh.code = m.shader.code.replace("shader_type spatial;\n", "shader_type spatial;\n" + DEFINES[k]); sh.set_meta("made_from", m.shader.get_meta("made_from", m.shader.resource_path)); _shaders[of] = sh
		var c := m.duplicate() as ShaderMaterial; c.shader = _shaders[of]; _kinds[m][k] = c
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
			k = ("far" if d > CLOSE_M and pixel_m(cam, sz.y * vp.scaling_3d_scale, sz.x / sz.y, d) > FP else "near") + p[5]
		_wear(p, k)

func _wear(p: Array, k: String) -> void:
	if k != p[4]: p[4] = k; p[0].set_surface_override_material(p[1], p[3] if k == "whole" else kind_of(p[3], k))

## Every piece in each of its programs once, each time followed by `then` (FirstPicture.rest): so all of them are built while the place loads and none in the middle of a swim
func all_kinds(then: Callable) -> void:
	for k in ["near", "far"]:
		for p in pieces: _wear(p, k + p[5])
		then.call()

func stats() -> Dictionary:
	var o := {"whole": 0, "near": 0, "far": 0}
	for p in pieces: o[p[4]] = o.get(p[4], 0) + 1
	return o
