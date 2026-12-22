## Grass planting check (lagoon surfaces thread, 22 Dec 2026): a meadow grows only on sand that sees the light, in any level.
## A bed of shoots over a sand floor with a rock head, a coral, a rock roof 1.5 m up, a steep sand wall and a swimmer in it: P1 no shoot
## stands on or under anything but sand; P2 the open sand keeps every shoot, 2 cm in, the swimmer changes nothing; P3 the drawn
## instances are the shoots that were kept; P4 a level without colliders keeps its meadow.
## P5, P6 (the grown meadow, style "ribbon"): its leaves are planted by the same rule, and so is what shades the sand under them.
## Planted fault "-- anyground": every collider counts as sand (the rule before 22 Dec) and must fail P1.
## Run: godot --headless --path . --script res://tests/test_grass_planting.gd [-- anyground]
extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _box(n: String, c: Vector3, size: Vector3, layer := 1, tilt := 0.0) -> void:
	var b := StaticBody3D.new(); b.name = "Collision"; b.collision_layer = layer
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	var h := Node3D.new(); h.name = n; h.position = c; h.rotation.x = tilt; h.add_child(b); root.add_child(h)

func _field(at: Vector3, style := "nemo_tile") -> GrassField:
	var tile := MeshInstance3D.new(); tile.name = "bed_seagrass"; tile.mesh = BoxMesh.new(); tile.position = at
	var holder := Node3D.new(); root.add_child(holder); holder.add_child(tile)
	var g := GrassField.new(); g.style = GrassField.STYLES[style]
	var rows := []
	for i in 81:
		for j in 81: rows.append([-4.0 + 0.1 * i, 0.0, -4.0 + 0.1 * j] + ([0.2, 0.1, 0.8, 0.2, 0.7, 0.1, 1.6, 0.8, 0.04, 0.5, 0.5, 0.0, fposmod(0.7 * (i * 81 + j), TAU), 0.1, 0.05] if style == "ribbon" else [1.0, 0.0, 0.8, 0.9, 0.014, 0.2, 0.32, 0.14]))
	g._blade_table = {"bed_seagrass": rows}
	root.add_child(g); g.adopt(holder)
	return g

func _run() -> void:
	var fault := "anyground" in OS.get_cmdline_user_args()
	_box("LG_floor_m0", Vector3(0, -0.5, 0), Vector3(20, 1, 20))
	_box("SB_Bommie_9", Vector3(-2, 0.1, -2), Vector3(2, 0.8, 2))      # a rock head, top 0.5 m
	_box("kf_brain_9", Vector3(2, 0.1, -2), Vector3(1, 0.4, 1))        # a coral
	_box("v8_head_9", Vector3(-2, 1.6, 2), Vector3(2, 0.2, 2))         # a rock roof 1.5 m over open sand
	_box("LG_floor_wall", Vector3(2.5, 0.0, 2.5), Vector3(1.5, 0.2, 1.5), 1, 1.0)   # sand too steep to lie
	_box("swimmer", Vector3(0, 0.6, 0), Vector3(1, 0.3, 1), 2)
	if fault: root.get_node("SB_Bommie_9").set_meta("substrate", "soft"); root.get_node("kf_brain_9").set_meta("substrate", "soft"); root.get_node("v8_head_9").set_meta("substrate", "soft")
	var g := _field(Vector3.ZERO)
	for i in 4: await physics_frame
	var ok := true
	var rects := [Rect2(-3, -3, 2, 2), Rect2(1.5, -2.5, 1, 1), Rect2(-3, 1, 2, 2)]
	var on_rock := 0; var open_kept := 0; var off_seat := 0; var steep := 0
	for l in g.tiles[0].leaves:
		var o: Vector3 = (l[0] as Transform3D).origin; var q := Vector2(o.x, o.z)
		var inside := false
		for r: Rect2 in rects: if r.grow(-0.02).has_point(q): inside = true
		if inside: on_rock += 1
		elif Rect2(1.9, 2.2, 1.2, 0.25).has_point(q): steep += 1
		elif not Rect2(1.5, 1.5, 2, 2).has_point(q):
			open_kept += 1
			if absf(o.y + 0.02) > 0.001 and not _edge(q, rects): off_seat += 1
	var want := 0
	for i in 81:
		for j in 81:
			var q := Vector2(-4.0 + 0.1 * i, -4.0 + 0.1 * j); var blocked := Rect2(1.5, 1.5, 2, 2).has_point(q)
			for r: Rect2 in rects: if r.grow(0.02).has_point(q): blocked = true
			if not blocked: want += 1
	var p1 := on_rock == 0 and steep == 0
	print("PASS" if p1 != fault else "FAIL", " P1 no shoot on rock, on coral, under a roof or on a steep face", " (fault anyground: caught)" if fault and not p1 else "", ": ", on_rock, " + ", steep)
	var p2 := open_kept >= want and off_seat == 0
	print("PASS" if p2 or fault else "FAIL", " P2 open sand keeps its shoots: ", open_kept, " of ", want, ", off the sand ", off_seat)
	var drawn: int = g.tiles[0].sets[0].mmi.multimesh.instance_count
	var p3: bool = drawn == g.tiles[0].leaves.size() and drawn == g.stats.blades and g.stats.tris == drawn * 16
	print("PASS" if p3 else "FAIL", " P3 drawn = kept: ", drawn, " ", g.stats)
	var g2 := _field(Vector3(100, 0, 0))
	for i in 4: await physics_frame
	var p4: bool = g2.tiles[0].leaves.size() == 81 * 81
	print("PASS" if p4 else "FAIL", " P4 no colliders: meadow kept ", g2.tiles[0].leaves.size())
	var g3 := _field(Vector3.ZERO, "ribbon")   # the grown meadow is planted by the same rule
	for i in 4: await physics_frame
	var mine: int = g3.tiles[0].leaves.size(); var low := 0
	for l in g3.tiles[0].leaves: if absf((l[0] as Transform3D).origin.y + 0.02) > 0.001: low += 1
	var p5: bool = mine == g.tiles[0].leaves.size() and (low == off_low(g)) and g3.tiles[0].sets.size() == 6
	print("PASS" if p5 else "FAIL", " P5 ribbons stand where the blades would: ", mine, " of ", g.tiles[0].leaves.size(), ", sets ", g3.tiles[0].sets.size())
	var sh: MultiMeshInstance3D = g3.tiles[0].shade; var want_sh := GrassField._tier_idx(g3.tiles[0].leaves, float(g3.style.shade_share)).size()
	var p6: bool = (sh == null) if not MoverShade.ON else (sh != null and sh.multimesh.instance_count == want_sh and sh.layers == 1 << (MoverShade.SHADE_LAYER - 1) and sh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	print("PASS" if p6 else "FAIL", " P6 the ribbons' shade: drawn for the shade map's camera alone, from the leaves that stand: ", want_sh if sh != null else 0)
	ok = (p1 != fault) and (p2 or fault) and p3 and p4 and p5 and p6
	quit(0 if ok else 1)

static func off_low(g: GrassField) -> int:
	var n := 0
	for l in g.tiles[0].leaves: if absf((l[0] as Transform3D).origin.y + 0.02) > 0.001: n += 1
	return n

static func _edge(q: Vector2, rects: Array) -> bool:
	for r: Rect2 in rects: if r.grow(0.03).has_point(q): return true
	return false
