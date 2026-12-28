## Atlas's light (adapters/godot/atlas_light.gd): the animal's points, the lamp's pictures, and when what is lit. No game, no drawing.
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
	u = Time.get_ticks_msec(); var pics := Light.pictures(); ms = Time.get_ticks_msec() - u; var w := []
	for f in [0, 20, 39]:
		var best := 0
		for x in Light.PIC: best = x if pics[f].get_pixel(x, Light.PIC / 2 + 4).v > pics[f].get_pixel(best, Light.PIC / 2 + 4).v else best
		w.append(best / float(Light.PIC) * 2.0 - 1.0)
	ok("AL3", absf(w[0] + Light.FILLS) < 0.06 and absf(w[1]) < 0.08 and absf(w[2] - Light.FILLS) < 0.06, "the bright line stands at %.2f, %.2f, %.2f (%d ms once, off the main thread)" % [w[0], w[1], w[2], ms])
	var jump := 0.0; var was := Way.path(0.0); var eye := 0
	for i in range(1, 401):
		var q := Way.path(i / 400.0); jump = maxf(jump, Vector2(q.x - was.x, (q.y - was.y) * 0.26).length()); was = q; eye += 1 if absf(q.x - Way.EYE) < 0.03 and Way.line(i / 400.0) > 3.0 else 0
	ok("AL7", jump < 0.03 and eye > 40 and Way.line(0.42) > 1.5, "the line never jumps (%.3f of the animal in 10 ms), climbs once, rests %.0f %% of the scan at the eye" % [jump, eye / 4.0])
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
	ok("AL4", wrong == "" and seen.size() == 2, "lamp only while he scans, rays only while he shows" if wrong == "" else wrong.left(120))
	ok("AL5", far < 0.6 and far > 0.3 and not light.rays.visible, "the fish of light swims %.2f m out, comes back, and is home in his eye at the end" % far)
	f.scan = 0.5; f.cast = -1.0; f.beat = Find.SCAN; light.stop()
	for i in 40: light.step(1.0 / 60.0, f, Transform3D(Basis(), f.pos), fish, her)
	ok("AL6", not light.lamp.visible and not light.points.visible, "out %.2f s after stop()" % Light.STOP_S)
	print("slowest step %d us" % most); print("ATLAS LIGHT ", "FAILED" if bad else "PASSED"); quit(1 if bad else 0); return true
