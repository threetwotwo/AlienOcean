## Waterline shots 0.1.0 (water surface artifacts thread, 28 Nov 2026): Gary's two views of the girl at the surface in the real
## test level (his 19:03/19:04 screenshots): low behind her with the lens just over the water, and high looking down on her.
## Each view saves a burst of consecutive frames (the waves and the swimmer keep running) so temporal faults (smear, boil,
## halo) show as differences between frames, not only in one still. Half resolution + TAA by default, as the Mac plays.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --script res://tools/waterline_shots.gd -- --out DIR [--burst 4] [--full] [--w 1352 --h 878]
## Env: AO_WL_U10=<m/s> (the lagoon's breeze), AO_WL_SCHOOL=1 (her spot = trevally school 0's centre, fish all round), AO_WL_AT=<teleport index> (her spot, default the open lagoon at 24, 30), AO_WL_VIEWS=low|above|shore|orbit (orbit = 8 headings x 3 heights; shore = 4 headings looking 49 deg down at the sand's edge), AO_WL_SEA_OFF=1 (sea surface hidden after she has settled: the straight view).
## Output: DIR/wl_<view>_<k>.png
extends SceneTree

var out := ""
var burst := 4
var full := false
var lvl = null

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var w := 1352; var h := 878
	for i in a.size():
		if a[i] == "--out" and i + 1 < a.size(): out = a[i + 1]
		if a[i] == "--burst" and i + 1 < a.size(): burst = int(a[i + 1])
		if a[i] == "--w" and i + 1 < a.size(): w = int(a[i + 1])
		if a[i] == "--h" and i + 1 < a.size(): h = int(a[i + 1])
		if a[i] == "--full": full = true
	if out == "": push_error("waterline_shots: --out DIR is required"); quit(2); return
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(w, h)
	# the approved-look check (AO_LC) pins its clock: day 0 noon, the day and tide its refs were taken at, so a change of the
	# game's opening day (SkyClock.START_DAY, a moonlit first night since #267) can't move the frames
	if OS.get_environment("AO_LC") != "" and OS.get_environment("AO_DAY") == "": OS.set_environment("AO_DAY", "0")
	var main = load("res://scenes/test_level.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred(main)

func _hide(n: Node) -> void:
	if n is CanvasItem: n.visible = false
	for k in n.get_children(): _hide(k)

func _frames(n: int, yaw: float, pitch: float) -> void:
	for i in n:
		lvl.game.cam.yaw = yaw; lvl.game.cam.pitch = pitch
		await process_frame

func _burst(name: String, yaw: float, pitch: float) -> void:
	await _frames(45, yaw, pitch)
	for k in burst:
		await _frames(1, yaw, pitch)
		await process_frame
		root.get_texture().get_image().save_png(out.path_join("wl_%s_%d.png" % [name, k]))
	var lens_y: float = lvl.game.cam.global_position.y
	print("WL %s lens-water %.2f m" % [name, lens_y - lvl.game.world_root.water.level])

func _run(main) -> void:
	while lvl == null or not lvl.ready_done:
		await process_frame
		if main.get_child_count() > 0: lvl = main.get_child(0)
	for c in main.get_children():
		if c != lvl: _hide(c)
	if not full:
		lvl.set_toggle("half_res", true)
		lvl.set_toggle("taa", true)
	var surf: float = lvl.game.world_root.water.level
	if OS.get_environment("AO_WL_U10") != "":   # the lagoon's breeze m/s (SeaSpectrum.LAGOON is 2.5): calmer / livelier lagoon comparisons
		var sp: Dictionary = SeaSpectrum.LAGOON.duplicate(); sp.U10 = float(OS.get_environment("AO_WL_U10"))
		lvl.game.sea.fft.set_params(sp)
	var at := OS.get_environment("AO_WL_AT")   # a test-level teleport's index (1 = the key-frame view), at the surface there
	if OS.get_environment("AO_WL_SCHOOL") == "1":   # Gary 23:39 (UTC+7): from above amid a trevally school (her DNA sampling)
		await _frames(30, 0.0, 0.0)
		var sn = lvl.game.school_nodes[0]
		var m := Vector3.ZERO
		for q in sn._cur: m += q
		m = sn.to_global(m / maxf(sn._cur.size(), 1))
		lvl.teleports.append({"name": "waterline", "feet": Vector3(m.x, surf - 1.2, m.z), "yaw": 0.0, "swim": true})
	elif at != "":
		var f: Vector3 = lvl.teleports[int(at)]["feet"]
		lvl.teleports.append({"name": "waterline", "feet": Vector3(f.x, surf - 1.2, f.z), "yaw": 0.0, "swim": true})
	else:
		lvl.teleports.append({"name": "waterline", "feet": Vector3(24.0, surf - 1.2, 30.0), "yaw": 0.0, "swim": true})
	lvl.teleport(lvl.teleports.size() - 1)
	Input.action_press("ascend")
	await _frames(150, 0.0, 0.0)
	Input.action_release("ascend")
	if OS.get_environment("AO_WL_SEA_OFF") == "1": lvl.set_toggle("sea", false)   # the scene under the surface, straight (checks)
	# AO_WL_HIDE_GIRL=1: her meshes draw only their shadow (she still swims and casts it), so a run with and a run without her
	# differ only by what her body puts on screen: tests/look_check.py measures that footprint (waterline ghost check)
	if OS.get_environment("AO_WL_HIDE_GIRL") == "1":
		for gi in lvl.game.girl.find_children("*", "GeometryInstance3D", true, false):
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var views := OS.get_environment("AO_WL_VIEWS")   # e.g. "low" or "above"; default both
	if views == "" or "low" in views: await _burst("low_behind", 0.0, -0.06)
	if views == "" or "above" in views: await _burst("above", 0.0, -1.38)
	if "orbit" in views:   # Gary 29 Nov ("accurate in all angles? 360 degree proof"): 8 headings round her x low, mid, high
		for pi_ in 3:
			for k in 8: await _burst("orbit_p%d_y%d" % [pi_, k], k * PI * 0.25, [-0.06, -0.6, -1.2][pi_])
	if "shore" in views:   # Gary 13:41Z: the sand's edge seen through the water from above, four headings (finds the shore)
		for k in 4: await _burst("shore%d" % k, k * PI * 0.5, -0.85)
	print("WL done")
	quit(0)
