## The far sea from under water (look/sea_waves.gdshaderinc sea_vertex_world): a swimmer looks level all round. The surface overhead may not come down below
## the horizon, and the water there must change gradually: no bar, no line.
##   H1 from 3 places, 4 ways each: the largest jump in blue from one row of pixels to the next, near the horizon, over blocks of 24 columns
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_far_sea.gd [-- --fault]
##   --fault: the sea bends down with distance for an eye under it too, as until 23 Dec (a straight blue bar, seen in the swimmer views): H1 must fail
extends SceneTree
const LIMIT := 4.0            # of 255
const AT := [Vector2(-3.9, -1.6), Vector2(60, 0), Vector2(0, 90)]
var wr: WorldRoot; var cam: Camera3D; var n := 0; var i := 0; var worst := 0.0; var where := ""

func _fault(m: ShaderMaterial) -> void:
	var bend := FileAccess.get_file_as_string("res://look/sea_waves.gdshaderinc").replace("* sea_bends(cam.z - surf)", "")
	var sh := Shader.new(); sh.code = m.shader.code.replace("#include \"res://look/sea_waves.gdshaderinc\"", bend); m.shader = sh
	if not "SEA_CURVE_M) ;" in sh.code: print("FAIL the fault could not be planted")

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 45.0; wr.attach_camera(cam); var sea := wr.make_surface(); root.add_child(sea)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); sand.mesh = pm; sand.position.y = wr.water.level - 60.0   # deep: over shallow sand the floor hides what comes down
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.8, 0.76, 0.68); sand.material_override = m; root.add_child(sand)
	if "--fault" in OS.get_cmdline_user_args(): _fault(sea.under_mat)

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(-1.0)
	var p: Vector2 = AT[i / 4]; cam.position = Vector3(p.x, wr.water.level - 0.75, p.y); cam.rotation_degrees = Vector3(0, 90.0 * (i % 4), 0)
	if n % 6 != 5: return false
	var im := root.get_texture().get_image(); if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/h_%02d.png" % i)
	var mid := im.get_height() / 2; var last := []
	for y in range(mid - 12, mid + 13):
		var row := []
		for b in im.get_width() / 24:
			var s := 0.0
			for x in 24: s += im.get_pixel(b * 24 + x, y).b
			row.append(s / 24.0 * 255.0)
		if not last.is_empty(): for b in row.size(): if absf(row[b] - last[b]) > worst: worst = absf(row[b] - last[b]); where = "place %d, %d degrees, row %d, block %d" % [i / 4, 90 * (i % 4), y - mid, b]
		last = row
	i += 1
	if i < AT.size() * 4: return false
	print("PASS" if worst <= LIMIT else "FAIL", " H1 the largest step at the horizon %.1f of 255 (limit %.0f): %s" % [worst, LIMIT, where]); quit(0 if worst <= LIMIT else 1); return true
