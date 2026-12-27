extends SceneTree
## What Atlas's thinking costs with her resting at given places of the calm garden, and which of his questions to the world costs it (companions thread, 27 Dec 2026). Nothing is drawn; run it alone.
##   AO_GIRL_BODY=girl PLACES="-13,-39,-9.4,120;0.3,-3.6,-7.9" godot --headless --path . --script res://tools/atlas_cost.gd      x, y, z in the garden record's metres, the way she faces in degrees
class Ears:
	var w; var n := {}; var us := {}; var worst := 0
	func _add(k: String, u: int) -> void: n[k] = n.get(k, 0) + 1; us[k] = us.get(k, 0) + u; worst = maxi(worst, u)
	func nearest_surface(p: Vector3, r: float, f = null) -> Dictionary:
		var t := Time.get_ticks_usec(); var d: Dictionary = w.nearest_surface(p, r, f); _add("%s r%.1f" % [get_stack()[1].function if not get_stack().is_empty() else "?", r], Time.get_ticks_usec() - t); return d
	func ray(a: Vector3, b: Vector3) -> Dictionary: var t := Time.get_ticks_usec(); var d: Dictionary = w.ray(a, b); _add("ray", Time.get_ticks_usec() - t); return d
	func floor_height(x: float, z: float) -> float: return w.floor_height(x, z)
var m: KitPlay; var g: GameRoot
func _initialize() -> void:
	m = KitPlay.new(); m.g = KitPlay.make_game("res://sandboxes/calm_garden/profile.json"); g = m.g; _run.call_deferred()
func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	for i in 90: await physics_frame
	g.clock.paused = true; print("FIRST his slowest tick in the first 1.5 s: %.1f ms" % (root.find_child("AtlasPlug", true, false).slowest_us / 1000.0))
	var plug: Node = root.find_child("AtlasPlug", true, false); var ears := Ears.new(); ears.w = g.services.world
	for q in OS.get_environment("PLACES").split(";"):
		var c := q.split(","); var at := Vector3(float(c[0]), float(c[2]) + LagoonWaterField.SURFACE_Y, -float(c[1])); var yaw := deg_to_rad(float(c[3]) if c.size() > 3 else 0.0); var look := Vector3(-sin(yaw), 0, -cos(yaw))
		var her := {"others": [], "pos": at, "vel": Vector3.ZERO, "move": Vector3.ZERO, "yaw": yaw, "look": look, "cam": at - look * 2.6 + Vector3.UP * 0.5, "busy": false}
		var f = plug.atlas.flight; f.place(f.seat(her, 1.0)); f.rock_at = {}; f.side = 1.0; ears.n = {}; ears.us = {}; var tot := 0; var N := 600; var states := {}; var slow := 0; var round_ := 0
		for i in N:
			if i % 6 == 0: var t0 := Time.get_ticks_usec(); plug._look_round(her); round_ += Time.get_ticks_usec() - t0
			if i % 60 == 0: await physics_frame
			var t := Time.get_ticks_usec(); plug.atlas.tick(1.0 / 60.0, her, ears, LagoonWaterField.SURFACE_Y, Vector3.ZERO, plug.finds); var u := Time.get_ticks_usec() - t; tot += u; slow = maxi(slow, u); states[plug.atlas.mind.state] = states.get(plug.atlas.mind.state, 0) + 1
		print("COST at %s: %.2f ms a tick, slowest %.1f; looking round for finds %.2f more; he is %s, rock %s, side %s, states %s" % [q, tot / 1000.0 / N, slow / 1000.0, round_ / 1000.0 / N, f.pos - at, ears.w.nearest_surface(f.pos, 1.3).get("dist", 9), f.side, states])
		for k in ears.n: print("   %-26s %.2f a tick, %.2f ms each, %.2f ms a tick" % [k, float(ears.n[k]) / N, ears.us[k] / 1000.0 / ears.n[k], ears.us[k] / 1000.0 / N])
	quit()
