## Meadow beds check (thread "Rebuild the seagrass", 22 Dec 2026): the big outer beds (adapters/godot/meadow_beds.gd) on a small sand floor with a
## slope, a rock and a coral post, out of a file made here with the grower's own packing.
## B1 every leaf comes out of its 16 bytes as it went in, turned with the layout, 2 cm in the sand wherever that lies; B2 none stands on rock or passes through one, however
## the water and a swimmer turn it; B3 a square never leaves out a leaf the shader keeps, at any distance, and draws few more; B4 beds grown for another layout
## stay away; B5 what swims over a bed is felt there, what swims elsewhere is not; B6 the garden picture's plants stand in a level that has no meadow tile.
## B10 GrassField.grass_top, which her hands ask: the bed's top and closeness as the leaves themselves give them, on flat sand and up the slope; nothing beside the bed; cheap.
## Planted faults: "-- blind" (leaves are laid down without asking for room) must fail B2; "-- late" (counts one step too far down) must fail B3;
## "-- behind" (the first round waits behind the engine's shader building, as before 24 Dec) must fail B9: the beds stand up while such jobs run.
## Run: godot --headless --path . --script res://tests/test_meadow_beds.gd [-- blind | late | behind]
extends SceneTree
const Beds := preload("res://adapters/godot/meadow_beds.gd")
const FILE := "user://test_beds.bin"
var ok := true

func _initialize() -> void: _run.call_deferred()

func _say(p: bool, what: String, fault := false) -> void:
	print("PASS" if p != fault else "FAIL", " ", what, " (fault: caught)" if fault and not p else ""); ok = ok and p != fault

func _box(n: String, c: Vector3, size: Vector3, tilt := 0.0) -> void:
	var b := StaticBody3D.new(); b.name = "Collision"; var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh; b.add_child(cs)
	var h := Node3D.new(); h.name = n; h.position = c; h.rotation.z = tilt; h.add_child(b); root.add_child(h)

func _pack(rows: Array, layout: String) -> void:
	## rows: [x, z, phase, foot x, z, tip along, across, length, width, age, tone, canopy, gx, gz]; the same bytes as grow_meadow.py pack()
	var sq := {}
	for r in rows: sq.get_or_add(Vector2i(floori(r[0] / 2.0), floori(r[1] / 2.0)), []).append(r)
	var o := PackedByteArray(); var list := []; var n := 0
	for k: Vector2i in sq:
		var L: Array = sq[k]; L.sort_custom(func(a, b): return GrassField.rank(roundf(a[2] / TAU * 65536.0) / 65536.0 * TAU) < GrassField.rank(roundf(b[2] / TAU * 65536.0) / 65536.0 * TAU)); list.append([k.x, k.y, n, L.size()]); n += L.size()
		for r in L:
			var i := o.size(); o.resize(i + 16); o.encode_u16(i, roundi((r[0] / 2.0 - k.x) * 65535)); o.encode_u16(i + 2, roundi((r[1] / 2.0 - k.y) * 65535)); o.encode_u16(i + 4, roundi(r[2] / TAU * 65536.0) % 65536)
			for q in [[6, r[3], 0.85], [7, r[4], 0.85], [8, r[5], 2.65], [9, r[6], 2.65], [14, r[12], 1.2], [15, r[13], 1.2]]: o.encode_s8(i + q[0], roundi(q[1] / q[2] * 127))
			o[i + 10] = roundi(r[7] / 1.6 * 255); o[i + 11] = roundi(r[8] / 0.04 * 255); o[i + 12] = roundi(r[9] * 7) | (roundi((r[10] + 2.0) / 4.0 * 31) << 3); o[i + 13] = roundi(r[11] / 1.6 * 255)
	var h := JSON.stringify({"version": "test", "layout": layout, "square": 2.0, "leaves": n, "squares": list}).to_utf8_buffer(); while h.size() % 16: h.append(32)
	var f := FileAccess.open(FILE, FileAccess.WRITE); f.store_buffer("MEADOW1".to_ascii_buffer() + PackedByteArray([0])); f.store_32(h.size()); f.store_32(0); f.store_buffer(h); f.store_buffer(o)

func _run() -> void:
	var args := OS.get_cmdline_user_args(); var rng := RandomNumberGenerator.new(); rng.seed = 5
	_box("LG_floor_flat", Vector3(-5, -0.5, 0), Vector3(10, 1, 20)); var tilt := 0.12; _box("LG_floor_slope", Vector3(5.0 * cos(tilt) + 0.5 * sin(tilt), 5.0 * sin(tilt) - 0.5 * cos(tilt), 0), Vector3(10, 1, 20), tilt)      # sand that climbs from x = 0
	_box("SB_Bommie_9", Vector3(-4, 0.6, 1), Vector3(1.6, 1.4, 1.6)); _box("kf_staghorn_9", Vector3(-2, 0.5, -3), Vector3(0.1, 1.2, 0.1))
	var xf := Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.6, 0.0, -0.4)); var rows := []
	for i in 6000: rows.append([rng.randf_range(-7, 7), rng.randf_range(-7, 7), rng.randf() * TAU, rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(0.6, 2.0), rng.randf_range(-0.6, 0.6), rng.randf_range(0.2, 1.5), 0.028, rng.randi_range(0, 7) / 7.0, rng.randf_range(-2, 2), rng.randf(), 0.1, -0.2])
	_pack(rows, "9.9")
	var g := GrassField.new(); g.style = GrassField.STYLES["ribbon"]; g.comb = Vector2(0.6, 0.8); g.drift = 0.05; g.set_process(false); root.add_child(g); var none := Node3D.new(); root.add_child(none); g.adopt(none)
	var b = Beds.new(); b.keep = true; var other: bool = b.open(g, xf, "9.8", FILE); _say(not other and b.squares.is_empty(), "B4 beds of another layout stay away")
	b.open(g, xf, "9.9", FILE); b.blind = "blind" in args; root.add_child(b); var n := 0
	while not b.done() and n < 4000: await physics_frame; n += 1
	# B1: match by place
	var at := {}; var got := 0; var off := 0; var worst := 0.0
	for s in b.squares: for i in s.leaves.size() / 20: at[Vector2i(roundi(s.leaves[i * 20 + 3] * 500.0), roundi(s.leaves[i * 20 + 11] * 500.0))] = [s, i * 20]
	for r in rows:
		var p := xf * Vector3(r[0], 0.0, r[1]); var hit = null
		for dx in [0, -1, 1]: for dz in [0, -1, 1]: if hit == null: hit = at.get(Vector2i(roundi(p.x * 500.0) + dx, roundi(p.z * 500.0) + dz))
		if hit == null: continue
		var o: PackedFloat32Array = hit[0].leaves; var j: int = hit[1]; var y := maxf(p.x, 0.0) * tan(tilt) - 0.02; var c := g.comb.normalized(); var tip := c * float(r[5]) + Vector2(-c.y, c.x) * float(r[6]); var f := xf.basis * Vector3(r[3], 0, r[4]); got += 1
		if o[j + 5] == 0.0: continue
		var e := maxf(maxf(absf(o[j + 7] - y), absf(o[j + 14] - tip.x) * 0.5), maxf(absf(o[j + 12] - f.x), absf(o[j + 13] - f.z))); if absf(p.x) > 0.3: worst = maxf(worst, e)
		if e > 0.03 and absf(p.x) > 0.3: off += 1
	_say(b.done() and off == 0 and got > 5000, "B1 leaves as they were grown, on their sand: %d of %d stand, furthest off %.3f, after %d ticks, %s" % [got, rows.size(), worst, n, b.stats])
	# B2: every way each leaf may lie, against the level itself
	var room = GrassField.LeafRoom.new(root.get_world_3d().direct_space_state, 1); var bad := 0; var near := 0; var walled := 0
	for s in b.squares: for i in s.leaves.size() / 20:
		var o: PackedFloat32Array = s.leaves; var j: int = i * 20; var L := o[j + 5]; var p := Vector3(o[j + 3], o[j + 7], o[j + 11]); if L == 0.0 or not room.solid_near(p, L): continue
		near += 1; var wall := Vector2(o[j + 1], o[j + 9]); if wall != Vector2.ZERO: walled += 1
		for w in GrassField.LeafRoom.ways(Vector2(o[j + 14], o[j + 15]) + g.comb.normalized() * g.drift * GrassField.leaf_give(L)):
			if not room._hit(p, Vector2(o[j + 12], o[j + 13]), w, wall, Vector2(o[j + 4], o[j + 8]), L).is_empty(): bad += 1; break
	_say(bad == 0 and near > 200 and walled > 50 or (b.blind and bad == 0), "B2 through a rock or a coral: %d of %d near one, %d lean on their wall" % [bad, near, walled], b.blind)
	# B3: what the shader keeps is always among the first n of its square, or of the patch that is drawn in its squares' place, and never in both
	while not b._joined and n < 4600: await physics_frame; n += 1
	var short := 0; var twice := 0; var drawn := 0; var kept := 0; var calls := []
	for d: float in [0.0, 3.0, 5.5, 8.0, 14.0, 23.0, 41.0, 90.0, -14.0]:      # the last through a lens that looks four times closer
		var lens := 4.0 if d < 0.0 else 1.0; var eye := xf * Vector3(7.0 + absf(d), 0.8, 1.3); for k in 4: b.frame(eye, lens)
		if "late" in args:
			for s in b.squares: if s.has("mm"): s.mm.visible_instance_count = s.cut[mini(s.level + 1, Beds.CUTS)]
			for p in b.patches: p.mm.visible_instance_count = p.cut[mini(Beds._level(b._away(xf.affine_inverse() * eye, p.at, p.size, p.hi, lens)) + 1, Beds.CUTS)]
		var there := {}; var many := 0
		for x: Array in b.squares.map(func(s): return [s, s.get("mmi"), s.get("mm")]) + b.patches.map(func(p): return [p, p.get("mmi"), p.get("mm")]):
			if x[1] == null or not x[1].visible: continue
			many += 1; drawn += x[2].visible_instance_count
			for i in x[2].visible_instance_count: var k := Vector2(x[0].leaves[i * 20 + 3], x[0].leaves[i * 20 + 11]); there[k] = there.get(k, 0) + 1
		calls.append(many)
		for s in b.squares:
			if not s.has("mm"): continue
			for i in s.leaves.size() / 20:
				var o: PackedFloat32Array = s.leaves; var j: int = i * 20; var far := eye.distance_to(Vector3(o[j + 3], o[j + 7], o[j + 11]))
				var times: int = there.get(Vector2(o[j + 3], o[j + 11]), 0); if times > 1: twice += 1
				if GrassField.rank(o[j + 16]) < Beds.SLIM * clampf(pow(Beds.NEAR * lens / maxf(far, 0.01), 2.0), Beds.LEAST, 1.0): kept += 1; if times == 0: short += 1
	_say(short == 0 and twice == 0 and drawn < 2.2 * kept, "B3 left out although the shader keeps it: %d of %d, drawn twice: %d; drawn %.2f of what is seen" % [short, kept, twice, float(drawn) / kept], "late" in args)
	_say(calls[6] == b.patches.size() and calls[7] == b.patches.size() and calls[0] > 30, "B8 pieces drawn from 0, 3, 5.5, 8, 14, 23, 41, 90 m: %s; %d squares, %d patches" % [calls.slice(0, 8), b.squares.size(), b.patches.size()])
	_say(b.over(xf * Vector3(2, 1, 2)) and not b.over(xf * Vector3(30, 1, 2)) and b.reach.has_point(xf * Vector3(2, 1, 2)), "B5 a swimmer over the bed is felt, one elsewhere is not")
	# B7: a square something swims through has a place in the leaves' memory while it does, holding its own leaves, and gives it back
	var ch := GrassField.LeafChain.new(); g.chain = ch; var mv := GrassField.LeafMovers.new(); var way := AABB(Vector3(-50, -9, -50), Vector3(100, 18, 100)); var sp := {"p": xf * Vector3(3.0, 0.4, 3.0)}; mv.parts_fn["girl"] = func(): return [[sp.p, sp.p, 0.1]]
	mv.tick(); mv.frame(0.02, 1.0, sp.p, [way], way); b.touch(mv, 0.0); var held: int = b._held.size(); var own := true
	for s in b._held: var r: PackedFloat32Array = s.rows.decompress(int(s.n) * 80, FileAccess.COMPRESSION_ZSTD).to_float32_array(); own = own and r == s.leaves and int(r[(int(s.n) - 1) * 20 + 6]) == int(s.n) - 1
	sp.p += Vector3(40, 0, 0); mv.tick(); mv.frame(0.02, 1.0, sp.p, [way], way); b.touch(mv, 1.0); var still: int = b._held.size(); b.touch(mv, Beds.STAY + 0.1); g.chain = null
	_say(held >= 1 and held <= 9 and own and still == held and b._held.is_empty() and ch.used == 0, "B7 squares in the leaves' memory while something swims there: %d, a second later %d, then %d" % [held, still, b._held.size()])
	var gp := GrassField.new(); gp.style = GrassField.STYLES["ribbon"]; gp.set_process(false); root.add_child(gp); gp.lie_with(LagoonCurrent.new()); gp.adopt(none); var there: bool = gp.open_beds(Transform3D.IDENTITY, "Garden, locked look", "res://world_dress/garden_plants.bin"); n = 0
	if there: gp.beds.tick_us = 0      # as on a machine so slow that a tick's time is always up: it takes more ticks, but it ends
	while there and not gp.beds.done() and n < 6000: await physics_frame; n += 1
	_say(there and gp.beds.done() and gp.beds.stats.grown > 1000 and absf(gp.comb.length() - 1.0) < 1e-3, "B6 the garden's plants, in a level without meadow tiles: %s" % [gp.beds.stats if there else "did not open"])
	var jobs := []; for i in 40: jobs.append(WorkerThreadPool.add_task(func(): OS.delay_msec(250)))      # low priority, as Godot's own shader jobs
	var q = Beds.new(); q.behind = "behind" in args; q.open(g, xf, "9.9", FILE); root.add_child(q); var t0 := Time.get_ticks_msec()
	while q._made < q.squares.size() and Time.get_ticks_msec() - t0 < 6000: await physics_frame
	var ms := Time.get_ticks_msec() - t0; for j in jobs: WorkerThreadPool.wait_for_task_completion(j)
	_say(ms < 1500, "B9 %d of %d squares stand after %d ms while shaders are built" % [q._made, q.squares.size(), ms], q.behind)
	g.beds = b; var off_y := 0.0; var off_n := 0.0; var asked := 0      # (leaves near an edge of the circle may fall on either side of it: their squares are a quarter of a metre)
	for i in 60:
		var c := Vector2(rng.randf_range(-5.5, 5.5), rng.randf_range(-5.5, 5.5)); var p := xf * Vector3(c.x, 0.7, c.y); if absf(p.x) < 1.0: continue
		var top: Dictionary = g.grass_top(p, 0.75); var y := 0.0; var m := 0
		for r in rows: if c.distance_to(Vector2(r[0], r[1])) < 0.75 and not Vector2(r[0], r[1]).is_zero_approx(): var w := xf * Vector3(r[0], 0, r[1]); if at.has(Vector2i(roundi(w.x * 500.0), roundi(w.z * 500.0))): y += maxf(w.x, 0.0) * tan(tilt) + minf(r[11], r[7]); m += 1
		if m < 20: continue
		asked += 1; off_y = maxf(off_y, absf(top.get("y", 99.0) - y / m)); off_n = maxf(off_n, absf(top.get("share", 0.0) * GrassField.TOP_FULL * PI * 0.5625 / m - 1.0))
	var t1 := Time.get_ticks_usec(); for i in 1000: g.grass_top(xf * Vector3(1.0, 0.7, 2.0), 0.4)
	var us := (Time.get_ticks_usec() - t1) / 1000.0
	_say(asked > 20 and off_y < 0.09 and off_n < 0.35 and g.grass_top(xf * Vector3(9.5, 0.5, 0), 0.5).is_empty() and us < 60.0, "B10 the tips a hand asks for: %d places, height off by %.3f m at most, closeness by %.0f %%, %.0f us a question" % [asked, off_y, 100.0 * off_n, us])
	if there:
		var close := []; for sq in gp.beds.squares: if sq.has("tops"): for i in range(1, sq.tops.size(), 2): if sq.tops[i] > 0.0: close.append(sq.tops[i] / (GrassField.TOP_M * GrassField.TOP_M))
		close.sort(); print("closeness of the garden's plants, leaves on a square metre: half of the squares ", close[close.size() / 2], ", nine in ten ", close[close.size() * 9 / 10])
	quit(0 if ok else 1)
