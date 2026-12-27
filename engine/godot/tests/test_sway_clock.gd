## Plants that sway know which frame they are asked for (hero corals thread, 26 Dec 2026). TAA follows a moving edge only when the shader gives this frame's place in the drawn frame and last
## frame's place in the engine's look back (look/water_sway.gdshaderinc sway_ago). WaterSway reads the renderer's TIME once, in steps of 1/4096 s; the rounding must cost neither answer.
##   K1 begun in the very first drawn frame, the clock is known (it read as -0.0001 s = "not known", and no fan or grass looked back in that session)
##   K2 the drawn frame is "now", exactly 0, with the clock right, 0.12 ms behind and 0.12 ms ahead (ahead, it answered with last frame's place)
##   K3 a frame earlier is the look back, right to a quarter of a millisecond
## Run (needs a Vulkan device): xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tests/test_sway_clock.gd
extends SceneTree
const ASK := "shader_type canvas_item;\nrender_mode unshaded, blend_disabled;\n#include \"res://look/water_sway.gdshaderinc\"\nuniform float dt;\nvoid fragment() { COLOR = vec4(sway_ago(TIME) * 100.0, sway_ago(TIME - dt), water_sway(vec2(0.0), sway_tau).x, 1.0); }"
const DT := 1.0 / 30.0
var t := 100.0
var bad := 0

func _init() -> void: _go.call_deferred()
func _ok(n: String, good: bool, s: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", n, s]); bad += int(not good)

func _go() -> void:
	if RenderingServer.get_rendering_device() == null: print("FAIL no Vulkan device"); quit(1); return
	WorldRoot.declare_globals(); var field := LagoonWaterField.new(); field.set_clock(9.0)
	var v := SubViewport.new(); v.size = Vector2i(4, 4); v.use_hdr_2d = true; v.disable_3d = true; v.transparent_bg = true; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(v)
	var r := ColorRect.new(); r.size = Vector2(4, 4); var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = ASK; m.set_shader_parameter("dt", DT); r.material = m; v.add_child(r)
	var ws := WaterSway.new(); ws.flow = field.flow
	ws.time_fn = func(): return t
	root.add_child(ws); WaterSway.join(m, 0.4)
	process_frame.connect(func(): t += DT)
	for f in 12: await process_frame
	_ok("K1", ws.drawn_at >= 0.0 and float(m.get_shader_parameter("sway_rate")) > 0.99, "TIME %.4f, game seconds a second %.3f" % [ws.drawn_at, float(m.get_shader_parameter("sway_rate"))])
	if bad > 0: print("the clock is not known: K2 and K3 not asked"); quit(1); return
	for off in [0.0, -0.00012, 0.00012]:
		ws.drawn_at += off
		for f in 4: await process_frame
		await RenderingServer.frame_post_draw
		var c := v.get_texture().get_image().get_pixel(1, 1); ws.drawn_at -= off
		_ok("K2", c.r == 0.0, "clock off by %+.2f ms: the drawn frame lies %.3f ms from now" % [off * 1000.0, c.r * 10.0])
		_ok("K3", absf(c.g + DT) < 0.0003, "the look back lies %.2f ms ago, a frame is %.2f" % [-c.g * 1000.0, DT * 1000.0])
	print("sway clock: ", "PASS" if bad == 0 else "FAIL"); quit(int(bad > 0))
