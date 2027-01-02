## Atlas's light (adapters/godot/atlas_light.gd): the animal's points, the way of its line, and when what is lit. No game, no drawing.
## Run: godot --headless --path . --script res://tests/test_atlas_light.gd      exit 0 = pass
extends SceneTree
const Light := preload("res://adapters/godot/atlas_light.gd")
const Way := preload("res://core/m39_companion/atlas_scan_path.gd")
const Find := preload("res://core/m39_companion/atlas_find.gd")
var bad := 0; var n := 0; var light: Light; var body := SphereMesh.new()
class Slot: var multimesh := MultiMesh.new()
class School: var _mm := [Slot.new()]
func ok(id: String, good: bool, what: String) -> void: print("%s %s  %s" % ["PASS" if good else "FAIL", id, what]); bad += 0 if good else 1
func _initialize() -> void:
	body.radius = 0.5; body.height = 0.5; var u := Time.get_ticks_msec(); var s := Light.sample([body.get_mesh_arrays()], 24000, 1); var ms := Time.get_ticks_msec() - u; var P: PackedVector3Array = s.arrays[Mesh.ARRAY_VERTEX]; var off := 0.0; var front := 0
	for p in P: off = maxf(off, absf(Vector3(p.x, p.y * 2.0, p.z).length() - 0.5)); front += 1 if p.x > 0.0 else 0
	ok("AL1", absi(P.size() - 24000) < 60 and off < 0.02 and absf(float(front) / P.size() - 0.5) < 0.02, "%d points on the skin, at most %.3f off it, %.2f of them in the front half (%d ms, off the main thread)" % [P.size(), off, float(front) / P.size(), ms])
	var gap := 0.0; for i in s.ends.size(): gap = maxf(gap, absf(s.ends[i].x - (0.5 - (i + 0.5) / Light.RAYS)))
	ok("AL2", s.ends.size() == Light.RAYS and gap < 0.05, "%d rays, spread from nose to tail (at most %.3f from their place)" % [s.ends.size(), gap])
	var jump := 0.0; var was := Way.path(0.0); var eye := 0
	for i in range(1, 401):
		var q := Way.path(i / 400.0); jump = maxf(jump, Vector2(q.x - was.x, (q.y - was.y) * 0.26).length()); was = q; eye += 1 if absf(q.x - Way.EYE) < 0.03 and Way.line(i / 400.0) > 3.0 else 0
	ok("AL3", jump < 0.03 and eye > 40 and Way.line(0.42) > 1.5, "the line never jumps (%.3f of the animal in 10 ms), climbs once, rests %.0f %% of the scan at the eye" % [jump, eye / 4.0])
	light = Light.new(); root.add_child(light); var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(-2, 0.2, 2); var school := School.new(); var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body.get_mesh_arrays()); school._mm[0].multimesh.mesh = m; light.begin(school, 0)
func _process(_d: float) -> bool:
	n += 1
	if n < 3: return false
	while light._task >= 0 and not WorkerThreadPool.is_task_completed(light._task): OS.delay_msec(5)
	var f := Find.new(); var fish := {"pos": Vector3.ZERO, "head": Vector3.LEFT, "long": 0.3}; var her := Vector3(-1, 0, 1.6); f.start(Vector3(1, 0.5, 1), Vector3(-1, 0, -1), fish, her, Vector3(0.2, 0.3, 0.8), Vector3(0.3, 0.4, 0.9)); var seen := {}; var wrong := ""; var most := 0; var far := 0.0
	while f.beat != Find.SHOW or f.t < 10.0:
		f.step(1.0 / 60.0, fish, her); var u := Time.get_ticks_usec(); light.step(1.0 / 60.0, f, Transform3D(Basis(), f.pos), fish, her); most = maxi(most, Time.get_ticks_usec() - u)
		if light.lamp.visible != (f.scan >= 0.0): wrong += "lamp at beat %d; " % f.beat
		if light.rays.visible: seen.rays = true; far = maxf(far, light.points.global_position.distance_to(f.cast_at)); if f.cast < 0.0: wrong += "rays before he shows; "
		if light.points.visible and f.beat < Find.SCAN: wrong += "points before the scan; "
		if light.lamp.visible: seen.lamp = true
		if light.lamp.light_projector != null: wrong += "the lamp has a picture (that builds every shader anew); "
	ok("AL4", wrong == "" and seen.size() == 2, "lamp only while he scans, rays only while he shows" if wrong == "" else wrong.left(120))
	ok("AL5", far < 0.6 and far > 0.3 and not light.rays.visible, "the fish of light swims %.2f m out, comes back, and is home in his eye at the end" % far)
	f.scan = 0.5; f.cast = -1.0; f.beat = Find.SCAN; light.stop()
	for i in 40: light.step(1.0 / 60.0, f, Transform3D(Basis(), f.pos), fish, her)
	ok("AL6", not light.lamp.visible and not light.points.visible, "out %.2f s after stop()" % Light.STOP_S)
	# a fish out of a group that hangs over a coral (the Canyons): the group tells of a dozen at once, whose middle is empty water
	for kind in ["fish", "eel"]:
		var homes := PackedVector3Array(); var cov := PackedVector3Array()
		for i in 12: homes.append(Vector3(sin(i * 2.4), 1.0 + 0.1 * (i % 3), cos(i * 2.4)) * 0.8); cov.append(Vector3.ZERO)
		var col = load("res://blockout/blockout_colony.gd").new(); col.setup(kind, homes, cov, 3, {"fish": {"long": 0.1}}); col.sim.out.fill(1.0); root.add_child(col); col._draw_all()
		var F1: Dictionary = col.atlas_one("", homes[5])
		if kind == "eel": ok("AL8", F1.is_empty(), "eels in their holes: none for him"); col.free(); continue
		var K1: int = int(F1.id.get_slice("_", F1.id.get_slice_count("_") - 1)); var again1: Dictionary = col.atlas_one(F1.id, Vector3.ZERO)
		ok("AL8", K1 % 4 != 0 and F1.pos.distance_to(homes[K1]) < 0.4 and absf(F1.head.length() - 1.0) < 0.001 and F1.long > 0.05 and F1.long < 0.2 and again1.id == F1.id and col.atlas_one("other_3", Vector3.ZERO).is_empty(), "one fish of a group: %s" % [F1])
		var B1: Dictionary = col.atlas_body(); var nose: Vector3 = B1.turn.basis * Vector3(0, 0, -0.1); light.begin_body(B1.mesh, B1.turn, K1); light._wait(); var box1 := light.skin.mesh.get_aabb()
		ok("AL9", nose.distance_to(Vector3(1, 0, 0)) < 0.01 and light._made.arrays[Mesh.ARRAY_VERTEX].size() > 20000 and box1.size.x > 0.8 and box1.size.x < 1.4, "its form for the light: nose to +X, %s big, %d points" % [box1.size, light._made.arrays[Mesh.ARRAY_VERTEX].size()]); col.free()
	print("slowest step %d us" % most); print("ATLAS LIGHT ", "FAILED" if bad else "PASSED"); quit(1 if bad else 0); return true
