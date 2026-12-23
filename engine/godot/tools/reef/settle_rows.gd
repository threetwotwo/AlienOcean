## settle_rows.gd 0.1.0 (reef life, 23 Dec 2026): a grown reef follows a small change of its ground without being grown again.
## Rocks that moved straight up or down carry the colonies standing on them; then the new sand is asked what it covers:
##   up to KEEP of sand round a foot stays (living coral stands with sand drifted round it); deeper, the colony rises with the sand where its
##   whole foot still lies on something (the checks of tests/test_lagoon_reef.gd: gap, foot_gap, buried); else it goes.
## Rows keep their slot (the slot picks the mesh): what goes becomes r = 0. Rebuild the cells after it (tools/reef/build_cells.py, new skin).
## For rocks that turned, changed shape or moved sideways use ride.py or grow again.
## Run: godot --headless --path . --script res://tools/reef/settle_rows.gd -- --grow <rows.json> --out <rows.json> --old <manifest before> \
##        [--new res://world_dress/lagoon_v8.json] [--lib res://assets/world/reef/lib_garden8] [--moved "81,42"]   (item numbers; same in both manifests)
extends SceneTree

const KEEP := 0.028
const LIFT_MAX := 0.13
const DRAW := 2.34           # drawn width of a colony of r = 1
const PIECES := "res://assets/world/lagoon_keyframe"
var args := {"grow": "", "out": "", "old": "", "new": "res://world_dress/lagoon_v8.json", "lib": "res://assets/world/reef/lib_garden8", "moved": ""}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

## The moved rocks as drawn, each on its own physics layer from 24 up; returns their seated heights.
func _rocks(g: ReefGameGround, moved: Array) -> Array:
	var out := []
	for q in moved.size():
		for e in g.dress.items:
			if e.item != g.dress.manifest["items"][moved[q]]: continue
			var f := PackedVector3Array()
			for mi in (e.node as Node3D).find_children("*", "MeshInstance3D", true, false): f.append_array(mi.global_transform * mi.mesh.get_faces())
			var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(f); var c := CollisionShape3D.new(); c.shape = sh
			var b := StaticBody3D.new(); b.collision_layer = 1 << (24 + q); b.collision_mask = 0; b.add_child(c); g.lagoon.add_child(b); out.append((e.node as Node3D).global_position.y)
	return out

func _run() -> void:
	var grow: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(args.grow))); var sy := float(grow.surface_y)
	var feet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(args.lib).path_join("library.json"))).feet
	var moved := Array(String(args.moved).split(",", false)).map(func(s): return int(s)); var rows := []
	for c in grow.cells: rows.append_array(grow.cells[c].filter(func(r): return float(r[7]) > 0.0))
	var on := []; var y0 := []; var y1 := []
	if not moved.is_empty():
		var o := await ReefGameGround.build(self, String(args.old), PIECES)
		if o == null: quit(1); return
		y0 = _rocks(o, moved); await physics_frame; await physics_frame
		for r in rows:
			var p := Vector3(r[1], r[3] + sy, -r[2]); var n := Vector3(r[4], r[6], -r[5]).normalized(); var w := -1
			for q in moved.size():
				if w < 0 and not root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + n * 0.06, p - n * 0.06, 1 << (24 + q))).is_empty(): w = q
			on.append(w)
		o.lagoon.free(); await physics_frame; await physics_frame
	var g := await ReefGameGround.build(self, String(args.new), PIECES)
	if g == null: quit(1); return
	if not moved.is_empty(): y1 = _rocks(g, moved)
	await g.solid(self); var sp := root.get_world_3d().direct_space_state; var rode := 0; var up := 0; var gone := {}
	for i in rows.size():
		var r: Array = rows[i]; var n := Vector3(r[4], r[6], -r[5]).normalized(); var rad := float(r[7])
		if not on.is_empty() and on[i] >= 0: r[3] = snappedf(r[3] + y1[on[i]] - y0[on[i]], 0.0001); rode += 1
		var p := Vector3(r[1], r[3] + sy, -r[2]); var sand := g.buried(sp, p + n * 0.01); var ok := g.gap(sp, p, n, rad * DRAW / 2) <= 0.03
		if sand > KEEP:
			ok = false; var F: Array = feet.get(r[0], [0.2, 0.07])
			for k in [1.0, 0.8, 0.6]:
				var q: Vector3 = p + Vector3.UP * sand * k
				if ok or sand * (1.0 - k) > KEEP or sand * k > LIFT_MAX: continue
				if g.gap(sp, q, n, rad * DRAW / 2) <= 0.02 and g.foot_gap(sp, q, n, F[0] * rad * DRAW) <= F[1] * rad * DRAW and g.buried(sp, q + n * 0.01) <= KEEP: ok = true; r[3] = snappedf(r[3] + sand * k, 0.0001); up += 1
		if not ok: r[7] = 0; gone[r[0]] = int(gone.get(r[0], 0)) + 1
	print("SETTLE %d colonies: %d rode a rock, %d rose with the sand, gone %d %s" % [rows.size(), rode, up, gone.values().reduce(func(a, b): return a + b, 0), str(gone)])
	FileAccess.open(String(args.out), FileAccess.WRITE).store_string(JSON.stringify(grow)); quit()
