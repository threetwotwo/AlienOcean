## Reef life pass checks (Grow reef life across the atoll thread, 5 Dec 2026), on a built reef cell in the drawn live ground.
## godot --headless --path . --script res://tests/test_reef_cell.gd -- --cell 2,-2 [--cells res://assets/world/reef/cells]
## R1 seated: every colony's base touches the drawn live ground (the live cell's own height-map collider, TerrainCells/TerrainMesher):
##    the closest of its centre and a ring at 0.3 r, cast down its seat normal, is within 2 cm (floating = 0)
## R2 nothing drawn crosses: no two colonies' grown outlines cross, band by band (round 4; drawn discs 1.17 r for cells without outlines), except a
##    clonal stand of one kind by its fuse share (grow run.fuse)
## R6 budget: at 9 eye spots round and over the cell (crest, wall face, wall foot, drone), triangles the GPU is given for reef
##    (MultiMeshes whose node range holds the eye, all instances) <= 1.5M, and drawn (instances in their own size/distance range)
##    <= 400k; reef draw calls (visible MultiMeshes) <= 350. Round 3 (5 Dec): was 450k / 250k at the 2,500-triangle sketch top level; the close
##    levels (maker view 20k, tables' CLOSE_MIN) raise it to the independent critique's round 3 bound (worst view <= 1.5M with near tables at 20k).
## R7 streaming: threaded load + instantiate + add on the main thread <= 2 ms (S2), file <= 6 MB
## R8 collision: every hard colony r >= 0.2 has a hull on the cell's StaticBody3D, every soft one a sphere on its Area3D; a ray at the
##    biggest hard colony hits its hull
## Planted faults: build_cells.gd --fault seat_up (R1), grow_cells.js FAULT=no_standoff (R2), --fault no_pick here (R6), --fault narrow_cone here (R6 cone loss).
## Exit 0 = all pass.
extends SceneTree

var fails := 0
var args := {"fault": "", "cell": "2,-2", "cells": "res://assets/world/reef/cells", "world": "res://assets/world/island", "lib": "res://assets/world/reef/lib"}

func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["PASS" if ok else "FAIL", name, info]); if not ok: fails += 1

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var w := WorldHeight.new(); w.surface_y = LagoonWaterField.SURFACE_Y
	w.load_dir(args.world)
	var c := CellStreamer.coords(args.cell)
	var x0 := c.x * 64.0; var z0 := c.y * 64.0
	# the drawn live ground of the cell and its 8 neighbours, as colliders (the same arrays the streamer draws)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var m: Dictionary = TerrainMesher.build(w, x0 + dx * 64.0, z0 + dz * 64.0, 64.0, 2.0, 0.0, null)
			var faces := PackedVector3Array(); var v: PackedVector3Array = m.verts; var ix: PackedInt32Array = m.indices
			for i in ix: faces.append(v[i])
			var sh := ConcavePolygonShape3D.new(); sh.set_faces(faces); sh.backface_collision = true
			var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs); b.collision_layer = 2; root.add_child(b)
	# round 5: World Maker's rock pieces over the ground (the near level, lod 0, is what is drawn and what colonies seat on)
	if w.get("rock") is Dictionary and (w.get("rock") as Dictionary).has("file"):
		var rb := FileAccess.get_file_as_bytes(String(w.get("source_dir")).path_join(String(w.get("rock").file))); var o := 8; var rfaces := PackedVector3Array()
		var sky: bool = (load("res://tools/reef/reef_skin.gd") as Script).call("rock_has_sky", rb, String(w.get("rock").get("format", "")))
		for pc in rb.decode_u32(4):
			var lod := rb.decode_s32(o); var nv := int(rb.decode_u32(o + 12)); var nt := int(rb.decode_u32(o + 16)); o += 20
			var tail: int = nv + (4 - nv % 4) % 4 if sky else 0
			if lod != 0: o += nv * 24 + nt * 12 + tail; continue
			var vv := PackedVector3Array(); vv.resize(nv)
			for v in nv: vv[v] = Vector3(rb.decode_float(o + 12 * v) + w.origin.x, w.surface_y + rb.decode_float(o + 12 * v + 8), -rb.decode_float(o + 12 * v + 4) + w.origin.y)
			o += nv * 24
			for t in nt * 3: rfaces.append(vv[int(rb.decode_u32(o + 4 * t))])
			o += nt * 12 + tail
		var rsh := ConcavePolygonShape3D.new(); rsh.set_faces(rfaces); rsh.backface_collision = true
		var rbd := StaticBody3D.new(); var rcs := CollisionShape3D.new(); rcs.shape = rsh; rbd.add_child(rcs); rbd.collision_layer = 2; root.add_child(rbd)
		print("  rock pieces lod 0 as colliders: %d triangles" % (rfaces.size() / 3))
	var path := String(args.cells).path_join(String(args.cell).replace(",", "_") + ".scn")
	var bytes := FileAccess.get_file_as_bytes(path).size()
	var t0 := Time.get_ticks_usec()
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: OS.delay_msec(1)
	var ps := ResourceLoader.load_threaded_get(path) as PackedScene
	var t1 := Time.get_ticks_usec()
	var warm := ps.instantiate() as Node3D     # first reef cell of a session loads the reef material (game start preloads them)
	var tw := Time.get_ticks_usec(); root.add_child(warm); var tw2 := Time.get_ticks_usec(); warm.free()
	print("  first cell of a session: add %.2f ms" % ((tw2 - tw) / 1000.0))
	t1 = Time.get_ticks_usec()
	var cell := ps.instantiate() as Node3D     # the stream loader does this on a worker (stream_loader.gd 0.2.1)
	if args.fault == "no_pick": cell.set("pick_all", true)
	var t2 := Time.get_ticks_usec()
	root.add_child(cell)
	var t3 := Time.get_ticks_usec()
	check("R7 main thread add (enter tree + ready) <= 1 ms", (t3 - t2) / 1000.0 <= 1.0, "%.2f ms (load %.0f ms + instantiate %.1f ms on a worker)" % [(t3 - t2) / 1000.0, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0])
	check("R7 file <= 6 MB", bytes <= 6 * 1024 * 1024, "%.2f MB" % (bytes / 1048576.0))
	await physics_frame; await physics_frame
	var space := root.get_world_3d().direct_space_state
	# colonies, one each (an instance is in every tier it can show at): seat, normal (scaled basis y), radius
	var seats: PackedVector3Array = cell.get("seat"); var rads: PackedFloat32Array = cell.get("radius")
	var kix: PackedInt32Array = cell.get("kind"); var fzs: PackedFloat32Array = cell.get("fuse")
	var nrm := {}
	var mmis: Array = cell.draws()
	for mmi in mmis:
		var ids: PackedInt32Array = mmi.ids; var src: PackedFloat32Array = mmi.src
		for j in ids.size():
			if not nrm.has(ids[j]):
				var st := 20 if (mmi.mm as MultiMesh).use_colors else 16; var nx := src[j * st + st - 2]; var nz := src[j * st + st - 1]
				nrm[ids[j]] = Vector3(nx, sqrt(maxf(0.0, 1.0 - nx * nx - nz * nz)), nz)
	var cols := []
	var sn: PackedVector3Array = cell.get("seat_n")     # round 5: the true seat normal (the instance rows keep only x z, y taken as up)
	for i in seats.size(): cols.append([Transform3D(Basis.IDENTITY, seats[i]), rads[i], sn[i] if sn.size() == seats.size() else nrm[i]])
	# R1
	var floating := 0; var gaps := []
	for cl in cols:
		var xf: Transform3D = cl[0]; var r: float = cl[1]
		var n: Vector3 = cl[2]; var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t)
		var best := 1e9
		for q in 7:
			var o := xf.origin
			if q > 0: o += (t * cos(q * TAU / 6.0) + u * sin(q * TAU / 6.0)) * 0.3 * r
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + n * 0.5, o - n * 1.0, 2))
			if hit: best = minf(best, (o + n * 0.5).distance_to(hit.position) - 0.5)
		if best > 1e8: continue
		gaps.append(best)
		if best > 0.02:
			floating += 1
			if floating <= 5: print("  floating: seat %s r %.2f n %s gap %.3f" % [xf.origin, r, n, best])
	gaps.sort()
	check("R1 every colony seated (floating > 2 cm = 0)", floating == 0, "colonies %d floating %d gap p50 %.3f p99 %.3f max %.3f m" % [cols.size(), floating, gaps[gaps.size() / 2], gaps[int(gaps.size() * 0.99)], gaps[-1]])
	# R2: nothing drawn crosses: by the colonies' own outlines when the cell carries them (round 4), else by drawn discs (1.17 r)
	var olm: PackedInt32Array = cell.get("ol_mesh"); var olr: PackedFloat32Array = cell.get("ol_rs"); var ols: PackedFloat32Array = cell.get("ol_s"); var oln: PackedStringArray = cell.get("ol_names")
	var use_ol := olm.size() == cols.size()
	var libm := {}
	if use_ol: libm = JSON.parse_string(FileAccess.get_file_as_string(String(args.lib).path_join("library.json"))).meshes
	var PL := []
	for i in cols.size():
		if not use_ol: PL.append({}); continue
		var bs := Basis(Vector3(olr[i * 9], olr[i * 9 + 1], olr[i * 9 + 2]), Vector3(olr[i * 9 + 3], olr[i * 9 + 4], olr[i * 9 + 5]), Vector3(olr[i * 9 + 6], olr[i * 9 + 7], olr[i * 9 + 8]))
		var ng: Vector3 = cols[i][2]
		PL.append({"ent": libm[oln[olm[i]]], "s": ols[i], "rs": bs, "p": cols[i][0].origin, "n": Vector3(ng.x, -ng.z, ng.y).normalized(), "rad": cols[i][1]})
	var grid := {}
	for i in cols.size():
		var o: Vector3 = cols[i][0].origin
		var gk := Vector3i(floori(o.x / 4.0), floori(o.y / 4.0), floori(o.z / 4.0))
		if not grid.has(gk): grid[gk] = []
		grid[gk].append(i)
	var cross := 0; var touch := 0; var pairs := 0
	for i in cols.size():
		var o: Vector3 = cols[i][0].origin; var ri: float = cols[i][1]
		var gk := Vector3i(floori(o.x / 4.0), floori(o.y / 4.0), floori(o.z / 4.0))
		for ddx in range(-1, 2):
			for ddy in range(-1, 2):
				for ddz in range(-1, 2):
					for j in grid.get(gk + Vector3i(ddx, ddy, ddz), []):
						if j <= i: continue
						var same := kix.size() == cols.size() and kix[i] == kix[j]
						if use_ol:
							if o.distance_to(cols[j][0].origin) > 1.17 * (ri + cols[j][1]) * 1.6 + 0.5: continue
							var dn := ReefCell.pair_need(PL[i], PL[j], fzs[i] if same else 0.0)
							if dn.y <= 0.0: continue
							pairs += 1
							if dn.x < dn.y - 0.005: cross += 1
							elif dn.x < dn.y * 1.15: touch += 1
						else:
							var fu := fzs[i] * minf(ri, cols[j][1]) if same else 0.0     # same-kind stand: SurfGrow fuse share
							if o.distance_to(cols[j][0].origin) < 1.17 * (ri + cols[j][1] - fu) - 0.005: cross += 1
	if use_ol: print("  R2 outlines: neighbour pairs %d, touching (within 15 %%) %d = %.2f" % [pairs, touch, float(touch) / maxf(1.0, pairs)])
	check("R2 nothing drawn crosses (overlapping drawn discs = 0)", cross == 0, "pairs %d" % cross)
	# R6 budget at eye spots
	var sy := w.surface_y
	var cx := x0 + 32.0; var cz := z0 + 32.0
	var wall := Vector3(cx, 0, cz)
	for s in 64:    # the steepest point along the cell's middle row = the wall face
		var px := x0 + s
		if w.y_at(px, cz, 2.0) - w.y_at(px + 1.0, cz, 2.0) > w.y_at(wall.x, cz, 2.0) - w.y_at(wall.x + 1.0, cz, 2.0): wall.x = px
	var eyes := {"crest": Vector3(wall.x - 12, 0, cz), "lip": Vector3(wall.x - 1, 0, cz + 10), "face_hi": Vector3(wall.x + 4, -14, cz), "face_mid": Vector3(wall.x + 5, -35, cz - 10),
		"face_lo": Vector3(wall.x + 6, -55, cz + 12), "foot": Vector3(wall.x + 14, 0, cz), "corner": Vector3(x0 + 2, 0, z0 + 2), "drone": Vector3(cx, 30.0, cz), "far_edge": Vector3(x0 - 40, 0, cz)}
	var worst := {"sub": 0, "drawn": 0, "calls": 0}
	var cone_lost := 0
	var cam := Camera3D.new(); cam.fov = 70.0; cam.far = 200.0; root.add_child(cam)
	for e in eyes:
		var p: Vector3 = eyes[e]
		if e == "drone": p.y = sy + 30.0
		elif e.begins_with("face"): p.y = sy + p.y
		else: p.y = w.y_at(p.x, p.z, 2.0) + 2.5
		var look := Vector3(wall.x, w.y_at(wall.x, cz, 2.0) - 10.0, cz) if e != "drone" else Vector3(cx, w.y_at(cx, cz, 2.0), cz + 0.1)
		if e == "face_hi" or e == "face_mid" or e == "face_lo": look = Vector3(wall.x - 4.0, p.y - 2.0, p.z + 6.0)
		cam.look_at_from_position(p, look, Vector3.UP if e != "drone" else Vector3.FORWARD)
		var drawn_all := 0
		var sub := 0; var drawn := 0; var calls := 0; var by_t := [0, 0, 0, 0, 0]
		for pass_i in 2:    # 0: all round the eye, 1: the widened frustum the game uses; it must lose nothing the camera sees
			sub = 0; drawn = 0; calls = 0; by_t = [0, 0, 0, 0, 0]
			cell.pick_now(p, (ReefCell.view_of(cam, 0.0, 0.5) if args.fault == "narrow_cone" else ReefCell.view_of(cam, ReefCell.TURN_DEG)) if pass_i == 1 else [])
			for mi in cell.draws():
				if not mi.visible: continue
				var gxf: Transform3D = mi.xf
				var bb: AABB = gxf * (mi.mm as MultiMesh).custom_aabb
				if not _aabb_in_frustum(cam, bb): continue   # instance culled by the camera (its picked instances' box)
				var mm: MultiMesh = mi.mm; var tr := mm.mesh.get_faces().size() / 3; var t := int(mi.tier)
				if mm.visible_instance_count == 0: continue
				calls += 1; sub += tr * mm.visible_instance_count; by_t[t] += tr * mm.visible_instance_count
				for i in (mm.visible_instance_count if args.fault in ["", "narrow_cone"] else 0):
					var o := (gxf * mm.get_instance_transform(i)).origin
					var r := mm.get_instance_custom_data(i).r
					var dd := o.distance_to(p)
					var wd := ReefCell.window(mi.win, r)
					if dd >= wd.x and dd < wd.y and cam.is_position_in_frustum(o): drawn += tr
			if pass_i == 0: drawn_all = drawn
		cone_lost = maxi(cone_lost, drawn_all - drawn)
		print("  eye %-9s given %7d (by tier %s) drawn %7d calls %4d" % [e, sub, str(by_t), drawn, calls])
		worst.sub = maxi(worst.sub, sub); worst.drawn = maxi(worst.drawn, drawn); worst.calls = maxi(worst.calls, calls)
	check("R6 reef triangles given <= 1.5M", worst.sub <= 1500000, str(worst))
	check("R6 reef triangles drawn <= 400k", worst.drawn <= 400000, str(worst))
	check("R6 reef draw calls <= 350", worst.calls <= 350, str(worst))
	check("R6 the view pick loses nothing in view (triangles lost = 0)", cone_lost == 0 or args.fault not in ["", "narrow_cone"], "worst %d" % cone_lost)
	# R8 collision
	var st: Dictionary = cell.stats()
	var rep = JSON.parse_string(FileAccess.get_file_as_string(String(args.cells).path_join("cells_report.json")))
	var cr: Dictionary = rep.cells[args.cell]
	check("R8 hulls and soft spheres as built", st.hard == int(cr.rigid) and st.soft == int(cr.soft) and st.hard > 0, "hard %d soft %d" % [st.hard, st.soft])
	var frames := 0; var cworst := 0.0; var all := 0.0
	while true:
		var tf := Time.get_ticks_usec(); var done: bool = cell.fill(0.0); var ms := (Time.get_ticks_usec() - tf) / 1000.0
		cworst = maxf(cworst, ms); all += ms; frames += 1
		if done: break
	check("R8 collision fills one chunk a frame, worst <= 1 ms", cworst <= 1.0, "%d chunks, worst %.2f ms, all %.1f ms" % [frames, cworst, all])
	await physics_frame; await physics_frame
	var big := -1; var br := 0.0
	for i in cols.size():
		if cols[i][1] > br: br = cols[i][1]; big = i
	var bo: Vector3 = cols[big][0].origin; var bn: Vector3 = cols[big][2]
	var top := bo + bn * br * 0.3
	var rq := PhysicsRayQueryParameters3D.create(top + bn * 6.0, top - bn * 1.0, 1); rq.collide_with_areas = true   # the biggest colony may be soft (a black coral tree's sphere on the cell's area)
	var hit := space.intersect_ray(rq)   # along the seat normal from the water side (a straight-down ray met the rock above a wall colony: Arch cells, 12 Dec)
	check("R8 a ray hits the biggest colony (hull or soft sphere)", not hit.is_empty() and hit.collider == cell, "r %.2f" % br)
	print("RESULT %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)

const CHUNK_R := 24.0

static func _aabb_in_frustum(cam: Camera3D, bb: AABB) -> bool:
	for pl in cam.get_frustum():
		var p := bb.get_support(pl.normal)
		if pl.is_point_over(bb.get_support(-pl.normal)) and pl.is_point_over(p): return false
	return true
