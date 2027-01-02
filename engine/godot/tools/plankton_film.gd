## Plankton film 0.1.0 (thread "Make creatures glow through the plankton", 29 Dec 2026): who swims in the glowing water of the moonless night, through the game's own input, light and eye, over open sand.
## SCENE=her | fish | atlas | ship | dolphins | whale | rays (stand-ins that swim their own way, blockout/blockout_rider.gd)   CAM=game (the player's own camera) or right/ahead/up/look-ahead/lens, metres from the one that is filmed, e.g. CAM=3/1/.4/0/50   OUT=dir W=960 HH=540 FROM=3 TO=9 (s) EVERY=2 (ticks a picture)
## CAM=0:...,4:... cuts from one to the next at those seconds   UNDER_EV=-1 a darker or lighter sea, stops
## MOOD=star_night ("" = the plain day, HOUR=11)   PACE=.8 how hard she swims   FISH=snapper COUNT=24
## Run: AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 -s res://tools/plankton_film.gd
## TAA=0 = without Godot's own smoothing over time: it wipes sparks out wherever the sea's floor is behind them and leaves them before open water, so they end at the horizon's line (the game smooths with FSR 2)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const AT := Vector3(110, -0.4, 110); static var DEEP := float(_env("DEEP", "4.6"))
var g: GameRoot; var v: VesselRig; var cam: Camera3D; var eye: Node; var t := 0.0; var n := 0; var k := 0; var at_ := Vector3.INF; var hd := 0.0; var set_ := false; var spent := 0
static func _env(q: String, d: String) -> String: return OS.get_environment(q) if OS.has_environment(q) else d
var scene := _env("SCENE", "her"); var out := _env("OUT", "/tmp/pf"); var from_ := float(_env("FROM", "3")); var to_ := float(_env("TO", "9")); var every := int(_env("EVERY", "2")); var view := _env("CAM", "3.0/0.8/0.5/0.0/50")
func _initialize() -> void:
	SkyMap.DRAFTS = true; Engine.physics_ticks_per_second = 60; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = _env("TAA", "1") == "1"; DirAccess.make_dir_recursive_absolute(out)
	if scene == "atlas": OS.set_environment("AO_ATLAS", "1")
	g = GameRoot.new(); g.input_source = _pad; g.spawn_feet = AT; g.spawn_swim = true; g.start_hour = float(_env("HOUR", "11")); g.schools = []; g.tide_on = false
	if scene == "fish" or _env("FISH", "") != "": g.schools = [{"species": _env("FISH", "snapper"), "home": AT + Vector3(0.5, 0.2, -7.0), "count": int(_env("COUNT", "24")), "seed": 3, "home_r": 3.0, "spawn_len": 3.0}]
	if CAST.has(scene): Plankton.CELL = float(_env("CELL", str(CAST[scene].cell)))
	root.add_child(g)
const CAST := {"dolphins": {"species": "dolphin", "cell": 0.15, "at": [[0, 0, 0], [1.5, -0.35, 1.7], [-1.6, 0.15, 2.6]]}, "whale": {"species": "humpback", "cell": 0.27, "at": [[0, -2.5, 0]]}, "rays": {"species": "manta", "cell": 0.2, "at": [[0, 0, 0], [5.0, -1.0, 4.0]], "scale": 0.7}, "jacks": {"species": "dolphin", "cell": 0.06, "at": [[0, 0, 0], [0.5, -0.12, 0.35], [-0.45, 0.1, 0.5], [0.15, 0.25, 0.9]], "scale": 0.19, "jack": true}}
var herd: Array = []
var still := false      # the camera keeps its side of the world while they turn
func _herd() -> void:
	var c: Dictionary = CAST[scene]
	for i in c.at.size():
		var move := _env("MOVE", "")      # wild | breach (tools/plankton_wild.gd), else its calm loop
		var r = load("res://tools/plankton_wild.gd").new() if move != "" else (GiantSwimmer if GiantSwimmer.available(c.species) else load("res://blockout/blockout_rider.gd")).new()
		r.species = c.species; r.scale_k = float(c.get("scale", 1.0)); r.path_override = {"L": 300.0, "H": 0.6}
		if move != "": r.how = move; r.jack = c.get("jack", false); r.late = 0.23 * i; hd = 0.0; still = true
		r.origin = AT + Vector3(-9, 0.4, 40) + Vector3(c.at[i][0], c.at[i][1], c.at[i][2]); r.t = 0.0; g.add_child(r); herd.append(r); g.plankton.parts_fn["herd%d" % i] = r.wet_parts
		var law := {"mode": int(r.prof.mode == "flap"), "len_m": r.prof.length, "half_span": float(r.prof.get("span", 6.0)) * 0.5, "amp": r.prof.amp, "wave_k": r.prof.k, "env_u": Vector2(r.prof.env[0], r.prof.env[1])}
		if _env("SKIN", "1") == "1": PlanktonSkin.put(r.get_node("skin0"), g.plankton, int(_env("POINTS", "30000")), law, func() -> float: return fposmod(r.swum if move != "" else r.omega * r.t, 2.0 * TAU))
func _pad(_t: float):
	var i = Packet.new()
	if scene == "ship" and t > 0.5: i.move = Vector2(0, 1); i.look = Vector2(0.35 * sin(t * 0.7), 0.0); return i
	if CAST.has(scene): return i
	if t > 0.5: i.move = Vector2(0, float(_env("PACE", "0.8"))); i.look = Vector2(0.30 * sin(t * 0.8), 0.10 * sin(t * 0.6))
	return i
func _physics_process(dt: float) -> bool:
	if not g.ready_done: return false
	if not set_:
		set_ = true; g.lagoon.find_child("StandInFloor", true, false).position.y = -DEEP; g.world_root.floor_y = -DEEP
		if scene == "ship":
			v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), AT + Vector3(0, -minf(3.5, DEEP * 0.4), 0)); g.add_child(v); g.register_plug(v)
			var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = 0; ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated")
		if _env("STONES", "") != "": var sp := ScenePlace.new(); sp.part = true; g.add_child(sp); sp.setup(_env("STONES", ""), [], 0.0)      # STONES=file: a scene-place/1 file (adapters/godot/scene_place.gd) of stones on the floor, heights as in the world
		if CAST.has(scene): _herd()
		if scene == "atlas" and g.get_tree().get_nodes_in_group("companions").is_empty(): var p = load("res://adapters/godot/atlas_plug.gd").new(); g.add_child(p); g.register_plug(p)
		if _env("MOOD", "star_night") != "": g.world_root.set_sky_mood(_env("MOOD", "star_night")); g.clock.set_hours(g.world_root.hours)
		if _env("UNDER_EV", "") != "": g.world_root.sky_mood = g.world_root.sky_mood.duplicate(true); g.world_root.sky_mood.under.ev = float(_env("UNDER_EV", ""))      # a trial: how bright the night is seen from below, stops

		if view != "game": cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.make_current(); g.film_cam = cam
		eye = preload("res://tools/film_eye.gd").new(g, _see); root.add_child(eye); for q in root.find_children("*", "PlanktonSkin", true, false): print("PF skin on ", q.get_parent().name, ", ", q.who, ", points ", q.mesh.surface_get_array_len(0))
		print("PF ready ", Time.get_ticks_msec() / 1000, " s")
	if g.plankton and _env("LIT", "") != "": g.plankton.lit_gain = float(_env("LIT", ""))      # LIT=0: bodies not lit by the glow, a trial
	if g.plankton: g.plankton.strength = 1.0 if t > from_ - float(_env("LATE", "99")) else 0.0      # LATE=1.0: the glow is worked out only that long before the first picture, for a quick look
	t += dt; ticks += 1; if ticks % 30 == 0: print("PF tick ", ticks, " clock ", Time.get_ticks_msec() / 1000.0)
	return false
var ticks := 0; var sky_ := false
func _who() -> Vector3:
	if not herd.is_empty(): return herd[0].global_position
	if v != null: return eye.sub(v).origin
	if scene == "fish" and not g.school_nodes.is_empty():
		var c := Vector3.ZERO; var q: PackedVector3Array = g.school_nodes[0]._cur
		for p in q: c += p / q.size()
		return c if not q.is_empty() else AT
	if scene == "atlas": for m in g.get_tree().get_nodes_in_group("companions"): if m.atlas != null: return m.atlas.global_position
	return eye.her()
func _see() -> void:
	if cam == null: return
	var c := _who(); var s: float = v.sub.yaw if v != null else (herd[0].global_transform.basis.get_euler().y if not herd.is_empty() else g.girl.body.motor.swimmer.yaw); if still: s = 0.0
	hd = s if at_ == Vector3.INF else lerp_angle(hd, s, 0.03); at_ = c if at_ == Vector3.INF or at_.distance_to(c) > 3.0 else at_.lerp(c, float(_env("FOLLOW", "0.15")))
	var now := view
	if ":" in view: for w in view.split(","): if t >= float(w.get_slice(":", 0)): now = w.get_slice(":", 1)      # one after the other: CAM=0:3/1/.4/0/50,4:0/-3/.2/0/50
	if now == "game": cam.global_transform = g.cam.global_transform; g.world_root.set_fov(g.cam.fov); return
	var q := now.split_floats("/"); var b := Basis(Vector3.UP, hd); cam.global_position = at_ + b * Vector3(q[0], q[2], -q[1]); cam.look_at(at_ + b * Vector3(0, 0, -q[3])); g.world_root.set_fov(q[4])
func _process(_d: float) -> bool:
	if not set_: return false
	if t > from_ - 0.6 and not sky_ and g.world_root.sky_map != null: sky_ = true; g.world_root.sky_map.now()      # the night's sky, whole at once
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540")))      # (again: the project's own size comes back after _initialize)
	if _env("LODPX", "") != "": root.mesh_lod_threshold = float(_env("LODPX", ""))      # LODPX=0.1: no simplified shapes (from 3 m Godot's own steps drop her upper arms, 29 Dec 2026)
	RenderingServer.render_loop_enabled = t > from_ - 0.6; k += 1
	if t > from_ and k % every == 0 and RenderingServer.render_loop_enabled:
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.94); n += 1
		if n % 15 == 1: var p := g.plankton; print("PF %.1f s, at %s, %.2f m/s, eye %.1f, %.4f lux, plankton: %s bodies, awake %.1f, rings %s, clock %d s" % [t, _who().snapped(Vector3.ONE * 0.1), g.girl.velocity().length(), g.world_root.exposure, float(g.world_root.state.get("total", -1)), p.bodies if p else -1, p.awake if p else 0.0, str(p._rings.map(func(q): return "%.2f" % q[2])) if p else "", Time.get_ticks_msec() / 1000])
	if t > to_: print("PF done ", n, " pictures ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
	return false
