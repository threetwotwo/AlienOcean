## Headless test: where the lagoon's own floor ends and the drawn seabed past it (adapters/godot/reef_terrain.gd) begins.
## Run: godot --headless --path . --script res://tests/test_reef_rim.gd   (no assets = SKIP)
## RR1 the far seabed is nowhere drawn over the lagoon's sand; RR2 past the rim it goes on at the sand's height: no ledge and no gap over 3 cm;
## RR3 its shadow copy stands nowhere above the ground that is drawn (it would lay a flat grey shadow in every hollow: 23 Dec, swimmer view 139).
extends SceneTree

const PIECES := "res://assets/world/lagoon_base"
const DRESS := "res://world_dress/lagoon_v8.json"
const DRESS_PIECES := "res://assets/world/lagoon_keyframe"
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["PASS" if ok else "FAIL", name, info]); if not ok: fails += 1

func _init() -> void: process_frame.connect(_run, CONNECT_ONE_SHOT)

## solid copy of a mesh on its own layer, hit from both sides
func _solid(mi: MeshInstance3D, layer: int) -> void:
	var sh := mi.mesh.create_trimesh_shape(); if sh == null: return
	sh.backface_collision = true
	var sb := StaticBody3D.new(); sb.collision_layer = layer; sb.collision_mask = 0; var cs := CollisionShape3D.new(); cs.shape = sh; sb.add_child(cs)
	root.add_child(sb); sb.global_transform = mi.global_transform

func _y(space: PhysicsDirectSpaceState3D, x: float, z: float, layer: int) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 6, z), Vector3(x, -9, z), layer); var h := space.intersect_ray(q)
	return h.position.y if not h.is_empty() else NAN

func _run() -> void:
	if not FileAccess.file_exists(LayeredFloor.DEFAULT_DIR.path_join("floor.json")) or not DirAccess.dir_exists_absolute(PIECES):
		print("SKIP  no floor pack or lagoon pieces (tools/fetch_assets.py)"); quit(0); return
	var g := GameRoot.new(); g.pieces_dir = PIECES
	var lag := Node3D.new(); root.add_child(lag); var tiles: Array[MeshInstance3D] = []
	for f in DirAccess.get_files_at(PIECES):
		if not f.begins_with("LG_floor") or not f.ends_with(".glb"): continue
		var sc := GlbLoader.load_scene(PIECES.path_join(f)); lag.add_child(sc)
		for mi in sc.find_children("*", "MeshInstance3D", true, false): tiles.append(mi)
	var wr := WorldRoot.new(); var reef := ReefTerrain.new(); lag.add_child(reef)
	if reef.has_method("join"): reef.join(tiles)
	reef.build(wr.bathymetry(), LagoonWaterField.SURFACE_Y)
	var d := DressCell.new(); d.setup(DRESS, DRESS_PIECES)
	var fl := LayeredFloor.lay(LayeredFloor.DEFAULT_DIR, lag, d, null)
	for mi in fl.find_children("*", "MeshInstance3D", true, false):
		if not fl._hard.is_ancestor_of(mi): _solid(mi, 1 << 20)
	for c in reef.get_children():
		if c is MeshInstance3D and c.get_aabb().position.length() < 400.0: _solid(c, (1 << 22) if String(c.name).ends_with("_shadow") else (1 << 21))
	await physics_frame; await physics_frame
	var space := root.get_world_3d().direct_space_state
	var over := 0; var worst := 0.0; var shade := 0; var shade_m := 0.0; var n := 0; var bare := 0; var at := Vector2.ZERO
	var x := -80.013
	while x <= 80.0:
		var z := -80.006   # off the diagonal: a ray exactly along a seam between two pieces hits neither
		while z <= 80.0:
			var s := _y(space, x, z, 1 << 20); var r := _y(space, x, z, 1 << 21); var c := _y(space, x, z, 1 << 22); n += 1
			if is_nan(s) and is_nan(r): bare += 1
			if not is_nan(s) and not is_nan(r) and r > s + 0.001: over += 1; worst = maxf(worst, r - s)
			var top := r if is_nan(s) else (s if is_nan(r) else maxf(s, r))
			if not is_nan(c) and c > top + 0.001:
				shade += 1
				if c - top > shade_m: shade_m = c - top; at = Vector2(x, z)
			z += 0.37
		x += 0.37
	check("RR1 the far seabed is not drawn over the lagoon's sand", over == 0 and bare == 0, "%d of %d places, up to %.3f m; %d places without any ground" % [over, n, worst, bare])
	var step := 0.0; var gaps := 0; var e := 0; var sat := Vector2.ZERO
	for side in 4:
		var t := -50.2
		while t <= 50.2:
			var o := Vector2(t, 50.4).rotated(side * PI * 0.5); var dir := Vector2(0, 1).rotated(side * PI * 0.5)
			var a := _y(space, o.x - dir.x * 0.01, o.y - dir.y * 0.01, 1 << 20); var b := _y(space, o.x + dir.x * 0.01, o.y + dir.y * 0.01, 1 << 21); e += 1
			if is_nan(a) or is_nan(b): gaps += 1
			elif absf(a - b) > step: step = absf(a - b); sat = o
			t += 0.21
	check("RR2 no ledge at the rim", gaps == 0 and step <= 0.03, "%.3f m at %s, %d of %d places with a gap" % [step, sat, gaps, e])
	check("RR3 its shadow copy is nowhere above the ground", shade == 0, "%d of %d places, up to %.3f m at %s" % [shade, n, shade_m, at])
	print("REEF RIM %d fails" % fails); g.free(); wr.free(); quit(1 if fails else 0)
