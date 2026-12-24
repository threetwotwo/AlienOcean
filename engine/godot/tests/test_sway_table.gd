## The current's push on the plants, read from a table that is drawn once a frame, is the push itself (60 fps thread, 24 Dec 2026): look/water_sway_table.gdshader against the 28
## waves added up, in the shaders' own words (look/water_sway.gdshaderinc with SWAY_SUM) and on the CPU (PlantSway.tip).
##   T1 the sum in the shader is the CPU's                                              T2 the table is the sum, for leaves near and far, stiff and soft: under 1.5 mm off, 0.4 mm on average
##   T3 a frame ago as well (what the smoothing over frames looks back at)               T4 the eye swims on: a leaf that stands still does not move for it
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_sway_table.gd [-- late]   (late: the table is a frame behind: T2 must fail)
extends SceneTree

const N := 64
const ASK := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\n%s#include \"res://look/water_sway.gdshaderinc\"\nuniform float look; uniform vec2 mid;\nvoid fragment() {\n	vec2 px = floor(UV * 64.0), r = fract(px * vec2(0.7548777, 0.5698403) + px.yx * 0.31);\n	COLOR = vec4(water_sway_ago(mid + (r - 0.5) * 80.0, 0.45 * exp(px.x / 63.0 * 2.7), look), r);\n}\n"
var bad := 0
func _ok(n: String, good: bool, s: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", n, s]); bad += int(not good)
func _initialize() -> void: _run.call_deferred()

func _ask(sum: bool) -> Array:
	var v := SubViewport.new(); v.size = Vector2i(N, N); v.use_hdr_2d = true; v.transparent_bg = true; v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var r := ColorRect.new(); r.size = Vector2(N, N); var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = ASK % ("#define SWAY_SUM\n" if sum else ""); r.material = m; v.add_child(r); return [v, m]

func _run() -> void:
	WorldRoot.declare_globals(); var late := "late" in OS.get_cmdline_user_args(); var w := LagoonWaterField.new(); w.set_clock(9.0); var s := PlantSway.new(w.flow)
	var a := _ask(false); var b := _ask(true); var got := {}
	for q in [["now", 700.0, 0.0, Vector3.ZERO], ["ago", 700.0, -0.02, Vector3.ZERO], ["moved", 700.0, 0.0, Vector3(7.3, 1.0, -5.6)]]:
		var u := s.uniforms(q[1])
		for m: ShaderMaterial in [a[1], b[1]]: m.set_shader_parameter("sway_k", u[0]); m.set_shader_parameter("sway_u", u[1]); m.set_shader_parameter("sway_mean", u[2]); m.set_shader_parameter("look", q[2]); m.set_shader_parameter("mid", Vector2(3.0, -2.0))
		WaterSwayTable.write(s.uniforms(q[1] - 0.05) if late else u, -0.02, q[3]); await process_frame; await process_frame; await RenderingServer.frame_post_draw
		got[q[0]] = [a[0].get_texture().get_image(), b[0].get_texture().get_image()]
	var off := func(x: Image, y: Image) -> Array:
		var most := 0.0; var sum := 0.0
		for j in N: for i in N: var p := x.get_pixel(i, j); var q := y.get_pixel(i, j); var d := Vector2(p.r - q.r, p.g - q.g).length() * 1000.0; most = maxf(most, d); sum += d * d
		return [most, sqrt(sum / (N * N))]
	var cpu := 0.0; var size := 0.0
	for j in range(0, N, 5): for i in range(0, N, 5):
		var p: Color = got.now[1].get_pixel(i, j); var r := Vector2(fposmod(i * 0.7548777 + j * 0.31, 1.0), fposmod(j * 0.5698403 + i * 0.31, 1.0)); var t := s.tip(Vector2(3.0, -2.0) + (r - Vector2.ONE * 0.5) * 80.0, 700.0, 0.45 * exp(i / 63.0 * 2.7))
		cpu = maxf(cpu, Vector2(p.r, p.g).distance_to(t) * 1000.0); size = maxf(size, t.length() * 1000.0)
	_ok("T1", cpu < 0.5 and size > 40.0, "the shader's sum is at most %.2f mm from the CPU's, of up to %.0f mm" % [cpu, size])
	var e: Array = off.call(got.now[0], got.now[1]); _ok("T2", e[0] < 1.5 and e[1] < 0.4, "the table is at most %.2f mm from the sum, %.2f mm on average" % e)
	e = off.call(got.ago[0], got.ago[1]); var step: Array = off.call(got.ago[1], got.now[1]); _ok("T3", e[0] < 1.5 and e[1] < 0.4 and step[0] > 0.8, "a frame ago: at most %.2f mm, %.2f mm on average (the water moved a plant by up to %.2f mm)" % [e[0], e[1], step[0]])
	var by := off.call(got.now[0], got.moved[0]) as Array; _ok("T4", by[0] < 0.3, "the eye 9 m further: a plant is drawn at most %.2f mm from where it was" % by[0])
	print("SWAY_TABLE ", "ALL GREEN" if bad == 0 else "FAILURES"); quit(1 if bad else 0)
