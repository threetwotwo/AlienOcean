## The storm's net in blocks (SeaNet): from every eye the very same picture as the whole net gives, with a third of its triangles or less; and one side of the sea where one is enough (SeaSurface.BY_M).
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sea_net.gd
extends SceneTree
var bad := 0; var w := WorldRoot.new(); var cam := Camera3D.new(); var n := 0; var i := 0; var s: SeaSurface; var net: SeaNet; var whole: ArrayMesh; var a: Image; var b: Image
const EYES := [[18.0, 20.0, -0.15, 0.0], [14.0, 200.0, -0.05, 0.1], [45.0, 75.0, -0.5, 0.0], [60.0, 310.0, -1.5, 0.0], [-12.0, 20.0, 0.45, 0.0], [-12.0, 140.0, 0.1, 0.35], [-30.0, 250.0, 1.5, 0.0], [0.5, 40.0, 0.0, 0.0]]      # m over the still level, heading, pitch and roll (radians)
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	root.size = Vector2i(480, 270); SkyMap.SIZE = Vector2i(512, 128); w.tide_on = false; w.motes = false; w.floor_y = -4000.0; root.add_child(w); root.add_child(cam); w.attach_camera(cam); root.add_child(w.make_surface()); cam.position.y = w.water.level + 12.0; cam.far = 20000.0
	w.apply(cam.position.y); w.set_sky_mood("storm", false); s = w._surface; if w.rain: w.rain.set_now(0.0)      # (it compares two pictures taken one after the other: falling rain and drifting specks are never twice the same, 2 Jan 2027)
	whole = SeaSurface.ring_mesh(SeaSurface.NQ * WhiteWater.net, SeaSurface.LEVELS - int(log(WhiteWater.net) / log(2.0)), SeaSurface.D0)
func _look(k: int) -> void:
	var e: Array = EYES[k]; var y: float = w.water.level + e[0]; if absf(e[0]) < 1.0: y += s.fft.height_at(3.0, 5.0)
	cam.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(e[1])) * Basis(Vector3.RIGHT, e[2]) * Basis(Vector3.BACK, e[3]), Vector3(3.0, y, 5.0)); w.apply(y)
func _process(_d: float) -> bool:
	n += 1
	if n < 2 * SeaSurface.WARM + 4: w.apply(cam.position.y); return false
	if n == 2 * SeaSurface.WARM + 4:
		s.fft.hold = true; net = s.net; _ok("SN1", net != null and net.half.size() * net.tris == whole.surface_get_array_index_len(0) / 3, "the blocks hold the whole net: %d of %d triangles each, %d in all" % [net.half.size(), net.tris, whole.surface_get_array_index_len(0) / 3]); n = 1000; _look(0); return false
	w.apply(cam.position.y); var k := (n - 1000) % 6
	if k == 3: a = root.get_texture().get_image(); s.net = null; net.visible = false; s.mesh_instance.mesh = whole; s._side = 9
	if k == 0 and n > 1000:
		b = root.get_texture().get_image(); var most := 0.0; var off := 0
		for y in range(0, 270, 1): for x in range(0, 480, 1): var p := a.get_pixel(x, y); var q := b.get_pixel(x, y); var d := maxf(absf(p.r - q.r), maxf(absf(p.g - q.g), absf(p.b - q.b))); most = maxf(most, d); off += 1 if d > 0.02 else 0
		if OS.get_environment("OUT") != "": a.save_png("%s/net_%d.png" % [OS.get_environment("OUT"), i]); b.save_png("%s/whole_%d.png" % [OS.get_environment("OUT"), i])
		var share := float(net.shown.size()) / net.half.size(); _ok("SN2." + str(i), off < 30, "eye %5.1f m, %d of %d blocks: %d pixels differ, by %.3f at most; side %d" % [EYES[i][0], net.shown.size(), net.half.size(), off, most, s._side])
		if absf(EYES[i][0]) > 10.0: _ok("SN3." + str(i), s._side == (1 if EYES[i][0] > 0.0 else -1), "one side of the sea is enough there (the waves are %.1f m)" % s.fft.moments.mom_r.w)
		if i < 2 or i == 4: _ok("SN4." + str(i), share < 0.5, "%.0f %% of the net is drawn" % (100.0 * share))
		s.net = net; s.mesh_instance.mesh = null; s._side = 9; i += 1
		if i == EYES.size():
			var t := Time.get_ticks_usec(); for q in 200: cam.rotate_y(0.01); net.see(cam, w.water.level, 19.0, Vector3.ZERO)
			var us := (Time.get_ticks_usec() - t) / 200.0; _ok("SN5", us < 2500.0, "picking them takes %.0f microseconds here" % us); print("SEA NET ", "FAIL" if bad else "PASS"); quit(1 if bad else 0); return true
		_look(i)
	return false
