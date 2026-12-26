## Graze spots 0.1.0 (25 Dec 2026): where a grazing school can pick on given stones of the lagoon: up-facing, sunlit, drawn rock that no coral covers. Stones: found by the reef thread (project files plans/reef_life/graze_dec25). Writes world_dress/lagoon_v8_graze.json,
## read by blockout/blockout_graze.gd through TestLevel. Run again when rocks or corals move: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/blockout/graze_spots.gd
extends SceneTree
const OUT := "res://world_dress/lagoon_v8_graze.json"
const CELLS := "res://assets/world/reef/cells_lagoon_v8"
func _init() -> void: _run.call_deferred()
func _run() -> void:
	ReefCell.MATS = ["res://assets/world/reef/lib_garden9/reef.tres"]
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT)); var g := await ReefGameGround.build(self, "res://world_dress/lagoon_v8.json", "res://assets/world/lagoon_keyframe"); await g.solid(self)
	var space := root.get_world_3d().direct_space_state; var ax: Transform3D = g.dress.anchor_xform; var sun := (ax.basis * Vector3(-.155, .966, -.207)).normalized(); var corals := []
	for f in DirAccess.get_files_at(CELLS):
		if not f.ends_with(".scn"): continue
		var c = load(CELLS.path_join(f)).instantiate(); root.add_child(c)
		for i in c.seat.size(): corals.append([c.global_transform * c.seat[i], float(c.radius[i])])
	for q in rec.stones:
		var c := Vector3(q.c[0], q.c[1], q.c[2]); var r := float(q.r); var near := corals.filter(func(k): return k[0].distance_to(c) < r + k[1] + 0.3); q.spots = []; var got: Array = []
		var x := -r
		while x <= r:
			var z := -r
			while z <= r:
				var at := Vector3(c.x + x, 0, c.z + z); z += 0.07
				if Vector2(at.x - c.x, at.z - c.z).length() > r: continue
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(at.x, 3, at.z), Vector3(at.x, -12, at.z), ReefGameGround.DRAWN))
				if h.is_empty(): continue
				var n: Vector3 = h.normal; if n.y < 0.0: n = -n
				var p: Vector3 = h.position
				if n.y < 0.55 or p.y < c.y - 0.7 or g.buried(space, p) > -0.02 and g.buried(space, p) < 0.5 and g.buried(space, p) > 0.0: continue
				if near.any(func(k): return k[0].distance_to(p) < k[1] * 0.85 + 0.03): continue
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * .03, p + n * .03 + sun * 8.0, ReefGameGround.DRAWN)).is_empty(): continue
				got.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001), snappedf(n.x, 0.01), snappedf(n.y, 0.01), snappedf(n.z, 0.01)])
			x += 0.07
		seed(7); got.shuffle(); q.spots = got.slice(0, 130); print("stone ", q.c, " r ", r, ": ", got.size(), " places, corals near ", near.size())
	FileAccess.open(OUT, FileAccess.WRITE).store_string(JSON.stringify(rec)); quit()
