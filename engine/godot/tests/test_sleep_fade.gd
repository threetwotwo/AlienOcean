## Sleep fade (adapters/godot/sleep_fade.gd): she falls asleep under one sky and wakes under another. A small world with the game's own water and light, two sleeps, about 3 minutes in the cloud.
##  SF1 the clock goes forward, never back, to the mood's hour; twice begun is one sleep
##  SF2 everything changes in the full dark: at that moment nothing but the ink is on the screen
##  SF3 the picture her eyes open on already stands: laid bare at the first moment of waking it is the one she sees at the end (no place's light more than SETTLED apart, the waves' play aside)
##  SF4 the fade has no jumps: between two pictures the screen's light never changes more than STEP
##  SF5 a mood brings its sea, and the place gets its own back; on a later day a mood's moons stand where they were composed
##  SF6 the storm wears its 11 m waves over deep water alone, and nothing of them stays
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tests/test_sleep_fade.gd      OUT=dir keeps the pictures of SF3
extends SceneTree
const SETTLED := 0.05; const STEP := 0.07
class Game:
	var world_root: WorldRoot; var clock: SimClock
var bad := 0; var g := Game.new(); var cam := Camera3D.new(); var s: SleepFade; var todo := ["moon_night", "rain_coming", ""]; var n := 0; var first: Image; var last := -1.0; var worst := 0.0; var h0 := 0.0; var fresh := false; var own := {}; var bare := false; var dark_ok := false; var state := -1
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	root.size = Vector2i(320, 180); root.use_taa = true; SkyMap.SIZE = Vector2i(512, 128)
	var w := WorldRoot.new(); g.world_root = w; w.tide_on = false; w.floor_y = -6.0; root.add_child(w); root.add_child(cam); w.attach_camera(cam); root.add_child(w.make_surface())
	g.clock = SimClock.new(24.0 * SkyClock.START_DAY + 15.0); w.hours = g.clock.hours; own = w.sea_params(); w.lit_anew.connect(func() -> void: fresh = true)
	# (SF6, before the first picture: the storm's own sea over deep water, the sheltered one over a reef)
	w.set_sky_mood("storm", false); var reef: float = SeaSpectrum.moments(SeaSpectrum.derive(w._surface.fft.params)).hs; w.floor_y = -4000.0; w.set_sky_mood("storm", false); var deep := w._surface.fft.params.hash() == SeaSpectrum.young_storm(11, 40.0).hash(); w.floor_y = -6.0; w.set_sky_mood("", false)
	_ok("SF6", deep and reef < 0.5 * (w.water.level + 6.0) and w._surface.fft.params.hash() == own.hash(), "storm: young_storm(11, 40) in the open %s, waves of %.1f m over a reef %.1f m down (they break from half the depth on), the place's own sea back %s" % [deep, reef, w.water.level + 6.0, w._surface.fft.params.hash() == own.hash()])
	var q := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(300, 300); q.mesh = p; q.position.y = w.floor_y; root.add_child(q)
	cam.look_at_from_position(Vector3(0, w.water.level + 1.6, 0), Vector3(8, w.water.level + 1.3, 5)); w.apply(cam.position.y)
func _part(im: Image, x0: int, y0: int, w: int, h: int) -> Vector3:      # the mean colour of a piece of the picture
	var c := Vector3.ZERO; var k := 0
	for y in range(y0, y0 + h, 3): for x in range(x0, x0 + w, 3): var p := im.get_pixel(x, y); c += Vector3(p.r, p.g, p.b); k += 1
	return c / k
func _light(im: Image) -> float: return _part(im, 0, 0, 320, 180).dot(Vector3(.2126, .7152, .0722))
func _process(_d: float) -> bool:
	n += 1; var w := g.world_root
	if fresh: fresh = false; w.apply(cam.position.y)
	if n < 40: return false
	var im := root.get_texture().get_image()
	if s == null:
		if todo.is_empty(): print("sleep fade: ", bad, " failed"); quit(1 if bad else 0); return true
		h0 = g.clock.hours; last = -1.0; worst = 0.0; first = null; bare = false; dark_ok = false
		s = SleepFade.begin(g, todo[0]); _ok("SF1", SleepFade.begin(g, "storm") == s, "begun twice is one sleep"); s.dark.connect(_dark); s.woke.connect(_woke); return false
	if bare: first = im; s.visible = true; bare = false; return false
	var l := _light(im)
	if first == null or state == SleepFade.OPENING: if last >= 0.0: worst = maxf(worst, absf(l - last))
	last = l
	if s.state == SleepFade.OPENING and first == null: s.visible = false; bare = true      # laid bare for one picture
	state = s.state
	return false
func _dark() -> void:
	var im := root.get_texture().get_image(); var most := 0.0
	for y in range(0, 180, 3): for x in range(0, 320, 3): most = maxf(most, im.get_pixel(x, y).get_luminance())
	_ok("SF2", most < 0.045, "%s: brightest point on the screen when everything changes %.3f" % [todo[0], most])
func _woke() -> void:
	var im := root.get_texture().get_image(); var w := g.world_root; var m: String = todo.pop_front()
	if OS.get_environment("OUT") != "": first.save_png(OS.get_environment("OUT") + "/%s_first.png" % m); im.save_png(OS.get_environment("OUT") + "/%s_end.png" % m)
	var d := 0.0
	for y in 4: for x in 8: var e := (_part(first, x * 40, y * 45, 40, 45) - _part(im, x * 40, y * 45, 40, 45)).abs(); d = maxf(d, maxf(e.x, maxf(e.y, e.z)))
	_ok("SF3", d < SETTLED, "%s: first and last moment of waking differ by %.3f at the most" % [m, d])
	_ok("SF4", worst < STEP, "%s: largest step of the screen's light %.3f" % [m, worst])
	var mood := SkyMap.named(m); var h := fposmod(g.clock.hours, 24.0)
	_ok("SF1", (g.clock.hours > h0 and absf(h - float(mood.hour)) < 1e-3) if m != "" else g.clock.hours == h0, "%s: from %.2f to %.2f on the clock" % [m, h0, g.clock.hours])
	var sea := w.sea_params(); var ok := true
	for k in mood.get("sea", {}): ok = ok and w._surface.fft.params[k] == mood.sea[k]
	if m == "": ok = w._surface.fft.params.hash() == own.hash()
	_ok("SF5", ok and sea.hash() == w._surface.fft.params.hash(), "%s: the drawn sea is the mood's" % m)
	if m != "":
		var was := SkyClock.sky_state(24.0 * SkyClock.START_DAY + float(mood.hour), float(SunMap.level.get("turn", w.noon_yaw))); var off := 0.0
		for k in ["sun", "A", "B"]: off = maxf(off, (was[k].dir as Vector3).distance_to(w.state[k].dir))
		_ok("SF5", off < 1e-4, "%s: sun and moons stand as composed (day %d)" % [m, int(g.clock.hours / 24.0)])
	s = null; n = 30
