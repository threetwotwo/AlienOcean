## Sky pass (adapters/godot/sky_pass.gd): the hours run by while she sleeps. A small world with the game's own water and light; one dawn seen from under the water and from over it, one dusk from both; CASE=0 to 3 runs one of them alone (as nightly.sh does), about 3 minutes each in the cloud.
##  SP1 the clock goes forward to the mood's hour, and at the end nothing of the passing is left: the mood stands as it was made, the eye is let go
##  SP2 the light comes and goes evenly: while the sun climbs from 14 degrees under the sea to 12 over it the picture never falls back by more than BACK stops, nor leaps by more than LEAP between two pictures
##      (15 pictures a second); at a dusk the same the other way. The first film had two leaps of two and three stops before sunrise
##  SP3 from the plain sky, or to it, the big sleep is the plain fade; begun twice is one sleep
##  SP4 layers of glowing air that only one of two skies has come up out of the dark in their own place
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sky_pass.gd      OUT=dir keeps every picture
extends SceneTree
const BACK := 0.8; const LEAP := 1.5
class Game:
	var world_root: WorldRoot; var clock: SimClock
var bad := 0; var g := Game.new(); var cam := Camera3D.new(); var s: Node; var fresh := false; var n := 0; var h0 := 0.0; var last := NAN; var peak := 0.0; var back := 0.0; var leap := 0.0; var elev := NAN; var run := ""; var pics := 0
var todo := [["dawn under the water", "moon_night", "trade_day", -3.2], ["dawn over the water", "moon_night", "trade_day", 1.8], ["dusk under the water", "golden_hour", "moon_night", -3.2], ["dusk over the water", "golden_hour", "moon_night", 1.8]]
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	var night := [[0.4, 0.2, 0.1, 2.0, 3.6], [0.1, 0.2, 0.5, 4.0, 9.0]]; var P := load("res://adapters/godot/sky_pass.gd"); var half: Array = P.blend(night, [], 0.5); var back_: Array = P.blend([], night, 1.0)
	_ok("SP4", half.size() == 2 and is_equal_approx(half[0][0], 0.2) and is_equal_approx(half[1][4], 9.0) and is_equal_approx(back_[1][2], 0.5) and P.blend([], [], 0.3).is_empty(), "two layers of glowing air into none: half their light half way, each in its place %s" % [half])
	if OS.has_environment("CASE"): todo = [todo[int(OS.get_environment("CASE"))]]
	root.size = Vector2i(256, 144); root.use_taa = true; SkyMap.SIZE = Vector2i(512, 128)
	var w := WorldRoot.new(); g.world_root = w; w.tide_on = false; w.floor_y = -6.6; root.add_child(w); root.add_child(cam); w.attach_camera(cam); root.add_child(w.make_surface()); g.clock = SimClock.new(24.0 * SkyClock.START_DAY + 12.0); w.hours = g.clock.hours
	w.lit_anew.connect(func() -> void: fresh = true); w.apply(0.0)
	var q := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(300, 300); q.mesh = p; q.position.y = w.floor_y; root.add_child(q)
func _set_up() -> void:
	var w := g.world_root; var T: Array = todo[0]; run = T[0]; w.set_sky_mood(T[1], false); g.clock.set_hours(24.0 * floorf(g.clock.hours / 24.0) + float(w.sky_mood.hour)); w.hours = g.clock.hours; w.apply(w.water.level + T[3])
	var to := w.state.sun.dir as Vector3; if w.state.sun.elev < -14.0: to = w.state.B.dir if w.state.B.elev > w.state.A.elev else w.state.A.dir
	var a := WorldRoot.to_godot(to); var turn := deg_to_rad(float(w.sky_mood.view)); a = Vector3(a.x, 0, a.z).normalized().rotated(Vector3.UP, -turn); a.y = 0.23; var from := Vector3(0, w.water.level + T[3], 0)
	cam.look_at_from_position(from, from + a); w.set_fov(75.0); w.apply(cam.position.y)
func _seen(im: Image) -> float:
	var sum := 0.0; var k := 0
	for y in range(4, 144, 8): for x in range(4, 256, 8): sum += im.get_pixel(x, y).srgb_to_linear().get_luminance(); k += 1
	return log(sum / k + 5e-4) / log(2.0)
func _process(_d: float) -> bool:
	var w := g.world_root; n += 1
	if fresh: fresh = false; w.apply(cam.position.y)
	if n == 1:
		s = SleepFade.begin(g, "trade_day", -1.0, true); _ok("SP3", s is SleepFade and SleepFade.begin(g, "storm") == s, "from the plain sky it is the fade; begun twice is one sleep"); s.free(); s = null
	if s == null and n == 2: _set_up()
	if n < 40: return false
	if s == null: h0 = g.clock.hours; last = NAN; back = 0.0; leap = 0.0; elev = NAN; s = SleepFade.begin(g, todo[0][2], -1.0, true); s.woke.connect(_woke); return false
	var im := root.get_texture().get_image(); var l := _seen(im); if OS.get_environment("OUT") != "": im.save_jpg("%s/%04d.jpg" % [OS.get_environment("OUT"), pics])
	pics += 1; var e: float = w.state.sun.elev; var up: bool = todo[0][2] != "moon_night"
	if e > -14.0 and e < 12.0:
		if not is_nan(last): leap = maxf(leap, absf(l - last)); peak = maxf(peak, l) if up else minf(peak, l); back = maxf(back, absf(peak - l))
		else: peak = l
		last = l
	return false
func _woke() -> void:
	var w := g.world_root; var T: Array = todo.pop_front(); var m := SkyMap.named(T[2])
	_ok("SP2", back < BACK and leap < LEAP and not is_nan(last), "%s: falls back by %.2f stops, largest leap %.2f" % [run, back, leap])
	_ok("SP1", g.clock.hours > h0 and absf(fposmod(g.clock.hours, 24.0) - float(m.hour)) < 1e-3 and w.sky_mood.hash() == m.hash() and is_nan(w.run_day) and w.held_ev == 0.0 and w.sky_map.share * w.sky_map.veil == 1.0 and is_nan(w.sky_map.hold_turn), "%s: from %.2f to %.2f on the clock, the mood as it was made" % [run, h0, g.clock.hours])
	s = null; n = 1
	if todo.is_empty(): print("sky pass: ", bad, " failed"); quit(1 if bad else 0)
