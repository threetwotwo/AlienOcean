## Headless test for world_dress/layered_floor.gd on the real lagoon pieces and the fetched floor pack.
## Run: godot --headless --path . --script res://tests/test_layered_floor.gd   (AO_FLOOR_LAYERS=<dir> tests another pack; no assets = SKIP)
## LF1 the pack replaces the level tiles it names, and rays down over their whole area land on it (no hole, no level tile left);
## LF2 at the pack's outer edge its sand stands on the neighbouring level tile's height (<= 1 mm); LF3 rocks and cameras stand exactly where
## they stand without the pack; LF4 no sand skirt or stand-in knoll is built; LF5 every hard-seated colony rests on rock, plate or rubble,
## never on sand (WORLD_RULES R16); LF6 no stone or plate rim hangs more than 1 cm over the sand; LF7 the drawn triangles are the stamp's;
## LF8 a rock, seated, ends 10 cm or more under the water or stands 1.5 m clear of it: a top at the surface breaks it in every trough.
## LF9 no rock lies in the surface of the sand, nearly level with it (it would show as slivers and pale flat patches): at most 0.3 m2 in the whole lagoon.
## Planted fault: a pack stamped for another layout must be refused with the level's tiles left alone.
extends SceneTree

const PIECES := "res://assets/world/lagoon_base"
const DRESS := "res://world_dress/lagoon_v8.json"
const DRESS_PIECES := "res://assets/world/lagoon_keyframe"
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["PASS" if ok else "FAIL", name, info]); if not ok: fails += 1

func _init() -> void: process_frame.connect(_run, CONNECT_ONE_SHOT)

func _lagoon(at: Vector3) -> Node3D:
	var lag := Node3D.new(); root.add_child(lag); lag.global_position = at
	for f in DirAccess.get_files_at(PIECES):
		if not f.begins_with("LG_floor") or not f.ends_with(".glb"): continue
		var sc := GlbLoader.load_scene(PIECES.path_join(f)); lag.add_child(sc)
		for mi in sc.find_children("*", "MeshInstance3D", true, false): mi.create_trimesh_collision()
	return lag

func _dress(lag: Node3D, pack: String) -> Array:
	var d := DressCell.new(); d.setup(DRESS, DRESS_PIECES)
	var fl: LayeredFloor = LayeredFloor.lay(pack, lag, d, null) if pack != "" else null
	lag.add_child(d); d.build()
	return [d, fl]

func _down(space: PhysicsDirectSpaceState3D, x: float, z: float, mask := 1, excl := []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -6, z)); q.collision_mask = mask; q.exclude = excl; q.collide_with_areas = false
	return space.intersect_ray(q)

func _run() -> void:
	var pack := LayeredFloor.wanted() if LayeredFloor.wanted() != "" else LayeredFloor.DEFAULT_DIR
	if not FileAccess.file_exists(pack.path_join("floor.json")) or not DirAccess.dir_exists_absolute(PIECES):
		print("SKIP  no floor pack or lagoon pieces (tools/fetch_assets.py)"); quit(0); return
	# as it is today: where the rocks and cameras stand
	var lag := _lagoon(Vector3.ZERO); var d0: DressCell = _dress(lag, "")[0]
	await physics_frame; await physics_frame
	var space := root.get_world_3d().direct_space_state
	d0.seat(space)
	var ys := {}
	for e in d0.items: ys[[e.p, e.item.at]] = e.node.global_position.y
	var cams := d0._cam_ground.duplicate(true)
	lag.free(); await physics_frame
	# planted fault: the same pack stamped for another layout
	lag = _lagoon(Vector3.ZERO)
	var bad := "user://layered_floor_bad"; DirAccess.make_dir_recursive_absolute(bad)
	var st := DressCell.load_manifest(pack.path_join("floor.json")); st.manifest = "0.0.0"
	var f := FileAccess.open(bad.path_join("floor.json"), FileAccess.WRITE); f.store_string(JSON.stringify(st)); f.close()
	var n0 := lag.find_children("LG_floor_*", "MeshInstance3D", true, false).size()
	var r := _dress(lag, bad)
	check("fault: a pack for another layout is refused", r[1] == null and lag.find_children("LG_floor_*", "MeshInstance3D", true, false).size() == n0 and r[0].layered_floor.is_empty())
	r[0].free()
	# the floor
	st = DressCell.load_manifest(pack.path_join("floor.json"))
	r = _dress(lag, pack); var d: DressCell = r[0]; var fl: LayeredFloor = r[1]
	if fl == null: check("LF1 pack laid", false); quit(1); return
	await physics_frame; await physics_frame
	d.seat(space); fl.release(); await physics_frame; await physics_frame
	var excl := []
	for e in d.items: excl.append(e.node.get_node("Body").get_rid())
	var hole := 0; var old := 0; var n := 0; var step := 0.0; var edge := 0
	for t in st.replaces:
		var p: PackedStringArray = String(t).split("_"); var x0 := -50.4 + 25.2 * int(p[2]); var z0 := -50.4 + 25.2 * int(p[3])
		for j in 63:
			for i in 63:
				var h := _down(space, x0 + 0.4 * i + 0.21, z0 + 0.4 * j + 0.17, 1, excl); n += 1
				if h.is_empty(): hole += 1
				elif not (fl.is_ancestor_of(h.collider) or fl._hard.is_ancestor_of(h.collider)): old += 1
		for side in [[Vector2(x0, z0), Vector2(1, 0), Vector2(0, -1)], [Vector2(x0, z0 + 25.2), Vector2(1, 0), Vector2(0, 1)], [Vector2(x0, z0), Vector2(0, 1), Vector2(-1, 0)], [Vector2(x0 + 25.2, z0), Vector2(0, 1), Vector2(1, 0)]]:
			for i in range(1, 63):
				var c: Vector2 = side[0] + side[1] * 0.4 * i
				var a := _down(space, c.x - side[2].x * 0.001, c.y - side[2].y * 0.001, 1, excl); var b := _down(space, c.x + side[2].x * 0.001, c.y + side[2].y * 0.001, 1, excl)
				if a.is_empty() or b.is_empty() or fl.is_ancestor_of(b.collider) or fl._hard.is_ancestor_of(a.collider) or fl._hard.is_ancestor_of(b.collider): continue   # sand against the neighbour's sand: a loose stone lying across the line is no step
				step = maxf(step, absf(a.position.y - b.position.y)); edge += 1
	check("LF1 the pack is the floor", fl.stats.replaced == st.replaces.size() and hole == 0 and old == 0, "%d rays, %d holes, %d on level tiles" % [n, hole, old])
	if edge == 0 and st.replaces.size() == 16:      # the pack is the whole level (4 x 4 tiles): no level tile is left beside it, so its rim is held to the level's own ground by the builder's measure
		check("LF2 no step at its edge", float(st.checks.edge_step_max_m) <= 0.001, "%.5f m against the level's own rim (measured by the builder)" % st.checks.edge_step_max_m)
	else: check("LF2 no step at its edge", edge > 0 and step <= 0.001, "%.4f m over %d points" % [step, edge])
	var dy := 0.0; var skirts := 0; var on_sand := []; var nh := 0
	for e in d.items:
		if e.kind == "rock": dy = maxf(dy, absf(e.node.global_position.y - float(ys[[e.p, e.item.at]])))
		if e.kind == "skirt" or String(st.drop_role) in String(e.item.get("role", "")): skirts += 1
		if String(e.item.get("seat", "")) == "hard":
			nh += 1
			var ex := []
			for x in d.items:
				if x.kind != "rock": ex.append(x.node.get_node("Body").get_rid())
			var h := _down(space, e.node.global_position.x, e.node.global_position.z, 1, ex)
			if h.is_empty() or fl.is_ancestor_of(h.collider): on_sand.append([e.p, e.item.at])
			elif absf(e.node.global_position.y - float(e.item.at[2]) - h.position.y) > 0.01: on_sand.append([e.p, "off by", e.node.global_position.y - float(e.item.at[2]) - h.position.y])
	var dc := 0.0
	for c in cams: for k in 2: dc = maxf(dc, absf(float(cams[c][k]) - float(d._cam_ground[c][k])))
	check("LF3 rocks and cameras stay put", dy <= 0.001 and dc <= 0.001, "rocks %.4f m, cameras %.4f m" % [dy, dc])
	check("LF4 no skirts or stand-in knolls", skirts == 0, str(skirts))
	check("LF5 colonies on hard ground", on_sand.is_empty(), "%d of %d %s" % [nh - on_sand.size(), nh, str(on_sand)])
	var fl_m := {}
	for h in st.hard: fl_m[h] = float(st.checks[String(h).get_basename() + "_float_max_m"])
	check("LF6 nothing hangs over its bed", fl_m.values().max() <= 0.01, "%s m (measured by the builder)" % str(fl_m))
	check("LF7 triangles as stamped", int(fl.stats.tris) == int(st.sand_tris) + st.hard.reduce(func(n, h): return n + int(st[String(h).get_basename() + "_tris"]), 0), "%d drawn, %d more than the tiles it replaces" % [fl.stats.tris, st.added_tris])
	var wz := float(d.manifest.water_z); var tops := []
	for e in d.items:
		if e.kind != "rock": continue
		var top := -INF
		for mi in e.node.find_children("*", "MeshInstance3D", true, false): top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y - lag.global_position.y)
		tops.append([snappedf(top - wz, 0.001), e.p, e.item.at])
	var wet := func(up: float) -> Array: return tops.filter(func(r): return r[0] + up > -0.10 and r[0] + up < 1.5)
	check("LF8 no rock at the water surface", tops.size() > 0 and wet.call(0.0).is_empty(), "%d rocks, over the water [m, rock, place] %s" % [tops.size(), str(wet.call(0.0))])
	check("LF8 planted fault: the rocks raised 10 cm are caught", not wet.call(0.10).is_empty(), "%d" % wet.call(0.10).size())
	var lying: Array = st.checks.get("rock_in_surface_m2", [INF, INF])
	check("LF9 sand has settled over the rocks' flat toes", float(lying[1]) <= 0.3, "%s m2 of rock in the sand's surface, %s before it settled (measured by the builder)" % [lying[1], lying[0]])
	print("RESULT %s" % ("PASS" if fails == 0 else "FAIL %d" % fails)); quit(1 if fails else 0)
