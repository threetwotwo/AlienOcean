## The light a school of thousands leaves (fish/school_shade.glsl, adapters/godot/school_shade.gd) against what can be worked out by hand. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_school_shade.gd [-- --fault]      (exit 0 = all pass)
## SS1 an even block of fish: in its middle the sun is down by exp(-what stands in the way); SS2 its sunny edge keeps the sun, its far edge is the darkest; SS3 soft light is lost less than the sun and never all of it;
## SS4 the box goes on by whole cells and the light stays where it was. --fault: the sun from the other side; SS2 must fail.
extends SceneTree
const Shade := preload("res://adapters/godot/school_shade.gd")
var bad := 0; var d: PackedByteArray; var rd: RenderingDevice
func ok(id: String, good: bool, say: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", id, say]); bad += 0 if good else 1
func _initialize() -> void:
	rd = RenderingServer.create_local_rendering_device(); if rd == null: print("FAIL SS0 no rendering device"); quit(1); return
	var fault := "--fault" in OS.get_cmdline_user_args(); var s := Shade.new(); s.start(rd, false); if s.bad: ok("SS0", false, "does not build"); quit(1); return
	const W := Vector3(12, 8, 12); const COUNT := 20000; var bl := 0.5; var r := RandomNumberGenerator.new(); r.seed = 4; var f := PackedFloat32Array(); f.resize(28 * COUNT)
	for i in COUNT:
		var x := Vector3(r.randf() - 0.5, r.randf() - 0.5, r.randf() - 0.5) * W / bl; for k in 3: f[28 * i + k] = x[k]; f[28 * i + 24 + k] = x[k]
		f[28 * i + 16] = 1.0
	var b := f.to_byte_array(); var fish := rd.storage_buffer_create(b.size(), b); var sun := Vector3(0.6, 0.8, 0.0); var o := Vector3(3, -9, 2); var thick := COUNT * Shade.AREA * bl * bl / (W.x * W.y * W.z)
	s.hold(AABB(o - W / 2, W)); var go := func() -> PackedByteArray: s.run(fish, COUNT, o, bl, 1.0, sun * (Vector3(-1, 1, 1) if fault else Vector3.ONE)); rd.submit(); rd.sync(); return rd.texture_get_data(s._left, 0)
	d = go.call(); var get_ := func(p: Vector3) -> Color:
		var c := Vector3i(((p - s.at) / s.wide).floor()); var at: int = 8 * (c.x + Shade.N.x * (c.y + Shade.N.y * c.z)); return Color(d.decode_half(at), d.decode_half(at + 2), d.decode_half(at + 4), d.decode_half(at + 6))
	var mid: Color = get_.call(o + Vector3(0.1, 0.1, 0.1)); var tau := -log(mid.r) / Shade.stops.x; var q: Vector3 = ((o + Vector3.ONE * 0.1 - s.at) / s.wide).floor() * s.wide + Vector3.ONE * s.wide / 2 + s.at - o; var want := thick * minf((W.x / 2 - q.x) / 0.6, (W.y / 2 - q.y) / 0.8); ok("SS1", absf(tau / want - 1.0) < 0.15, "fish in the sun's way in the middle %.2f m2 a m2, by hand %.2f" % [tau, want])
	var lit: Color = get_.call(o + Vector3(5.5, 3.5, 0)); var far: Color = get_.call(o + Vector3(-5.5, -3.5, 0)); var rim := exp(-Shade.stops.x * thick * 0.5 / 0.8); ok("SS2", absf(lit.r - rim) < 0.1 and far.r < mid.r and mid.r < lit.r, "sun left: half a metre under the bright edge %.2f (by hand %.2f), middle %.2f, far edge %.2f" % [lit.r, rim, mid.r, far.r])
	ok("SS3", mid.g > 1.5 * mid.r and far.g > 0.1 and mid.b > 0.1, "middle: sun %.2f, from above %.2f, sides %.2f, below %.2f" % [mid.r, mid.g, mid.b, mid.a])
	var was := s.at; var p := o + Vector3(1.6, 0.8, -1.2); var before: Color = get_.call(p); s.hold(AABB(o - W / 2 + Vector3(0.5, 0.0, 0.5), W)); d = go.call(); var after: Color = get_.call(p); var step_ := (s.at - was) / s.wide
	ok("SS4", step_.is_equal_approx(step_.round()) and step_ != Vector3.ZERO and absf(after.r - before.r) < 0.03 and absf(after.g - before.g) < 0.03, "the box went on by %s cells, the light there %.3f to %.3f" % [step_, before.r, after.r])
	s.free_all(); rd.free_rid(fish); print("RESULT ", "ALL GREEN" if bad == 0 else "%d FAIL" % bad); rd.free(); quit(1 if bad else 0)
