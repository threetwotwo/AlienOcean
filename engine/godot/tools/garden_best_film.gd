## The calm garden's best moments in one visit, 0.1.0 (2 Jan 2027): she swims in past the surgeonfish, along the lilac hill, films a snapper, Atlas scans it, the clownfish family, and out past the blue carpet. Played through the game's own input (atlas_meets_film.gd); nothing in the game is changed.
## Only what stands between "roll" and "cut" in the plan is drawn. ["roll", name, "game"] = the player's own camera; ["roll", name, "beside", side m, ahead m, up m] = a second camera that swims beside her;
## ["roll", name, "glide", from, to, look from, look to, secs] = a camera that glides by itself.
## Run: GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 --script res://tools/garden_best_film.gd -- --who calm --film DIR --every 1 --size 1280 720 [--only a,b] [--secs s]
## ["roll", name, "on", Callable, seen from, metres off, up m, lens degrees] = on an animal.
##   --every 24 = one picture a second, a quick look. Headless without --film: only when each shot would run ("ROLL", "CUT"). Writes DIR/name_0000.jpg and so on.
extends "res://tools/atlas_meets_film.gd"
var roll := []; var roll_t := 0.0; var lens: Camera3D; var _lp := Vector3.ZERO; var _la := Vector3.ZERO; var kept := {}; var hooked := false; var _hid := []
func _start() -> Vector3: return w(-16.0, -36.0, -8.6)
func _calm() -> Array:
	return [["mark", "start"], ["go", w(-12.5, -31.5, -8.9), 0.6, 1.5], ["go", w(-9.0, -27.0, -9.0), 0.6, 1.5], ["roll", "way_in", "game"], ["go", w(-5.5, -18.5, -8.6), 0.6, 1.5], ["cut"],
		["roll", "beside", "beside", -1.9, 2.1, 0.15], ["go", w(-2.6, -12.0, -8.2), 0.5, 1.0], ["go", w(0.1, -4.0, -8.0), 0.45, 0.9], ["cut"],
		["stay", func(): return _told("greet"), 60.0], ["roll", "scan", "game"], ["film", "snapper", 12.0], ["stay", _seen_enough, 26.0], ["cut"], ["stay", _shown, 26.0], ["pause", 3.0],
		["roll", "clownfish", "on", _clown, w(0.18, -0.95, -8.2), 0.85, 0.1, 42.0], ["pause", 7.5], ["cut"],
		["roll", "glide", "glide", w(-3.0, -8.4, -7.5), w(0.3, -4.9, -7.2), w(1.6, 1.0, -7.5), w(1.8, 2.0, -7.1), 8.0], ["pause", 9.0], ["cut"],
		["go", w(0.4, 3.1, -7.5), 0.5, 0.8], ["go", w(1.6, 9.0, -7.2), 0.6, 1.2], ["roll", "idols", "on", _pair.bind("couple"), w(4.2, 17.0, -5.4), 1.3, 0.1, 44.0], ["pause", 7.5], ["cut"], ["roll", "way_on", "game"], ["go", w(3.34, 15.0, -7.3), 0.6, 1.5], ["go", w(8.0, 20.0, -7.0), 0.6, 1.5], ["cut"], ["mark", "end"], ["end"]]
func _pad(t: float):
	if m.kit != null and g.ready_done and not placed:
		var out = super._pad(t); var to := w(-9.0, -27.0, -9.0) - _start(); var b = g.girl.body; b.motor.mode = b.motor.Mode.SWIM; b.motor.swimmer.yaw = atan2(-to.x, -to.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.core = g.cam.core.get_script().new(); g.cam.yaw = b.motor.swimmer.yaw; g.cam.pitch = 0.0; return out
	while m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] in ["roll", "cut"]:
		if plan[i][0] == "roll": roll = plan[i]; roll_t = 0.0; print("ROLL %s at %.1f, she %s" % [roll[1], g.clock.t, _map(g.girl.centre())])
		else: print("CUT %s at %.1f after %.1f s, she %s" % [roll[1], g.clock.t, roll_t, _map(g.girl.centre())]); roll = []
		_next()
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "pause":
		step_t += 1.0 / 60.0
		if step_t > float(plan[i][1]): _next()
		return Packet.new()
	return super._pad(t)
func _clown() -> Vector3: return _mid() + Vector3.UP * 0.1
func _seen_enough() -> bool: var k = _meets(); return k != null and k.find != null and k.find.beat == Find.SHOW and k.find.t > 5.5      # the fish of light has turned before her
func _pair(mind: String) -> Vector3: var l: Array = g.level.plugs.filter(func(n): return is_instance_valid(n) and n is Dwell and n.rec.mind == mind)[0].mind.fish; return l[0].pos.lerp(l[1].pos, 0.5) if l[0].pos.distance_to(l[1].pos) < 1.0 else l[0].pos
const Dwell := preload("res://blockout/blockout_dwell.gd")
func _map(p: Vector3) -> Vector3: return Vector3(p.x, -p.z, p.y - Y0).snapped(Vector3.ONE * 0.1)
func _process(d: float) -> bool:
	if film == "" or g == null or not g.ready_done or m.kit == null: return false
	var only := _arg("--only", ""); var warm_s := float(_arg("--warm", "1.6")); var on: bool = not roll.is_empty() and (only == "" or roll[1] in only.split(",")); frame += 1
	if root.size != size_ or root.screen_space_aa != Viewport.SCREEN_SPACE_AA_SMAA: root.size = size_; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; print("SIZE %s" % root.size)      # the game's start sets its own window size; SMAA as in the game
	# the lens finds its place from the first picture of a roll on; the first warm_s of it settle the light and are not kept
	if on != _drew: _drew = on; for v in root.find_children("*", "SubViewport", true, false): RenderingServer.viewport_set_active(v.get_viewport_rid(), on)
	root.disable_3d = not (on and (roll_t <= warm_s or every == 1 or (roundi(roll_t / d) + 1) % every < 2))      # a quick look draws only what it keeps and the picture before it
	if g.sea != null and g.sea.get("fft") != null:
		if on and not g.sea.fft.is_processing(): g.sea.fft.time_s = fmod(g.clock.t, 600.0)
		g.sea.fft.set_process(on)
	if on:
		_lens(d, roll_t == 0.0); roll_t += d; var k: int = roundi(roll_t / d)
		if roll_t > warm_s and k % every == 0:
			var n: int = kept.get(roll[1], 0); kept[roll[1]] = n + 1; RenderingServer.frame_post_draw.connect(_keep.bind("%s/%s_%04d.jpg" % [film, roll[1], n]), CONNECT_ONE_SHOT)
	else: roll_t += d
	if done or g.clock.t > secs: _finish(); return true
	return false
func _keep(path: String) -> void: root.get_texture().get_image().save_jpg(path, 0.95); var c := root.get_camera_3d(); print("KEPT %s %.1f s wall %.0f, %s at %s, %.0f deg" % [path.get_file(), g.clock.t, Time.get_ticks_msec() / 1000.0, "lens" if c == lens else "game", _map(c.global_position), c.fov])
func _lens(d: float, first: bool) -> void:
	var mine: bool = roll[2] != "game"
	if lens == null:
		lens = Camera3D.new(); lens.fov = 52.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens)
		RenderingServer.frame_pre_draw.connect(func(): if lens.current: g.girl.head_visible = true; g.girl.draw(1.0))
	if mine and not lens.current:
		lens.current = true; _hid = root.find_children("*", "CanvasLayer", true, false).filter(func(n): return n.visible); for n in _hid: n.visible = false
	if not mine and lens.current:
		g.cam.current = true; for n in _hid: if is_instance_valid(n): n.visible = true
	if not mine: return
	lens.fov = 52.0
	if roll[2] == "on":      # on an animal, seen from the side of a given place, so many metres off
		var on: Vector3 = roll[3].call(); var off: Vector3 = (roll[4] - on).normalized().rotated(Vector3.UP, 0.05 * (roll_t - 3.0)) * float(roll[5]) + Vector3.UP * float(roll[6]); lens.fov = float(roll[7])
		_lp = on + off if first else _lp.lerp(on + off, 1.0 - exp(-1.5 * d)); _la = on if first else _la.lerp(on, 1.0 - exp(-2.5 * d)); lens.look_at_from_position(_lp, _la, Vector3.UP); return
	if roll[2] == "glide":
		var u := smoothstep(-0.15, 1.15, roll_t / float(roll[7])); lens.look_at_from_position(roll[3].lerp(roll[4], u), roll[5].lerp(roll[6], u), Vector3.UP); return
	var v: Vector3 = g.girl.velocity() * Vector3(1, 0, 1); var fw := v.normalized() if v.length() > 0.15 else -g.girl.body.global_basis.z; var at: Vector3 = g.girl.centre() + fw * 0.35 + Vector3.UP * 0.1
	var want := at + fw.cross(Vector3.UP) * float(roll[3]) + fw * float(roll[4]) + Vector3.UP * float(roll[5]); var hit: Dictionary = g.services.world.ray(at, want)
	if not hit.is_empty(): want = at.lerp(hit.get("position", hit.get("pos", want)), 0.85)
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-2.2 * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-4.0 * d)); lens.look_at_from_position(_lp, _la, Vector3.UP)
