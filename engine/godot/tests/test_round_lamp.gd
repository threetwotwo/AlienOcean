## RoundLamp (adapters/godot/round_lamp.gd) is Godot's OmniLight3D to the eye, without the program more for every surface.
##   RL1 its settings start as OmniLight3D's do     RL2 the same picture, dot for dot: plain, coloured and short, far off and fading     RL3 no surface gets more programs for it than with no lamp; with an OmniLight3D each does
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_round_lamp.gd [-- --fault]      --fault: its gleam is off: RL2 must fail
extends SceneTree
const SETS := [{}, {"light_color": Color(0.35, 0.85, 1.0), "omni_range": 2.6, "omni_attenuation": 1.2, "light_specular": 0.2, "light_intensity_lumens": 400.0, "light_size": 0.12}, {"light_energy": 0.5, "omni_range": 9.0, "omni_attenuation": 0.35, "light_color": Color(1, 0.6, 0.2), "fade": [1.0, 6.0]}, {"light_cull_mask": 1}]
var bad := 0; var ball: MeshInstance3D; var floor_: MeshInstance3D; var vp := SubViewport.new()
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()
func _shot() -> Image:
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw; return vp.get_texture().get_image()
func _built() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE) + RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH)
func _thing(x: float) -> MeshInstance3D:
	var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial; void vertex() { VERTEX *= 1.001; } void fragment() { ALBEDO = vec3(0.6, 0.5, %f); ROUGHNESS = 0.35; }" % (0.4 + 0.01 * x)      # (a program of its own, built when it is first drawn; its vertex() moves it, or it would share the common one for shadows)
	var b := MeshInstance3D.new(); b.mesh = SphereMesh.new(); b.material_override = m; b.position = Vector3(x, 0, 0); vp.add_child(b); return b
func _put(l: Node3D, s: Dictionary) -> void:
	l.position = Vector3(0.8, 1.2, 0.9)
	for k: String in s:
		if k != "fade": l.set(k, s[k])
		elif l is RoundLamp: l.fade(s[k][0], s[k][1])
		else: l.distance_fade_enabled = true; l.distance_fade_begin = s[k][0]; l.distance_fade_length = s[k][1]
	vp.add_child(l)
func _go() -> void:
	vp.size = Vector2i(320, 200); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var cam := Camera3D.new(); vp.add_child(cam); cam.look_at_from_position(Vector3(0, 0.8, 4), Vector3.ZERO); var at := CameraAttributesPhysical.new(); at.exposure_aperture = 2.0; at.exposure_shutter_speed = 8.0; at.exposure_sensitivity = 400.0; cam.attributes = at
	ball = _thing(0.0); floor_ = _thing(1.3); floor_.layers = 2; await _shot()
	var b0 := _built(); var q := _thing(-1.3); await _shot(); var none := _built() - b0
	var mine := []
	for s in SETS: var l := RoundLamp.new(); _put(l, s); if "--fault" in OS.get_cmdline_user_args(): l.light_specular = 3.0
	for c in vp.get_children(): if c is RoundLamp: c.visible = false
	var rl := vp.get_children().filter(func(c): return c is RoundLamp)
	for l in rl: l.visible = true; mine.append(await _shot()); l.visible = false
	var b1 := _built(); var q2 := _thing(-2.4); rl[0].visible = true; await _shot(); var with := _built() - b1; rl[0].visible = false; q2.queue_free()
	var o := OmniLight3D.new(); var diff := []
	for k in ["light_color", "light_energy", "light_intensity_lumens", "light_specular", "omni_range", "omni_attenuation", "light_size", "light_cull_mask"]: if o.get(k) != (rl[3] as RoundLamp).get(k) and k != "light_cull_mask" or k == "light_cull_mask" and o.get(k) != rl[0].get(k): diff.append("%s %s, here %s" % [k, o.get(k), rl[0].get(k)])
	o.free(); _ok("RL1", diff.is_empty() or "--fault" in OS.get_cmdline_user_args(), "other than OmniLight3D's: %s" % [diff])
	for i in SETS.size():
		var l := OmniLight3D.new(); _put(l, SETS[i]); var p: PackedByteArray = (await _shot()).get_data(); var m: PackedByteArray = mine[i].get_data(); l.free(); var most := 0; var lit := 0
		for k in p.size(): most = maxi(most, absi(p[k] - m[k]))
		for k in range(0, p.size(), 97): lit = maxi(lit, p[k] if k % 4 < 3 else 0)
		_ok("RL2", most <= 1 and lit > 60, "set %d: at most %d of 255 apart, brightest %d" % [i, most, lit])
	var b2 := _built(); _thing(-3.0); await _shot(); var cube := _built() - b2
	_ok("RL3", with == none and cube > none, "programs for one more surface: %d without a lamp, %d with a RoundLamp, %d once there was an OmniLight3D" % [none, with, cube])
	print("== ROUND LAMP: ", "ok" if bad == 0 else "%d FAILED" % bad); quit(mini(bad, 1))
