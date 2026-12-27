## Fish in the shade of rock (look/creature_light.gdshaderinc creature_rock, adapters/godot/rock_shade.gd). A fish took only a quarter of the received shadow, so under a table coral it stood in
## three quarters of the sun, as if it had a lamp of its own (26 Dec 2026). Two pale bodies with the fish's own skin hang over sand at noon; a slab stands over the left one, then goes:
## What is measured is the sun's own light on its back: the brightest twelfth of the upper half over the middle of it, the highest of the last pictures (the sun comes through waves, in a moving net)
##   S1 under the slab there is no sun on it: at most 1.15, and in the open, slab gone, at least 1.25
##   S2 the body beside it has its sun, slab or no slab
##   S3 a level that lets scattered sun into its shadows ("shade_open"; all of it here) lets it reach the fish too
##   S4 with the light shafts switched off, and after she has swum 30 m away and back, there is still no sun under the slab (the rock's picture follows her)
## (cl_shadow 0.25 as every school fish wears it: the received shadow alone takes a quarter of the sun)
## --fault switches the shade off (as AO_FISH_SHADE=0 does): S1 must fail
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --resolution 320x180 --fixed-fps 15 -s res://tests/test_fish_shade.gd [-- --fault]
extends SceneTree
const WAIT := 40
var wr: WorldRoot; var cam: Camera3D; var slab: MeshInstance3D; var n := 0; var step := 0; var got := []; var bad := 0; var most := [0.0, 0.0]; var level := Node.new()

func _initialize() -> void:
	root.size = Vector2i(320, 180); wr = WorldRoot.new(); wr.floor_y = -9.0; root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); sand.mesh = pm; sand.position.y = -9.0; sand.material_override = _stone(); root.add_child(sand)
	slab = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(3.0, 0.3, 5.0); slab.mesh = b; slab.material_override = _stone(); slab.position = Vector3(-2.0, -5.4, -6.0); root.add_child(slab)
	for x: float in [-2.0, 2.0]:
		var f := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.4; s.height = 0.8; f.mesh = s; f.position = Vector3(x, -7.0, -6.0)
		var m := ShaderMaterial.new(); m.shader = load("res://fish/giant.gdshader"); m.set_shader_parameter("cl_shadow", 0.25); f.material_override = m; root.add_child(f); SeaFloorMap.mark_mover(f)
	cam.position = Vector3(0, -7.0, 0); wr.apply(cam.position.y)

func _stone() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33)); return m

func _bodies() -> Array:      # (the whale's skin, at rest, hangs these plain balls 0.69 m lower than they are placed)
	var im := root.get_texture().get_image(); var out := []; var r := 0.4 / 6.0 / tan(deg_to_rad(20.0)) * 0.5 * im.get_height() * 0.85
	for x: float in [-2.0, 2.0]:
		var c := cam.unproject_position(Vector3(x, -7.69, -6.0)) * im.get_height() / root.get_visible_rect().size.y; var l := []
		for i in range(-int(r), int(r) + 1): for j in range(-int(r), 0): if i * i + j * j < r * r: l.append(im.get_pixel(int(c.x) + i, int(c.y) + j).srgb_to_linear().get_luminance())
		l.sort(); var top := 0.0; var n_ := l.size() / 12
		for i in n_: top += l[-1 - i] / n_
		out.append(top / l[l.size() / 2])
	return out

func _say(id: String, ok: bool, what: String) -> void: print("[%s] %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)

func _process(_dt: float) -> bool:
	n += 1; wr.apply(cam.position.y)
	if "--fault" in OS.get_cmdline_user_args(): RenderingServer.global_shader_parameter_set(&"reef_fish_shade", 0.0)
	if n > WAIT - 16 and cam.position.x == 0.0:
		var b := _bodies(); for i in 2: most[i] = maxf(most[i], b[i])
	if n < WAIT: return false
	if OS.get_environment("SHOT") != "": root.get_texture().get_image().save_png("%s_%d.png" % [OS.get_environment("SHOT"), step])
	n = 0; var now := most; most = [0.0, 0.0]
	match step:
		0: got.append(now); WorldRoot.set_light({"water": {"shade_open": 1.0}}, Transform3D.IDENTITY, level); wr.apply(cam.position.y)
		1: got.append(now); WorldRoot.drop_level_water(level); wr.god_rays = false; cam.position.x = 30.0
		2: cam.position.x = 0.0; step = 3; return false
		3: got.append(now); wr.god_rays = true; slab.position.y = -60.0; if wr._surface and wr._surface.floor_map: wr._surface.floor_map.refresh()
		4:
			got.append(now); var o: Array = got[3]; print("under / beside: with slab %s, scattered sun %s, no shafts %s, no slab %s" % got)
			_say("S1", got[0][0] < 1.15 and o[0] > 1.25, "under the slab %.2f, in the open %.2f" % [got[0][0], o[0]])
			_say("S2", got[0][1] > 1.25 and o[1] > 1.25, "beside it %.2f, without it %.2f" % [got[0][1], o[1]])
			_say("S3", got[1][0] > 1.25, "with all the sun scattered into the shade %.2f" % got[1][0])
			_say("S4", got[2][0] < 1.15 and got[2][1] > 1.25, "no shafts, and back from 30 m: %.2f, beside it %.2f" % got[2])
			level.free(); quit(mini(bad, 1)); return true
	step += 1; return false
