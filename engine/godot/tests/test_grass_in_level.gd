## The lagoon as the game loads it: no blade of its seagrass stands in or hangs through anything solid there (seagrass thread, 22 Dec 2026;
## Gary: "Make sure the grass never clips"). test_grass_clip.gd proves the rule on a bed of its own; this proves that in the level the grass has
## been told of everything: found 22 Dec by the made-vs-drawn check, the grown reef (ReefCell) puts its colliders in over the first frames, and the
## first beds had by then been fitted to the rocks alone, so their blades went through the colonies beside them.
## L1 every bed is seated and every reef cell has its colliders in; L2 no blade passes through anything solid, at rest and half way and all the way
## round in the lagoon's swell; L3 the same for the big meadows between the outer islands, which stand and are fitted too. Planted fault "-- early": the grass does not wait for the reef; L2 must fail. "-- post":
## a post is put in the thick of an outer meadow after it has grown; L3 must fail.
## L4 each thing that carries a shader value of its own (an "instance uniform": a grass square's place in the leaves' memory, a reef colony's detail
## window) has a place in the engine's buffer for them, 16 slots each. Found 22 Dec: grass and reef together asked for 4,415 places of 4,096, and
## what came last read its value from nowhere. "-- small": the engine's own buffer size; L4 must fail.
## Run: godot --headless --path . --script res://tests/test_grass_in_level.gd [-- early | post | small]
extends SceneTree
const TL := preload("res://adapters/godot/test_level/test_level.gd")
var ok := true
func _initialize() -> void: _run.call_deferred()
func _say(good: bool, name_: String, what: String) -> void: ok = ok and good; print("PASS " if good else "FAIL ", name_, " ", what)

func _run() -> void:
	var early := "early" in OS.get_cmdline_user_args(); var post := "post" in OS.get_cmdline_user_args()
	if early and "wait_solid" in GrassField: GrassField.wait_solid = false
	var lvl = TL.new(); root.add_child(lvl)
	var t0 := Time.get_ticks_msec(); var full := -1; var sat := -1
	for f in 3000:
		await process_frame
		if lvl.grass != null and lvl.grass.beds != null: lvl.grass.beds.keep = true; lvl.grass.beds.tick_us = 200000      # (no one swims here: fitted in seconds, not minutes)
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
	var b = g.beds; var past := 0
	while b != null and not b._joined and past < 6000: await physics_frame; past += 1
	if post and b != null:
		var thick: Dictionary = b.squares[0]
		for s in b.squares: if s.n > thick.n: thick = s
		var sb := StaticBody3D.new(); sb.name = "Post"; var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.15; cy.height = 2.0; cs.shape = cy; sb.add_child(cs); sb.position = thick.mid + Vector3(0, thick.lo + 1.0, 0); root.add_child(sb)
		await physics_frame; await physics_frame
	var through := {}; var asked := 0; var stand := 0
	if b != null: for s in b.squares:
		if not s.has("leaves"): continue
		stand += s.leaves.size() / 20
		if not room.solid_near(s.mid + Vector3(0, s.lo, 0), 3.2): continue
		for i in s.leaves.size() / 20:
			var o: PackedFloat32Array = s.leaves; var j: int = i * 20; var L := o[j + 5]; var p := Vector3(o[j + 3], o[j + 7], o[j + 11])
			if L == 0.0 or not room.solid_near(p, L): continue
			asked += 1; var tip := Vector2(o[j + 14], o[j + 15]) + g.comb.normalized() * g.drift * GrassField.leaf_give(L)
			for w in GrassField.LeafRoom.ways(tip).slice(0, GrassField.LeafRoom.SWAY):
				var h := room._hit(p, Vector2(o[j + 12], o[j + 13]), w, Vector2(o[j + 1], o[j + 9]), Vector2(o[j + 4], o[j + 8]), L)
				if h.has("collider"): var q := String(h.collider.name) if h.collider is Node3D else "?"; through[q] = int(through.get(q, 0)) + 1; break
	var more := 0; for k in through: more += through[k]
	_say(b != null and b._joined and (more == 0) != post and asked > 1000, "L3 no leaf of the outer meadows through anything solid", "%s: %d of the %d near something, in %s; %d stand, all fitted after %d ticks more; %s" % [" (fault post: caught)" if post and more > 0 else "", more, asked, through, stand, past, b.stats if b != null else "no outer meadows"])
	var small := "small" in OS.get_cmdline_user_args(); var places: int = (65536 if small else int(ProjectSettings.get_setting("rendering/limits/global_shader_variables/buffer_size", 65536))) / 16; var by := _own_values(lvl); var all := 0
	for k in by: all += by[k]
	_say((all < 0.8 * places) != small, "L4 every piece with a shader value of its own has a place for it", "%s: %d of %d, %s" % [" (fault small: caught)" if small and all > 0.8 * places else "", all, places, by])
	quit(0 if ok else 1)

## how many pieces take a place in that buffer, by shader (the headless renderer keeps no such buffer, so they are counted here)
func _own_values(lvl) -> Dictionary:
	var by := {}; var st: Array[Node] = [root]
	while not st.is_empty():
		var n: Node = st.pop_back(); st.append_array(n.get_children(true))
		if not n is GeometryInstance3D: continue
		var mats: Array = [n.material_override, n.material_overlay]
		if n.material_override == null and n is MeshInstance3D and n.mesh != null: for s in n.mesh.get_surface_count(): mats.append(n.get_active_material(s))
		if n.material_override == null and n is MultiMeshInstance3D and n.multimesh != null and n.multimesh.mesh != null: for s in n.multimesh.mesh.get_surface_count(): mats.append(n.multimesh.mesh.surface_get_material(s))
		for m in mats:
			if m is ShaderMaterial and m.shader != null and _has_own(m.shader.code): var k: String = m.shader.resource_path.get_file(); by[k] = int(by.get(k, 0)) + 1; break
	for c in lvl.reef_cells: by.reef = int(by.get("reef", 0)) + (c._rids + c._sh_rids).filter(func(q): return q is RID and q.is_valid()).size()      # these are drawn without nodes
	return by

var _known := {}
func _has_own(code: String) -> bool:
	if _known.has(code): return _known[code]
	var yes := false
	for line in code.split("\n"):
		var l := line.strip_edges()
		if l.begins_with("instance uniform") or (l.begins_with("#include") and _has_own(FileAccess.get_file_as_string(l.get_slice("\"", 1)))): yes = true; break
	_known[code] = yes; return yes
