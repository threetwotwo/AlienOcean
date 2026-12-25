## A thing thinner than a world place can tell apart, far from the world's origin (look/port_view.gdshaderinc PORT_VIEW_THIN, 25 Dec 2026).
##   TF1 two sheets 0.05 mm apart, as a fin's two faces, 600 m and 2,000 m out, turned as a fish turns: the eye sees the near one alone.
##       Planted: through PORT_VIEW, by way of each vertex's world place, the far one comes through in bricks.
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_thin_far.gd
extends SceneTree
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
void vertex() { vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; %s(wp) }
void fragment() { ALBEDO = COLOR.rgb; }
"""
const GAP := 0.00005
const OUT := [600.0, 2000.0]
var cam: Camera3D; var sheet: MeshInstance3D; var n := 0; var k := 0; var share := []

func _mesh() -> ArrayMesh:      # a fin's sheet, 4 cm, 24 x 24 cells, a little wavy, both faces
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in 2:
		st.set_color(Color.GREEN if face == 0 else Color.RED)
		for i in 24:
			for j in 24:
				for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
					var p := (Vector2(i, j) + q) / 24.0 - Vector2(0.5, 0.5); st.add_vertex(Vector3(p.x * 0.04, p.y * 0.04, 0.0015 * sin(9.0 * p.x + 4.0 * p.y) - GAP * face))
	return st.commit()

func _paint(way: String) -> ShaderMaterial:
	var s := Shader.new(); s.code = CODE % way; var m := ShaderMaterial.new(); m.shader = s; return m

func _set_up() -> void:
	var at := Vector3(OUT[k / 2], -2.0, 0.37 * OUT[k / 2]); sheet.material_override = _paint(["PORT_VIEW_THIN", "PORT_VIEW"][k % 2])
	sheet.transform = Transform3D(Basis(Vector3(0.3, 1.0, 0.1).normalized(), 0.6), at); cam.position = at + sheet.transform.basis.z * 0.12; cam.basis = sheet.transform.basis

func _initialize() -> void:
	root.size = Vector2i(320, 240); cam = Camera3D.new(); cam.fov = 26.0; cam.near = 0.05; cam.far = 4000.0; root.add_child(cam)
	sheet = MeshInstance3D.new(); sheet.mesh = _mesh(); sheet.custom_aabb = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18)); root.add_child(sheet); _set_up()

func _process(_d: float) -> bool:
	n += 1
	if n < 6: return false
	n = 0; var im := root.get_texture().get_image(); var red := 0; var green := 0
	for y in im.get_height():
		for x in im.get_width():
			var c := im.get_pixel(x, y); red += int(c.r > 0.4 and c.g < 0.3); green += int(c.g > 0.4 and c.r < 0.3)
	share.append(float(red) / maxi(red + green, 1) if red + green > 5000 else -1.0); k += 1
	if k < 2 * OUT.size(): _set_up(); return false
	var ok: bool = share[0] == 0.0 and share[2] == 0.0 and share[1] > 0.001 and share[3] > 0.02
	print("%s  TF1 two faces %.2f mm apart, 600 and 2,000 m from the origin: the far one never comes through; planted: by way of the world place it does  %s" % ["PASS" if ok else "FAIL", GAP * 1000.0, share])
	quit(0 if ok else 1); return true
