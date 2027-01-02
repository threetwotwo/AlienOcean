## The game's own fish moved by a mind that keeps its fish in plain arrays (blockout/told_sim.gd): flashlight fish (blockout_lamps.gd "body") and sweepers under a roof (blockout_hang.gd). No level needed: a few seconds.
## Run: godot --headless --path . --script res://tests/test_told_alone.gd
extends SceneTree
class Who:
	var pos := Vector3(25, -10, 0)
	var vel := Vector3.ZERO
	var pace: float:
		get: return vel.length()
class Crew:
	var who := Who.new()
	func player(): return who
class Desk:
	var actors := Crew.new()
	var world_root = null
var bad := 0
func say(name: String, ok: bool, text: String) -> void: bad += int(not ok); print("%s %-4s %s" % ["PASS" if ok else "FAIL", name, text])
func _initialize() -> void: go.call_deferred()

func go() -> void:
	await process_frame
	var desk := Desk.new(); var her: Who = desk.actors.who; var dt := 1.0 / 60.0
	var n = load("res://blockout/blockout_lamps.gd").new()
	n.setup({"species": "flashlight_fish", "body": "flashlightfish", "seed": 3, "params": {"n": 30}, "rooms": [[0, 0, -10, 2.2], [2.2, 0.5, -10, 1.9]], "way": [[-1.5, 0, -10], [3.5, 0.5, -10]]}, 0.0); root.add_child(n)
	for k in 400: if n.school.sim == null: await process_frame
	var off := 0.0; var wrong := 0; var looks := 0; var turned := 0.0; var moving := 0; var steep := 0.0; var us := 0
	for k in 3600:
		var t := k * dt
		if t > 30.0 and t < 33.0: her.pos = Vector3(6.0 - 3.0 * (t - 30.0), -10, 0); her.vel = Vector3(-3, 0, 0)      # she rushes in
		elif t >= 33.0: her.vel = Vector3.ZERO; her.pos = Vector3(25, -10, 0)
		var u := Time.get_ticks_usec(); n.plug_tick(dt, desk); us += Time.get_ticks_usec() - u; var s = n.school.sim; n.school.draw_now(0.0, dt)      # (the lamps turn as they are drawn)
		if k % 6 != 0 or k < 60: continue
		for i in n.lamps.n:
			var at: Vector3 = s.origin + s.x[i] * s.bl; off = maxf(off, at.distance_to(n.lamps.pos[i])); looks += 1; steep = maxf(steep, absf(rad_to_deg(asin(clampf((s.e[i] as Vector3).y, -1, 1)))))
			if n.lamps.held[i] > 0.2 and absf(n.school.head.light(i) - n.lamps.lit[i]) > 0.1: wrong += 1
			if n.lamps.vel[i].length() > 0.15: turned += (s.e[i] as Vector3).angle_to(n.lamps.vel[i]); moving += 1
	say("T1", off < 0.12, "each flashlight fish is drawn where its mind has it, to %.3f m" % off)
	say("T2", float(wrong) / looks < 0.02, "its light is open and shut with its mind's: %.1f %% of looks differ" % (100.0 * wrong / looks))
	say("T3", rad_to_deg(turned / moving) < 25.0 and steep < 42.0, "it swims where its nose points: %.0f degrees off in the middle, never steeper than %.0f" % [rad_to_deg(turned / moving), steep])
	one("flashlight fish", n, n.lamps.pos)
	print("lamps: %.2f ms a tick for %d" % [us / 3600.0 / 1000.0, n.lamps.n]); n.queue_free()
	n = load("res://blockout/blockout_hang.gd").new(); n.setup({"seed": 2, "body": "glassysweeper", "at": [0, 0, -10], "wide": [2.2, 1.6, 0.8], "looks": 0, "params": {"n": 300}}, 0.0); root.add_child(n); her.pos = Vector3(8, -10, 0); her.vel = Vector3.ZERO
	for k in 400: if n.school.sim == null: await process_frame
	var near := INF; var calm := 0.0; var fastest := 0.0; var jerk := 0.0; var tight := INF; var fled := 0.0; var back := 0.0; var was := PackedVector3Array(); var still := 0.0
	for k in 4200:
		var t := k * dt; her.vel = Vector3.ZERO
		if t > 15.0 and t < 30.0: her.vel = Vector3(-0.8, 0, 0)      # she swims slowly through the cloud
		elif t >= 45.0 and t < 48.0: her.vel = Vector3(3.2, 0, 0)     # and rushes back
		her.pos += her.vel * dt; var then: float = n.mind.t; n.plug_tick(dt, desk); var m = n.mind; var took := maxf(m.t - then, dt) / dt      # ticks this thought stands for: it thinks at 30 or 15 a second and the drawing glides between
		for i in m.n:
			var v: float = m.vel[i].length(); fastest = maxf(fastest, v); if k > 0: jerk = maxf(jerk, (m.vel[i] - was[i]).length() / took)
			if t < 15.0: calm = maxf(calm, v); still += v / (900.0 * m.n)
			elif t < 30.0: near = minf(near, m.pos[i].distance_to(her.pos))
			if k == 600: for j in i: tight = minf(tight, m.pos[i].distance_to(m.pos[j]))
		was = m.vel.duplicate()
		if t > 45.0 and t < 50.0: fled = maxf(fled, m.gone_share())
	for i in n.mind.n: back = maxf(back, n.mind.pos[i].distance_to(n.mind.rocked(i)))
	say("T4", calm < 0.35 and still > 0.03, "sweepers hang quietly while she is off, and never quite still: %.2f m/s at most, %.2f in the middle; no two nearer than %.2f m" % [calm, still, tight])
	say("T5", near > 0.35 and near < 1.2, "she swims through slowly: they open round her, never nearer than %.2f m" % near)
	say("T6", fled > 0.8 and back < 0.6, "she rushes: %.0f %% go for the dark; 22 s later each is back on its spot to %.2f m" % [100.0 * fled, back])
	say("T7", jerk < 0.5 and fastest < 3.2, "no jumps: at most %.2f m/s more in a tick, %.1f m/s at the fastest" % [jerk, fastest])
	one("sweepers", n, n.mind.pos)
	print("sweepers: %.2f ms a tick for %d" % [n.tick_ms / n.ticks, n.mind.n])
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(mini(bad, 1))

## Atlas's scan asks for one fish, not for the middle of them all
func one(what: String, n, P: PackedVector3Array) -> void:
	var f: Dictionary = n.atlas_one("", P[7]); var g: Dictionary = n.atlas_one(f.get("id", ""), Vector3.ZERO); var i := int(String(f.get("id", "_-1")).get_slice("_", String(f.get("id", "_-1")).get_slice_count("_") - 1))
	say("T8", i >= 0 and f.pos.distance_to(P[i]) < 0.15 and f.pos.distance_to(P[7]) < 0.3 and g.pos == f.pos and f.long > 0.04 and f.long < 0.25 and absf(f.head.length() - 1.0) < 0.01 and n.atlas_one("other_2", P[7]).is_empty(), "%s: Atlas gets one of them: %s" % [what, f])
