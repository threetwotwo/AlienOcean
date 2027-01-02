## GameRoot 0.1.0 (adapters/godot; game root thread, 27 Nov 2026): the game's one root node. It builds the world and
## its services, plugs in the girl, the fish schools, the lagoon, the sea and the streamed world, and runs ONE explicit
## tick order, so nothing depends on the order Godot happens to call _physics_process in.
## Ported from Thalassa v20.19 style/runtime.js updateSimulation() (the composition root): sample input, step the
## actors, sync live fauna before anything reads them, then camera, then the world; optional systems mounted through
## Thalassa's FeatureMountManager (core/m32_game/feature_mounts.gd). Not ported: the browser frame plumbing
## (requestAnimationFrame, the 50 ms dt clamp): Godot's fixed physics tick replaces it, so every render rate runs the same
## simulation.
## Deviation D1 from Thalassa: fauna read the player AFTER she moves this tick (Thalassa synced fauna with the
## pre-move position). Either way fauna are synced before anything reads them; ours is one tick fresher.
##
## Tick order (TICK_ORDER, checked every tick by tests/test_game_root.gd):
##   clock     SimClock.step(): t and the world hour advance (nothing else owns time)
##   input     one InputPacket (InputReader, or a scripted source for tests and films)
##   player    ActorRig.tick: motor (M02) -> body rig (M04)
##   actors    every owner writes its actor, then ActorRegistry.commit (readers never see half a tick)
##   fauna     each school gets registry.perceived() around its home, then advances (M31)
##   plugs     every registered plug's plug_tick(dt, services), in registration order
##   camera    no-cut camera (M03) after the player moved; the girl is drawn with its head/alpha choice
##   world     WorldRoot.apply (sky, light, exposure, tide, water uniforms) and M12 streaming around the viewers
##
## Plugs: register_plug(node, mount) adds any node with plug_tick(dt, services); optional plug_ready(services) (called on
## registration) and plug_write_actors(services) (called in "actors", before the commit). mount = a FeatureMounts key
## (unknown keys are refused) or "" for always on. While the clock is paused only "clock" and "world" run.
class_name GameRoot
extends Node3D

signal ticked(tick: int)                       # end of each game tick (all phases done); tests and films hook here

const TICK_ORDER := ["clock", "input", "player", "actors", "fauna", "plugs", "camera", "world"]
const Rig := preload("res://adapters/godot/camera_rig.gd")
const InputReaderScript := preload("res://adapters/godot/input_reader.gd")
const StreamLoader := preload("res://adapters/godot/stream_loader.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
const LENS_R := 0.12          # m round the lens that stay free of leaves; the picture starts 2 cm in front of it
const Packet := preload("res://core/m01_input/input_packet.gd")
const FishSenses := preload("res://core/m31_school/fish_senses.gd")
const GirlNoise := preload("res://core/m31_school/girl_noise.gd")
const WaterOptics := preload("res://core/world/water_optics.gd")

@export var start_hour := 12.0                 # hour of the day on the first game day (start_day); >= 24 = a clock hour
@export var start_day := SkyClock.START_DAY     # the clock day the game opens on (checks pin their own: AO_DAY)
@export var hours_per_second := 0.0            # 0 = the time of day holds
@export var tide_on := true
@export var interior_lux := 0.0               # > 0: an indoor place; the eye meters this light (lux), not the sky (WorldRoot)
@export var pieces_dir := ""                   # lagoon world pieces (GLB, world coordinates); "" = a flat stand-in floor
@export var worldtex_dir := ""                 # the shared ground material's textures (AO_WORLDTEX)
@export var dress_manifest := ""               # an authored place (world_dress/<name>.json) and its pieces
@export var dress_pieces := ""
@export var reef_on := true                    # with the pieces: the reef drop-off round the lagoon (adapters/godot/reef_terrain.gd)
@export var world := ""                        # "" = the lagoon + the reef stress ring; "island" = the streamed 4 x 4 km open world (the
											   # eroded atoll, core/world/world_height.gd; streaming thread 4 Dec), the lagoon at spawn on top
@export var world_dir := "res://assets/world/island"   # the world height record (island.json + grids; tools/fetch_assets.py)
@export var spawn_feet := Vector3(0, 1.6, 18)  # the girl's feet at start (the lagoon: sand at y 0, surface at 4 m)
@export var spawn_swim := true
@export var blockout := false                  # build the blockout gym (blockout/blockout_gym.gd) instead of the lagoon; F6 = next station
@export var blockout_station := ""             # start at this station (label or kind), "" = the first
@export var kit_level: Dictionary = {}         # a level made of kit shapes and stand-in animals (blockout/blockout_level.gd) instead of the lagoon
@export var schools: Array = []                # [{species, home: Vector3, count, seed, tethered, path, path_speed, path_phase, lead_frac, home_r, body_m, water_y: Callable (enclosed water; default the world water), current, params: {record overrides}}] (TestLevel: the dress manifest's `schools`)
@export var school_sense_radius := 24.0        # how far a school looks for actors around its home (m)
@export var use_camera := true
@export var use_sea := true                    # the drawn FFT sea needs a RenderingDevice (off headless)
@export var with_mannequin := true
var sound: GameSound = null                    # what is heard (adapters/godot/game_sound.gd)
@export var bubbles_on := true                 # air bubbles under water (adapters/godot/bubbles.gd, a plug: her exhales, kicks, plunges, creatures)
@export var cells_dir := "res://assets/world/reef/cells"   # streamed cell files (reef life: tools/reef/build_cells.gd)
@export var apply_every_hours := 1.0 / 120.0   # re-light when the clock moved this far (30 game seconds), or the eye crossed the surface

var services := GameServices.new()
var clock: SimClock
var mounts := FeatureMounts.new()
var actors := ActorRegistry.new()
var world_root: WorldRoot
var streamer: Node3D
var girl: ActorRig
var cam: Camera3D = null
var film_cam: Camera3D = null      # a tool's own camera: the sky, the light and the eye go by where it is, not by the game's camera
var view: ViewSmoother = null
var reader = null
var input_source := Callable()                 # (t) -> InputPacket; set by tests/films, else the InputReader
var packet_filters: Array[Callable] = []       # (dt, InputPacket) -> void, in order, before anyone reads it (the raised camera slows her and the stick)
var school_nodes: Array = []
var fish_lux := 10000.0                         # M31 D11: the light on the sea the schools were given this tick (lux)
var girl_noise_db := 88.0                       # M31 D11: her noise the fish hear (dB re 1 uPa at 1 m), each tick
var _girl_noise := GirlNoise.new()
var _fish_kd := FishSenses.kd(WaterOptics.optics(WaterOptics.LOOK_SET.cdom, WaterOptics.LOOK_SET.scat_k))   # 1/m at green
var _fish_water_c := FishSenses.beam_c(WaterOptics.optics(WaterOptics.LOOK_SET.cdom, WaterOptics.LOOK_SET.scat_k))   # 1/m at green
var bubbles: Node = null                       # Bubbles plug (bubbles thread)
var touch: SeaTouch = null                      # splash and wake: everything that breaks the surface (bubble and splash thread)
var lagoon: Node3D
var sea: Node3D = null
var trace: Array = []                          # phases run this tick, in order (the stress test checks TICK_ORDER)
var last_inp = null
var ready_done := false
var _applied_hours := -INF
var _applied_under := false
var plankton: Plankton = null
var _plugs: Array = []                         # [[node, mount]] in registration order
var plug_us := {}                              # what each plug has taken so far; counted only when something is in it at the start (tests/test_calm_garden.gd, G10)
var stats := {"tick_ms": 0.0, "max_tick_ms": 0.0, "phase_ms": {}, "lives_ms": 0.0}      # lives_ms: what the level itself brought of the plugs (its animals), without the game's own (her bubbles, sand marks, sound, open sky)
var _lives := {}

func _init() -> void:
	name = "GameRoot"

func _ready() -> void:
	WorldRoot.declare_globals()     # before any water shader compiles
	# a start hour of the day (< 24) lands on the clock's first game day (SkyClock.START_DAY: a moonlit first night);
	# 24 and up is a clock hour as it is (stills, checks)
	var h0 := start_hour + (start_day * 24.0 if start_hour < 24.0 else 0.0)
	clock = SimClock.new(h0, 1.0 / Engine.physics_ticks_per_second)
	clock.hours_per_second = hours_per_second
	# the world: light, sky, exposure, water (engine thread)
	world_root = WorldRoot.new(); world_root.tide_on = tide_on; world_root.interior_lux = interior_lux; world_root.hours = h0; world_root.sim_clock = clock
	add_child(world_root); world_root.lit_anew.connect(func() -> void: _applied_hours = -INF)
	lagoon = Node3D.new(); lagoon.name = "Lagoon"; add_child(lagoon)
	FirstPicture.rest(get_tree()); _build_lagoon(); KeptShade.take.call_deferred(lagoon); FirstPicture.rest(get_tree())
	_make_sea()
	streamer = StreamLoader.new(); streamer.name = "Streamer"; streamer.cells_dir = cells_dir; add_child(streamer)
	world_root.streamer = streamer
	streamer.ground_changed.connect(world_root.ground_changed)
	if world == "island": _open_world()
	# the girl (gameplay + body threads' modules, assembled)
	girl = ActorRig.new(); girl.with_mannequin = with_mannequin; add_child(girl)
	girl.spawn(spawn_feet, spawn_swim)
	actors.add("girl", "player", 0.25, {"label": "Mira", "half_len": 0.44, "axis": Vector3.UP, "priority": 1.0})
	if use_camera:
		cam = Rig.new(); cam.name = "GameCamera"; add_child(cam)
		cam.body = girl.body; cam.exclude.append(girl.body.get_rid()); cam.current = true
		world_root.attach_camera(cam)
	view = ViewSmoother.new(); view.cam = cam; view.figure = girl.mq; add_child(view)      # both drawn between the game's steps
	if not input_source.is_valid():
		reader = InputReaderScript.new(); add_child(reader)
	grey_toggle = preload("res://blockout/grey_mode_toggle.gd").new(); grey_toggle.roots = [lagoon, streamer]; add_child(grey_toggle)
	if blockout:
		var play = preload("res://blockout/blockout_play.gd").new(); play.girl = girl; play.stations = blockout_gym.stations
		add_child(play)
	# services
	services.clock = clock; services.water = world_root.water; services.actors = actors; services.mounts = mounts
	services.world_root = world_root; services.streamer = streamer
	services.world = WorldQuery.new(get_world_3d(), 1)
	if not schools.is_empty(): FirstPicture.rest(get_tree())      # the girl in one picture, the schools in the next: together two fish took the calm garden's fullest to 59 of 64 KB (tools/perf_runner/handover_count, 29 Dec)
	for s in schools: add_school(s)
	# her senses: registry actors, the schools, the authored place's landmarks, the camera (adapters/godot/brain_senses.gd)
	var bs := ActorRig.BrainSenses.new()
	bs.actors = actors; bs.schools = school_nodes; bs.camera = cam; bs.dress = _dress; bs.tree = get_tree()
	girl.senses = bs
	world_root.apply(spawn_feet.y + 1.0)
	_applied_hours = clock.hours
	if SeaTouch.ON: touch = SeaTouch.new(); add_child(touch); register_plug(touch)      # splash and wake (AO_SEA_TOUCH=0: none)
	if bubbles_on and OS.get_environment("AO_BUBBLES") != "0":   # AO_BUBBLES=0: off (speed A/B on the Mac)
		bubbles = Bubbles.new(); add_child(bubbles); register_plug(bubbles)
	if SandMarks.ON: var sand := SandPlug.new(); add_child(sand); register_plug(sand)      # sand that keeps marks (AO_SAND_MARKS=0: none)
	for n in level.get("plugs", []): _lives[n] = register_plug(n)
	if GameSound.ON and GameSound.there(): sound = GameSound.new(); add_child(sound); register_plug(sound)      # the game's sound (AO_SOUND=0: none)
	if Plankton.ON: plankton = Plankton.new(); add_child(plankton); plankton.live_in(self)      # plankton that glows where something swims, in the dark (AO_PLANKTON=0: none)
	if kit_level.has("light_grid") and OS.get_environment("AO_PLACE_LIGHT") != "0": world_root.place_light = PlaceLight.from(kit_level.light_grid)      # a place with real rock: its light worked out once
	if world_root.place_light != null: world_root.place_light.deep = float(kit_level.get("deep", 0.0))      # how far the eye opens in its shade (a roofed level: "cave": {"deep"})
	if kit_level.get("roofed", false): sky_share = SkyShare.new(); sky_share.set_look(kit_level.get("cave", {})); add_child(sky_share); register_plug(sky_share)      # a level with a roof of rock
	FirstPicture.rest(get_tree())
	ready_done = true

## A fish school (fish school thread's FishSchool, M31) plugged into the registry. Returns the node, or null when the
## module isn't in this build (its branch not merged yet): the game runs without it.
func add_school(cfg: Dictionary) -> Node:
	var scr := _global_script("FishSchool")
	if scr == null:
		push_warning("GameRoot: FishSchool not in this build, school skipped")
		return null
	var s: Node = scr.new()
	s.species_id = String(cfg.get("species", "trevally"))
	s.count = int(cfg.get("count", 0))
	s.seed_ = int(cfg.get("seed", school_nodes.size() + 1))
	s.home = cfg.get("home", Vector3(0, 2, 0))
	s.tethered = bool(cfg.get("tethered", true))
	# D10 lead path, tether radius, body size (v8 life: the dress manifest's `schools` entries, DressCell.school_configs; school_node.gd)
	if cfg.has("path"): s.path = PackedVector3Array(cfg.path)
	s.path_speed_m = float(cfg.get("path_speed", 0.0))
	s.path_phase_m = float(cfg.get("path_phase", 0.0))
	s.lead_frac = float(cfg.get("lead_frac", 0.1))
	s.home_radius_m = float(cfg.get("home_r", -1.0))
	if cfg.has("forms"): s.forms = cfg.forms                # some of them wear another life's body: young, old, egg-full, rare, male (school_node.gd)
	if cfg.has("wears"): s.wears = String(cfg.wears)
	s.label = String(cfg.get("label", "")); s.doing = String(cfg.get("doing", s.doing))      # named = she can film it
	if cfg.has("curious"): s.curious = float(cfg.curious)
	if cfg.has("spawn_len"): s.spawn_len_m = float(cfg.spawn_len)
	if cfg.has("body_m"): s.body_m = float(cfg.body_m)     # e.g. a juvenile school of a species whose export is the adult
	s.overrides = cfg.get("params", {})
	s.water_y = cfg.get("water_y", world_root.water.water_y)   # an enclosed water (a tank, a pool) gives its own surface
	s.current = cfg.get("current", world_root.water.current)   # and its own current: a tank's still water, not the lagoon's tide (fish drifted to one tank wall)
	s.process_mode = Node.PROCESS_MODE_DISABLED      # the game root steps it, in tick order
	add_child(s)
	school_nodes.append(s)
	return s

## Her noise for the fish (M31 D11): speed, the breath clock's exhales under water, splashes at the surface.
func _update_girl_noise(step_dt: float) -> void:
	if girl == null or girl.body == null or girl.brig == null: return
	var sw = girl.body.motor.swimmer
	var bo: Dictionary = girl.brig.brain_out
	var head: Vector3 = girl.pose.headMat.origin if girl.pose.has("headMat") else girl.centre()
	var under := head.y < world_root.water.water_y(head.x, head.z, clock.t) - 0.03
	girl_noise_db = _girl_noise.update(step_dt, (sw.vel as Vector3).length(), int(girl.brig.underwater_exhales),
		float(bo.get("breathPhase", 0.0)), under, float(sw.splash_cooldown))

static func _global_script(cls: String) -> Script:
	for c in ProjectSettings.get_global_class_list():
		if c["class"] == cls: return load(c["path"])
	return null

func _physics_process(_delta: float) -> void:
	if not ready_done: return
	var t0 := Time.get_ticks_usec()
	trace.clear()
	# clock
	var dt := clock.step()
	# the tide moves with the clock here, before anyone reads the water this tick (the light follows in "world")
	# (gameplay water: it follows the clock whatever is mounted; the "world" mount only switches the lighting)
	if dt > 0.0 and world_root.tide_on: world_root.water.set_clock(clock.hours)
	_mark("clock", t0)
	if dt <= 0.0:                                   # paused: nothing simulates; the world keeps drawing and streaming
		_world_phase(Time.get_ticks_usec())
		view.keep(true)
		ticked.emit(clock.tick)
		return
	var t := clock.t
	# input
	var tp := Time.get_ticks_usec()
	var inp
	if input_source.is_valid(): inp = input_source.call(t)
	elif reader != null: inp = reader.read(dt)
	else: inp = Packet.new()
	for f in packet_filters: f.call(dt, inp)
	if cam != null and mounts.is_mounted("camera"):
		cam.integrate_look(dt, inp.look)            # this tick's look reaches the motor this tick (as Thalassa)
	if cam != null:
		inp.cam_yaw = cam.yaw; inp.cam_pitch = cam.pitch
	last_inp = inp
	_mark("input", tp)
	# player
	tp = Time.get_ticks_usec()
	if mounts.is_mounted("girl"): girl.tick(dt, inp, world_root.water, t)
	_mark("player", tp)
	# actors: every owner writes, then one commit
	tp = Time.get_ticks_usec()
	actors.begin()
	actors.move("girl", girl.centre(), girl.velocity() if mounts.is_mounted("girl") else Vector3.ZERO, girl.capsule.axis, girl.capsule.half_len)
	for pm in _plugs:
		if (pm[1] == "" or mounts.is_mounted(pm[1])) and pm[0].has_method("plug_write_actors"): pm[0].plug_write_actors(services)
	actors.commit(clock.tick)
	_mark("actors", tp)
	# fauna
	tp = Time.get_ticks_usec()
	_update_girl_noise(dt)
	if mounts.is_mounted("fauna"):
		for s in school_nodes:
			# M31 D11: the fish sense her through the water (clarity -> vision range) and hear her (noise from her speed);
			# the registry's views are shared and never edited, so the player's is copied before the noise is added
			var seen := actors.perceived(s.home, school_sense_radius)
			for k in seen.size():
				if seen[k].kind == "player":
					var pv: Dictionary = seen[k].duplicate()
					pv["noise_db"] = girl_noise_db
					seen[k] = pv
			if s.sim != null:
				s.water_c = _fish_water_c
				# the light the school sees: the sky clock's light on the sea, down through the water to the school
				var wy: float = world_root.water.water_y(s.home.x, s.home.z, clock.t)
				fish_lux = float(world_root.state.get("total", 10000.0))      # last tick's sky (the world phase comes after)
				s.light = FishSenses.light_level(fish_lux, wy - s.home.y, _fish_kd)
			s.actors = seen
			s.advance(dt, false)                  # step only; drawn once per rendered frame in _process
	_mark("fauna", tp)
	# plugs
	tp = Time.get_ticks_usec()
	var lives := 0
	for pm in _plugs:
		if pm[1] != "" and not mounts.is_mounted(pm[1]): continue
		var tl := Time.get_ticks_usec(); pm[0].plug_tick(dt, services); tl = Time.get_ticks_usec() - tl; if _lives.has(pm[0]): lives += tl
		if not plug_us.is_empty(): _count(pm[0], tl)
	_mark("plugs", tp); stats.lives_ms = lives / 1000.0
	# camera, then the girl drawn with the camera's head / alpha choice
	tp = Time.get_ticks_usec()
	var wy: float = services.water_y(girl.body.global_position.x, girl.body.global_position.z)
	if cam != null and mounts.is_mounted("camera"):
		cam.request(_shot_for(girl.mode_name()))
		cam.lie = girl.lie_share(); cam.lie_line = girl.lie_line(); cam.stand = girl.stand_share(); cam.touch_at = girl.touching(); cam.hem = girl.jacket_hem()
		var f: Dictionary = cam.tick(dt, girl.eye_point(), inp.look, wy)
		world_root.set_fov(cam.fov)                 # CameraAttributesPhysical owns the field of view
		girl.head_visible = f.show_head or cam.shot == "observe"      # the lens decides: her head goes when it is about to pass through it, not when the change to her eyes begins (she was seen from behind without a head for a quarter of a second, 27 Dec 2026)
		girl.draw(f.body_alpha)
	else:
		girl.draw(1.0)
	view.keep()
	_mark("camera", tp)
	_world_phase(Time.get_ticks_usec())
	stats.tick_ms = (Time.get_ticks_usec() - t0) / 1000.0
	stats.max_tick_ms = maxf(stats.max_tick_ms, stats.tick_ms)
	ticked.emit(clock.tick)

var _applied_deep := 0
var _applied_roof := 1.0
func _world_phase(tp: int) -> void:
	var lens := film_cam if film_cam != null else cam
	## sky, light, exposure and water uniforms (WorldRoot), then M12 streaming around the committed viewers
	if mounts.is_mounted("world"):
		var eye: Vector3 = lens.global_position if lens != null else girl.eye_point()
		# the eye is under water when it is under the wave drawn over it, not under the still level (Gary 28 Nov, force 12:
		# standing in a trough the eye was metres under the still level but in air, and got the under-water exposure, sky and
		# haze: the sky blew out to white and a hard line cut the arch). The world's light and the under-water view take the
		# eye's height above that wave as if the sea were still there.
		var dh: float = (sea as SeaSurface).fft.height_at(eye.x, eye.z) if sea is SeaSurface and sea.visible else 0.0
		world_root.set_eye_wave(dh)
		var eye_y: float = eye.y - dh
		var under := eye_y < world_root.water.level
		# the deep eye (WorldRoot.deep_eye_stops) follows the eye's depth in 1 m steps past the knee
		var deep_step := floori(maxf(world_root.water.level - eye_y - WorldRoot.light_neutral_z, 0.0))
		if absf(clock.hours - _applied_hours) >= apply_every_hours or under != _applied_under or deep_step != _applied_deep or absf(world_root.roof_light - _applied_roof) > 0.015 or WorldRoot.room_step(eye):
			world_root.hours = clock.hours
			world_root.apply(eye_y)
			_applied_hours = clock.hours; _applied_under = under; _applied_deep = deep_step; _applied_roof = world_root.roof_light      # under a roof of rock (sky_share.gd) the light changes as she swims
		if lens != null: world_root.view_adapt(-lens.global_transform.basis.z.y, get_physics_process_delta_time(), world_root.water.level - eye_y, world_root.water.level - float(level.height.call(eye.x, eye.z)) if under and level.has("height") else -1.0, -lens.global_transform.basis.z)   # the eye adapts to what it faces, and to the ground it swims over
	SeaSurface.level = world_root.water.level
	RenderingServer.global_shader_parameter_set("water_y", world_root.water.level)   # the drawn sea = the gameplay level, every tick
	if mounts.is_mounted("streaming"):
		streamer.step(_viewers(), lens.global_position if lens != null else girl.eye_point())
	if sea != null: sea.visible = mounts.is_mounted("sea")
	lagoon.visible = mounts.is_mounted("lagoon")
	_mark("world", tp)

func _process(delta: float) -> void:
	## the schools' MultiMesh write once per drawn frame, interpolated to render time (school thread PR #49), after the
	## physics ticks of this frame, so the fish are drawn where the camera already is
	if not ready_done or not mounts.is_mounted("fauna"): return
	var since := Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second
	for s in school_nodes: s.draw_now(since, delta)

func _mark(phase: String, since: int) -> void:
	trace.append(phase)
	stats.phase_ms[phase] = (Time.get_ticks_usec() - since) / 1000.0

func _count(n: Node, us: int) -> void:
	var r = n.get("rec"); var k: String = n.get_script().resource_path.get_file().get_basename() + (" " + String(r.get("species", r.get("label", ""))) if r is Dictionary else "")
	plug_us[k] = plug_us.get(k, 0) + us

## Add a plug to the tick (after GameRoot is ready). Returns false when refused (unknown mount, no plug_tick).
func register_plug(node: Node, mount := "") -> bool:
	if not node.has_method("plug_tick"):
		push_error("GameRoot: plug %s has no plug_tick" % node.name); return false
	if mount != "" and not mounts.mounts.has(mount):
		push_error("GameRoot: plug %s names unknown mount '%s'" % [node.name, mount]); return false
	_plugs.append([node, mount])
	if node.has_method("plug_ready"): node.plug_ready(services)
	return true

func unregister_plug(node: Node) -> void:
	_plugs = _plugs.filter(func(pm): return pm[0] != node)

func _shot_for(mode: String) -> String:
	if cam.shot == "first_person" or cam.shot == "observe": return cam.shot   # a chosen first-person view holds
	return "swim" if (mode == "SWIM" or mode == "TREAD") else "explore"

## The streamed open world (world = "island"): the ground of the whole 4 x 4 km from the world height record in streamed tiers
## (adapters/godot/terrain_cells.gd), the water's floor beyond from the same record, and the lagoon's drawn pieces on top of it
## (the record dips under their tiles). Without the record the game keeps the lagoon and its reef ring.
var world_height: WorldHeight = null
var terrain: TerrainCells = null
var rock_pieces: RockPieces = null
var coral_pieces: CoralPieces = null
var cave_pieces: RockPieces = null
var clast_field: ClastField = null
func _open_world() -> void:
	var w := WorldHeight.new(); w.surface_y = LagoonWaterField.SURFACE_Y
	w.keep_under = Rect2()                      # no lagoon slice tiles in the open world (two levels): no dip
	if OS.get_environment("AO_WORLD_DIR") != "": world_dir = OS.get_environment("AO_WORLD_DIR")   # A/B shots of another World Maker export
	if not w.load_dir(world_dir):
		push_warning("GameRoot: no world height record in %s, keeping the lagoon world" % world_dir); world = ""
		if pieces_dir == "" or not DirAccess.dir_exists_absolute(pieces_dir): _flat_floor()
		return
	world_height = w
	terrain = TerrainCells.new(); terrain.name = "Terrain"; streamer.add_child(terrain)
	streamer.use_terrain(terrain, w)
	if _ground is ShaderMaterial and OS.get_environment("AO_LIVE_PAINT") != "1": terrain.use_ground(_ground)   # the lagoon floor's material on the streamed ground near her
	terrain.build_horizon()
	# World Maker S3 rock (level design R4): the 3-D Wall face over the recessed ground, in the live tier's material
	if not w.rock.is_empty():
		rock_pieces = RockPieces.new(); rock_pieces.name = "Rock"; streamer.add_child(rock_pieces)
		rock_pieces.build(w, terrain.painter, terrain.mats.live)
	# World Maker S3 caves (level design R19): the Caves thread's locked rock set (Rift, Blue Hole, skylights, Pillars chamber)
	if not w.caves.is_empty():
		cave_pieces = RockPieces.new(); cave_pieces.name = "Caves"; streamer.add_child(cave_pieces)
		cave_pieces.build(w, terrain.painter, terrain.mats.live, w.caves)
	# World Maker S3 heads (level design R5): the approved Giant Heads coral-tree forest, grown on the drawn ground
	if not w.heads.is_empty():
		coral_pieces = CoralPieces.new(); coral_pieces.name = "Heads"; streamer.add_child(coral_pieces)
		coral_pieces.build(w)
		clast_field = ClastField.new(); clast_field.name = "Clasts"; streamer.add_child(clast_field)
		clast_field.build(w)
	world_root.set_depth_map(w)
	world_root.use_world_height(w)   # the eye floor for god rays and the deep grade from the world record (water thread)

func _viewers() -> Array:
	## M12 viewers: the player (later vessels): {x, z, vx, vz} from the registry, so streaming follows what is committed
	var out := []
	for a in actors.order:
		if a.kind == "player" or a.kind == "vessel":
			out.append({"x": a.pos.x, "z": a.pos.z, "vx": a.vel.x, "vz": a.vel.z})
	return out

# ---- the lagoon: world pieces, the authored place, collision ----

var blockout_gym := {}                         # BlockoutGym.build() result in blockout mode
var grey_toggle: Node = null                   # F7 grey mode (blockout/grey_mode_toggle.gd) over the lagoon and streamed cells

var sky_share: SkyShare = null
var level := {}                                # BlockoutLevel.build() result of kit_level

## The level's light and ground first, then the sea (its programs are built once, with the level's own numbers), then the place. The sea brings the pictures that nearly every material reads (its waves, the floor seen from above, the
## reef's light, the mirror). Made after the place, as until 1 Jan 2027, all that was there already was handed to the graphics card a second time, in one picture: 43 of the 64 KB a Mac takes, and more with every new thing in it.
## AO_SEA_FIRST=0 = after the place, as before (tools/perf_runner/handover_count)
func _take_level(ground: Dictionary) -> void:
	if FirstPicture.screen_first: world_root.screen_pictures(Graphics.drawn(get_viewport()))
	world_root.take_level(ground)
	if OS.get_environment("AO_SEA_FIRST") != "0": _make_sea()
	if FirstPicture.screen_first and sea != null and sea.mirror != null: sea.mirror.prepare(get_viewport())

func _make_sea() -> void:
	if use_sea and sea == null and RenderingServer.get_rendering_device() != null: sea = world_root.make_surface(); add_child(sea)

func _build_lagoon() -> void:
	if not kit_level.is_empty():
		level = preload("res://blockout/blockout_level.gd").build(lagoon, kit_level, LagoonWaterField.SURFACE_Y, _take_level)
		spawn_feet = level.spawn; spawn_swim = true
		schools.append_array(level.schools)
		return
	if blockout:
		blockout_gym = preload("res://blockout/blockout_gym.gd").build(lagoon, LagoonWaterField.SURFACE_Y)
		var sts: Array = blockout_gym.stations
		var pick: Dictionary = sts[0]
		for st in sts:
			if blockout_station != "" and (st.label == blockout_station or st.kind == blockout_station): pick = st; break
		spawn_feet = pick.start.origin + Vector3(0, 0.05, 0)
		spawn_swim = pick.water
		return
	if world == "island":
		# TWO LEVELS (Gary 5 Dec 05:28Z-05:30Z: "two separate levels, one for streaming, one for vertical lagoon slice"; "the lagoon
		# slice doesn't fit into the world the world sketch came up with"): the streamed open world is the World Sketch atoll alone.
		# The lagoon slice (pieces, shell beds, authored dressing) is its own level (world ""), so none of it is built here; the
		# two share the ground material, water, light and settings, so they don't drift apart.
		if worldtex_dir != "": _ground = WorldTextures.make_material(worldtex_dir)
		return
	if pieces_dir == "" or not DirAccess.dir_exists_absolute(pieces_dir):
		_flat_floor()
	else:
		var tiles := _load_pieces()
		if reef_on and world_root.lagoon_radius > 0.0 and world != "island":   # the drawn seabed past the tiles: the reef and its drop-off to the deep
			var reef := ReefTerrain.new(); reef.name = "Reef"; lagoon.add_child(reef)
			reef.join(tiles)
			reef.build(world_root.bathymetry(), LagoonWaterField.SURFACE_Y)   # the mean level (the seabed does not follow the tide)
	if pieces_dir != "" and OS.get_environment("AO_SHELLS") != "0":   # the Debris Maker's shell beds on open sand (sand audit 29 Nov); AO_SHELLS=0 = off
		var shells := ShellBedView.new(); shells.name = "ShellBeds"; lagoon.add_child(shells); _shells = shells
		shells.hold = dress_manifest != "" and OS.get_environment("AO_SHELL_HOLD") != "0"   # laid once seat_dress() has seated the dressing (ShellBedView 0.2.0)
	if dress_manifest != "":
		var dress := DressCell.new(); dress.setup(dress_manifest, dress_pieces)
		dress.ground_material = _ground
		if LayeredFloor.wanted() != "": _floor = LayeredFloor.lay(LayeredFloor.wanted(), lagoon, dress, _ground)   # the built floor in place of the level's sand tiles (AO_FLOOR_LAYERS=0 = off)
		lagoon.add_child(dress); dress.build()
		_dress = dress

var _ground: Material = null
var _dress: DressCell = null
var _floor: LayeredFloor = null
var _shells: ShellBedView = null

## Seat the authored place on the floor (needs one physics frame for the floor collision to exist), then the meadow's blades.
func seat_dress() -> Dictionary:
	if _dress == null:
		adopt_grass(); return {}
	var space := get_world_3d().direct_space_state
	var r := {"seat": _dress.seat(space), "keep_clear": _dress.keep_clear_report(space)}
	if _floor: _floor.release()   # rocks and cameras have taken their heights from the level's ground
	# lever (look thread 13 Dec, A22 critics: even stripes across the thin v68 table plate's shadow): the shadow map sees through
	# a thin single-sided plate in bands; dress pieces cast from both faces. AO_SHADOW_2SIDED=1
	if OS.get_environment("AO_SHADOW_2SIDED") == "1":
		var n2 := 0
		for gi in _dress.find_children("*", "GeometryInstance3D", true, false):
			if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED; n2 += 1
		r["shadow_2sided"] = n2
	if _shells: _shells.release()   # the ground is final now: the shell beds seat on the laid skirts and banks, not the bare floor under them
	adopt_grass()
	return r

## The seagrass as the game draws it: GrassField's instanced blades (look/seagrass.gdshader) in place of the tile meshes. Owned here
## since 12 Dec (was wired in TestLevel only, so every tool that builds GameRoot directly - coherence shots, game_film, nav_probe -
## drew the old 6 mm tile blades the player never sees). Idempotent; AO_GRASS=0 = the tiles as before (A/B).
var grass: GrassField = null
## Rooted soft things (seagrass, sea fans) sway in the water's own current, on the game clock, between ticks as drawn (Gary's pick
## with the 9 cm swell, 22 Dec). AO_GRASS_FLOW=0 = the grass on two fixed sines and still fans, as before.
static var flow_sway := OS.get_environment("AO_GRASS_FLOW") != "0"
func _add_sway() -> void:
	var ws := WaterSway.new(); ws.name = "WaterSway"; ws.flow = world_root.water.flow; add_child(ws)
	ws.time_fn = func(): return clock.t - (1.0 - Engine.get_physics_interpolation_fraction()) / Engine.physics_ticks_per_second
func adopt_grass() -> GrassField:
	if grass != null: return grass
	grass = GrassField.new(); grass.name = "Grass"; add_child(grass)
	grass.girl_fn = func(): return girl.centre()
	grass.girl_capsule_fn = func(): return [girl.capsule.centre, girl.capsule.axis, girl.capsule.half_len] if not girl.pose.is_empty() else [girl.centre(), Vector3.UP, 0.3]
	grass.schools = school_nodes
	girl.soft_top = grass.grass_top; if not girl.benv.is_empty(): girl.benv["soft_top"] = grass.grass_top
	grass.flow_sway = flow_sway
	if grass.style.has("meadow"):      # everything that swims or walks here, at its own size (leaf_movers.gd)
		grass.movers = GrassField.LeafMovers.new(); grass.movers.actors = actors; grass.movers.schools = school_nodes; grass.movers.parts_fn["girl"] = girl.parts
		grass.movers.parts_fn["lens"] = func(): return [] if cam == null else [[cam.global_position, cam.global_position, LENS_R]]   # no leaf is cut by the picture's edge
	grass.lie_with(world_root.water.flow)
	if flow_sway: _add_sway()
	grass.adopt(lagoon)
	if grass.style.has("meadow") and _dress != null: grass.open_beds(_dress.anchor_xform, String(_dress.manifest.get("version", "")))      # the big beds among the outer islands
	if OS.get_environment("AO_GRASS") == "0": grass.set_enabled(false)
	return grass

func _flat_floor() -> void:
	## stand-in floor when no pieces are given (headless tests): open sand at y 0 under the 4 m lagoon
	var sb := StaticBody3D.new(); sb.name = "StandInFloor"
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(400, 1, 400); cs.shape = bx
	cs.position = Vector3(0, -0.5, 0); sb.add_child(cs)
	var mi := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); mi.mesh = pm
	var m := ShaderMaterial.new(); m.shader = load("res://look/seabed_surface.gdshader"); m.set_shader_parameter("sand_lock", 1.0)
	mi.material_override = m; sb.add_child(mi)
	lagoon.add_child(sb)

func _load_pieces() -> Array:   # -> its floor tiles
	## the lagoon pieces as tools/lagoon_shots.gd builds them (engine thread): floor tiles in the shared ground material,
	## the rest in the water-lit seabed material; solid pieces get trimesh collision (grass stays swim-through)
	var seabed := ShaderMaterial.new(); seabed.shader = load("res://look/seabed_surface.gdshader")
	if worldtex_dir != "": _ground = WorldTextures.make_material(worldtex_dir)
	var floors := []; var tiles := []
	# pieces of the bare slice that the dressed place replaces (its "clears"): the slice's five test corals stood loose on the garden's sand
	var clears: Array = DressCell.load_manifest(dress_manifest).get("clears", []) if dress_manifest != "" else []
	for f in DirAccess.get_files_at(pieces_dir):
		if not f.ends_with(".glb") or clears.any(func(q): return f.begins_with(q)): continue
		var sc := GlbLoader.load_scene(pieces_dir.path_join(f))   # imported GLBs bring their LODs and shadow meshes
		if sc == null: continue
		lagoon.add_child(sc)
		var lf := f.to_lower()
		var mat: Material = seabed
		if "floor" in lf:
			if _ground: mat = _ground
			else:
				mat = seabed.duplicate(); mat.set_shader_parameter("sand_lock", 1.0)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, mat)
			if not "seagrass" in lf: mi.create_trimesh_collision()
			if "floor" in lf: tiles.append(mi)
			if mat == _ground and _ground != null: floors.append(mi)
	if not floors.is_empty() and OS.get_environment("AO_SAND_BAKE") != "0":
		_bake_sand.call_deferred(SandBake.island_rect(floors))
	return tiles

## The sand's fixed noise fields baked once over the floor tiles (adapters/godot/sand_bake.gd): until it lands (a couple of frames)
## the ground shader computes them itself, and the picture is the same either way.
var sand_bake: SandBake = null
var sand_split: GroundSplit = null
var _bake_to := []                # the materials it was handed to
func _bake_sand(rect: Rect2) -> void:
	var b := SandBake.new()
	await b.bake(self, rect)
	sand_bake = b
	_bake_to = SandBake.grounds(lagoon, _ground.shader) if _ground is ShaderMaterial else []
	if _ground is ShaderMaterial and not _ground in _bake_to: _bake_to.append(_ground)      # (whoever copies it later starts with the bake)
	for m in _bake_to: b.apply(m)
	if terrain and terrain.mats.live is ShaderMaterial and terrain.mats.live != _ground and terrain.mats.live.shader == _ground.shader: b.apply(terrain.mats.live)
	if _ground is ShaderMaterial: sand_split = GroundSplit.new(); add_child(sand_split); sand_split.take(lagoon, _ground.shader, b.box); sand_split.all_kinds(FirstPicture.rest.bind(get_tree()))      # (built here, not when she first swims up to a piece: that stood still in the middle of a swim)
	if sand_split: print("SAND SPLIT %d pieces in small programs, %d of them parted from their steep spots, %.0f ms" % [sand_split.pieces.size(), sand_split.parted, sand_split.ms])
	print("SAND BAKE on %d materials, %dx%d texels over %.0fx%.0f m, %.1f MB, %.0f ms%s" % [_bake_to.size(), b.px.x, b.px.y, b.box.z, b.box.w, b.bytes() / 1048576.0, b.ms, " (from the disk cache)" if b.cached else ""])

func set_sand_bake(on: bool) -> void:
	if sand_bake: for m: ShaderMaterial in _bake_to: m.set_shader_parameter("sand_on", 1.0 if on else 0.0)
