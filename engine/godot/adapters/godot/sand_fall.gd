## Falling sand 0.1.0 (28 Dec 2026, sand thread): the grains that rain off a back (look/sand_fall.gdshader). One draw for everybody's; nothing is drawn when nothing falls. drop(where, how fast, how wide the bunch m)
class_name SandFall
extends MultiMeshInstance3D
const MOST := 160; const GRAINS := 26; const LIFE := 2.4
var _t := 0.0; var _i := 0; var _last := -9.0; var _y := -INF; var _mat := ShaderMaterial.new()
func _init() -> void:
	name = "SandFall"; top_level = true; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 5
	for g in GRAINS: var c := Color(r.randf(), r.randf(), r.randf()); for q in [Vector3(-1, -0.8, 0), Vector3(1, -0.8, 0), Vector3(0, 1.2, 0)]: st.set_color(c); st.set_normal(Vector3.UP); st.add_vertex(q)
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.mesh = st.commit(); multimesh.instance_count = MOST; for i in MOST: multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 1, 0), Vector3.ZERO), Vector3.ZERO))
	_mat.shader = load("res://look/sand_fall.gdshader"); material_override = _mat; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED; visible = false; extra_cull_margin = 4000.0
func floor_y(y: float) -> void: _y = y
func drop(p: Vector3, v: Vector3, wide: float) -> void:
	multimesh.set_instance_transform(_i, Transform3D(Basis(v, Vector3(_t, LIFE, randf()), Vector3(_y, wide, 0)), p)); _i = (_i + 1) % MOST; _last = _t
func tick(dt: float) -> void: _t += dt; visible = _t - _last < LIFE; if visible: _mat.set_shader_parameter("now", _t)
