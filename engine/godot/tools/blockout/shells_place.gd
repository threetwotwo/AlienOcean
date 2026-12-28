## Shells place 0.1.0 (27 Dec 2026): finds the drawn skin again under every animal of a "shells" file and writes its spot and relief into it (blockout/blockout_shells.gd).
## Needs of each: "at": [x, y, z] level metres near its spot, "look": the point of her way it faces, "patch": half width of the relief, m. Run again when the wood or the sand there changes:
##   godot --headless --path . --script res://tools/blockout/shells_place.gd -- res://sandboxes/coral_trees/profile.json res://world_dress/coral_trees_shells.json
extends SceneTree
const Drawn := preload("res://blockout/drawn_skin.gd")
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var kp := KitPlay.new(); kp.g = KitPlay.make_game(a[0]); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1])); var bad := 0; var w := func(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -float(q[1]))
	for q: Dictionary in d.shells:
		var c: Vector3 = w.call(q.at); var skin := Drawn.new(root, c, 1.5); var h := skin.hit(c + Vector3.UP * 0.3, c - Vector3.UP * 0.3)
		if h.is_empty(): print("FAIL ", q.label, ": nothing drawn under ", q.at); bad += 1; continue
		var p: Vector3 = h.position; var ring := []; var up := Vector3.ZERO
		for k in 8: var o := Vector3(cos(TAU * k / 8), 0, sin(TAU * k / 8)) * 0.05; var g := skin.hit(p + o + Vector3.UP * 0.12, p + o - Vector3.UP * 0.12); ring.append(g.position if not g.is_empty() else p + o)
		for k in 8: up += (ring[(k + 2) % 8] - p).cross(ring[k] - p)
		up = up.normalized(); if up.y < 0.0: up = -up
		var f: Vector3 = (w.call(q.look) as Vector3) - p; f = (f - up * f.dot(up)).normalized()
		q.p = Drawn._a(p); q.up = Drawn._a(up); q.face = Drawn._a(f); q.relief = skin.relief(p, up, f, Vector2.ONE * float(q.patch), 0.0125)
		var lo := INF; var hi := -INF; for x in q.relief.h: lo = minf(lo, x); hi = maxf(hi, x)
		print("PLACE %s %s slope %.0f deg, relief %.0f to %.0f mm, gaps %d" % [q.label, q.p, rad_to_deg(up.angle_to(Vector3.UP)), lo * 1000, hi * 1000, q.relief.gaps])
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(d) + "\n"); quit(bad)
