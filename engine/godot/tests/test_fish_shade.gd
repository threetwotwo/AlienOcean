## Fish in the shade of rock (look/creature_light.gdshaderinc creature_rock, adapters/godot/rock_shade.gd). A fish took only a quarter of the received shadow, so under a table coral it stood in
## three quarters of the sun, as if it had a lamp of its own (26 Dec 2026). Two pale bodies with the fish's own skin hang over sand at noon; a slab stands over the left one, then goes:
##   S1 under the slab at most half of its light in the open is left (without this shade it keeps most of the sun)
##   S2 the body in the open does not know that there is a slab: the same light within 2 %
##   S3 a level that lets scattered sun into its shadows ("shade_open") lets it reach the fish too: lighter than S1, darker than in the open
##   S4 with the light shafts switched off it is as dark as in S1, within 5 %, and stays so when she has swum on 30 m and back (the picture follows her)
## --fault takes the picture of the rock away: S1 must fail
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --resolution 320x180 --fixed-fps 15 -s res://tests/test_fish_shade.gd [-- --fault]
extends SceneTree
const WAIT := 40
var wr: WorldRoot; var cam: Camera3D; var slab: MeshInstance3D; var n := 0; var step := 0; var got := []; var bad := 0; var level := Node.new()

func _initialize() -> void:
	root.size = Vector2i(320, 180); wr = WorldRoot.new(); wr.floor_y = -9.0; root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); sand.mesh = pm; sand.position.y = -9.0; sand.material_override = _stone(); root.add_child(sand)
	slab = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(3.0, 0.3, 5.0); slab.mesh = b; slab.material_override = _stone(); slab.position = Vector3(-2.0, -5.4, -6.0); root.add_child(slab)
	for x: float in [-2.0, 2.0]:
		var f := MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.4; s.height = 0.8; f.mesh = s; f.position = Vector3(x, -7.0, -6.0)
		var m := ShaderMaterial.new(); m.shader = load("res://fish/giant.gdshader"); f.material_override = m; root.add_child(f); SeaFloorMap.mark_mover(f)
	cam.position = Vector3(0, -7.0, 0); wr.apply(cam.position.y)

func _stone() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33)); return m

func _bodies() -> Array:      # the mean linear light on each body's lit half
	var im := root.get_texture().get_image(); var out := []
	for x: float in [-2.0, 2.0]:
		var c := cam.unproject_position(Vector3(x, -6.68, -5.8)); var sum := 0.0
		for i in 9: for j in 5: sum += im.get_pixel(int(c.x) + i - 4, int(c.y) + j - 2).srgb_to_linear().get_luminance()
		out.append(sum / 45.0)
	if OS.get_environment("SHOT") != "": im.save_png("%s_%d.png" % [OS.get_environment("SHOT"), step])
	return out

func _say(id: String, ok: bool, what: String) -> void: print("[%s] %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)

func _process(_dt: float) -> bool:
	n += 1; wr.apply(cam.position.y)
	if "--fault" in OS.get_cmdline_user_args(): RenderingServer.global_shader_parameter_set(&"god_rock_o", Vector4.ZERO)
	if n < WAIT: return false
	n = 0
	match step:
		0: got.append(_bodies()); WorldRoot.set_light({"water": {"shade_open": 0.2}}, Transform3D.IDENTITY, level); wr.apply(cam.position.y)
		1: got.append(_bodies()); WorldRoot.drop_level_water(level); wr.god_rays = false; cam.position.x = 30.0
		2: cam.position.x = 0.0; step = 3; return false
		3: got.append(_bodies()); wr.god_rays = true; slab.position.y = -60.0; if wr._surface and wr._surface.floor_map: wr._surface.floor_map.refresh()
		4:
			got.append(_bodies()); var o: Array = got[3]; print("under / beside: with slab %s, scattered sun %s, no shafts %s, no slab %s" % got)
			_say("S1", got[0][0] < 0.5 * o[0], "under the slab %.2f of its light in the open" % (got[0][0] / o[0]))
			_say("S2", absf(got[0][1] / o[1] - 1.0) < 0.02, "beside it %.3f" % (got[0][1] / o[1]))
			_say("S3", got[1][0] > 1.05 * got[0][0] and got[1][0] < 0.8 * o[0], "with scattered sun %.2f" % (got[1][0] / o[0]))
			_say("S4", absf(got[2][0] / got[0][0] - 1.0) < 0.05, "shafts off, and back from 30 m: %.3f of S1" % (got[2][0] / got[0][0]))
			level.free(); quit(mini(bad, 1)); return true
	step += 1; return false
