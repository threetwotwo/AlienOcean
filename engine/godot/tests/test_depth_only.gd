## A camera whose picture is read for its depths alone does not paint (adapters/godot/depth_only_effect.gd). A ball, a cut-out card and a box with a bright material:
##   DO1 its colours stay empty: nothing was painted (the same camera without the effect paints them)
##   DO2 its depths are the very same: a quad that writes the depth out gives the same picture with the effect and without, dot for dot
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_depth_only.gd [-- --fault]
##   --fault leaves the depths aside: DO2 must fail
extends SceneTree
const QUAD := "shader_type spatial; render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D d : hint_depth_texture, filter_nearest; void vertex() { POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0); }
void fragment() { float z = texture(d, SCREEN_UV).r; ALBEDO = vec3(z, z > 0.0 ? 1.0 : 0.0, 0.0); ALPHA = 1.0; }"
const CUT := "shader_type spatial; void fragment() { if (fract(UV.x * 5.0) > 0.5) discard; ALBEDO = vec3(1.0, 0.3, 0.1); EMISSION = vec3(1.0); }"
var vps: Array[SubViewport] = []; var n := 0; var bad := 0

func _initialize() -> void:
	var w := World3D.new()
	for k in 4:      # with the effect, without; the same two with the quad
		var vp := SubViewport.new(); vp.size = Vector2i(200, 120); vp.use_hdr_2d = true; vp.transparent_bg = true; vp.world_3d = w; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam := Camera3D.new(); cam.position = Vector3(0, 0, 2.4); cam.environment = Environment.new(); cam.compositor = Compositor.new(); cam.cull_mask = 1 | (2 if k >= 2 else 0); vp.add_child(cam); root.add_child(vp); vps.append(vp)
		if k % 2 == 0: DepthOnlyEffect.on(cam); if "--fault" in OS.get_cmdline_user_args(): cam.compositor.compositor_effects = [cam.compositor.compositor_effects[0]]
	var m := StandardMaterial3D.new(); m.emission_enabled = true; m.emission = Color(1, 0.5, 0.2); var c := ShaderMaterial.new(); c.shader = Shader.new(); c.shader.code = CUT; var q := ShaderMaterial.new(); q.shader = Shader.new(); q.shader.code = QUAD
	for r in [[SphereMesh.new(), Vector3(-1.2, 0, 0), m, 1], [BoxMesh.new(), Vector3(1.4, 0.2, -1), m, 1], [QuadMesh.new(), Vector3(0.1, 0, 0.5), c, 1], [QuadMesh.new(), Vector3.ZERO, q, 2]]:
		var i := MeshInstance3D.new(); i.mesh = r[0]; i.position = r[1]; i.material_override = r[2]; i.layers = r[3]; i.extra_cull_margin = 16000.0 if r[3] == 2 else 0.0; vps[0].add_child(i)

func _process(_d: float) -> bool:
	n += 1; if n < 30: return false
	var p := vps.map(func(v): return v.get_texture().get_image()); var painted := [0, 0]; var off := 0; var seen := 0
	for y in 120:
		for x in 200:
			for k in 2: var c: Color = p[k].get_pixel(x, y); painted[k] += int(c.a > 0.01 or c.r > 0.01)
			off += int(p[2].get_pixel(x, y) != p[3].get_pixel(x, y)); seen += int(p[3].get_pixel(x, y).g > 0.5)
	if OS.get_environment("OUT") != "": for k in 4: p[k].save_exr(OS.get_environment("OUT").path_join("do%d.exr" % k))
	_say("DO1", "painted %d dots with the effect, %d without" % painted, painted[0] == 0 and painted[1] > 2000)
	_say("DO2", "%d of %d dots with a depth differ" % [off, seen], off == 0 and seen > 2000 and seen == painted[1])
	print("== DEPTH ONLY: ", "ALL GREEN" if bad == 0 else "%d FAILURES" % bad); quit(bad); return true
func _say(id: String, what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1
