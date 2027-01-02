## Above the reef light's grid stands open water (look/reef_light.gdshaderinc reef_over): a floor 45 m down, a small grey body 9 m under the surface, drawn with the grid and without it, as rock reads it
## (w_fill_here) and as a fish does (live_sides). Until 2 Jan 2027 it got the light of the grid's top layer, 42 m down, and schools lost their silver half a second after every start.
## A1 as rock: within 3 % of open water. A2 as a fish: every side at least .97. A3: near the ground, between two walls, the grid still has its say. (Before the cure: A1 .57 to 1.94, A2 .57.)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_reef_light_above.gd
extends SceneTree
const DEEP := 45.0; const UP := 36.0
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
uniform int ask; uniform vec3 at;
void vertex() { POSITION = PROJECTION_MATRIX[3][3] > 0.5 ? vec4(2.0, 2.0, 2.0, 1.0) : vec4(UV * 2.0 - 1.0, 1.0, 1.0); }      // (the floor map's cameras look straight down: to them this sheet was ground)
void fragment() {
	float z = max(water_y - at.y, 0.0); vec3 n = vec3(0.0, UV.x < 0.5 ? 1.0 : -1.0, 0.0), r;
	if (ask == 2) r = vec3(1.0);      // the card: what open water's light reads in this picture, the camera's exposure in it
	else if (ask == 0) r = w_fill_here(at, n, z, 0.5 + 0.5 * n.y) / max(w_ratio_at(z, 0.5 + 0.5 * n.y), vec3(1e-6));
	else { vec3 e[6]; live_sides(at, e); r = e[0]; for (int i = 1; i < 6; i++) r = min(r, e[i]); }
	ALBEDO = clamp(r * 0.5, 0.0, 1.0);
}"""
var wr; var cam: Camera3D; var fm: SeaFloorMap; var m := ShaderMaterial.new(); var n := 0; var k := 0; var bad := 0
var card := 1.0; var ASK := [["card", 2, 0.0], ["A1 as rock, 36 m over the floor", 0, UP], ["A2 as a fish, 36 m over the floor", 1, UP], ["A3 between the walls", 0, 0.4]]

func _box(lo: Vector3, hi: Vector3) -> void:
	var i := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = hi - lo; i.mesh = b; i.position = (lo + hi) * .5; var g := StandardMaterial3D.new(); g.albedo_color = Color(.4, .4, .4); i.material_override = g; root.add_child(i)

func _initialize() -> void:
	root.size = Vector2i(64, 32); wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.floor_y = LagoonWaterField.SURFACE_Y - DEEP
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); cam.position = Vector3(0, wr.floor_y + UP, 0)
	var y: float = wr.floor_y; _box(Vector3(-60, y - 1, -60), Vector3(60, y, 60)); _box(Vector3(-3, y, -1.6), Vector3(3, y + 2.2, -0.6)); _box(Vector3(-3, y, 0.6), Vector3(3, y + 2.2, 1.6))
	SeaFloorMap.UNDER_ON = true; fm = SeaFloorMap.new(); root.add_child(fm); wr.set_reef_light(true)

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(cam.position.y); wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0
		var sh := Shader.new(); sh.code = CODE; m.shader = sh; var q := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.material = m; q.mesh = qm; q.extra_cull_margin = 1e4; root.add_child(q); q.position = cam.position + Vector3(0, 0, -2)
		fm.set_ambient(wr._floor_amb, wr._rl_s.sand_nits)
	if n < 2: return false
	if wr.under_quad: wr.under_quad.layers = 0
	fm.follow(cam.position); wr.reef_light.step(fm, cam.position, wr._rl_s)
	m.set_shader_parameter("ask", ASK[k][1]); m.set_shader_parameter("at", Vector3(0, wr.floor_y + ASK[k][2], 0))
	if n < 64 or n % 6 != 0: return false
	var im := root.get_texture().get_image(); var a := im.get_pixel(16, 16).srgb_to_linear() * 2.0; var b := im.get_pixel(48, 16).srgb_to_linear() * 2.0
	var lo := minf(minf(minf(a.r, a.g), a.b), minf(minf(b.r, b.g), b.b)); var hi := maxf(maxf(maxf(a.r, a.g), a.b), maxf(maxf(b.r, b.g), b.b))
	if k == 0: card = lo; k = 1; return false
	lo /= card; hi /= card; var ok: bool = [lo > 0.97 and hi < 1.03, lo > 0.97, hi > 1.1 or lo < 0.9][k - 1]; if not ok: bad += 1
	print("%-4s %s: %.3f to %.3f of open water's light" % ["ok" if ok else "FAIL", ASK[k][0], lo, hi]); k += 1
	if k < ASK.size(): return false
	print("reef light above its grid: %s" % ("PASS" if bad == 0 else "FAIL")); quit(1 if bad else 0); return true
