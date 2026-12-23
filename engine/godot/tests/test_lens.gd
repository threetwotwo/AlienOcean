## The film camera's lens (look/underwater_view.gdshader lens_light, WorldRoot.LENS_MM).
##   L1 its soft disc never reaches past the picture's edge: a bright wall along the right edge leaves the left edge as it is without the wall
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_lens.gd [-- --fault]
##   --fault: looks past the edge count and come round from the other side, as until 23 Dec: L1 must fail
extends SceneTree
const LIMIT := 2.0            # of 255
const EDGE := 4               # columns
var wr: WorldRoot; var cam: Camera3D; var wall: MeshInstance3D; var n := 0; var without: Image

func _fault(m: ShaderMaterial) -> void:
	var sh := Shader.new(); sh.code = m.shader.code.replace("if (at != clamp(at, vec2(0.0), vec2(1.0))) continue;", "at = fract(at);")
	if sh.code == m.shader.code: print("FAIL the fault could not be planted")
	m.shader = sh

func _initialize() -> void:
	root.size = Vector2i(960, 540); WorldRoot.LENS_MM = 12.0; WorldRoot.LENS_FOCUS_M = 0.4
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 45.0; wr.attach_camera(cam); cam.position = Vector3(0, wr.water.level - 2.0, 0)
	var back := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(20, 12); back.mesh = q; back.position = Vector3(0, 0, -3); cam.add_child(back)
	var grey := StandardMaterial3D.new(); grey.albedo_color = Color(0.3, 0.3, 0.3); back.material_override = grey
	wall = MeshInstance3D.new(); var b := QuadMesh.new(); b.size = Vector2(1, 6); wall.mesh = b; cam.add_child(wall)
	var red := StandardMaterial3D.new(); red.albedo_color = Color(0.9, 0.1, 0); red.emission_enabled = true; red.emission = Color(1, 0.1, 0); red.emission_energy_multiplier = 20000.0; wall.material_override = red
	wall.visible = false

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(cam.position.y)
		if "--fault" in OS.get_cmdline_user_args(): _fault(wr.under_mat)
	if n == 60:
		without = root.get_texture().get_image(); wall.visible = true
		wall.position = cam.to_local(cam.project_position(Vector2(root.size.x - 24.0, root.size.y / 2.0), 2.5)) + Vector3(0.5, 0, 0)   # its left side 24 pixels inside the right edge
	if n < 100: return false
	var im := root.get_texture().get_image(); var w := im.get_width(); var worst := 0.0; var right := 0.0
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/lens.png")
	for x in EDGE:
		var s := 0.0; var t := 0.0
		for y in im.get_height():
			var a := im.get_pixel(x, y); var c := without.get_pixel(x, y); s += absf(a.r - c.r) + absf(a.g - c.g) + absf(a.b - c.b)
			var e := im.get_pixel(w - 1 - x, y); var f := without.get_pixel(w - 1 - x, y); t += absf(e.r - f.r) + absf(e.g - f.g) + absf(e.b - f.b)
		worst = maxf(worst, s / im.get_height() * 255.0); right = maxf(right, t / im.get_height() * 255.0)
	var ok := worst <= LIMIT and right > 30.0
	print("PASS" if ok else "FAIL", " L1 a wall at the right edge changes the left edge by %.2f of 255 (limit %.0f), the right edge by %.0f (it must be seen: over 30)" % [worst, LIMIT, right]); quit(0 if ok else 1); return true
