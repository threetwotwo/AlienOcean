## Sleep film 0.2.0 (sky thread, 28 Dec 2026): she falls asleep under one sky and wakes under another, filmed in a level as it is played (adapters/godot/sleep_fade.gd). Several films in one go: a level takes minutes to load.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 --script res://tools/sky/sleep_film.gd -- --record sandboxes/calm_garden/profile.json --out DIR --films films.json [--size W H]
## films.json: [{"name": "below", "way": "fade" | "pass" (sky_pass.gd), "from": "moon_night", "to": "trade_day", "at": [x, y, z], "look": [x, y, z] (the level's own metres, z = 0 at the still surface),
##               "eye": true = through a free eye standing there, she is left out, "before": 1.5, "after": 2.5 (s of picture on either side)}, ...]
extends SceneTree
var a := {"--record": "res://sandboxes/calm_garden/profile.json", "--out": "/tmp/sleep", "--films": ""}
var size_ := Vector2i(640, 360); var films: Array; var F: Dictionary
var m: KitPlay; var g: GameRoot; var n := 0; var s: Node; var pics := 0; var stop := -1; var eye: Camera3D
const Y0 := LagoonWaterField.SURFACE_Y; const FROM := 90      # frames before the first picture: the soft light settles
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for i in u.size():
		if a.has(u[i]): a[u[i]] = u[i + 1]
		if u[i] == "--size": size_ = Vector2i(int(u[i + 1]), int(u[i + 2]))
	films = JSON.parse_string(FileAccess.get_file_as_string(a["--films"]))
	DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_; root.use_taa = true
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)
func _v(q: Array) -> Vector3: return Vector3(q[0], q[2] + Y0, -q[1])
func _save() -> void: root.get_texture().get_image().save_jpg("%s/%s/%04d.jpg" % [a["--out"], F.name, pics], 0.93); pics += 1
func _process(_d: float) -> bool:
	if not g.ready_done or m.kit == null: return false
	var fps := 1.0 / root.get_process_delta_time(); var b = g.girl.body
	if n == 0:
		if films.is_empty(): quit(); return true
		F = films.pop_front(); s = null; pics = 0; stop = -1; DirAccess.make_dir_recursive_absolute("%s/%s" % [a["--out"], F.name])
		m.ui.visible = false; g.world_root.set_sky_mood(F.from, false); g.clock.set_hours(24.0 * SkyClock.START_DAY + float(SkyMap.named(F.from).hour)); g.world_root.lit_anew.emit()
		g.girl.mq.visible = not F.get("eye", false); g.cam.request("first_person" if F.get("eye", false) else "swim")
	var at := _v(F.at); var to := _v(F.look) - at
	if n == 0 or F.get("eye", false): b.global_position = at; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO
	if n == 0: b.motor.mode = b.motor.Mode.SWIM; b.motor.swimmer.yaw = atan2(-to.x, -to.z); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw
	g.cam.yaw = atan2(-to.x, -to.z); g.cam.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	n += 1
	root.scaling_3d_scale = 0.3 if n < FROM - 20 or (is_instance_valid(s) and s is SleepFade and s.state == SleepFade.DARK and s._n < SleepFade.FRAMES - 20) else 1.0      # (small where nobody sees it)
	if n < FROM: return false
	if not RenderingServer.frame_post_draw.is_connected(_save): RenderingServer.frame_post_draw.connect(_save)
	if s == null and stop < 0 and n >= FROM + int(float(F.get("before", 1.5)) * fps):
		s = SkyPass.begin(g, F.to) if F.way == "pass" else SleepFade.begin(g, F.to); print("ASLEEP ", F.name, " at picture ", pics)
		s.woke.connect(func() -> void: print("AWAKE ", F.name, " at picture ", pics); stop = n + int(float(F.get("after", 2.5)) * fps))
	if stop > 0 and n >= stop: RenderingServer.frame_post_draw.disconnect(_save); print("FILM ", F.name, " ", pics, " pictures"); n = 0
	return false
