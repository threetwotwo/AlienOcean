## The lagoon as the game loads it: no blade of its seagrass stands in or hangs through anything solid there (seagrass thread, 22 Dec 2026;
## Gary: "Make sure the grass never clips"). test_grass_clip.gd proves the rule on a bed of its own; this proves that in the level the grass has
## been told of everything: found 22 Dec by the made-vs-drawn check, the grown reef (ReefCell) puts its colliders in over the first frames, and the
## first beds had by then been fitted to the rocks alone, so their blades went through the colonies beside them.
## L1 every bed is seated and every reef cell has its colliders in; L2 no blade passes through anything solid, at rest and half way and all the way
## round in the lagoon's swell. Planted fault "-- early": the grass does not wait for the reef; L2 must fail.
## Run: godot --headless --path . --script res://tests/test_grass_in_level.gd [-- early]
extends SceneTree
const TL := preload("res://adapters/godot/test_level/test_level.gd")
var ok := true
func _initialize() -> void: _run.call_deferred()
func _say(good: bool, name_: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", name_, " ", what)

func _run() -> void:
	var early := "early" in OS.get_cmdline_user_args()
	if early and "wait_solid" in GrassField: GrassField.wait_solid = false
	var lvl = TL.new(); root.add_child(lvl)
	var t0 := Time.get_ticks_msec(); var full := -1; var sat := -1
	for f in 3000:
		await process_frame
		if not lvl.ready_done: continue
		if full < 0 and lvl.reef_cells.all(func(c): return c._next >= c._chunk_order.size()): full = Engine.get_physics_frames()
		if sat < 0 and lvl.grass.tiles.all(func(t): return t.seated): sat = Engine.get_physics_frames()
		if full >= 0 and sat >= 0: break
	var g: GrassField = lvl.grass
	_say(full >= 0 and sat >= 0 and lvl.reef_cells.size() > 0, "L1 the beds are seated and the reef is solid", ": %d beds in tick %d, %d reef cells in tick %d, %.0f s, %s" % [g.tiles.size(), sat, lvl.reef_cells.size(), full, (Time.get_ticks_msec() - t0) / 1000.0, g.stats])
	await physics_frame; await physics_frame
	var room := GrassField.LeafRoom.new(g.get_world_3d().direct_space_state, g.seat_mask); var bad := {}; var n := 0; var who := {}
	for t in g.tiles:
		for l in t.leaves:
			n += 1; var b: Basis = l[0].basis; var L := b.y.y; var o: Vector3 = l[0].origin; var c := g.comb.normalized() * g.drift * GrassField.leaf_give(L)
			if not room.solid_near(o, L): continue
			var tip := Vector2(l[1].b, l[1].a) + c
			for w in GrassField.LeafRoom.ways(tip).slice(0, GrassField.LeafRoom.SWAY):
				var h := room._hit(o, Vector2(l[1].r, l[1].g), w, Vector2(b.y.x, b.y.z), Vector2(b.x.y, b.x.z), L)
				if h.has("collider"): bad[t.src.name] = int(bad.get(t.src.name, 0)) + 1; var q := String(h.collider.name) if h.collider is Node3D else "?"; who[q] = int(who.get(q, 0)) + 1; break
	var sum := 0; for k in bad: sum += bad[k]
	_say((sum == 0) != early, "L2 no blade through anything solid in the lagoon", "%s: %d of %d %s, in %s" % [" (fault early: caught)" if early and sum > 0 else "", sum, n, bad, who])
	quit(0 if ok else 1)
