## Reef life (lagoon v8 key frames, 13 Dec 2026): a reef skin (format reef-skin/1, the one tools/reef/grow_cells.js reads) from a
## DRESS manifest (world_dress/dress_cell.gd: the lagoon key-frame place, rock heads as pieces). The rock is the very triangles DressCell
## draws (each rock piece's visible meshes at its item transform); the ground is the sand under them.
## STAND-IN (dry run): the sand is a flat 1 m grid at the anchor's height (y 0), not the game's drawn lagoon ground (lagoon_base +
## worldtex) and items are not seated (DressCell.seat needs the floor collision). Root: read the drawn lagoon floor like reef_skin reads
## the streamed live ground; owner reef life, when the v8 manifest leaves massing (coherence lead swaps in grown heads).
## Frame out: SurfGrow's (x = godot x, y = -godot z, z = godot y - surface_y). Skirts (sand banks round heads) count as ground.
## godot --headless --path . --script res://tools/reef/reef_skin_dress.gd -- --manifest <json> --pieces <dir> --out <skin.json>
##   [--bounds "x0,y0,x1,y1"] (key-frame metres, default the manifest's items + 4 m) [--cell 64]
##   [--game 1] THE GAME'S OWN GROUND (22 Dec, reef life; closes the STAND-IN above): the level's sand tiles, the built floor pack (LayeredFloor, --floor_pack,
##   default the game's) and every rock and coral seated by DressCell.seat, exactly as TestLevel does it. Ground = the drawn sand; rock = the seated rocks +
##   plates, rubble and coral rubble. Also writes coral_pts: surface points (3 cm) of every hand-placed coral as drawn: living coral is not ground.
##   [--floor <dir>] the layered floor (tools/floor/layered_floor.py --out dir): floor_soft.glb is the ground in place of the flat sand
##   stand-in; floor_hard.glb (exposed pavement) and rubble.glb are ROCK, so colonies seat on them (world rule R16 hard ground)
extends SceneTree

# keep radius factor per kf_ kind (1.0 when not listed): table 0.5 = stalk + inner canopy ring stay free, the canopy edge may be crowded
const KEEP_FACTOR := {"table": 0.5}
const KF_KINDS := ["tiered_table", "table", "staghorn_thicket", "staghorn", "brain_dome", "brain", "fan_hero", "fan", "finger", "boulder", "cathedral_spire", "wall_plates", "wall_whip", "cup_coral", "sponge", "leather", "crust", "plate"]
# lowest and highest drawn mesh point per 5 cm column of a piece (skin frame): a colony may stand inside a reduced keep (table canopy ring)
# only where its top stays under the piece's lowest point there, so nothing sits on the plate or pokes through it
static func _under_grid(n: Node3D, lift: Vector3, sg: Callable, lo: Array, hi: Array, step := 0.05) -> Dictionary:
	var nx := int(ceil((float(hi[0]) - float(lo[0])) / step)) + 1; var ny := int(ceil((float(hi[1]) - float(lo[1])) / step)) + 1
	var zmin := PackedFloat32Array(); zmin.resize(nx * ny); zmin.fill(1e9); var zmax := PackedFloat32Array(); zmax.resize(nx * ny); zmax.fill(-1e9)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D; var xf := m.global_transform
		var fs := m.mesh.get_faces()     # sample every triangle at < step spacing (vertices alone leave holes under big canopy faces)
		for t in range(0, fs.size(), 3):
			var a: Vector3 = sg.call(xf * fs[t] + lift); var b: Vector3 = sg.call(xf * fs[t + 1] + lift); var c: Vector3 = sg.call(xf * fs[t + 2] + lift)
			var ns := maxi(1, int(ceil(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / (step * 0.7))))
			for i in ns + 1:
				for j in ns + 1 - i:
					var q := a + (b - a) * (float(i) / ns) + (c - a) * (float(j) / ns)
					var ix := int((q.x - float(lo[0])) / step); var iy := int((q.y - float(lo[1])) / step)
					if ix < 0 or iy < 0 or ix >= nx or iy >= ny: continue
					var k := iy * nx + ix; zmin[k] = minf(zmin[k], q.z); zmax[k] = maxf(zmax[k], q.z)
	return {"x0": lo[0], "y0": lo[1], "step": step, "nx": nx, "ny": ny, "zmin": Array(zmin), "zmax": Array(zmax)}
# surface points of a piece as drawn (skin frame), one per step cube, flat [x, y, z, ...]
static func _surface_pts(n: Node3D, sg: Callable, step := 0.03) -> Array:
	var seen := {}
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var fs: PackedVector3Array = mi.mesh.get_faces(); var xf: Transform3D = mi.global_transform
		for t in range(0, fs.size(), 3):
			var a: Vector3 = sg.call(xf * fs[t]); var b: Vector3 = sg.call(xf * fs[t + 1]); var c: Vector3 = sg.call(xf * fs[t + 2])
			var ns := maxi(1, int(ceil(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / step)))
			for i in ns + 1:
				for j in ns + 1 - i:
					var q := a + (b - a) * (float(i) / ns) + (c - a) * (float(j) / ns); seen[Vector3i((q / step).round())] = true
	var out := []
	for k in seen: out.append_array([snappedf(k.x * step, 0.01), snappedf(k.y * step, 0.01), snappedf(k.z * step, 0.01)])
	return out
static func _kf_kind(p: String) -> String:
	var n := p.trim_prefix("kf_")
	for k in KF_KINDS:
		if n == k or n.begins_with(k + "_"): return k
	return n.get_slice("_", 0)
var args := {"manifest": "", "pieces": "", "out": "/tmp/skin_dress.json", "bounds": "", "cell": "64", "keep": "", "accent": "", "floor": "", "floor_rubble": "0", "game": "0", "floor_pack": ""}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var sy := 2.4
	var d := DressCell.new()
	d.setup(String(args.manifest), String(args.pieces))
	if d.manifest.is_empty(): push_error("no manifest"); quit(1); return
	sy = float(d.manifest.get("water_z", 2.4))
	var GAME := String(args.game) == "1"; var lag: Node3D = null; var fl: LayeredFloor = null
	if GAME:
		lag = Node3D.new(); root.add_child(lag); const TILES := "res://assets/world/lagoon_base"
		for f in DirAccess.get_files_at(TILES):
			if not f.begins_with("LG_floor") or not f.ends_with(".glb"): continue
			var sc := GlbLoader.load_scene(TILES.path_join(f)); lag.add_child(sc)
			for mi in sc.find_children("*", "MeshInstance3D", true, false): mi.create_trimesh_collision()
		fl = LayeredFloor.lay(String(args.floor_pack) if String(args.floor_pack) != "" else LayeredFloor.DEFAULT_DIR, lag, d, null)
		if fl == null: push_error("the floor pack does not fit this manifest"); quit(1); return
		lag.add_child(d); d.build()
		for e in d.items: e["y0"] = (e.node as Node3D).global_position.y
		await physics_frame; await physics_frame
		d.seat(root.get_world_3d().direct_space_state); fl.release(); await physics_frame; await physics_frame
	else:
		root.add_child(d)
		d.build()
	var bx := []
	if String(args.bounds) != "": bx = Array(String(args.bounds).split_floats(","))
	else:
		bx = [1e9, 1e9, -1e9, -1e9]
		for it in d.manifest.items:
			bx[0] = minf(bx[0], it.at[0] - 4.0); bx[1] = minf(bx[1], it.at[1] - 4.0); bx[2] = maxf(bx[2], it.at[0] + 4.0); bx[3] = maxf(bx[3], it.at[1] + 4.0)
	var pos := PackedFloat32Array(); var idx := PackedInt32Array()
	var sg := func(g: Vector3) -> Vector3: return Vector3(g.x, -g.z, g.y - sy)
	# ground: flat sand grid (stand-in, see top) over the bounds, 1 m
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9     # the anchor turns with the sun (match_sun_hour): box all 4 corners
	for c in [[bx[0], bx[1]], [bx[2], bx[1]], [bx[0], bx[3]], [bx[2], bx[3]]]:
		var g: Vector3 = d.to_world([c[0], c[1], 0.0]); x0 = minf(x0, g.x); x1 = maxf(x1, g.x); z0 = minf(z0, g.z); z1 = maxf(z1, g.z)
	var nx := int(ceil(x1 - x0)) + 1; var nz := int(ceil(z1 - z0)) + 1
	var FL := String(args.floor)
	# floor GLBs: glTF y-up written from the layout frame as (x, z, -y), no anchor: layout = (v.x, -v.z, v.y), then the manifest anchor
	var floor_tris := func(file: String, out_pos: PackedFloat32Array, out_idx: PackedInt32Array) -> int:
		var doc := GLTFDocument.new(); var st := GLTFState.new()
		if doc.append_from_file(file, st) != OK: push_error("floor: cannot read " + file); return 0
		var sc: Node = doc.generate_scene(st); var n := 0; var stack := [sc]
		while stack.size():
			var nd: Node = stack.pop_back(); stack.append_array(nd.get_children())
			if not nd is MeshInstance3D: continue
			var mi := nd as MeshInstance3D; var xf := Transform3D.IDENTITY; var pn: Node = mi
			while pn is Node3D: xf = (pn as Node3D).transform * xf; pn = pn.get_parent()
			var f: PackedVector3Array = mi.mesh.get_faces()
			for k in range(0, f.size(), 3):
				var base := out_pos.size() / 3
				for v in [f[k], f[k + 2], f[k + 1]]:   # same winding flip as the rock pieces
					var l: Vector3 = xf * v; var p: Vector3 = sg.call(d.to_world([l.x, -l.z, l.y])); out_pos.append_array([p.x, p.y, p.z])
				out_idx.append_array([base, base + 1, base + 2]); n += 1
		sc.free(); return n
	if FL != "":
		floor_tris.call(FL + "/floor_soft.glb", pos, idx); nz = 0     # the floor's soft part is the ground: no flat grid
	var world_tris := func(n: Node, up_only: bool) -> int:     # every drawn triangle under n, as it stands
		var k0 := idx.size()
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var f: PackedVector3Array = (mi as MeshInstance3D).mesh.get_faces(); var xf: Transform3D = (mi as MeshInstance3D).global_transform
			for k in range(0, f.size(), 3):
				var a: Vector3 = xf * f[k]; var b: Vector3 = xf * f[k + 1]; var c: Vector3 = xf * f[k + 2]
				if up_only and (maxf(a.x, maxf(b.x, c.x)) < x0 or minf(a.x, minf(b.x, c.x)) > x1 or maxf(a.z, maxf(b.z, c.z)) < z0 or minf(a.z, minf(b.z, c.z)) > z1): continue
				var base := pos.size() / 3
				for v in [a, c, b]:
					var p: Vector3 = sg.call(v); pos.append_array([p.x, p.y, p.z])
				idx.append_array([base, base + 1, base + 2])
		return (idx.size() - k0) / 3
	if GAME:
		nz = 0; world_tris.call(fl, true)
		for t in lag.get_children():
			if t != d and t != fl and t != fl._hard: world_tris.call(t, true)     # the level's sand past the pack
	for j in nz:
		for i in nx:
			var p: Vector3 = sg.call(Vector3(x0 + i, 0.0, z0 + j)); pos.append_array([p.x, p.y, p.z])
	for j in nz - 1:
		for i in nx - 1:
			var a0 := j * nx + i; var a1 := a0 + 1; var b0 := a0 + nx; var b1 := b0 + 1
			idx.append_array([a0, a1, b0, a1, b1, b0])
	var counts := {"rock_pieces": 0, "skirt_pieces": 0, "rock_tris": 0}
	# skirts (sand banks) are ground too: before rock_from, normals made upward by grow_cells
	var add_mesh := func(e: Dictionary) -> int:
		var h: Node3D = e.node; var n := 0
		for mi in h.get_children():
			if not mi is MeshInstance3D: continue
			var f: PackedVector3Array = (mi as MeshInstance3D).mesh.get_faces(); var xf: Transform3D = (mi as MeshInstance3D).global_transform
			for k in range(0, f.size(), 3):
				var a: Vector3 = xf * f[k]; var b: Vector3 = xf * f[k + 1]; var c: Vector3 = xf * f[k + 2]
				if e.kind == "rock" and not GAME and maxf(a.y, maxf(b.y, c.y)) < -0.02: continue     # rock buried in the sand (pieces sink into it): not habitat
				var base := pos.size() / 3
				for v in [a, c, b]:   # get_faces winds clockwise from outside: flipped so (b-a)x(c-a) faces out in SurfGrow's frame
					var p: Vector3 = sg.call(v); pos.append_array([p.x, p.y, p.z])
				idx.append_array([base, base + 1, base + 2]); n += 1
		return n
	# what is rock / sand skirt: DressCell's kind (SB_ pieces) or, for grown v8 pieces (surfaces' heads: v8_head_*, v8_bommie_*,
	# v8_pinnacle_*), the name: "<piece>_skirt" is its sand skirt
	var kind_of := func(e: Dictionary) -> String:
		var p := String(e.p)
		if p.begins_with("v8_"): return "skirt" if p.ends_with("_skirt") else "rock"
		return String(e.kind)
	for e in d.items:
		e.kind = kind_of.call(e)
	for e in d.items:
		if e.kind == "skirt": add_mesh.call(e); counts.skirt_pieces += 1
	var rock_from := idx.size() / 3
	var tri_piece := PackedInt32Array(); var pieces := []     # which rock each rock triangle belongs to, and how far seating moved that rock (game mode)
	for e in d.items:
		if e.kind == "rock":
			tri_piece.resize(idx.size() / 3 - rock_from)
			var k1 := tri_piece.size()
			add_mesh.call(e); var k2 := idx.size() / 3 - rock_from; tri_piece.resize(k2)
			for k in range(k1, k2): tri_piece[k] = pieces.size()
			counts.rock_tris += k2 - k1; counts.rock_pieces += 1; pieces.append({"p": e.p, "dy": snappedf((e.node as Node3D).global_position.y - float(e.get("y0", (e.node as Node3D).global_position.y)), 0.0001)})
	var piece_tris := idx.size() / 3 - rock_from
	if GAME: counts.floor_hard_tris = world_tris.call(fl._hard, false); counts.rock_tris += counts.floor_hard_tris
	if FL != "":     # exposed pavement and rubble are hard ground: rock for SurfGrow and the seat (hardGround)
		counts.floor_hard_tris = floor_tris.call(FL + "/floor_hard.glb", pos, idx)
		# floor_hard already covers the rubble aprons (fields hard = pavement + rubble apron); the rubble pieces themselves (~3M tris) only with --floor_rubble 1
		if String(args.floor_rubble) == "1" and FileAccess.file_exists(FL + "/rubble.glb"): counts.rubble_tris = floor_tris.call(FL + "/rubble.glb", pos, idx)
		counts.rock_tris += counts.floor_hard_tris + counts.get("rubble_tris", 0)
	# checked 13 Dec: unflipped, the 200 highest rock triangles had mean nz -0.89; flipped, rock tops face up
	# INSIDE FACES (13 Dec, coherence lead: 60 % of reef vertices sat >2 cm inside the grown v8 heads): a grown head is built of
	# overlapping parts, so its mesh keeps faces inside the rock volume; SurfGrow sampled them and colonies grew inside. A rock triangle
	# whose outward ray first meets the BACK of a rock face is inside the volume: dropped (face_index tells which face was hit).
	var gof := func(o: int) -> Vector3: return Vector3(pos[o], pos[o + 2] + sy, -pos[o + 1])
	var nrock := idx.size() / 3 - rock_from
	var faces := PackedVector3Array(); faces.resize(nrock * 3)
	var nrm := PackedVector3Array(); nrm.resize(nrock)
	for t in nrock:
		var ia := idx[(rock_from + t) * 3] * 3; var ib := idx[(rock_from + t) * 3 + 1] * 3; var ic := idx[(rock_from + t) * 3 + 2] * 3
		var A: Vector3 = gof.call(ia); var B: Vector3 = gof.call(ib); var C: Vector3 = gof.call(ic)
		faces[t * 3] = A; faces[t * 3 + 1] = B; faces[t * 3 + 2] = C
		var ns := Vector3(pos[ib] - pos[ia], pos[ib + 1] - pos[ia + 1], pos[ib + 2] - pos[ia + 2]).cross(Vector3(pos[ic] - pos[ia], pos[ic + 1] - pos[ia + 1], pos[ic + 2] - pos[ia + 2]))
		nrm[t] = Vector3(ns.x, ns.z, -ns.y).normalized()     # outward, in Godot
	var sh := ConcavePolygonShape3D.new(); sh.set_faces(faces.slice(0, piece_tris * 3)); sh.backface_collision = true
	# only the rock pieces are closed volumes: the floor's plates are open sheets, and one under an overhang flipped the count (22 Dec: every rock underside over a plate was lost)
	var body := StaticBody3D.new(); body.collision_layer = 1 << 20; var cs := CollisionShape3D.new(); cs.shape = sh; body.add_child(cs); root.add_child(body)
	if not GAME:     # the dry run drops its own hard-seated items below: they rest on the floor's hard ground too
		var sh2 := ConcavePolygonShape3D.new(); sh2.set_faces(faces); sh2.backface_collision = true
		var b2 := StaticBody3D.new(); var cs2 := CollisionShape3D.new(); cs2.shape = sh2; b2.add_child(cs2); root.add_child(b2)
	await physics_frame; await physics_frame
	var space := root.get_world_3d().direct_space_state
	var keep_piece := PackedInt32Array(); var keep := PackedInt32Array(); keep.append_array(idx.slice(0, rock_from * 3))
	var inside := 0; var nhit := 0; var nfi := 0; var kept_pieces := 0
	for t in nrock:
		var c := (faces[t * 3] + faces[t * 3 + 1] + faces[t * 3 + 2]) / 3.0; var n: Vector3 = nrm[t]
		# parity: count the rock surfaces crossed going out along the normal (Godot reports every hit's normal facing the ray, so a
		# back face can't be told from its normal); odd = this face lies inside the rock volume
		var o := c + n * 0.003; var cross := 0
		for q in 24:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o, c + n * 30.0, 1 << 20))
			if hit.is_empty(): break
			cross += 1; o = (hit.position as Vector3) + n * 0.002
		if cross > 0: nhit += 1
		if cross % 2 == 1:
			inside += 1; continue
		if t < piece_tris: kept_pieces += 1; keep_piece.append(tri_piece[t])
		keep.append_array(idx.slice((rock_from + t) * 3, (rock_from + t) * 3 + 3))
	idx = keep; counts.rock_inside_dropped = inside; counts.rays_hit = nhit; counts.rays_face_index = nfi; counts.rock_tris = nrock - inside
	var cell := float(args.cell)
	var cores := []
	var cmin := Vector2i(floori(x0 / cell), floori(z0 / cell)); var cmax := Vector2i(floori(x1 / cell), floori(z1 / cell))
	for cz in range(cmin.y, cmax.y + 1):
		for cx in range(cmin.x, cmax.x + 1): cores.append([cx, cz])
	# hand-placed hero colonies (kf_ coral items: the coherence lead's crown table etc. on T3's shelves): their spots stay free of grown
	# colonies (grow_cells skips samples within r + 0.3 m of each); r from the piece's drawn bounds
	var keep_free := []; var keep_items := []; var seated_n := 0; var coral_pts := []
	for e in d.items:
		var p := String(e.p)
		if not p.begins_with("kf_") or "seagrass" in p or "rubble" in p: continue
		var bb := AABB(); var first := true
		for mi in (e.node as Node3D).get_children():
			if mi is MeshInstance3D:
				var b2: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb(); bb = b2 if first else bb.merge(b2); first = false
		if first: continue
		# SEAT 'hard' like the rig (scene_v8 / dress seat rules: highest rock hit at the item's x, y + its at z). The dry run leaves items at
		# the sand, so their keep spheres sat under the rock tops and the colonies they guard (crown table, branch coral on N1) were not kept
		# clear, while bald rock round them was (r7h: key-left head N1 had 0 colonies; v061 spires inside the crown's teal branch coral).
		var lift := 0.0
		if not GAME and String(e.item.get("seat", "")) == "hard":
			var o3: Vector3 = (e.node as Node3D).global_position
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(o3.x, 30.0, o3.z), Vector3(o3.x, -5.0, o3.z)))
			if not hit.is_empty(): lift = (hit.position as Vector3).y + float(e.item.at[2]) - o3.y; seated_n += 1
		# per-kind keep factor (KEEP_FACTOR): a table keeps only its stalk + inner ring (0.5 x canopy half-extent; lead 19 Dec: real tables
		# shade a ring under the canopy, but colonies crowd up to the stalk and the canopy edge); every other kind keeps its full bounds
		var kf_kind := _kf_kind(p); var kfac := float(KEEP_FACTOR.get(kf_kind, 1.0))
		var c: Vector3 = sg.call(bb.get_center() + Vector3(0, lift, 0)); keep_free.append([c.x, c.y, c.z, maxf(bb.size.x, bb.size.z) * 0.5 * kfac])
		# the piece's drawn box (skin frame, seated) so compose/grow tools can keep colonies off and out from under its mesh (table canopies)
		var lo: Vector3 = sg.call(bb.position + Vector3(0, lift, 0)); var hi: Vector3 = sg.call(bb.end + Vector3(0, lift, 0))
		var ki := {"p": p, "kind": kf_kind, "keep_factor": kfac, "lo": [minf(lo.x, hi.x), minf(lo.y, hi.y), minf(lo.z, hi.z)], "hi": [maxf(lo.x, hi.x), maxf(lo.y, hi.y), maxf(lo.z, hi.z)]}
		if kfac < 1.0: ki["under"] = _under_grid(e.node as Node3D, Vector3(0, lift, 0), sg, ki.lo, ki.hi)
		keep_items.append(ki)
		if GAME: coral_pts.append({"p": p, "pts": _surface_pts(e.node as Node3D, sg)})
	# --keep "x,y,z,r;..." (layout metres): extra spots the coherence lead asks to keep clear (v0.4.8: T3 top within 0.6 m of [-1.15, 4.35])
	for kk in String(args.keep).split(";", false):
		var v := kk.split_floats(",")
		if v.size() < 4: continue
		var gk: Vector3 = sg.call(d.to_world([v[0], v[1], v[2]])); keep_free.append([gk.x, gk.y, gk.z, v[3]])
	# --accent "x,y,z,kind,n,r;..." (layout metres): an authored accent cluster (v0.4.9: one small orange cup cluster at the gate's lit right edge); grow_cells seats it
	var accents := []
	for ac in String(args.accent).split(";", false):
		var w := ac.split(",")
		if w.size() < 6: continue
		var ga: Vector3 = sg.call(d.to_world([float(w[0]), float(w[1]), float(w[2])])); accents.append([ga.x, ga.y, ga.z, w[3], int(w[4]), float(w[5]), float(w[6]) if w.size() > 6 else 0.0, int(w[7]) if w.size() > 7 else 0])     # 8th field 1 = may seat inside a placed item's bounds radius (author checks the clash: tools/reef/accent_vis.py)
	# fish school homes (manifest schools, v0.4.1: data, keep 1.5 m clear) and keep_clear volumes: no grown colony within r of them
	for sc in d.manifest.get("schools", []):
		var g: Vector3 = sg.call(d.to_world(sc.home)); keep_free.append([g.x, g.y, g.z, 1.5])
	for kc in d.manifest.get("keep_clear", []):
		if not kc.has("at"): continue
		var g2: Vector3 = sg.call(d.to_world(kc.at)); var sz: Array = kc.get("size", [1.0, 1.0, 1.0])
		keep_free.append([g2.x, g2.y, g2.z, maxf(float(sz[0]), float(sz[1])) * 0.5 + 0.5])
	var out := {"format": "reef-skin/1", "frame": "x = godot x, y = -godot z, z = godot y - surface_y", "surface_y": sy, "cell": cell,
		"cores": cores, "cells": [], "step": 1.0, "split": "dress manifest: sand grid then skirts (ground), rock pieces from rock_from",
		"rock_from": rock_from, "floor_from": (rock_from + kept_pieces) if FL != "" or GAME else -1, "pos": Array(pos), "idx": Array(idx), "source": {"manifest": args.manifest, "pieces": args.pieces, "bounds_kf": bx},
		"stand_in": "none: the game's ground, seated" if GAME else ("layered floor " + FL) if FL != "" else "flat sand at y 0, items unseated (dry run)", "counts": counts, "keep_free": keep_free, "keep_items": keep_items, "coral_pts": coral_pts, "pieces": pieces, "tri_piece": Array(keep_piece), "keep_seated_hard": seated_n, "accents": accents}
	var f := FileAccess.open(String(args.out), FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("REEF_SKIN_DRESS ", JSON.stringify(counts), " floor ", FL, " ground grid %dx%d rock_from %d tris %d cores %s" % [nx, nz, rock_from, idx.size() / 3, str(cores)])
	quit(0)
