## Digger place 0.1.0 (26 Dec 2026): the ground and the hole of a fish that digs in sand (blockout/blockout_dwell.gd, mind "digger", core/m35_lives/digger.gd), in a kit level.
## The file holds {"at": [x, y, z over the sea], "r": m}; this fills in "spots": [x, y, z] (engine metres) on bare flat ground, 0.4 m and more apart; "hole": {p, out, door}, the narrowest nook at a stone's or coral's foot nearby;
## "solids": [x, y, z of the foot, radius, height] of what it swims round (corals that are drawn only as well). --map prints the bare ground from above. Run again when stones or corals move:
##   godot --headless --path . --script res://tools/blockout/digger_place.gd -- res://sandboxes/calm_garden/profile.json res://world_dress/calm_garden_digger.json
extends "res://tools/blockout/shade_place.gd"
const BARE := 0.32        # m from a digging place to the next thing that stands there
const APART := 0.4
const HOLE := 3.2        # m: so far outside its ground its hole may lie
const WALL := 0.30        # m: in a hole there is stone within this on most sides
func _run() -> void:
	var a := OS.get_cmdline_user_args(); var path: String = a[0]; var level: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var kp := KitPlay.new(); kp.g = KitPlay.make_game(path); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	var y0 := LagoonWaterField.SURFACE_Y; var space: PhysicsDirectSpaceState3D = kp.g.get_world_3d().direct_space_state; var c := Vector3(rec.at[0], rec.at[2] + y0, -rec.at[1]); var r := float(rec.r)
	var small := _small(path.get_base_dir().path_join(level.place)).filter(func(k): return Vector2(k[0].x - c.x, k[0].z - c.z).length() < r + k[1] + 1.5)
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = 1; ray.hit_back_faces = true; var hit := func(p: Vector3, q: Vector3) -> Dictionary: ray.from = p; ray.to = q; return space.intersect_ray(ray)
	var ground := func(x: float, z: float) -> Vector3: var h: Dictionary = hit.call(Vector3(x, c.y + 6.0, z), Vector3(x, c.y - 4.0, z)); return h.position if h else Vector3(x, -99, z)
	# how far from a point just over the ground to the next thing that stands there; 0 = in it
	var bare := func(p: Vector3) -> float:
		var d := 1.2
		for q in small: d = minf(d, Vector2(q[0].x - p.x, q[0].z - p.z).length() - q[1])
		for k in 16: var o := Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16)); var h: Dictionary = hit.call(p + Vector3.UP * 0.14, p + Vector3.UP * 0.14 + o * 1.2); if h: d = minf(d, p.distance_to(h.position))
		return d
	if "--map" in a:
		for j in range(int(r * 2), -int(r * 2) - 1, -1):
			var line := "%6.1f " % (rec.at[1] + j * 0.5)
			for i in range(-int(r * 2), int(r * 2) + 1): var p: Vector3 = ground.call(c.x + i * 0.5, c.z - j * 0.5); var d: float = bare.call(p); line += "#" if d < 0.05 or p.y > c.y + 1.0 else "+" if d < BARE else "." if d < 0.8 else " "
			print("map ", line, "| %.1f" % (ground.call(c.x, c.z - j * 0.5).y - y0))
		print("map        x from ", rec.at[0] - r, " by 0.5"); quit(); return
	var rng := RandomNumberGenerator.new(); rng.seed = 7; var spots := []; var holes := []
	var ball := SphereShape3D.new(); ball.radius = 0.07; var fit := PhysicsShapeQueryParameters3D.new(); fit.shape = ball; fit.collision_mask = 1      # its body, a hand high
	for k in 26000:
		var w := rng.randf() * TAU; var d := sqrt(rng.randf()) * (r + HOLE); var p: Vector3 = ground.call(c.x + cos(w) * d, c.z + sin(w) * d); var e := 0.15
		if absf(ground.call(p.x + e, p.z).y - ground.call(p.x - e, p.z).y) + absf(ground.call(p.x, p.z + e).y - ground.call(p.x, p.z - e).y) > 0.16: continue
		var b: float = bare.call(p)
		if d < r and b >= BARE and spots.size() < 40 and spots.all(func(q): return q.distance_to(p) > APART): spots.append(p)
		if b < 0.12 or b > WALL: continue
		var shut := 0; var out := Vector3.ZERO; var m := p + Vector3.UP * 0.1
		for i in 24:
			var o := Vector3(cos(i * TAU / 24), 0, sin(i * TAU / 24)); if hit.call(m, m + o * 0.45).is_empty(): out += o
			else: shut += 1
		var door := p + out.normalized() * 0.5
		if shut < 11 or shut > 21 or bare.call(door) < 0.16: continue
		fit.transform.origin = p + Vector3.UP * 0.09; fit.motion = Vector3.ZERO
		if not space.intersect_shape(fit, 1).is_empty(): continue
		fit.motion = door + Vector3.UP * 0.16 - fit.transform.origin
		if space.cast_motion(fit)[0] < 1.0: continue
		holes.append([shut + (6 if hit.call(m, m + Vector3.UP * 1.0) else 0) - 1.5 * d / r, p, out.normalized(), door])
	holes.sort_custom(func(u, v): return u[0] > v[0]); var v3 := func(q: Vector3) -> Array: return [snappedf(q.x, .001), snappedf(q.y, .001), snappedf(q.z, .001)]
	rec.spots = spots.map(func(q): return v3.call(q)); print("digger ", rec.at, " r ", r, ": ", spots.size(), " places, ", holes.size(), " nooks")
	for h in holes.slice(0, 3): print("digger nook %.1f at level (%.2f, %.2f, %.2f), looks out %s" % [h[0], h[1].x, -h[1].z, h[1].y - y0, h[2]])
	if holes.is_empty(): push_error("digger: no nook within reach, nothing written: take another ground"); quit(1); return
	var h: Array = holes[0]; rec.hole = {"p": v3.call(h[1] + Vector3.UP * 0.09), "out": v3.call(h[2]), "door": v3.call(h[3] + Vector3.UP * 0.16)}
	rec.solids = small.map(func(q): var g: Vector3 = ground.call(q[0].x, q[0].z); return v3.call(g) + [snappedf(q[1], .01), snappedf(2.0 * (q[0].y - g.y), .01)]).filter(func(q): return q[4] > 0.12)
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(rec) + "\n"); quit()
