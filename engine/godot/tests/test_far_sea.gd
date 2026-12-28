## The far sea from under water (look/sea_waves.gdshaderinc sea_vertex_world): a swimmer looks level all round. The surface overhead may not come down below
## the horizon, and the water there must change gradually: no bar, no line.
##   H1 from 3 places, 4 ways each: the largest jump in blue from one row of pixels to the next, near the horizon, over blocks of 24 columns
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_far_sea.gd [-- --fault]
##   --fault: a straight bar of a slightly bluer blue at eye level, three pixels high, as it was seen in the swimmer views until 23 Dec: H1 must fail
##   It is laid over the picture. Its cause of then, the sea bent down for an eye under it (sea_bends), no longer shows even bent a hundred times as much: today's haze takes the surface away long
##   before it is that far off. So this test watches the picture, not that line of the shader
extends SceneTree
const LIMIT := 4.0            # of 255
const AT := [Vector2(-3.9, -1.6), Vector2(60, 0), Vector2(0, 90)]
var wr: WorldRoot; var cam: Camera3D; var n := 0; var i := 0; var worst := 0.0; var where := ""

func _fault() -> void:
	var over := CanvasLayer.new(); root.add_child(over); var bar := ColorRect.new(); bar.color = Color(0.0, 0.0, 1.0, 0.12); bar.position = Vector2(0, root.size.y / 2 + 3); bar.size = Vector2(root.size.x, 3); over.add_child(bar)

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 45.0; wr.attach_camera(cam); var sea := wr.make_surface(); root.add_child(sea)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(3000, 3000); sand.mesh = pm; sand.position.y = wr.water.level - 60.0   # deep: over shallow sand the floor hides what comes down
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.8, 0.76, 0.68); sand.material_override = m; root.add_child(sand)
	if "--fault" in OS.get_cmdline_user_args(): _fault()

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
