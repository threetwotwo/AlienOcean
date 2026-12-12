## Rock pieces test (level design R4, World Maker S3): the Wall's rock loads from the stamped world, in budget, with collision,
## and the swimmer meets rock (not the recessed ground) on the face.
##   RP1 loads: pieces built, lod 0 <= 275k tris (Wall 215k incl. the 7 m skirt + places 60k, R18 12 Dec), lod 1 <= 66k (50k + 16k), load time printed
##   RP2 collision: 20 rays from the blue (25 m east of the face, depths -12..-50) westward all hit the rock bodies
##   RP3 no ground in front of rock: none of those rays hits the terrain collider first
## Run: godot --headless --path . --script res://tests/test_rock_pieces.gd
extends SceneTree

func _init() -> void:
	var w := WorldHeight.new(); w.keep_under = Rect2()
	if not w.load_dir("res://assets/world/island"): print("RESULT FAIL no world"); quit(1); return
	var painter := TerrainPaint.new(); painter.surface_y = w.surface_y; painter.world = w
	var root := Node3D.new(); get_root().add_child.call_deferred(root)
	await process_frame
	var t := Time.get_ticks_msec()
	var rp := RockPieces.new(); root.add_child(rp)
	var ok := rp.build(w, painter, StandardMaterial3D.new())
	var ms := Time.get_ticks_msec() - t
	var p1: bool = ok and rp.tris[0] > 0 and rp.tris[0] <= 275000 and rp.tris[1] <= 66000
	print("RP1 rock loads: %s (lod0 %d, lod1 %d tris, %d ms)" % [p1, rp.tris[0], rp.tris[1], ms])
	# a ground collider strip under the Wall, as the live tier makes it (HeightMapShape3D from the same record at 2 m)
	var gb := StaticBody3D.new(); gb.name = "Ground"; root.add_child(gb)
	var hm := HeightMapShape3D.new(); var n := 65; hm.map_width = n; hm.map_depth = n
	var hd := PackedFloat32Array(); hd.resize(n * n)
	var c0 := Vector2(245.0 + w.origin.x, -20.0 + w.origin.y)   # island (245, 20) in Godot x z
	for j in n:
		for i in n: hd[j * n + i] = w.y_at(c0.x + (i - 32) * 2.0, c0.y + (j - 32) * 2.0, 2.0)
	hm.map_data = hd
	var cs := CollisionShape3D.new(); cs.shape = hm; cs.scale = Vector3(2, 1, 2); cs.position = Vector3(c0.x, 0, c0.y); gb.add_child(cs)
	for k in 3: await physics_frame
	var space := root.get_world_3d().direct_space_state
	var hits := 0; var ground_first := 0; var miss := []
	for r in 20:
		var y := -40.0 + 6.0 * r   # island y north along the wall
		var z := -12.0 - 2.0 * r
		var a := Vector3(270.0 + w.origin.x, w.surface_y + z, -y + w.origin.y); var b := a + Vector3(-45.0, 0, 0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))
		if hit.is_empty(): miss.append([y, z]); continue
		if hit.collider == gb: ground_first += 1
		else: hits += 1
	print("RP2 rays from the blue hit rock: %s (%d of 20; missed %s)" % [hits + ground_first == 20, hits, str(miss)])
	print("RP3 no ground in front of rock: %s (%d rays hit ground first)" % [ground_first == 0, ground_first])
	var pass_all: bool = p1 and hits == 20 and ground_first == 0
	print("RESULT " + ("PASS" if pass_all else "FAIL"))
	quit(0 if pass_all else 1)
