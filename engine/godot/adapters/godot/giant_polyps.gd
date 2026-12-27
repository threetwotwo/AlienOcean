## Giant polyps 0.1.0 (giant tree thread, 27 Dec 2026): the open polyps of a giant coral near the eye, as small soft bodies. Drawn on its skin alone they read as printed flowers from an arm's length.
## Their places are worked out once with the tree (tools/reef/kit/giants/finish.py -> <name>_polyps.res, cells of a metre); here the cells round the eye are handed to one batch. Beyond REACH they are only drawn on the skin
## (look/giant_coral.gdshaderinc bodies_m), and between the two each one grows out of it. (world_dress/polyp_field.gd does the same for the reef's own corals, from their meshes; a giant's mesh is too large to search while she swims.)
class_name GiantPolyps
extends MultiMeshInstance3D

const REACH := 2.8             # m from the eye
const STEP := 0.25             # m the eye goes before the cells are asked again
const MOST := 12000
static var on := OS.get_environment("AO_POLYPS") != "0"
static var _body: ArrayMesh
var cells := {}; var _seen := Vector3.INF; var _had := []

func setup(path: String, skin: ShaderMaterial) -> void:
	name = "Polyps"; cells = load(path).get_meta("cells"); cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; visible = false
	var m := ShaderMaterial.new(); m.shader = load("res://look/giant_polyps.gdshader"); m.set_shader_parameter("reach_m", REACH); WaterSway.join(m, 0.35); material_override = m; skin.set_shader_parameter("bodies_m", REACH)
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.mesh = body(); custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)

static func body() -> ArrayMesh:      # a stem and eight arms, 42 triangles; the shader bends them. UV: along, across; UV2: the way it points, 1 = the stem
	if _body != null: return _body
	var v := PackedVector3Array(); var t := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array(); var put := func(u: float, s: float, a: float, k: float) -> int: v.append(Vector3(cos(a) * u, u, sin(a) * u)); t.append(Vector2(u, s)); w.append(Vector2(a, k)); return v.size() - 1
	for i in 8:
		var a := TAU * i / 8.0; var q := []
		for u: float in [0.0, 0.6, 1.0]: q.append(put.call(u, -1.0, a, 0.0)); q.append(put.call(u, 1.0, a, 0.0))
		ix.append_array([q[0], q[2], q[1], q[1], q[2], q[3], q[2], q[4], q[3], q[3], q[4], q[5]])
	for i in 5: var a := TAU * i / 5.0; var b := TAU * (i + 1) / 5.0; ix.append_array([put.call(0.0, 0.0, a, 1.0), put.call(1.0, 0.0, a, 1.0), put.call(0.0, 0.0, b, 1.0), put.call(0.0, 0.0, b, 1.0), put.call(1.0, 0.0, a, 1.0), put.call(1.0, 0.0, b, 1.0)])
	var n := PackedVector3Array(); n.resize(v.size()); n.fill(Vector3.UP); var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = t; arr[Mesh.ARRAY_TEX_UV2] = w; arr[Mesh.ARRAY_INDEX] = ix
	_body = ArrayMesh.new(); _body.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return _body

func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var e := global_transform.affine_inverse() * cam.global_position
	if e.distance_to(_seen) < STEP: return
	_seen = e; var r := REACH + STEP; var who := []; var lo := Vector3i((e - Vector3.ONE * r).floor()); var hi := Vector3i((e + Vector3.ONE * r).floor())
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1):
		var c := Vector3i(x, y, z)
		if cells.has(c): var d := e.distance_to(e.clamp(Vector3(c), Vector3(c) + Vector3.ONE)); if d < r: who.append([d, c])
	who.sort(); var ids := who.map(func(q): return q[1])
	if ids == _had: return
	_had = ids; var rows := PackedFloat32Array()
	for c in ids:
		if rows.size() + cells[c].size() > MOST * 16: break
		rows.append_array(cells[c])
	multimesh.instance_count = 0; visible = rows.size() > 0      # (emptied first: no polyp takes another's place for its own last one)
	if visible: multimesh.instance_count = rows.size() / 16; multimesh.buffer = rows
