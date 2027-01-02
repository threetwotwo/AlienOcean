## The storm's dress (SeaSurface.take): a mood with a storm over deep water puts the breaking sea on (WhiteWater, SprayParcels, a finer net), any other sea takes all of it off again, and a second storm builds nothing anew.
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_storm_dress.gd
extends SceneTree
var bad := 0; var w := WorldRoot.new(); var cam := Camera3D.new(); var n := 0; var calm := []; var storm := []
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _wears() -> Array:      # what the sea has on, without the touched water
	var s := w._surface; var o := []
	for m: ShaderMaterial in [s.top_mat, s.under_mat, s.under_map_mat]: o.append(SeaTouch._dry.get(m.shader, m.shader)); o.append(int(m.get_shader_parameter("nq")) if m.get_shader_parameter("nq") != null else SeaSurface.NQ)
	o.append((s.mesh_instance.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); return o
func _kids(c: Variant) -> int: return w._surface.get_children().filter(func(q: Node) -> bool: return is_instance_of(q, c) and not q.is_queued_for_deletion()).size()
func _initialize() -> void:
	root.size = Vector2i(320, 180); SkyMap.SIZE = Vector2i(512, 128); w.tide_on = false; w.floor_y = -4000.0; root.add_child(w); root.add_child(cam); w.attach_camera(cam); root.add_child(w.make_surface())
	cam.look_at_from_position(Vector3(0, w.water.level + 12.0, 0), Vector3(40, w.water.level + 2.0, 20)); w.apply(cam.position.y)
func _process(_d: float) -> bool:
	n += 1; w.apply(cam.position.y)
	if n == 16:
		calm = _wears(); w.set_sky_mood("storm", false); storm = _wears(); var s := w._surface
		_ok("SD1", (storm[0].code as String).contains("#define WHITE_HOLE") and (storm[2].code as String).contains("#define WHITE_HOLE") and storm[1] == SeaSurface.NQ * WhiteWater.net and storm[6] > calm[6] and _kids(WhiteWater) == 1 and _kids(SprayParcels) == 1 and s.fft.params.get("breakers", false), "a storm over deep water wears the breaking sea: net %d (was %d), %d corners (%d)" % [storm[1], calm[1], storm[6], calm[6]])
		_ok("SD2", not (calm[0].code as String).contains("#define WHITE_HOLE") and calm[1] == SeaSurface.NQ, "the everyday sea has none of it")
	if n == 40: print(w._surface.parcels.count()); _ok("SD3", int(w._surface.parcels.count().get_slice(" ", 1)) > 50, "its spray is in the air after 24 pictures"); if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT") + "/storm.png")
	if n == 30: cam.position.y -= 22.0
	if n == 33: _ok("SD8", not w._surface.parcels.visible, "an eye 10 m under the storm sees none of its spray"); cam.position.y += 22.0
	if n == 36: _ok("SD9", w._surface.parcels.visible, "over the water again it is there")
	if n == 41: w.set_sky_mood("", false); var back := _wears(); _ok("SD4", back == calm and _kids(WhiteWater) == 0 and _kids(SprayParcels) == 0, "after it the sea wears just what it wore before: programs %s, net %s, corners %s" % [back[0] == calm[0] and back[2] == calm[2] and back[4] == calm[4], back[1], back[6]])
	if n == 44: _ok("SD5", w._surface.fft.riders.is_empty() and SprayParcels.now == null, "no parcel is left behind"); w.set_sky_mood("storm", false); var again := _wears(); _ok("SD6", again == storm, "a second storm builds no program anew")
	if n == 46:      # the hours run from the calm into the storm: the sea between wears the storm's dress from the start, and its numbers move
		var P := SkyPass.new(); P._seas = [SkyPass._whole(SeaSpectrum.LAGOON), SkyPass._whole(SeaSpectrum.tank_storm(11, 40.0))]; P.a = {}; P.b = {}; P._low = {}; P._dusk = {}; P.p = 0.5; var m: Dictionary = P._mixed().sea; P.free()
		_ok("SD7", m.breakers is bool and m.breakers and m["break"] == SeaSpectrum.tank_storm(11, 40.0)["break"] and absf(m.U10 - 0.5 * (float(SeaSpectrum.LAGOON.U10) + float(SeaSpectrum.tank_storm(11, 40.0).U10))) < 0.01, "half way into a storm: wind %.1f m/s, breaking by the rule %s" % [m.U10, m.breakers])
		print("STORM DRESS ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true
	return false
