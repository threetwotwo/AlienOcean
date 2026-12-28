## Shade place 0.1.1 (27 Dec 2026): where fish that shun the light can hang by day in a kit level: under a roof, free water round them, little of the open water's light. For blockout/blockout_dwell.gd (mind "shade").
## The file holds {"at": [x, y, z over the sea], "r": m, "dark": the most of the open water a place may see (0.22), "seen": 1.0, "way": [[x, y, z], [x, y, z]] a stretch of her way (places that stand in her camera's picture for "seen" metres of it are the front of the room, where they hang while nothing worries them)}; this fills in "spots": [x, y, z (engine metres), how much of the upper half of the water is open there 0 .. 1, x and z of the way the light comes from, 1 = the front of the room].
## Most small corals are drawn only and stop no ray: their places come from scene.json, their sizes from their models. Run again when stones or corals move:
##   godot --headless --path . --script res://tools/blockout/shade_place.gd -- res://sandboxes/calm_garden/profile.json res://world_dress/calm_garden_cleaner.json
extends "res://tools/blockout/graze_place.gd"
const Rig := preload("res://adapters/godot/camera_rig.gd")
const STEP := 0.15        # m between places tried
const BODY := 0.28        # m: so far round it no sun may fall (its snout and its tail, and as much again: a plate as it is drawn is ragged at its rim where the one that stops rays is whole)
const ROOM := 0.17        # m free round each: half a fish deep and more
const DARK := 0.22        # the most that may be open, if the file does not say
const VIEW := 0.85        # rad: so far from straight ahead her camera still shows it
const RAYS := 48
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var path: String = a[0]; var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var kp := KitPlay.new(); kp.g = KitPlay.make_game(path); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	var y0 := LagoonWaterField.SURFACE_Y; var space: PhysicsDirectSpaceState3D = kp.g.get_world_3d().direct_space_state; var sun: Vector3 = kp.g.world_root._sun_w.normalized(); print("sun as it comes under water %s, the lamp's %s" % [sun, kp.g.world_root.light.global_basis.z]); var c := Vector3(rec.at[0], rec.at[2] + y0, -rec.at[1]); var r := float(rec.r)
	var small := _small(path.get_base_dir().path_join(level.place)).filter(func(k): return (k[0] as Vector3).distance_to(c) < r + k[1] + 1.0)
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; ray.hit_back_faces = true; var free := func(p: Vector3, q: Vector3) -> bool: 
		ray.from = p; ray.to = q
		if not space.intersect_ray(ray).is_empty(): return false
		ray.from = q; ray.to = p; return space.intersect_ray(ray).is_empty()      # both ways: from inside a stone, a hollow shell, a ray leaves unhindered
	var dark := float(rec.get("dark", DARK)); var eyes := []; var seen := int(rec.get("seen", 1.0) * 4.0)
	if rec.has("way"):
		var w: Array = rec.way.map(func(q): return Vector3(q[0], q[2] + y0, -q[1])); var on: Vector3 = (w[1] - w[0]).normalized(); for i in int(w[0].distance_to(w[1]) / 0.25): eyes.append(w[0] + on * (i * 0.25 - float(Rig.OVER_BACK.dist) + 0.70) + Vector3.UP * (float(Rig.OVER_BACK.shoulder_y) + 0.20))      # her camera, by its own numbers (27 Dec: it rose 0.4 m and the plate hid three of the five; measured in a slow visit: 1.55 over her middle, 0.9 behind it)
		eyes.append(on)
	var ball := SphereShape3D.new(); ball.radius = ROOM; var room := PhysicsShapeQueryParameters3D.new(); room.shape = ball; room.collision_mask = 1; var got := []; var n := int(r / STEP); var tried := 0
	for i in range(-n, n + 1): for j in range(-n, n + 1): for k in range(-n, n + 1):
		var p := c + Vector3(i, k, j) * STEP
		if p.distance_to(c) > r or small.any(func(q): return (q[0] as Vector3).distance_to(p) < q[1] + 0.08): continue
		room.transform.origin = p
		if not space.intersect_shape(room, 1).is_empty() or free.call(p, p + Vector3.UP * 2.5) or free.call(p, p + Vector3.DOWN * 4.0) or [Vector3.ZERO, Vector3(BODY, 0, 0), Vector3(-BODY, 0, 0), Vector3(0, 0, BODY), Vector3(0, 0, -BODY), Vector3(0, BODY * 0.6, 0)].any(func(o): return free.call(p + o, p + o + sun * 20.0)): continue      # no sun on its snout, tail or back either (26 Dec: one of five hung in a stray beam)
		tried += 1; var open := 0; var from := Vector3.ZERO
		for q in RAYS:
			var y := (q + 0.5) / RAYS; var w := q * 2.399963; var d := Vector3(cos(w) * sqrt(1 - y * y), y, sin(w) * sqrt(1 - y * y))
			if free.call(p, p + d * 14.0): open += 1; from += d
		if open == 0 or float(open) / RAYS > dark: continue      # (closed all round: a hole in the stone nobody can look into)
		var front := int(eyes.is_empty() or eyes.slice(0, -1).filter(func(e): return e.distance_to(p) < 7.0 and (eyes[-1] as Vector3).angle_to(p - e) < VIEW and free.call(e, p + Vector3.UP * 0.08) and free.call(e, p - Vector3.UP * 0.08)).size() >= seen)      # (its back and its belly: a fish half behind the edge of the roof is not seen)
		from.y = 0.0; from = from.normalized(); got.append([snappedf(p.x, .01), snappedf(p.y, .01), snappedf(p.z, .01), snappedf(float(open) / RAYS, .01), snappedf(from.x, .01), snappedf(from.z, .01), front])
	# only those that hang together: a fish must be able to swim from one to the next
	got.sort_custom(func(u, v): return Vector3(u[0], u[1], u[2]).distance_to(c) < Vector3(v[0], v[1], v[2]).distance_to(c)); var joined := got.slice(0, 1); var rest := got.slice(1); var more := true
	while more:
		more = false
		for q in rest.duplicate():
			var at := Vector3(q[0], q[1], q[2])
			for u in joined: if at.distance_to(Vector3(u[0], u[1], u[2])) < STEP * 1.8 and free.call(at, Vector3(u[0], u[1], u[2])): joined.append(q); rest.erase(q); more = true; break
	rec.spots = joined; print("shade ", rec.at, " r ", r, ": ", tried, " places under a roof, ", got.size(), " dark, ", joined.size(), " of them one room, ", joined.filter(func(q): return q[6] == 1).size(), " its front, corals near ", small.size())
	if not joined.is_empty(): for k in 3: var v: Array = joined.map(func(q): return q[k]); print("  ", "xyz"[k], " ", v.min(), " .. ", v.max())
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(rec) + "\n"); quit()

## [middle, half its width] of every coral that stops no ray.
func _small(scene: String) -> Array:
	var s: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(scene)); var out := []
	for q in s.reef + s.soft:
		if q.get("solid", false): continue
		var wide := _wide("res://" + String(q.file)) if q.has("file") else 1.0
		for a in q.at: var b := Basis(Vector3(a[0], a[4], a[8]), Vector3(a[1], a[5], a[9]), Vector3(a[2], a[6], a[10])); var h := 0.5 * wide * pow(absf(b.determinant()), 1.0 / 3.0); out.append([Vector3(a[3], float(a[11]) + LagoonWaterField.SURFACE_Y + 0.5 * h, -float(a[7])), h * 0.8])
	return out
