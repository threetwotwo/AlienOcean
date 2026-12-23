## Slow gradients (night water, the deep, the sky) must not come out in flat plates of one level: the last step to 8 bits is dithered
## (project.godot, rendering/anti_aliasing/quality/use_debanding).
##   D1 the game's window has it on
##   D2 in a dark gradient that climbs some 11 levels over the picture's height, at most 10 % of the picture lies in plates (13 pixels and more of one single level). Not 0:
##      where the gradient passes a whole level the rounding has nothing to spread, a few rows in each step; 4 % here, 73 % without
##   D3 it is no more than rounding: no pixel is further than 1.5 levels from the mean of its row, which is one shade of the gradient
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_smooth_steps.gd [-- --fault]
##   --fault draws it without: D1 and D2 must fail
extends SceneTree
const SHADER := "shader_type spatial; render_mode unshaded, fog_disabled, cull_disabled, depth_test_disabled; void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 0.5, 1.0); } void fragment() { ALBEDO = vec3(0.004 + 0.0055 * (1.0 - SCREEN_UV.y)); }"
var n := 0

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	if "--fault" in OS.get_cmdline_user_args(): root.use_debanding = false
	var cam := Camera3D.new(); root.add_child(cam); cam.environment = Environment.new()      # as in the game: without an environment there is no last step to dither
	cam.environment.background_mode = Environment.BG_COLOR
	var q := QuadMesh.new(); q.size = Vector2(1, 1); q.custom_aabb = AABB(Vector3.ONE * -99.0, Vector3.ONE * 198.0)
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = SHADER
	var i := MeshInstance3D.new(); i.mesh = q; i.material_override = m; root.add_child(i)

func _process(_d: float) -> bool:
	n += 1
	if n < 6: return false
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
	var w := im.get_width(); var h := im.get_height(); var plates := 0; var far := 0.0; var seen := 0; var lo := 255; var hi := 0
	for y in range(8, h - 8, 4):
		var mean := 0.0
		for x in w: mean += float(im.get_pixel(x, y).g8) / w
		for x in range(8, w - 8, 4):
			var c := im.get_pixel(x, y).g8; var flat := true; seen += 1; lo = mini(lo, c); hi = maxi(hi, c); far = maxf(far, absf(c - mean))
			for d in range(-6, 7):
				if im.get_pixel(x + d, y).g8 != c or im.get_pixel(x, y + d).g8 != c: flat = false; break
			if flat: plates += 1
	var share := 100.0 * plates / seen; var bad := 0
	for t in [["D1 on in the game's window", root.use_debanding], ["D2 flat plates %.1f %% of the picture (levels %d to %d)" % [share, lo, hi], share <= 10.0 and hi - lo >= 6], ["D3 furthest from its row's shade %.2f levels" % far, far <= 1.5]]:
		print("PASS " if t[1] else "FAIL ", t[0]); bad += 0 if t[1] else 1
	quit(1 if bad else 0); return true
