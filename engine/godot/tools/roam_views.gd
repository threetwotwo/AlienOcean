## Roam views 0.3.0 (thread "Make the reef look good from anywhere", 22 Dec 2026): random places a swimmer's camera could be, so the
## game is judged from anywhere and not only from the authored key frame cameras. Used by tools/coherence_shots.gd (AO_COH_ROAM).
## A view is drawn, never chosen: the same seed gives the same views; judge each round on a seed no fix was tuned on.
##   place    area-uniform (stratified: one draw per equal-width slice of a shuffled low-discrepancy sequence) over the zone
##   height   0.5 m above the ground to 0.35 m under the surface (the swimmer's water), uniform
##   heading  uniform; pitch normal, mean -6 deg, sd 12 deg, held to -40..+30 (a swimmer looks a little down)
##   lens     the game's swim camera field of view (74 deg vertical, core/m03_camera/nocut_camera.gd ots_fov)
##   refused  a lens the game's own spring arm would not allow: solid within 0.3 m, or inside rock
## Zones: "garden" = within MARGIN m of an item of the place's manifest that is not an outer island (role "outer ..."); "islands" = within MARGIN m of
## an outer island and not in the garden; "flats" = the rest of the drawn lagoon floor. 0.3.0: the garden no longer grows with the islands round it. It
## did for one scan (seed 84 on layout 0.4.28): 58 of its 80 "garden" places stood out among the islands, so it could not be compared with any before.
extends RefCounted

const FOV := 74.0
const MARGIN := 4.0
const CLEAR := 0.3
const FLOOR := Rect2(-50.0, -50.0, 100.0, 100.0)   # the drawn floor tiles LG_floor_* (world x z)

## Returns [[name, "fixed", at, look, fov], ...] and fills log with one row per view (world and layout coordinates).
static func draw(g: GameRoot, seed_: int, n: int, zone: String, log: Array) -> Array:
	var rng := RandomNumberGenerator.new(); rng.seed = seed_
	var garden: Array[Vector2] = []; var outer: Array[Vector2] = []
	for it in g._dress.manifest.get("items", []):
		var w: Vector3 = g._dress.to_world(it.at)
		if String(it.p).contains("seagrass"): continue      # a tile's origin is not where its blades stand
		(outer if String(it.get("role", "")).begins_with("outer") else garden).append(Vector2(w.x, w.z))
	var sites := outer if zone == "islands" else garden
	if zone == "islands" and sites.is_empty(): push_warning("roam_views: this layout has no outer islands"); return []
	var box := FLOOR
	if zone != "flats":
		box = Rect2(sites[0], Vector2.ZERO)
		for s in sites: box = box.expand(s)
		box = box.grow(MARGIN)
	var space := g.get_world_3d().direct_space_state
	var ex: Array[RID] = [g.girl.body.get_rid()]
	var ball := SphereShape3D.new(); ball.radius = CLEAR
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = ball; sq.exclude = ex; sq.collide_with_areas = false
	var out := []
	var tries := 0
	var shift := Vector2(rng.randf(), rng.randf())
	while out.size() < n and tries < n * 400:
		# R2 sequence (golden ratio in 2-D): any run of draws covers the area evenly
		var u := Vector2(fposmod(shift.x + 0.7548776662 * tries, 1.0), fposmod(shift.y + 0.5698402910 * tries, 1.0))
		tries += 1
		var p := box.position + box.size * u
		var in_g := _nearest(garden, p); var in_o := _nearest(outer, p); var near := minf(in_g, in_o)
		var here := "garden" if in_g <= MARGIN else ("islands" if in_o <= MARGIN else "flats")
		if here != zone or not FLOOR.has_point(p): continue
		var wy: float = g.world_root.water.level
		var rq := PhysicsRayQueryParameters3D.create(Vector3(p.x, wy + 6.0, p.y), Vector3(p.x, wy - 30.0, p.y), 1, ex)
		var ground := -INF      # the lowest hit: the sand under an arch, not the arch's top
		var guard := 0
		while guard < 12:
			guard += 1
			var h := space.intersect_ray(rq)
			if h.is_empty(): break
			ground = h.position.y
			rq.from = h.position - Vector3(0, 0.02, 0)
		if ground == -INF: continue
		var lo := ground + 0.5; var hi := wy - 0.35
		if hi <= lo: continue
		var at := Vector3(p.x, rng.randf_range(lo, hi), p.y)
		sq.transform = Transform3D(Basis(), at)
		if not space.intersect_shape(sq, 1).is_empty() or _inside(space, at, ex): continue
		var yaw := rng.randf() * TAU
		var pitch := deg_to_rad(clampf(rng.randfn(-6.0, 12.0), -40.0, 30.0))
		var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
		var nm := "r%d_%s_%03d" % [seed_, zone, out.size()]
		out.append([nm, "fixed", at, at + dir * 4.0, FOV])
		var l: Vector3 = g._dress.anchor_xform.affine_inverse() * at
		var d: Vector3 = g._dress.anchor_xform.basis.inverse() * dir
		log.append({"name": nm, "zone": zone, "at": [at.x, at.y, at.z], "layout_at": [l.x, -l.z, l.y], "layout_dir": [d.x, -d.z, d.y],
			"yaw_deg": rad_to_deg(yaw), "pitch_deg": rad_to_deg(pitch), "fov": FOV, "above_ground": at.y - ground, "below_surface": wy - at.y, "item_dist": near})
	if out.size() < n: push_warning("roam_views: %d of %d views found in %s" % [out.size(), n, zone])
	return out

static func _nearest(sites: Array[Vector2], p: Vector2) -> float:
	var d := INF
	for s in sites: d = minf(d, s.distance_to(p))
	return d

## The places of an earlier run once more (its views.json): the "after" of a pair whose layout changed. A draw would move with the layout: its zone
## is measured from the items, and one place refused by a new rock shifts every later one. A place that is now inside solid is left out, by name.
static func again(g: GameRoot, path: String, log: Array) -> Array:
	var space := g.get_world_3d().direct_space_state
	var ex: Array[RID] = [g.girl.body.get_rid()]
	var ball := SphereShape3D.new(); ball.radius = CLEAR
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = ball; sq.exclude = ex; sq.collide_with_areas = false
	var out := []
	var rows: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not rows is Array: push_error("roam_views: no views in " + path); return out
	for r in rows:
		var at := Vector3(r.at[0], r.at[1], r.at[2]); sq.transform = Transform3D(Basis(), at)
		if not space.intersect_shape(sq, 1).is_empty() or _inside(space, at, ex): print("ROAM %s is inside solid now, left out" % r.name); continue
		var yaw := deg_to_rad(r.yaw_deg); var pitch := deg_to_rad(r.pitch_deg)
		out.append([r.name, "fixed", at, at + Vector3(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch)) * 4.0, float(r.fov)]); log.append(r)
	return out

## Inside a hollow (triangle) rock: the first face straight up shows its back.
static func _inside(space: PhysicsDirectSpaceState3D, p: Vector3, ex: Array[RID]) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, 12, 0), 1, ex); q.hit_back_faces = true
	var h := space.intersect_ray(q)
	return not h.is_empty() and h.normal.y > 0.0
