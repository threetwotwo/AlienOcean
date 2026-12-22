## A clear sky seen from under a calm sea (look/sea_under.gdshader). Gary, 22 Dec 2026, on invented bright patches in the surface: "if there are no clouds then it
## should not look like there are clouds". Water shows sky only where a wave's facet turns inside the critical angle, 48.6 degrees off its normal: for a sea this calm
## (slope 0.05 to 0.08 root mean square) none of it when the eye looks up less than 25 degrees, all but the ripples' own specks from 55 degrees.
## Each view is drawn twice with the waves held still, its sky 60 x too bright and its sky black: a pixel that differs shows sky (a twentieth of it is enough), and those are
## counted by how steeply the eye looks up. (Counting white alone missed them: the water before them tints them.)
##   C1 noon, clear, wind 2.5 m/s, 1 m down: at most 0.3 % of the surface shows sky between 4 and 25 degrees      C2 at least 95 % between 55 and 70 degrees
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_clear_sky_surface.gd [-- --fault]
##   --fault: a steep swell that is not in the lagoon, a metre high and 6 m long: its slope is that of the invented patches: C1 must fail
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var n := 0; var part := 0; var bad := 0; var lit: Image

func _initialize() -> void:
	root.size = Vector2i(640, 360); root.use_taa = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); pm.subdivide_width = 200; pm.subdivide_depth = 200
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33))
	sand.mesh = pm; sand.material_override = m; sand.position.y = wr.water.level - 2.4; root.add_child(sand)
	_look(15.0)

func _look(up: float) -> void:
	cam.position = Vector3(0, wr.water.level - 1.0, 0); cam.rotation_degrees = Vector3(up, 20, 0); wr.set_fov(30.0); wr.apply(cam.position.y)
	Engine.time_scale = 1.0; _sky(60.0)

func _sky(k: float) -> void: RenderingServer.global_shader_parameter_set("water_snell", Vector2(k, 0.0))      # (0: the sun's own disc out, it is no cloud)

func _shows(lo: float, hi: float) -> float:   # share of pixels in the middle columns that show sky, of those whose ray looks up lo to hi degrees
	var im := root.get_texture().get_image(); var w := im.get_width(); var h := im.get_height(); var got := 0; var all := 0
	for y in h:
		var el := cam.rotation_degrees.x + rad_to_deg(atan((0.5 - (y + 0.5) / h) * 2.0 * tan(deg_to_rad(15.0))))
		if el < lo or el > hi: continue
		for x in range(w / 4, 3 * w / 4): all += 1; got += int(absf(im.get_pixel(x, y).get_luminance() - lit.get_pixel(x, y).get_luminance()) > 0.06)
	return 100.0 * got / maxi(all, 1)

func _say(ok: bool, t: String) -> void: print("PASS " if ok else "FAIL ", t); bad += int(not ok)

func _process(_d: float) -> bool:
	n += 1
	if n == 2 and "--fault" in OS.get_cmdline_user_args(): var p: Dictionary = wr.sea_params(); p.swell_hs = 1.0; p.swell_tp = 2.0; wr._surface.fft.set_params(p)
	if n == 40: Engine.time_scale = 0.0      # the waves stand still
	if n == 56:
		lit = root.get_texture().get_image(); _sky(0.0)
		if OS.get_environment("OUT") != "": lit.save_png("%s/clear_%d.png" % [OS.get_environment("OUT"), part + 1])
	if n < 72: return false
	n = 2; part += 1
	if part == 1: var s := _shows(4.0, 25.0); _say(s <= 0.3, "C1 looking up 4 to 25 degrees, %.2f %% of the surface shows sky (at most 0.3)" % s); _look(60.0); return false
	var s2 := _shows(55.0, 70.0); _say(s2 >= 95.0, "C2 looking up 55 to 70 degrees, %.1f %% shows sky (at least 95)" % s2)
	print("clear sky surface: ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true
