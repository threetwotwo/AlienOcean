## 1.0.0 soak (MILESTONES.md, 4 Dec 2026: "30 min cloud soak, 0 script errors"; owner: the automated tests thread).
## The real game, drawn (TestLevel on GameRoot with the lagoon assets), played by a scripted pad for --secs of wall clock after the
## level is ready. Only the pad is scripted: GameRoot.input_source returns the same InputPacket a DualSense fills. A deterministic
## loop of legs (cruise, sprint, dive, surface, idle, look around, random stick, interact) plays while the world cycles through
## the moods every --cycle seconds (noon, dusk, moonlit night, storm B9 with a fast day, back to the calm lagoon) and she is
## teleported to the next spot every cycle / 2 (the reef, the arch, the sand). Checks:
##   S1 ran       the full wall time; the game clock ticked in every 30 s window; no frame gap over --stall (software GPU: 20 s)
##   S2 errors    0 "SCRIPT ERROR" lines (tests/run_soak.sh reads the log: Godot prints them, a script cannot catch them)
##   S3 player    her position finite every frame, inside the world (|x|, |z| < 5 km, y > -500 m), never inside rock for > 2 s
##   S4 memory    no leak: the peak process memory (RSS) of the last mood cycle within 5 % of the first full cycle's, the peak
##                node count within 2 %, orphan nodes not climbing (+50). Same moods in both windows, so a storm's extra
##                buffers count in both.
##   S5 frames    median / p99 / worst frame (reported: the cloud's software GPU is not the Mac)
## Planted faults (must FAIL): error (a real script error at 60 s), leak (nodes and 8 MB buffers kept every second).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_soak.gd -- [--secs 1800] [--cycle 360]
##      [--seed 1] [--out f.json] [--fault error|leak]        (tests/run_soak.sh runs it with the faults)
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const SAMPLE_S := 30.0
const MOODS := [
	{"name": "noon", "hour": 12.0, "sea": "lagoon", "speed": "hold"},
	{"name": "dusk", "hour": 18.6, "sea": "lagoon", "speed": "hold"},
	{"name": "night", "hour": 23.5, "sea": "lagoon", "speed": "hold"},
	{"name": "storm", "hour": 15.0, "sea": "B9", "speed": "2 min day"},
]
const LEGS := ["cruise", "sprint", "dive", "surface", "idle", "look", "random", "interact"]

var lvl: TestLevel
var secs := 1800.0
var cycle := 360.0
var stall_s := 60.0
var game_secs := 0.0           # > 0: run on the game clock (headless --fixed-fps soak) instead of the wall clock
var seed_v := 1
var fault := ""
var out_path := ""
var rng := RandomNumberGenerator.new()
var results := []

# pad state
var leg := ""
var leg_end := 0.0
var stick := Vector2.ZERO
var look := Vector2.ZERO
var stick_next := 0.0
var interact_next := 0.0
var wall0 := 0.0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--secs": secs = float(a[i + 1])
			"--game-secs": game_secs = float(a[i + 1])
			"--cycle": cycle = float(a[i + 1])
			"--stall": stall_s = float(a[i + 1])
			"--seed": seed_v = int(a[i + 1])
			"--fault": fault = a[i + 1]
			"--out": out_path = a[i + 1]
	rng.seed = seed_v
	lvl = TestLevel.new()
	root.add_child(lvl)
	_run.call_deferred()

func _ok(id: String, ok: bool, detail) -> void:
	results.append({"id": id, "ok": ok, "detail": detail})
	print("%s %s  %s" % ["PASS" if ok else "FAIL", id, JSON.stringify(detail)])

func _wall() -> float:
	return Time.get_ticks_msec() / 1000.0 - wall0

var tick0 := 0
func _game_s() -> float:
	return (lvl.game.clock.tick - tick0) / float(Engine.physics_ticks_per_second)

## the soak's clock: wall seconds (drawn soak), or game seconds with --game-secs (headless soak)
func _now() -> float:
	return _game_s() if game_secs > 0.0 else _wall()

## ---- the scripted pad ----

func _pad(_t: float):
	var k = Packet.new()
	var t := _now()
	if t >= leg_end:
		leg = LEGS[rng.randi() % LEGS.size()]
		leg_end = t + rng.randf_range(20.0, 50.0)
		stick = Vector2(rng.randf_range(-0.4, 0.4), 1.0).limit_length(1.0)
		look = Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 0.2))
	match leg:
		"cruise":
			k.move = Vector2(0.25 * sin(t * 0.3), 0.8); k.look = Vector2(0.25 * sin(t * 0.17), 0.05 * sin(t * 0.11))
		"sprint":
			k.move = Vector2(0.0, 1.0); k.thrust = 1.0; k.look = Vector2(0.15 * sin(t * 0.2), 0.0)
		"dive":
			k.move = Vector2(0.0, 0.6); k.descend = true; k.descend_amount = 1.0
		"surface":
			k.move = Vector2(0.0, 0.3); k.ascend = true
		"idle":
			pass
		"look":
			k.look = look * (1.0 if fmod(t, 8.0) < 4.0 else -1.0)
		"random":
			if t >= stick_next:
				stick_next = t + rng.randf_range(0.3, 2.0)
				stick = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)).limit_length(1.0)
				look = Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-0.6, 0.6))
			k.move = stick; k.look = look; k.thrust = 1.0 if stick.length() > 0.9 else 0.0
			k.ascend = stick.y > 0.8; k.descend = stick.y < -0.8; k.descend_amount = 1.0 if k.descend else 0.0
		"interact":
			k.move = Vector2(0.0, 0.4)
			if t >= interact_next:
				interact_next = t + 3.0; k.interact_pressed = true
	return k

## ---- memory and objects ----

func _rss_mb() -> float:
	## the process's resident memory from ps (FileAccess reads /proc files as empty: they report size 0)
	var o := []
	if OS.execute("ps", ["-o", "rss=", "-p", str(OS.get_process_id())], o) == 0 and o.size() > 0 and String(o[0]).strip_edges().is_valid_int():
		return int(String(o[0]).strip_edges()) / 1024.0
	return OS.get_static_memory_usage() / 1048576.0

func _sample(t: float, mood: String) -> Dictionary:
	var P := Performance
	return {"t": snappedf(t, 0.1), "mood": mood, "rss_mb": snappedf(_rss_mb(), 0.1),
		"static_mb": snappedf(P.get_monitor(P.MEMORY_STATIC) / 1048576.0, 0.1),
		"video_mb": snappedf(P.get_monitor(P.RENDER_VIDEO_MEM_USED) / 1048576.0, 0.1),
		"objects": int(P.get_monitor(P.OBJECT_COUNT)), "nodes": int(P.get_monitor(P.OBJECT_NODE_COUNT)),
		"orphans": int(P.get_monitor(P.OBJECT_ORPHAN_NODE_COUNT)), "resources": int(P.get_monitor(P.OBJECT_RESOURCE_COUNT)),
		"tick": lvl.game.clock.tick, "frames": Engine.get_frames_drawn()}

func _peak(samples: Array, k: String, t0: float, t1: float) -> float:
	var m := 0.0
	for s in samples:
		if s.t >= t0 and s.t <= t1: m = maxf(m, float(s[k]))
	return m

func _planted_error() -> void:
	var d = null
	d.missing_method()

## ---- the run ----

func _run() -> void:
	var load0 := Time.get_ticks_msec()
	while not lvl.ready_done: await process_frame
	for i in 120: await process_frame     # the sand bake and first-frame pipeline compiles land before the clock starts
	var load_s := (Time.get_ticks_msec() - load0) / 1000.0
	var g := lvl.game
	g.input_source = _pad
	wall0 = Time.get_ticks_msec() / 1000.0
	tick0 = g.clock.tick
	var end_s := game_secs if game_secs > 0.0 else secs
	var samples := []
	var leak_keep := []
	var leak_holder := Node.new()        # never added to the tree: its children are orphans, as a forgotten node would be
	var frame_ms := PackedFloat32Array()
	var last_wall := 0.0
	var worst_gap := 0.0
	var non_finite := 0; var out_of_world := 0; var inside_s := 0.0; var inside_worst := 0.0
	var next_sample := 0.0
	var mood_i := -1; var mood_name := ""
	var tp_i := 0; var next_tp := cycle * 0.5; var teleports := 0
	var next_leak := 0.0
	var error_planted := false
	var dead_windows := 0; var win_tick := g.clock.tick; var next_win := SAMPLE_S
	var last_game := 0.0
	var stall_tick := -1; var stall_wall := 0.0
	while _now() < end_s:
		await process_frame
		var t := _now()
		var wdt := _wall() - last_wall; last_wall = _wall()
		frame_ms.append(wdt * 1000.0); worst_gap = maxf(worst_gap, wdt)
		var gdt := _game_s() - last_game; last_game = _game_s()
		# moods: one full turn of MOODS per cycle
		var mi := int(floor(t / (cycle / MOODS.size())))
		if mi != mood_i:
			mood_i = mi
			var m: Dictionary = MOODS[mi % MOODS.size()]
			mood_name = m.name
			lvl.set_day_speed(m.speed); lvl.set_hour(m.hour); lvl.set_sea_state(m.sea)
			print("SOAK %.0f s mood %s" % [t, mood_name])
		if t >= next_tp and lvl.teleports.size() > 0:
			next_tp += cycle * 0.5
			tp_i = (tp_i + 1) % lvl.teleports.size(); lvl.teleport(tp_i); teleports += 1
			print("SOAK %.0f s teleport %s" % [t, lvl.teleports[tp_i].name])
		# the player
		var b = g.girl.body
		var p: Vector3 = b.global_position
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)): non_finite += 1
		elif absf(p.x) > 5000.0 or absf(p.z) > 5000.0 or p.y < -500.0: out_of_world += 1
		if b.penetrating(): inside_s += gdt; inside_worst = maxf(inside_worst, inside_s)
		else: inside_s = 0.0
		# the game ticks (a frozen game clock ends the run: on the game clock it would never end otherwise)
		if g.clock.tick != stall_tick: stall_tick = g.clock.tick; stall_wall = _wall()
		elif _wall() - stall_wall > stall_s:
			dead_windows += 1; print("SOAK the game clock stopped at tick %d" % g.clock.tick); break
		if t >= next_win:
			next_win += SAMPLE_S
			if g.clock.tick == win_tick: dead_windows += 1
			win_tick = g.clock.tick
		if t >= next_sample:
			next_sample += SAMPLE_S
			var s := _sample(t, mood_name); samples.append(s)
			print("SOAK sample ", JSON.stringify(s))
		# planted faults
		if fault == "error" and not error_planted and t >= 60.0:
			error_planted = true
			print("SOAK planting a script error")
			_planted_error()             # a real runtime error in its own call: Godot prints SCRIPT ERROR, the soak goes on
		if fault == "leak" and t >= next_leak:
			next_leak += 1.0
			for i in 200:
				var n := MeshInstance3D.new(); n.mesh = BoxMesh.new(); leak_holder.add_child(n)
			var buf := PackedByteArray(); buf.resize(8 * 1048576); buf.fill(1); leak_keep.append(buf)
	g.input_source = Callable()
	var wall := _now()
	var wall_s := _wall()
	# S1
	_ok("S1 ran", wall >= end_s and dead_windows == 0 and worst_gap <= stall_s,
		{"clock": "game" if game_secs > 0.0 else "wall", "wall_s": snappedf(wall_s, 0.1), "load_s": snappedf(load_s, 0.1), "game_s": snappedf(g.clock.tick / float(Engine.physics_ticks_per_second), 0.1),
		"ticks": g.clock.tick, "frames": frame_ms.size(), "dead_30s_windows": dead_windows, "worst_gap_s": snappedf(worst_gap, 0.01),
		"stall_limit_s": stall_s, "moods": mood_i + 1, "teleports": teleports})
	# S3
	_ok("S3 player", non_finite == 0 and out_of_world == 0 and inside_worst <= 2.0,
		{"non_finite_frames": non_finite, "out_of_world_frames": out_of_world, "longest_inside_rock_game_s": snappedf(inside_worst, 0.01)})
	# S4: first full cycle against the last one
	var a0 := 0.0; var a1 := minf(cycle, wall * 0.5)
	var b0 := wall - a1; var b1 := wall
	if wall >= 2.0 * cycle: a0 = SAMPLE_S; a1 = cycle + SAMPLE_S   # skip the first sample (settling) when there is room
	var rss_a := _peak(samples, "rss_mb", a0, a1); var rss_b := _peak(samples, "rss_mb", b0, b1)
	var nod_a := _peak(samples, "nodes", a0, a1); var nod_b := _peak(samples, "nodes", b0, b1)
	var orp_a := _peak(samples, "orphans", a0, a1); var orp_b := _peak(samples, "orphans", b0, b1)
	var rss_g := (rss_b - rss_a) / maxf(rss_a, 1.0); var nod_g := (nod_b - nod_a) / maxf(nod_a, 1.0)
	_ok("S4 memory", rss_g <= 0.05 and nod_g <= 0.02 and orp_b - orp_a <= 50,
		{"window_first_s": [a0, snappedf(a1, 1)], "window_last_s": [snappedf(b0, 1), snappedf(b1, 1)],
		"rss_mb": [rss_a, rss_b], "rss_growth": snappedf(rss_g, 0.001), "nodes": [nod_a, nod_b], "node_growth": snappedf(nod_g, 0.001),
		"orphans": [orp_a, orp_b], "video_mb_end": samples[-1].video_mb if samples.size() > 0 else 0.0})
	# S5 (reported)
	var srt := Array(frame_ms); srt.sort()
	var n := srt.size()
	_ok("S5 frames", true, {"median_ms": snappedf(srt[n / 2], 0.1) if n > 0 else 0.0,
		"p99_ms": snappedf(srt[int(n * 0.99)], 0.1) if n > 0 else 0.0, "worst_ms": snappedf(srt[-1], 0.1) if n > 0 else 0.0,
		"reported_only": "cloud software GPU"})
	var ok := results.all(func(r): return r.ok)
	print("SOAK ", "ALL PASS" if ok else "FAIL", " (fault=%s)" % fault)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"fault": fault, "secs": secs, "game_secs": game_secs, "cycle": cycle, "seed": seed_v, "results": results, "samples": samples}, "  "))
		f.close()
	leak_holder.free()
	quit(0 if ok else 1)
