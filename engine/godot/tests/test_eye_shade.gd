## The screen's contact shade (CORTAO, look/screen_ao.gdshaderinc) is worked out from the eye's picture, so only the eye's picture may wear it. The water's mirror and the
## floor map draw the same materials through cameras of their own; at the same place of their screen stands something else, and it got that thing's shade.
## The shade is set to full dark for the whole picture, then taken away, and what each camera drew is compared:
##   E1 the eye sees the sand darker with it (the shade does reach the materials: by 8 % here, most of the sand's light is the sun's, which it leaves alone)
##   E2 the mirror's image is the same with and without it, within 1 %
##   E3 the floor map's light too
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_eye_shade.gd [-- --fault]
##   --fault gives the shade the mirror's size, so the mirror takes it for its own: E2 must fail
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var sea: SeaSurface; var n := 0; var got := []

func _initialize() -> void:
	root.size = Vector2i(320, 180); SeaMirror.ON = true; SeaMirror.EVERY = 1
	wr = WorldRoot.new(); wr.floor_y = 0.0; root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); sea = wr.make_surface(); root.add_child(sea)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); pm.subdivide_width = 60; pm.subdivide_depth = 60; sand.mesh = pm
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	sand.material_override = m; root.add_child(sand)
	cam.position = Vector3(0, wr.water.level - 1.2, 0); wr.apply(cam.position.y)

func _shade(on: bool) -> void:
	var size := sea.mirror._vp.size if "--fault" in OS.get_cmdline_user_args() else root.size
	var im := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8); im.fill(Color(0.0, 0.5, 0.5, 1.0))
	RenderingServer.global_shader_parameter_set("cortao_ao", _keep(ImageTexture.create_from_image(im))); RenderingServer.global_shader_parameter_set("cortao_on", 1.0 if on else 0.0)
	sea.floor_map.refresh()

var _kept: Texture2D
func _keep(t: Texture2D) -> Texture2D: _kept = t; return t

func _mean(im: Image, from := 0.0) -> float:      # the mean light of a picture, from this share of its height down, where something is drawn
	var s := 0.0; var k := 0
	for y in range(int(im.get_height() * from), im.get_height(), 2):
		for x in range(0, im.get_width(), 2): var c := im.get_pixel(x, y); if c.a > 0.0: s += c.r + c.g + c.b; k += 1
	return s / maxi(k, 1)

func _process(_d: float) -> bool:
	n += 1; sea.fft.set_process(false)
	if n == 60: _shade(false)
	if n == 100 or n == 140:
		got.append([_mean(root.get_texture().get_image(), 0.75), _mean(sea.mirror._vp.get_texture().get_image()), _mean(sea.floor_map._vp_alb.get_texture().get_image())])
		_shade(true)
	if n < 141: return false
	var r := []; for i in 3: r.append(got[1][i] / maxf(got[0][i], 1e-6))
	var bad := 0
	for t in [["E1 the eye's sand with the shade over it: %.2f of what it is without" % r[0], r[0] < 0.97], ["E2 the mirror's image: %.3f (light %.0f)" % [r[1], got[0][1]], absf(r[1] - 1.0) < 0.01 and got[0][1] > 0.0], ["E3 the floor map's light: %.3f (light %.0f)" % [r[2], got[0][2]], absf(r[2] - 1.0) < 0.01 and got[0][2] > 0.0]]:
		print("PASS " if t[1] else "FAIL ", t[0]); bad += 0 if t[1] else 1
	quit(1 if bad else 0); return true
