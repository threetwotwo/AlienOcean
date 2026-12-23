## A level's "clear" (WorldRoot.CLEAR_M, look/water_physics.gdshaderinc w_thin): the haze comes in over so many metres from the eye. Three black boards, 2, 5 and
## 12 m away, in the garden's water 9 m down, and the open water past them:
##   C1 the board 2 m away is at least 5 L* darker with it than without
##   C2 the open water stays within 5 L* of what it was: what is missing near the eye is a small part of all its haze
##   C3 the farther board is always the lighter one, with it and without
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_clear_near.gd [-- --fault]
##   --fault: only the silt comes in that way, as in the lagoon: C1 must fail
extends SceneTree
const FAR := [2.0, 5.0, 12.0]
var wr: WorldRoot; var cam: Camera3D; var n := 0; var got := []; var board := []

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	WorldRoot.set_light({"light": "sunny_garden", "water": {"depth": 9.0, "clear": 0.0}}, Transform3D.IDENTITY, self)
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 50.0; cam.position = Vector3(0, wr.water.level - 7.5, 0); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var black := StandardMaterial3D.new(); black.albedo_color = Color(0.02, 0.02, 0.02); black.metallic_specular = 0.0
	for i in 3:
		var b := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(0.22, 0.5) * FAR[i]; b.mesh = q; b.material_override = black; root.add_child(b); board.append(b)
		b.position = cam.position + Vector3((i - 1.5) * 0.36, 0.0, -1.0) * FAR[i]

func _l(im: Image, at: Vector3) -> float:
	var s := 0.0; var p := Vector2i(cam.unproject_position(at))
	for y in range(-10, 11): for x in range(-6, 7): s += im.get_pixel(p.x + x, p.y + y).srgb_to_linear().get_luminance() / 273.0
	return 116.0 * pow(s, 1.0 / 3.0) - 16.0 if s > 0.008856 else 903.3 * s

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(-1.0)
	if n == 40: WorldRoot.level_water["clear"] = 0.0 if "--fault" in OS.get_cmdline_user_args() else 2.0; wr.apply(-1.0)
	if n in [38, 80]:
		var im := root.get_texture().get_image(); var a := board.map(func(b: Node3D) -> float: return _l(im, b.global_position)); a.append(_l(im, board[2].global_position + cam.global_basis.x * 0.36 * FAR[2])); got.append(a)
		if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/clear_%d.png" % got.size())
	if n < 80: return false
	var a: Array = got[0]; var b: Array = got[1]; var ok := [a[0] - b[0] >= 5.0, absf(a[3] - b[3]) <= 5.0, a[0] < a[1] and a[1] < a[2] and b[0] < b[1] and b[1] < b[2]]
	print("L* of boards 2, 5, 12 m away and the open water: without %.1f %.1f %.1f %.1f, with %.1f %.1f %.1f %.1f" % (a + b))
	for i in 3: print("PASS" if ok[i] else "FAIL", " C", i + 1)
	quit(0 if ok == [true, true, true] else 1); return true
