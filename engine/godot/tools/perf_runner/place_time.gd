## Place time 0.6.0 (60 fps thread, 28 Dec 2026; the run of 30 Dec): what a frame costs in a place built from a record (KitPlay: the calm garden), as the game draws it. She is held at each view, the
## game stands still, vsync off; then parts are left out in turn, each between two untouched readings. Run by mac_session.sh (step garden_level) or
##   godot --path . --script res://tools/perf_runner/place_time.gd -- --record <profile.json> --views views.json --out DIR [--secs 4] [--questions "mirror,corals"] [--windowed] [--count] [--ride 1.5]
## --questions programs: what the corals' and the sand's own programs cost, piece by piece: each of its parts is taken out of the text in turn (PROGRAMS, SAND_PROGRAMS below), the shapes and the view stay as they are.
## --questions today: the short list of 28 Dec (TODAY below).
## --only a,b: these views alone. --water net_long=0,net_soft=1: the level's water with other settings than its record's.
## --questions now30: the run of 30 Dec (NOW30). --night 1: at the very end the moonless night with its glowing plankton: she hangs in it, then swims the way in, with the glow and without.
## --ride: afterwards she swims along the record's way in at about so many metres a second (1.4 to 3.3), with the game running: what a frame costs on the move (picks, maps, the light net), its slowest too.
## Started with --rendering-driver vulkan --gpu-profile it also writes what each drawing pass takes on the card (Metal gives none).
## views.json: [[name, [x, y, z], [look x, y, z], "eyes"], ...]; "eyes" = through her own eyes, the lens (not she) at that point, for things as near as the polyps; "brief" = its speed only, no questions; "fish" = the lens beside the first fish of a kind and going with it, ["name", her place, where she looks, "fish", species, m off]; "her" = the lens that far from her own face; "life" = the game runs on and each of what lives here is taken out in turn, drawing and thinking (Atlas, the small sub, the schools, she herself); "glass" = through her glass at its full zoom, with the questions about what it is given; in the record's frame (x east, y north, z up from the sea). Env AO_UNCAPPED=1, AO_PRESET. Writes DIR/place_time.json and a picture a view.
extends SceneTree

var a := {"--record": "", "--views": "", "--out": "/tmp/place_time", "--secs": "4", "--questions": "", "--ride": "0", "--water": "", "--only": "", "--night": "0"}
const Clock := preload("res://tools/perf_runner/perf_runner.gd")
var m: KitPlay; var g: GameRoot; var at_ := Vector3.ZERO; var to_ := Vector3.FORWARD
const O := preload("res://core/m06_observe/observe_camera.gd"); var glass := false
const LIFE := {"atlas": "AtlasPlug", "small_sub": "", "grazers": "Graze", "snappers": "Meeting", "clownfish": "Family", "far_schools": "FarLife", "crab": "Perch", "foxfaces": "Dwell_shy", "triggerfish": "Dwell_digger"}      # what lives here -> its node's name (the subs are a group)
const TODAY := ["a quarter of the pixels", "corals", "sand", "stones", "sun_shadows", "short_haze", "god_rays", "coral counted as moving, as before", "the sand's cut", "corals' short program far off", "anemones drawn as standing still",
	"mirror", "sea", "polyps", "a splash that never ends", "a sky mood", "small_sub", "atlas", "her drawing"]      # --questions today: the short session of 28 Dec, the most telling first
const NOW29 := ["a quarter of the pixels", "corals", "large corals as fine as before", "sun_shadows", "kept_shade", "MetalFX instead of FSR 2", "sand", "stones", "god_rays", "short_haze", "lists that stand still", "corals' short program far off", "sea", "mirror",
	"a splash that never ends", "her drawing"]      # --questions now29: the run of 29 Dec (polyps and a sky mood: 0 on 28 Dec, not asked again)
const NOW30 := ["a quarter of the pixels", "corals", "Godot's light on corals, rock, sand", "sun_shadows", "kept_shade", "sand", "stones", "god_rays", "sea", "mirror", "a splash that never ends", "her drawing"]      # --questions now30: the run of 30 Dec (what cost or brought under .3 ms on the 29th is not asked again)
const SHIP_ASKS := ["small_sub", "its lamps by day, as before", "atlas"]      # at the ship, near and from 14 m
const PICTURED := ["MetalFX instead of FSR 2", "kept_shade", "large corals as fine as before"]      # their picture is kept too
const GLASS_ASKS := ["corals", "sand", "stones", "sun_shadows", "glass_cut", "sand_tiles", "behind_stones"]
var rows := []; var count := "--count" in OS.get_cmdline_user_args()      # triangles only, for a slow machine: a few frames a question and no times

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size(): if a.has(u[k]) and k + 1 < u.size(): a[u[k]] = u[k + 1]
	DirAccess.make_dir_recursive_absolute(a["--out"]); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	if not "--windowed" in u and OS.get_environment("AO_WINDOWED") != "1": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g
	if OS.get_environment("AO_FRAME_MARK") == "1": _marks()
	_run.call_deferred()

## For tools/perf_runner/handover_count (what each picture hands over to the card): a list of a size nothing else has, after every picture
func _marks() -> void:
	var rd := RenderingServer.get_rendering_device(); var src := "#version 450\nlayout(local_size_x = 1) in;\n"; var us := []; var b := rd.storage_buffer_create(16)
	for i in 37: src += "layout(set = 0, binding = %d) buffer B%d { uint x%d; };\n" % [i, i, i]; var u := RDUniform.new(); u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER; u.binding = i; u.add_id(b); us.append(u)
	var s := RDShaderSource.new(); s.language = RenderingDevice.SHADER_LANGUAGE_GLSL; s.source_compute = src + "void main() { x0 = 0u" + "".join(range(1, 37).map(func(i): return " + x%d" % i)) + "; }"
	var sh := rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(s))
	_mark_of = [us, sh]; RenderingServer.frame_post_draw.connect(func(): RenderingServer.call_on_render_thread(_mark))      # (a bound method, never a lambda: tests/run_quit.sh)
var _mark_of := []
func _mark() -> void: var rd := RenderingServer.get_rendering_device(); rd.free_rid(rd.uniform_set_create(_mark_of[0], _mark_of[1], 0))

func _v(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

var stand_ := Vector3.ZERO; var hold := false      # she stays where the view puts her: her drift moved the ledge's triangles by .1 million from one run to the next (25 Dec)
var free_aim := false      # she looks where she likes (in the ship)
func _aim() -> void:
	if free_aim: return
	if hold: g.girl.body.global_position = stand_; g.girl.body.velocity = Vector3.ZERO; g.girl.body.motor.swimmer.vel = Vector3.ZERO
	if m.kit != null: m.kit.want_up = glass
	if glass: Input.action_press("thrust")
	var d := to_ - at_; g.cam.yaw = atan2(-d.x, -d.z); g.cam.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func _wait(s: float, frames := 10) -> void:
	var t := Time.get_ticks_usec() + int(s * 1e6); var n := 0
	if count: t = 0; frames = mini(frames, 16 if frames >= 20 else 2)
	while Time.get_ticks_usec() < t or n < frames: _aim(); await process_frame; n += 1

## Through the glass the lens itself is set, after the camera's own step: moved by moving her, it swung 1.6 to 9 m off its place (27 Dec)
var pinned := false
func _pin(_tick = 0) -> void:
	if pinned and _after.is_valid(): _after.call()
	if pinned: g.cam.look_at_from_position(at_, to_)

## The lens beside something that moves, a fish or her own head, and going with it (views "fish", "her"); she herself waits where the view says, so that the fish is not frightened
var _after := Callable()
func _fish(species: String) -> Callable:      # where the first fish of this kind is, [place, heading, length]
	for n in get_nodes_in_group("observe_subjects"):
		if n.get("mind") != null and n.get("rec") is Dictionary and n.rec.get("species", "") == species and "fish" in n.mind and not n.mind.fish.is_empty(): return func() -> Array: var f = n.mind.fish[0]; return [f.pos, f.face, f.len]
	for n in g.school_nodes: if n.species_id == species and n.sim != null: return func() -> Array: return [n.sim.origin + n.sim.x[0] * n.sim.bl, n.sim.e[0], n.sim.bl * n.sim.L[0]]
	return Callable()
func _beside(of: Callable, far: float) -> bool:      # an open side of it: as seen from abeam and a little ahead, or the next best
	var q: Array = of.call(); var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; var sky := g.get_world_3d().direct_space_state; var yaw := atan2(-q[1].z, q[1].x)
	for up: float in [0.15, 0.45, 0.9]:
		for k: float in [70.0, -70.0, 110.0, -110.0, 40.0, -40.0, 150.0, -150.0, 0.0, 180.0]:
			var d := Vector3(1, up, 0).normalized().rotated(Vector3.UP, yaw + deg_to_rad(k)) * far; ray.from = q[0] + d; ray.to = q[0]
			if not sky.intersect_ray(ray).is_empty(): continue
			_after = func() -> void: to_ = of.call()[0]; at_ = to_ + d
			_after.call(); return true
	return false

## ms from the last picture to this one, taken before this round's steps of the game. The clock read at process_frame comes after them: with one step in one picture and two in the next it goes to and fro by what a step
## takes (7 ms on the Mac, 28 Dec), though the pictures come evenly: every p95 of a running game before 29 Dec 2026 is too high by that. Godot cuts it at eight steps: a long stop shows in the other clock
func _shot(to: String) -> void:
	if DisplayServer.get_name() == "headless": return      # (a dry run without a window: nothing is ever drawn)
	await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg(a["--out"].path_join(to), 0.92)
## What the game holds, MB: pictures and shapes on the card (on a Mac the same memory as all else), and what its own code and data take. Programs and the system's own share are in neither: a Mac's "footprint" tells the whole
func _memory(at: String) -> String:
	var mb := func(m: int) -> float: return Performance.get_monitor(m) / 1048576.0
	return "PLACE MEMORY %-8s on the card %.0f MB (pictures %.0f, shapes %.0f), code and data %.0f, at most %.0f so far" % [at, mb.call(Performance.RENDER_VIDEO_MEM_USED), mb.call(Performance.RENDER_TEXTURE_MEM_USED), mb.call(Performance.RENDER_BUFFER_MEM_USED), mb.call(Performance.MEMORY_STATIC), mb.call(Performance.MEMORY_STATIC_MAX)]
func _gap() -> float: return root.get_process_delta_time() * 1000.0

func _glass_down() -> void:
	hold = false; pinned = false; _after = Callable()
	if glass: glass = false; Input.action_release("thrust"); m.kit.cam_core._zoom_spr.reset(1.0); await _wait(1.5, 20)

## The mean of a stretch, ms; `ab`: the frames with the water's mirror and those without, apart (it is drawn every second frame)
## 95 of 100: of what lies between two pictures, as Godot itself takes the time, at the start of a picture's round (_gap)
func _clock(secs: float) -> Dictionary:
	if count: _aim(); await process_frame; return {"mean_ms": 0.0, "ab": [0.0, 0.0], "p95_ms": 0.0, "frames": 1}
	var ms := []; var gaps := []; var prev := Time.get_ticks_usec(); var end := prev + int(secs * 1e6); var s := [0.0, 0.0]; var rd := RenderingServer.get_rendering_device(); var on_card := {}; var seen := 0; var last := -1
	while Time.get_ticks_usec() < end or ms.size() < 6 or ms.size() % 2 == 1:
		_aim(); await process_frame
		var now := Time.get_ticks_usec(); ms.append((now - prev) / 1000.0); prev = now; s[ms.size() % 2] += ms[-1]; gaps.append(_gap())
		if rd != null and rd.get_captured_timestamps_count() > 1 and rd.get_captured_timestamps_frame() != last: last = rd.get_captured_timestamps_frame(); seen += 1; Clock._add_passes(rd, on_card)
	for k in on_card: on_card[k] = snappedf(on_card[k] / seen, 0.001)
	var so := gaps.duplicate(); so.sort(); var h := ms.size() / 2.0
	return {"mean_ms": (s[0] + s[1]) / ms.size(), "ab": [maxf(s[0], s[1]) / h, minf(s[0], s[1]) / h], "p95_ms": so[int(ms.size() * 0.95)], "frames": ms.size(), "passes": on_card}

func _run() -> void:
	if g != null: g.ready.connect(func() -> void: print(_memory("built")))
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	print(_memory("loaded"))
	while (Kept._busy >= 0 or not Kept._todo.is_empty()) and DisplayServer.get_name() != "headless": await process_frame      # at a first start the fish's pictures are packed behind the play: not while the clock runs
	m.ui.visible = false
	if not "--windowed" in OS.get_cmdline_user_args() and OS.get_environment("AO_WINDOWED") != "1":
		await _wait(8.0)
		if DisplayServer.window_get_size().x < DisplayServer.screen_get_usable_rect().size.x: print("PLACE NOT_FULLSCREEN ", DisplayServer.window_get_size()); quit(4); return
	var w := g.world_root; var place: ScenePlace = null
	for q in root.find_children("*", "Node3D", true, false): if q is ScenePlace and not q.part: place = q      # (what stands beside it, way_out.json, is no garden of its own)
	var fx := func(what: Object, key: String, off, on) -> Array: return [what.set.bind(key, off), what.set.bind(key, on)]
	var ask := {"mirror": [func(): SeaMirror.SHOW = false, func(): SeaMirror.SHOW = true], "god_rays": fx.call(w, "god_rays", false, true), "sun_shadows": [_sun_shadows.bind(w, false), _sun_shadows.bind(w, true)], "short_haze": [func(): HazeProgram.ON = false, func(): HazeProgram.ON = true], "kept_shade": [      # "without" = Godot's own map in place of the kept shade, as before 29 Dec: saves less than nothing if that was worth it
		func(): KeptShade.ON = false, func(): KeptShade.ON = true], "lists that stand still": [func(): StillRows.ON = false, func(): StillRows.ON = true],
		"deep_net": [func(): CausticsMap.DEEP = false; w.caustics._push(), func(): CausticsMap.DEEP = true; w.caustics._push()], "shade_share": fx.call(w.light, "shadow_opacity", 1.0, w.light.shadow_opacity),
		"spray_hidden": [func(): SeaSpray.UNDER = false, func(): SeaSpray.UNDER = true], "sand_tiles": [func(): SandTiles.on = false, func(): SandTiles.on = true], "sea": [g.mounts.set_mount.bind("sea", false), g.mounts.set_mount.bind("sea", true)]}
	ask["Godot's light on corals, rock, sand"] = [_own_light.bind(false), _own_light.bind(true)]      # "without" = Godot's own light on them, as before 30 Dec: saves less than nothing
	ask["its lamps by day, as before"] = [func(): Rig.LAMP_COUNTS = 0.0, func(): Rig.LAMP_COUNTS = lamps_]      # "without" = the ship's lamps never off, as before 29 Dec: saves less than nothing
	if g.touch: ask["a splash that never ends"] = [_splash.bind(true), _splash.bind(false)]      # "without" = with it: saves less than nothing. Splash and wake (AO_SEA_TOUCH), which sleeps while nothing touches the water
	if place: ask["large corals as fine as before"] = [_big.bind(place.cell, 1.0), _big.bind(place.cell, ReefCell.big_near)]
	var mfx := Graphics.upscaler_of("metalfx_temporal"); var own_mode := root.scaling_3d_mode; var own_aa := root.screen_space_aa
	if mfx >= 0: ask["MetalFX instead of FSR 2"] = [func(): root.scaling_3d_mode = mfx; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED, func(): root.scaling_3d_mode = own_mode; root.screen_space_aa = own_aa]
	var ship: Node = get_first_node_in_group("vessels"); if ship and ship.get("_whole"): ask["ship in few pieces"] = [_whole.bind(ship, false), _whole.bind(ship, true)]      # "without" = in all its pieces, as before 29 Dec
	if place: ask["corals"] = [_corals.bind(place.cell, false), _corals.bind(place.cell, true)]; ask["soft_corals"] = fx.call(place.soft, "visible", false, true)
	if a["--water"] != "":      # other settings of this level's water than its record has: all programs are built anew with their numbers, once
		var by: Object = instance_from_id(WorldRoot.level_water.by); var now_ := WorldRoot.level_water.duplicate(); for k in ["by", "id"]: now_.erase(k)
		for p in a["--water"].split(","): now_[p.get_slice("=", 0)] = float(p.get_slice("=", 1))
		WorldRoot.set_level_water(now_, by); g._applied_hours = -99.0; print("PLACE water ", a["--water"]); await _wait(15.0 if float(a["--secs"]) >= 1.0 else 1.0, 20)
	for n: String in LIFE:
		var those: Array = get_nodes_in_group("vessels") if n == "small_sub" else root.find_children(LIFE[n], "Node", true, false)
		if not those.is_empty(): ask[n] = [_life.bind(those, false), _life.bind(those, true)]
	for n in g.school_nodes: ask[String(n.species_id)] = [n.set.bind("visible", false), n.set.bind("visible", true)]      # a school of its own: cowfish, boxfish
	ask["Atlas's display"] = [_feed.bind(true), _feed.bind(false)]      # "without" = the display in the ship with what Atlas's camera sees is ON, from where she looks: saves less than nothing; limit 25 ms a second, 3 ms a picture
	ask["a sky mood"] = [w.set_sky_mood.bind("trade_day", false), w.set_sky_mood.bind("", false)]      # "without" = clouds and true air on, at the place's own hour: saves less than nothing. Only when asked for by name
	if g.girl.mq != null: ask["her drawing"] = fx.call(g.girl.mq, "visible", false, true)
	if place: ask["glass_cut"] = [_pick.bind(place.cell, false), _pick.bind(place.cell, true)]
	if place and place.cell.screen: ask["behind_stones"] = [func(): ReefCell.behind = false, func(): ReefCell.behind = true; place.cell._look_eye = Vector3(1e9, 1e9, 1e9)]      # "without" = the corals behind the stones given too: it saves less than nothing
	if place:
		var stones := place.get_children().filter(func(q): return q is MeshInstance3D and not String(q.name).begins_with("Sand") and q.get_class() == "MeshInstance3D"); var sand := place.get_children().filter(func(q): return q is Node3D and String(q.name).begins_with("Sand"))
		for p in [["stones", stones], ["sand", sand]]: if not p[1].is_empty(): ask[p[0]] = [_show.bind(p[1], false), _show.bind(p[1], true)]
	if place and place.bodies: ask["polyps"] = [func(): PolypField.on = false, func(): PolypField.on = true]      # (its own _process sets `visible` anew each frame)
	if place: ask["corals' short program far off"] = [_far_corals.bind(place.cell, false), _far_corals.bind(place.cell, true)]      # "without" = one program for all, as before 28 Dec: saves less than nothing
	if not SoftLife._mats.is_empty(): ask["anemones drawn as standing still"] = [_soft_moving.bind(true), _soft_moving.bind(false)]      # "without" = counted as moving, as before 28 Dec: saves less than nothing
	if place: for n: String in PROGRAMS: ask["coral " + n] = [_program.bind(n), _program.bind("")]
	if place: for n: String in SAND_PROGRAMS: ask["sand " + n] = [_sand.bind(place, n), _sand.bind(place, "")]
	var places := root.find_children("*", "Node3D", true, false).filter(func(q): return q is ScenePlace)
	if place and place.sand_split: ask["the sand's cut"] = [_sand_old.bind(places, true), _sand_old.bind(places, false)]      # "without" = as before it: saves less than nothing
	var share := root.scaling_3d_scale; ask["a quarter of the pixels"] = fx.call(root, "scaling_3d_scale", share * 0.5, share)
	if root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT and Graphics.wanted() == "quality":      # what the smaller finished picture brings (Gary's pick B): this one saves less than nothing
		ask["enlarged to every line"] = [func(): Graphics.picture_lines(root, 0); root.scaling_3d_scale = Graphics.QUALITY_SCALE, func(): Graphics.canvas(root, "quality"); root.scaling_3d_scale = share]
	var names: Array = [] if a["--questions"] == "none" else a["--questions"].split(",") if a["--questions"] != "" else ask.keys().filter(func(n): return not LIFE.has(n) and not n.begins_with("coral ") and not n.begins_with("sand ") and not n in ["her drawing", "glass_cut", "a sky mood"]) + ["suit_room", "redraw"]
	if a["--questions"] == "programs": names = ["corals"] + Array(PROGRAMS.keys()).map(func(n): return "coral " + n) + ["corals' short program far off", "anemones drawn as standing still"].filter(func(n): return ask.has(n)) + ["sand", "the sand's cut"] + Array(SAND_PROGRAMS.keys()).map(func(n): return "sand " + n)
	if a["--questions"] == "today": names = TODAY.filter(func(n): return ask.has(n))
	if a["--questions"] == "now30": names = NOW30.filter(func(n): return ask.has(n))
	if a["--questions"] == "now29": names = NOW29.filter(func(n): return ask.has(n))
	var secs := float(a["--secs"])
	for view in JSON.parse_string(FileAccess.get_file_as_string(a["--views"])):
		if a["--only"] != "" and not view[0] in a["--only"].split(","): continue
		at_ = _v(view[1]); to_ = _v(view[2]); g.clock.paused = false
		if view[0] == "life_school": _to_school()
		if view.size() > 3 and view[3] in ["seated", "scan"]: print("PLACE at %s, %d s" % [view[0], Time.get_ticks_msec() / 1000])
		if view.size() > 3 and view[3] == "seated": await _seated(ship, secs); continue
		if view.size() > 3 and view[3] == "scan": await _scan(secs); continue
		if view.size() > 3 and view[3] == "ship" and ship: to_ = ship.global_position if ship is Node3D and ship.global_position != Vector3.ZERO else ship.frame().origin; at_ = to_ + (at_ - to_).normalized() * float(view[4])
		var b = g.girl.body; b.global_position = at_; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		_aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw; g.cam.core = g.cam.core.get_script().new()
		var how: String = view[3] if view.size() > 3 else ""; var eyes := how == "eyes"; await _glass_down()      # "eyes" = as she sees it herself, "brief" = how fast it runs, no questions
		g.cam.shot = "first_person" if eyes else "explore"
		if eyes: for i in 3: await _wait(1.0, 12); b.global_position += at_ - g.cam.global_position      # her head stands before her middle
		if how == "glass":
			glass = true; stand_ = at_; hold = true; var tries := 0
			while (m.kit.cam_core.zoom < O.ZOOM_MAX - 0.05 or m.kit.cam_core.blend < 0.99) and tries < 300: tries += 1; m.kit.cam_core._zoom_spr.reset(O.ZOOM_MAX); await _wait(0.02, 1)      # (turned up at once: on a slow machine the way there took minutes)
			if not g.ticked.is_connected(_pin): g.ticked.connect(_pin)
			pinned = true; await _wait(1.0, 10)
			print("PLACE %-8s the lens stands %.2f m from its place" % [view[0], g.cam.global_position.distance_to(at_)])
			if tries >= 300: print("PLACE %-8s the glass did not zoom in: %.2f" % [view[0], m.kit.cam_core.zoom])
		stand_ = b.global_position if eyes else stand_ if glass else at_; hold = true
		if how in ["fish", "her"]:
			var of := _fish(String(view[4])) if how == "fish" else func() -> Array: return [g.girl.eye_point(), -Basis(Vector3.UP, g.girl.body.motor.swimmer.yaw).z, 0.3]
			if not g.ticked.is_connected(_pin): g.ticked.connect(_pin)
			await _wait(2.0 if secs >= 1.0 else 0.1, 20)
			if not of.is_valid() or not _beside(of, float(view[5])): print("PLACE %-8s not found, or no open side" % view[0]); continue
			pinned = true; print("PLACE %-8s the lens %.2f m from it, she %.1f m" % [view[0], at_.distance_to(to_), stand_.distance_to(to_)])
		print("PLACE at %s, %d s" % [view[0], Time.get_ticks_msec() / 1000])
		await _wait(6.0 if secs >= 1.0 else 1.0, 20)      # the maps round her are drawn anew, the light settles, the programs are built
		if eyes and place and place.bodies and PolypField.on:
			var tries := 0
			while place.bodies.drawn == 0 and tries < 600: tries += 1; await _wait(0.05, 1)      # the polyps' places are found on a worker, the first time she is this close
		if place:      # after a jump the corals' pick keeps the wide slack of a very fast eye until she moves again (ReefCell._process), up to .6 million triangles: take it again standing still
			place.cell._last_eye = Vector3(1e9, 0, 0); await _wait(0.05, 2)
			var since := Time.get_ticks_msec()
			while not place.cell.idle() and Time.get_ticks_msec() - since < 20000: _aim(); await process_frame
			if not place.cell.idle(): print("PLACE %-8s the corals' pick does not come to rest (awake %s, in the tree %s, eye %.1f m from its last): timed all the same" % [view[0], place.cell.can_process(), place.cell.is_visible_in_tree(), place.cell._eye().distance_to(place.cell._last_eye)])
		var run := await _clock(secs)      # the game running
		if "suit_room" in names and view[0] in ["arrival", "ledge"]: await _suit_room(secs)
		var asks: Array = [] if how == "brief" or names.is_empty() else SHIP_ASKS if how == "ship" else ["her drawing"] if how == "her" else [view[4]] if how == "fish" else names if a["--questions"] != "" else (LIFE.keys() + ["her drawing"] if how == "life" else GLASS_ASKS if glass else names)
		g.clock.paused = not how in ["life", "ship", "fish"]; await _wait(1.0); var base := await _clock(secs)
		await _shot(view[0] + ".jpg")
		var R := RenderingServer; var tris := R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var row := {"view": view[0], "running": run, "still": base, "triangles": tris, "eye": _eye(), "size": str(root.get_visible_rect().size), "scale": share, "parts": []}; rows.append(row)
		print(_memory(view[0]))
		print("PLACE %-8s running %.1f ms (95 of 100 under %.1f), standing still %.1f, %d thousand triangles (the eye's own + its sun shadows: %s), %s at %.2f; polyps %d" % [view[0], run.mean_ms, run.p95_ms, base.mean_ms, tris / 1000, row.eye, row.size, share, place.bodies.drawn if place and place.bodies else 0])
		var steps: Array = base.get("passes", {}).keys(); steps.sort_custom(func(x, y): return base.passes[x] > base.passes[y])
		for k in steps.slice(0, 24): print("PLACE %-8s on the card %-44s %6.2f ms" % [view[0], k, base.passes[k]])
		if "redraw" in names and view[0] == "ledge": await _redraw(w, 1 if count else 8)
		if how == "life" and not asks.is_empty() and view[0] == "life_garden": await _thinks(maxf(secs * 2.0, 1.0))
		for n: String in asks:
			if not ask.has(n): continue
			ask[n][0].call(); await _wait(2.0 if secs >= 1.0 else 0.1, 4); await _built(); var off := await _clock(secs * 0.5); var left := R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); var eye := _eye()
			if n in PICTURED: await _shot("%s_without_%s.jpg" % [view[0], n.validate_filename().replace(" ", "_")])
			ask[n][1].call(); await _wait(2.0 if secs >= 1.0 else 0.1, 4)
			if n in ["sun_shadows", "kept_shade"]: await _built()      # the kept shadows stand again before the clock runs
			var again := await _clock(secs * 0.5)
			var saves: float = (base.mean_ms + again.mean_ms) * 0.5 - off.mean_ms; row.parts.append({"part": n, "saves_ms": saves, "off": off, "again": again, "triangles_left": left, "eye_left": eye})
			print("PLACE %-8s without %-24s saves %+.1f ms (untouched %.1f and %.1f; %d thousand triangles left, the eye's %s)" % [view[0], n, saves, base.mean_ms, again.mean_ms, left / 1000, row.parts[-1].eye_left]); base = again
			_save()
		_save()
	if float(a["--ride"]) > 0.0: await _glass_down(); await _ride(float(a["--ride"]))
	if a["--night"] == "1": await _glass_down(); await _night(secs, float(a["--ride"]))
	print("PLACE done"); quit()

const Rig := preload("res://adapters/godot/vessel_rig.gd"); const OwnPlace := preload("res://adapters/godot/own_light_place.gd"); var lamps_ := Rig.LAMP_COUNTS
func _own_light(on: bool) -> void: ReefCell.light_ours = on; OwnPlace.on = on

## The moonless night: all that swims lights the plankton round it (adapters/godot/plankton.gd). Its cost = with it and without it in the same minute, hanging still among the fish, and swimming (she herself stirs the most)
func _night(secs: float, speed: float) -> void:
	var pl = g.get("plankton"); if pl == null: print("PLACE night: no plankton here"); return
	var view: Array = JSON.parse_string(FileAccess.get_file_as_string(a["--views"])).filter(func(v): return v[0] == "arrival")[0]; at_ = _v(view[1]); to_ = _v(view[2]); stand_ = at_; hold = true; g.cam.shot = "explore"; g.clock.paused = false
	g.world_root.set_sky_mood("star_night"); g.clock.set_hours(g.world_root.hours); g.world_root.lit_anew.emit()      # (as sleep_fade.gd does it: a clock whose hours are set by hand goes back to the day)
	print("PLACE at night, %d s" % [Time.get_ticks_msec() / 1000]); await _wait(12.0 if secs >= 1.0 else 1.0, 20); await _built()
	var dark: Callable = pl.lux; var got := {}
	if dark.call() > pl.DARK: print("PLACE night: it is not dark (%.0f lux), so nothing is timed" % dark.call()); return
	for how: String in ["with", "without", "with again"]:
		pl.lux = dark if how != "without" else func() -> float: return 1e6
		await _wait(4.0 if secs >= 1.0 else 0.1, 4); got[how] = await _clock(secs); await _shot("night_%s.jpg" % how.replace(" ", "_"))
	rows.append({"view": "night", "with": got["with"], "without": got["without"], "again": got["with again"], "awake": pl.awake, "lux": dark.call()}); _save()
	print("PLACE night    hanging still: with the glow %.1f and %.1f ms, without %.1f (light on the sea %.4f lux, water stirred %.1f)" % [got["with"].mean_ms, got["with again"].mean_ms, got["without"].mean_ms, dark.call(), pl.awake])
	var ship: Node = get_first_node_in_group("vessels")
	if ship: 
		var of_: Vector3 = ship.global_position if ship is Node3D and ship.global_position != Vector3.ZERO else ship.frame().origin; to_ = of_; at_ = of_ + (_v([21, 29, -8.0]) - of_).normalized() * 6.0; stand_ = at_
		await _wait(8.0 if secs >= 1.0 else 0.5, 20); await _built(); var c := await _clock(secs); await _shot("night_ship.jpg"); rows.append({"view": "night_ship", "running": c}); _save(); print("PLACE night    at the ship, 6 m: %.1f ms (95 of 100 under %.1f)" % [c.mean_ms, c.p95_ms])
	if speed <= 0.0: return
	for on: bool in [true, false]:
		pl.lux = dark if on else func() -> float: return 1e6
		print("PLACE night    she swims, %s the glow:" % ["with" if on else "without"]); await _ride(speed)
	pl.lux = dark

## To where the grazing school is now, 3 m from its middle on a side with open water between
func _to_school() -> void:
	var q: Node = root.find_child("Graze", true, false)
	if q == null or q.graze.fish.is_empty(): return
	var mid := Vector3.ZERO; for f in q.graze.fish: mid += f.pos / q.graze.fish.size()
	for up: float in [0.5, 1.2]:
		for k in 12:
			var p := mid + Vector3(cos(k * TAU / 12.0) * 3.0, up, sin(k * TAU / 12.0) * 3.0)
			if q.graze.clear.call(p, mid + Vector3.UP * 0.3) and q.graze.clear.call(p, p - Vector3.UP * 0.8): at_ = p; to_ = mid; return
	print("PLACE life_school: no open side, so from where the list says")

## What Atlas's camera draws for its display in the ship (adapters/godot/atlas_lens.gd), here from her own eye, at the rate it has in play
class Fed extends Node:
	var lens := AtlasLens.new(); var from_us := Time.get_ticks_usec()
	func _ready() -> void: add_child(lens)
	func _physics_process(dt: float) -> void: lens.show_feed(dt, {"live": true, "lit": 1.0, "wide": 56.0, "eye": get_viewport().get_camera_3d().global_transform})
var _fed: Fed = null
func _feed(on: bool) -> void:
	if on: _fed = Fed.new(); root.add_child(_fed); _fed.lens.setup(g.world_root); return
	var n := RenderingServer.viewport_get_render_info(_fed.lens._vp.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("PLACE Atlas's display: %.1f pictures a second, %d thousand triangles in one" % [_fed.lens.drawn * 1e6 / (Time.get_ticks_usec() - _fed.from_us), n / 1000]); _fed.queue_free(); _fed = null

## Something alive taken out of the running game and put back: neither drawn nor thinking
var _all := []
func _sun_shadows(w: WorldRoot, on: bool) -> void:      # none at all: neither the kept ones nor Godot's map
	if not on: KeptShade.ON = false; w.kept_shade._off(); w.light.shadow_enabled = false; return
	w.light.shadow_enabled = true; KeptShade.ON = kept_
var kept_ := KeptShade.ON
func _big(c: ReefCell, k: float) -> void: ReefCell.big_near = k; c._fpx = 0.0; c._last_eye = Vector3(1e9, 0, 0)
func _whole(ship: Node, on: bool) -> void:
	for q in ship._whole: q.visible = on
	for q in ship.find_children("*", "MeshInstance3D", true, false): if q.has_meta("joined"): q.visible = not on

## She climbs in and sits: how fast it runs from the pilot's seat, with the small ship's displays on, then with Atlas's camera on its display too
var _press := false
func _seated(ship: Node, secs: float) -> void:
	if ship == null: return
	var had: Callable = g.input_source; hold = false; g.clock.paused = false; var b = g.girl.body; var act = b.motor.act; var from: Vector3 = ship.frame() * Vector3(-3.6, -0.3, 2.5)
	b.motor.swimmer.set_pose(from, 0.0, 0.0); b.global_position = from - Vector3(0, 0.42, 0); g.cam.core = g.cam.core.get_script().new(); g.cam.shot = "explore"
	g.input_source = func(_t: float): var k = preload("res://core/m01_input/input_packet.gd").new(); k.board_pressed = _press; _press = false; return k
	var t := 0.0; var again := 2.0
	while not (act.kind == "aboard" and act.phase == "seated") and t < 40.0:
		await process_frame; t += root.get_process_delta_time(); again -= root.get_process_delta_time(); if again < 0.0 and act.kind != "aboard": _press = true; again = 4.0
	if act.kind != "aboard": print("PLACE seated   she did not get in (%s)" % act.refused); g.input_source = had; return
	free_aim = true; await _wait(6.0 if secs >= 1.0 else 1.0, 20); var run := await _clock(secs); await _shot("seated.jpg")
	var row := {"view": "seated", "running": run, "still": run, "eye": _eye(), "parts": []}; rows.append(row); print("PLACE %-8s running %.1f ms (95 of 100 under %.1f), %s thousand triangles" % ["seated", run.mean_ms, run.p95_ms, row.eye])
	_feed(true); await _wait(2.0 if secs >= 1.0 else 0.1, 4); await _built(); var fed := await _clock(secs); _feed(false); row.parts.append({"part": "Atlas's display", "saves_ms": run.mean_ms - fed.mean_ms, "off": fed}); print("PLACE %-8s with Atlas's camera on the display %.1f ms (95 of 100 under %.1f)" % ["seated", fed.mean_ms, fed.p95_ms])
	free_aim = false; _press = true; t = 0.0
	while act.kind == "aboard" and t < 15.0: await process_frame; t += root.get_process_delta_time()
	g.input_source = had; _save()

## Atlas meets a species he does not know (since 29 Dec): his whole scan of a snapper, seen as she plays, every picture timed. It begins as her finished film would begin it (atlas_plug.gd met); what to look for is a stop at its first picture
func _scan(secs: float) -> void:
	var comp = get_first_node_in_group("companions"); if comp == null or comp.atlas == null or comp.atlas.get("meets") == null: print("PLACE scan     nobody here to scan"); return
	var had: Callable = g.input_source; hold = false; await _glass_down(); g.clock.paused = false; var b = g.girl.body; b.motor.mode = b.motor.Mode.SWIM; var k = comp.atlas.meets; k.known = {}
	b.motor.swimmer.set_pose(at_, 0.0, 0.0); b.global_position = at_; _aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw; g.cam.core = g.cam.core.get_script().new(); g.cam.shot = "explore"
	g.input_source = func(_t: float): return preload("res://core/m01_input/input_packet.gd").new()
	free_aim = true; await _wait(6.0 if secs >= 1.0 else 1.0, 20); var before := await _clock(secs); var seen := {}; var ever := false; var t := 0.0
	while k.find == null and t < 90.0:      # the snappers come to her by themselves; he begins once one is calm and near
		if seen.is_empty(): for n in get_nodes_in_group("observe_subjects"): var s: Dictionary = n.observe_subject(g.girl.eye_point(), -g.cam.global_basis.z); if s.get("species", "") == "snapper": seen = s; ever = true; comp.met(s); break
		await process_frame; t += root.get_process_delta_time(); if int(t / 15.0) != int((t - root.get_process_delta_time()) / 15.0): seen = {}      # (every 15 s she films one anew: the first may have left)
	if k.find == null:      # (29 Dec, on the Mac, twice, and never in the cloud: so it says what he waits for)
		var was_: float = k._wait; k._wait = 0.0; var f: Dictionary = comp._new_one(); k._wait = was_; var mind = comp.atlas.mind
		print("PLACE scan     he did not begin in 90 s (%s); he waits for %s, his seat %s for %.1f s, the animal %s, %.1f m from him, calm %.2f, she swims %.2f m/s" % ["a snapper seen" if ever else "no snapper seen", k.waits, mind.perch, mind.pass_t, f.get("id", "out of sight"), f.pos.distance_to(comp.atlas.flight.pos) if f.has("pos") else -1.0, f.get("calm", 0.0), b.velocity.length()])
	if k.find == null: g.input_source = had; free_aim = false; return
	var gaps := []; var beats := []; var notes := SlowNotes.new(null); var ends: int = k.events.size(); var shot := false; t = 0.0
	while t < 45.0 and not k.events.slice(ends).any(func(e): return e[0] == "shown" or String(e[0]).begins_with("broken")):
		await process_frame; var d := _gap(); t += d / 1000.0; notes.frame(gaps.size(), d); gaps.append(d); beats.append(k.find.beat if k.find != null else -1)
		if not shot and beats[-1] == 4: shot = true; await _shot("scan.jpg"); await process_frame; await process_frame
	var so := gaps.duplicate(); so.sort(); var sum := 0.0; for x in gaps: sum += x
	rows.append({"view": "scan", "before": before, "gap_ms": gaps, "beats": beats, "slow": notes.notes, "events": k.events.slice(ends)}); notes.say("PLACE scan    ")
	print("PLACE scan     before it %.1f ms; his scan %.0f s, mean %.1f ms, 95 of 100 under %.1f, slowest %.1f in picture %d of %d (beat %d); %s" % [before.mean_ms, sum / 1000.0, sum / gaps.size(), so[int(so.size() * 0.95)], so[-1], gaps.find(so[-1]), gaps.size(), beats[gaps.find(so[-1])], k.events.slice(ends)])
	g.input_source = had; free_aim = false; _save()

func _life(those: Array, on: bool) -> void:
	for q: Node in those: q.visible = on
	if not on: _all = g._plugs.duplicate(); g._plugs = _all.filter(func(p): return not p[0] in those)
	elif not _all.is_empty(): g._plugs = _all

## What each thing with a mind of its own thinks a tick, on the processor: every plug stands behind a clock for a while
class Clocked extends RefCounted:
	var of: Node; var us := 0; var n := 0
	func plug_tick(dt: float, services) -> void: var t := Time.get_ticks_usec(); of.plug_tick(dt, services); us += Time.get_ticks_usec() - t; n += 1

func _thinks(secs: float) -> void:
	var own: Array = g._plugs; var by := own.map(func(p): var c := Clocked.new(); c.of = p[0]; return [c, p[1]]); g._plugs = by; await _wait(secs, 60); g._plugs = own; var got := {}; var sum := 0.0
	for c in by: var ms: float = c[0].us / 1000.0 / maxi(c[0].n, 1); sum += ms; if ms >= 0.005: got[String(c[0].of.name)] = got.get(String(c[0].of.name), 0.0) + snappedf(ms, 0.001)
	rows.append({"view": "thinks", "ms_a_tick": got, "sum": sum, "ticks": by[0][0].n}); _save(); print("PLACE thinks, ms a tick: ", got, " together %.2f (%d ticks)" % [sum, by[0][0].n])

## The corals picked by the lens (on) or by the wide pass, at once
func _pick(c: ReefCell, on: bool) -> void: ReefCell.eye_tight = on; c._last_eye = Vector3(1e9, 0, 0)

## What the thick suit's say in her pose costs (core/m04_body/suit_room.gd): its own time on the processor, a call, and the frame with and without it. The game runs, or she is not posed
class Timed extends RefCounted:
	var of: RefCounted; var ok := true; var us := 0; var calls := 0
	var ground: Dictionary:      # (what she stands on is told to the room each frame: actor_rig.gd)
		set(v): of.ground = v
		get: return of.ground
	func clear(a, b, c): var t := Time.get_ticks_usec(); var r = of.clear(a, b, c); us += Time.get_ticks_usec() - t; calls += 1; return r

func _suit_room(secs: float) -> void:
	var skin = g.girl.mq.skin_body if g.girl.mq != null else null
	if skin == null or not "room" in skin or skin.room == null: print("PLACE suit_room is not worn here"); return
	var own: RefCounted = skin.room; var timed := Timed.new(); timed.of = own; var on := []; var off := []
	for k in 2:
		skin.room = timed; await _wait(0.3, 2); on.append((await _clock(secs)).mean_ms)
		skin.room = null; await _wait(0.3, 2); off.append((await _clock(secs)).mean_ms)
	skin.room = own
	rows.append({"view": "suit_room", "ms_a_call": timed.us / 1000.0 / maxi(timed.calls, 1), "calls": timed.calls, "with": on, "without": off}); _save()
	print("PLACE suit_room: %.2f ms a call on the processor (%d calls); frames with it %.1f and %.1f ms, without %.1f and %.1f" % [rows[-1].ms_a_call, timed.calls, on[0], on[1], off[0], off[1]])

## The single slow frame: now and then the maps of the sea floor and of the rock's shade are drawn again (when she has swum some metres). Asked for here `rounds` times; each frame's time and triangles, beside as many frames without
func _redraw(w: Node, rounds: int) -> void:
	var fm = w._surface.floor_map if is_instance_valid(w._surface) else null; if fm == null: print("PLACE redraw: no floor map"); return
	var all := {"calm": [], "redraw": []}; const N := 24
	for k in rounds:
		for what: String in all:
			if what == "redraw": fm.touch(Rect2(fm.centre - Vector2.ONE, Vector2.ONE * 2.0))
			var ms := []; var tris := []; var prev := Time.get_ticks_usec()
			for i in N:
				_aim(); await process_frame; var now := Time.get_ticks_usec(); ms.append(snappedf((now - prev) / 1000.0, 0.01)); prev = now
				tris.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000)
			all[what].append({"ms": ms, "triangles_k": tris})
	rows.append({"view": "redraw", "rounds": all}); _save()
	var worst := func(what: String, key: String) -> Array: var v: Array = all[what].map(func(q): return q[key].max()); v.sort(); return [v[v.size() / 2], v[-1]]
	var mean := func(what: String) -> float: return all[what].reduce(func(sum, q): return sum + q.ms.reduce(func(a_, b_): return a_ + b_, 0.0), 0.0) / (rounds * N)
	print("PLACE redraw: slowest of %d frames, in the middle round and the worst: %s ms with the maps drawn again, %s without; the most triangles in a frame %s and %s thousand; mean %.1f and %.1f ms" % [N, worst.call("redraw", "ms"), worst.call("calm", "ms"), worst.call("redraw", "triangles_k"), worst.call("calm", "triangles_k"), mean.call("redraw"), mean.call("calm")])

## Along the way in, swimming: tools/swim_along.gd holds the stick ahead and turns the lens, as a player does, so she strokes (until 29 Dec she was carried along and glided; Gary: "Why is the girl gliding. I see that
## in Mac runs too"). First she hangs at the start until everything is warm
const Along := preload("res://tools/swim_along.gd")
func _ride(speed: float) -> void:
	var way: Array = JSON.parse_string(FileAccess.get_file_as_string(a["--record"])).ways["in"].map(func(q): return _v(q)); var b = g.girl.body; g.clock.paused = false; hold = false
	var c := Curve3D.new(); for i in way.size(): c.add_point(way[i])
	var long := c.get_baked_length(); var ms := []; var gaps := []; var where := []; var steps := []; var warm := Time.get_ticks_usec() + (int(6e6) if not count and float(a["--secs"]) >= 1.0 else 0); var prev := Time.get_ticks_usec()
	var notes := SlowNotes.new(g.world_root._surface.floor_map if is_instance_valid(g.world_root._surface) else null)
	var along := Along.new(way, speed / 3.3); var on := {"steps": 0, "way": false}; var had: Callable = g.input_source
	if count: along.went = long - 3.0
	var step := func() -> void:
		on.steps += 1
		if on.way: return
		at_ = c.sample_baked(along.went); to_ = c.sample_baked(minf(along.went + 6.0, long)); b.global_position = at_; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		_aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw
	physics_frame.connect(step); var stuck := 0.0; var went := -1.0
	while not along.done and stuck < 8.0:
		on.steps = 0; await process_frame
		var now := Time.get_ticks_usec(); var d := (now - prev) / 1000.0; prev = now
		notes.frame(ms.size(), d)      # (in the warm-up too: they carry the frame the clock starts with, 0)
		if now < warm: continue
		if not on.way: on.way = true; g.input_source = along.packet.bind(g); continue
		stuck = 0.0 if along.went > went + 0.05 else stuck + d / 1000.0; went = maxf(went, along.went) if stuck == 0.0 else went
		ms.append(d); gaps.append(_gap()); where.append(snappedf(along.went, 0.1)); steps.append(on.steps)
	physics_frame.disconnect(step); g.input_source = had
	if not along.done: print("PLACE ride     she got no further than %.0f of %.0f m" % [along.went, long])
	var so := gaps.duplicate(); so.sort(); var sum := 0.0; for x in ms: sum += x
	rows.append({"view": "ride", "speed": speed, "metres": long, "frame_ms": ms, "gap_ms": gaps, "at_m": where, "steps": steps, "slow": notes.notes}); _save(); notes.say("PLACE ride    ")
	print("PLACE ride     %.0f m along the way in, swimming at about %.1f m/s: mean %.1f ms, half under %.1f, 95 of 100 under %.1f, 99 under %.1f, slowest %.1f at %.0f m (%d frames)" % [long, speed, sum / ms.size(), so[so.size() / 2], so[int(so.size() * 0.95)], so[int(so.size() * 0.99)], ms.max(), where[ms.find(ms.max())], ms.size()])

## The corals' program without one of its parts at a time: [what to find in the text the corals wear (after ProgramFit), what stands there instead]; "fragment" and "light" = the whole body of that function
const PLAIN := "DIFFUSE_LIGHT += max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR / PI;"
const PROGRAMS := {
	"counted as moving, as before": [["PORT_VIEW(wpos);", "if (TIME < -1.0) VERTEX.x += 1.0; PORT_VIEW(wpos);"]],      # until 28 Dec 2026 (tests/test_still_programs.gd): saves less than nothing
	"without its life": [["const float life_k = float(1.0);", "const float life_k = float(0.0);"]],
	"without its grain": [["if (life_k > 0.0 && !cups) {", "if (false) {"]],
	"without cups and grain": [["const float coral_macro_k = float(1.0);", "const float coral_macro_k = float(0.0);"], ["if (life_k > 0.0 && !cups) {", "if (false) {"]],
	"with plain sunlight": [["light", PLAIN]],
	"with plain paint": [["fragment", "ALBEDO = COLOR.rgb; ROUGHNESS = 0.85;"]],
	"with plain paint and sun": [["fragment", "ALBEDO = COLOR.rgb; ROUGHNESS = 0.85;"], ["light", PLAIN]],
	"with corners alone": [["fragment", "ALBEDO = COLOR.rgb; ROUGHNESS = 0.85;"], ["light", PLAIN], ["if (life_k > 0.0 && !IN_SHADOW_PASS) {", "if (false) {"]],
}
var _wore := {}      # material -> its own program
var _cut := {}       # its program and the part's name -> the program without it
## A ball of 25 cm that leaps out of the water and falls in again over her, all the time: the splash and wake at work
class Leaper extends Node:
	var of: SeaTouch; var at := Vector3.ZERO; var t := 0.0
	func _process(dt: float) -> void: dt = minf(dt, 0.05); t += dt; of.move("leaper", PackedVector3Array([at + Vector3(sin(t) * 0.5, 0.5 * sin(t * 6.0), 0)]), PackedFloat32Array([0.25]), PackedFloat32Array([0.065]), dt, of.t_ + dt, of.level_at); of.tick(dt, of.t_ + dt)
var _leaper: Leaper
func _splash(on: bool) -> void:
	if on: _leaper = Leaper.new(); _leaper.of = g.touch; _leaper.at = Vector3(stand_.x, g.touch.level_at(stand_.x, stand_.z), stand_.z); root.add_child(_leaper)
	elif _leaper: _leaper.queue_free(); _leaper = null; g.touch.gone("leaper"); g.touch.until = -INF
func _soft_moving(on: bool) -> void:
	for kind in SoftLife._mats: for m: ShaderMaterial in SoftLife._mats[kind]: m.shader = SoftLife.program(on or SoftLife.KINDS[kind].has("pulse"))
func _far_corals(cell: ReefCell, on: bool) -> void: ReefCell.far_program = on; cell._wear_far(true)
func _program(n: String) -> void:
	for m_: ShaderMaterial in ReefCell._mats:
		if m_.shader == null or not "coral_life" in m_.shader.code: continue      # (the shadows' own)
		if not _wore.has(m_): _wore[m_] = m_.shader
		var own: Shader = _wore[m_]; var key := str(own.get_instance_id()) + n
		if n == "": _put(m_, own); continue
		if not _cut.has(key):
			_cut[key] = _without(own, PROGRAMS[n], n)
		_put(m_, _cut[key])

## The text of `own` with each of these changes in it
func _without(own: Shader, changes: Array, n: String) -> Shader:
	var c := own.code
	for p in changes:
		if p[0] in ["fragment", "light"]:
			var at := c.find("void %s() {" % p[0]); var end := c.find("\n}", at); assert(at >= 0); c = c.substr(0, at) + "void %s() { %s" % [p[0], p[1]] + c.substr(end)
		else:
			if not p[0] in c: push_error("PLACE program '%s': '%s' is not in the text" % [n, p[0]])
			c = c.replace(p[0], p[1])
	var sh := Shader.new(); sh.code = c; return sh

## The same for the sand (look/ground_surface.gdshader), in the program each of its pieces wears here (GroundSplit)
const SAND_PAINT := "ALBEDO = vec3(0.6, 0.5, 0.35); ROUGHNESS = 0.9;"
const SAND_PROGRAMS := {
	"without its glints": [["if (jewel_k > 0.0 &&", "if (false &&"], ["G.glit = glit;", "G.glit = 0.0;"]],
	"with plain sunlight": [["light", PLAIN]],
	"with plain paint": [["fragment", SAND_PAINT]],
	"with plain paint and sun": [["fragment", SAND_PAINT], ["light", PLAIN]],
}
func _sand(place: ScenePlace, n: String) -> void:
	for q: MeshInstance3D in place.find_children("*", "MeshInstance3D", true, false):
		for m_ in [q.material_override] + range(q.get_surface_override_material_count()).map(q.get_surface_override_material):
			if not m_ is ShaderMaterial or m_.shader == null or not ("GroundBlend" in m_.shader.code or _wore.has(m_)): continue
			if not _wore.has(m_): _wore[m_] = m_.shader
			var key := str(_wore[m_].get_instance_id()) + "sand " + n
			if n != "" and not _cut.has(key): _cut[key] = _without(_wore[m_], SAND_PROGRAMS[n], n)
			_put(m_, _wore[m_] if n == "" else _cut[key])

## The sand as until 28 Dec 2026: its noise made anew for every pixel, in the one program of the whole ground
func _sand_old(places: Array, old: bool) -> void:
	GroundSplit.ON = not old
	for p: ScenePlace in places:
		if p.sand_split == null: continue
		var had := {}
		for q in p.sand_split.pieces: had[q[3]] = 1
		for m_: ShaderMaterial in had: if p.sand_bake: m_.set_shader_parameter("sand_on", 0.0 if old else 1.0)
		p.sand_split.same(); p.sand_split.pick()
func _put(m_: ShaderMaterial, sh: Shader) -> void:      # (handed over by name, as ProgramFit does)
	if m_.shader == sh: return
	var had := {}; for u in m_.shader.get_shader_uniform_list(): had[u.name] = m_.get_shader_parameter(u.name)
	m_.shader = sh
	for k in had: if had[k] != null: m_.set_shader_parameter(k, had[k])

## until no new program has been asked for in half a second
func _built() -> void:
	var ks: KeptShade = g.world_root.kept_shade; var most := Time.get_ticks_msec() + 15000
	while KeptShade.ON and Time.get_ticks_msec() < most and (not ks.on or not ks._next().is_empty()): _aim(); await process_frame
	var last := -1; var still := Time.get_ticks_msec(); var end := still + (15000 if not count else 0)
	while Time.get_ticks_msec() < end and Time.get_ticks_msec() - still < 500:
		var n: int = SlowNotes.KINDS.reduce(func(s, k): return s + RenderingServer.get_rendering_info(k), 0)
		if n != last: last = n; still = Time.get_ticks_msec()
		_aim(); await process_frame

## A ReefCell draws through the RenderingServer, so its node's `visible` changes nothing: what it draws is put on no layer at all (no camera and no shadow map sees it), and back
func _corals(c: ReefCell, on: bool) -> void:
	for i in c._rids.size():
		if not on:      # (first, and on lines of its own: an `else` under `if on: if ...` belongs to the inner one, and this did nothing until 25 Dec)
			for q: RID in [c._rids[i], c._mi_rids[i], c._ma_rids[i]] + c._sh_rids.slice(i * ReefCell.BANDS, (i + 1) * ReefCell.BANDS):
				if q.is_valid(): RenderingServer.instance_set_layer_mask(q, 0)
		elif c._rids[i].is_valid(): c._layers(i)

func _show(what: Array, on: bool) -> void:
	for q in what: q.visible = on

## Thousands of triangles in the eye's own picture, and in its sun shadows
func _eye() -> String:
	var R := RenderingServer; var id := root.get_viewport_rid(); var n := [0, 1].map(func(k): return R.viewport_get_render_info(id, k, R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000); return "%d + %d" % n

func _save() -> void:
	var f := FileAccess.open(a["--out"].path_join("place_time.json"), FileAccess.WRITE); f.store_string(JSON.stringify(rows, " ")); f.close()
