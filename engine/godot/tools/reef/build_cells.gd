## Reef life 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): builds the streamed reef cells from grown colonies.
## In: a reef-cells/1 file (tools/reef/grow_cells.js: colonies grown and seated on the drawn live ground) and the colony mesh library
## (tools/reef/bake_kinds.js: colony maker v28 meshes, kind x tilt band x variant x 3 detail levels).
## Out: <out>/<x>_<z>.tscn per cell, the scene the stream loader loads with the live cell (adapters/godot/stream_loader.gd), root =
## world_dress/reef_cell.gd. Inside: MultiMeshes per (chunk, mesh, detail tier) (tier 0 in 8 m chunks, tier 1 in 32 m, tier 2 per
## cell), each instance's custom data = (r, dy) so look/seabed_surface.gdshader picks its detail by size and distance and rides the
## ground's morph; collision: hard colonies (r >= RIGID_R) get their own convex hull on one StaticBody3D, soft ones (fans, whips,
## black coral trees: swim through, bend) a sphere on one Area3D marked soft, as DressCell does grass.
## Every colony keeps the transform its growth gave it: tilt band variant nearest its seat normal, turned to face down the seat's slope,
## tipped onto the exact seat normal, scaled to its grown radius (SurfGrow r = half the drawn width).
## godot --headless --path . --script res://tools/reef/build_cells.gd -- --grow /tmp/grow.json [--lib res://assets/world/reef/lib]
##        [--out res://assets/world/reef/cells] [--fault seat_up]
extends SceneTree

const CHUNK := [16.0, 32.0, 64.0]    # MultiMesh chunk per tier; inside one, ReefCell draws only the instances big enough for the eye's distance
const END := 80.0                     # the live morph band's far edge: no colony draws past it
const RIGID_R := 0.25                 # smaller colonies: swim over them (the rock collider holds the ground)
const DRAW := 1.17
const FILL_M := 6.0                   # collision is made one chunk this size a frame (ReefCell.fill); round 5: 8 m chunks on the rock crest cost 1.1 ms, 6 m keeps one under 1 ms
const SOFT := ["fan", "black_coral", "wall_whip", "ribbon_fan", "whip_forest", "soft_tree"]
const ROCK_CLEAR_M := 0.5            # round 5: a seat this far off the live ground stands on the rock pieces (adapters/godot/rock_pieces.gd)
const FORM_K := 2.2
const RIDGED := ["brain", "soft_tree"]      # corals made of fine ridges or florets: the outline holds long after the ridges have run together (made_vs_drawn A3, 25 Dec: drawn 1.4 to 1.7 times too wide at 5 m),
const RIDGED_K := [1.5, 2.3, 1.5, 1.5]      # ... so each coarser level begins this much farther off than their outline alone would allow
const NO_HULL := ["crust"]            # a thin skin on the rock: the rock's own collider holds it
const TILTS := [0, 45, 90]
const FREE_TURN := ["brain", "boulder", "crust", "sponge", "cup_coral", "glass_lantern", "coil_tower", "soft_tree"]
var fuse := {}     # the grow run's same-kind fuse shares (SurfGrow: a clonal pair may overlap by fuse x the smaller radius); R2 allows exactly that
var counts_stretch := [0, 0, 0]      # colonies, of them drawn outside 0.8-1.25x their grown mesh, of them over 1.6x

var lib := {}
var meshes := {}      # "name_lk" -> ArrayMesh
var hulls := {}       # name -> PackedVector3Array (l2 hull points, mesh frame)
var args := {"grow": "", "lib": "res://assets/world/reef/lib", "out": "res://assets/world/reef/cells", "fault": "", "world": "res://assets/world/island"}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	var t0 := Time.get_ticks_msec()
	lib = JSON.parse_string(FileAccess.get_file_as_string(String(args.lib).path_join("library.json")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(String(args.lib).path_join("meshes")))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args.out))
	_materials()
	var g = JSON.parse_string(FileAccess.get_file_as_string(args.grow))
	var w := WorldHeight.new(); w.surface_y = float(g.surface_y)
	if g.has("run") and g.run is Dictionary and g.run.has("fuse"): fuse = g.run.fuse
	# lagoon v8 (13 Dec): --world flat --skin <reef-skin.json> = a dress place on flat sand at y 0 (the key-frame dry run; no streamed
	# ground, so no morph: dy 0), seat check against the skin's own rock (tools/reef/reef_skin_dress.gd)
	if String(args.world) == "flat":
		_flat = true
		if String(args.get("skin", "")) != "": _skin_rock(String(args.skin))
	elif not w.load_dir(args.world): push_error("no world record"); quit(1); return
	if String(args.get("bare", "")) != "": _bare = JSON.parse_string(FileAccess.get_file_as_string(String(args.bare)))
	var report := {}
	for key in g.cells:
		if args.has("only") and String(key) != String(args.only): continue      # one process a cell (build_cells.py): four at once take a third of the time
		report[key] = _build_cell(String(key), g.cells[key], w)
	var f := FileAccess.open(String(args.out).path_join("cells_report%s.json" % ("_" + String(args.only).replace(",", "_") if args.has("only") else "")), FileAccess.WRITE)
	f.store_string(JSON.stringify({"grow": args.grow, "fault": args.fault, "cells": report}, " ")); f.close()
	if String(args.get("glb", "")) != "": _glb_write(String(args.glb))
	if String(args.get("dropped_out", "")) != "":
		var fd := FileAccess.open(String(args.dropped_out), FileAccess.WRITE); fd.store_string(JSON.stringify(_dropped)); fd.close()
	print("REEF_BUILD cells %d in %.1f s" % [report.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	quit(0)

func _materials() -> void:
	for t in 1:
		var p := String(args.lib).path_join("reef.tres")
		var m := ShaderMaterial.new(); m.shader = load("res://look/seabed_surface.gdshader")
		m.set_shader_parameter("reef_tier", 0)
		m.set_shader_parameter("reef_end_m", END)
		m.set_shader_parameter("morph_band", Vector2(56.0, 80.0))   # the live band (TerrainCells.add_morph_material sets the real one)
		ResourceSaver.save(m, p)

func _mesh(name: String, l: int) -> ArrayMesh:
	var key := "%s_l%d" % [name, l]
	if meshes.has(key): return meshes[key]
	var res_path := String(args.lib).path_join("meshes/%s.res" % key)
	var ent: Dictionary = lib.meshes[name]
	if args.has("only") and FileAccess.file_exists(res_path):      # several processes share the library: none writes what another reads
		var have: ArrayMesh = load(res_path); meshes[key] = have
		if l == ent.chain.size() - 1: hulls[name] = (have.create_convex_shape(true, true) as ConvexPolygonShape3D).points
		return have
	var glb := ProjectSettings.globalize_path(String(args.lib).path_join(ent.chain[l].file))
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	if doc.append_from_file(glb, st) != OK: push_error("glb " + glb); return null
	var sc := doc.generate_scene(st)
	var mi := sc.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var src: Mesh = mi.mesh
	var am := ArrayMesh.new()
	for s in src.get_surface_count(): am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.surface_get_arrays(s))
	am.resource_name = key
	sc.free()
	ResourceSaver.save(am, res_path)
	am = load(res_path)          # the saved resource, so the cell scene refers to the file instead of embedding the mesh
	meshes[key] = am
	if l == ent.chain.size() - 1: hulls[name] = (am.create_convex_shape(true, true) as ConvexPolygonShape3D).points
	return am

static func _hash(a: int, b: int) -> float:
	var h := (2166136261 ^ a) & 0xffffffff
	h = ((h ^ b) * 16777619) & 0xffffffff
	h ^= h >> 13; h = (h * 1274126177) & 0xffffffff
	return float((h ^ (h >> 16)) & 0xffffffff) / 4294967296.0

static func _tilt(nz: float) -> int:
	var a := rad_to_deg(acos(clampf(nz, -1.0, 1.0)))
	var best: int = TILTS[0]
	for t in TILTS:
		if absf(t - a) < absf(best - a): best = t
	return best

## y of a TerrainMesher grid's triangle surface at Godot (x, z) (quads split a1-b0, as drawn)
static func _tri_y(h: PackedFloat32Array, n: int, step: float, x0: float, z0: float, x: float, z: float) -> float:
	var fx := clampf((x - x0) / step, 0.0, n - 1.0001); var fz := clampf((z - z0) / step, 0.0, n - 1.0001)
	var i := int(fx); var j := int(fz); var tx := fx - i; var tz := fz - j
	var a0 := h[j * n + i]; var a1 := h[j * n + i + 1]; var b0 := h[(j + 1) * n + i]; var b1 := h[(j + 1) * n + i + 1]
	if tx + tz <= 1.0: return a0 + tx * (a1 - a0) + tz * (b0 - a0)
	return b1 + (1.0 - tx) * (b0 - b1) + (1.0 - tz) * (a1 - b1)

## The detail windows of a kind and tilt band, per metre of colony radius: level k shows from its chain's from_m to the next
## level's (the last to cull_m), measured by Horizon LOD on the kind drawn at its median width ref_w (tools/reef/measure_tiers.js). A colony of radius r
## is drawn 2 DRAW r / D times the baked size and its error scales with it, so a window x r is its distance window.
## A size class's seeds share one chain (measure_tiers.js measured it on the class's first seed); every seed draws at every level.
var _wins := {}
var stretch_capped := 0
const SEAT_RAYS_MIN := 4                 # of the 7 seat rays (centre + 6 at 0.3 r) that must touch the surface
func _wins_of(key: String) -> Array:      # key = <kind>_t<tilt>_c<j> (library 2) or <kind>_t<tilt> (library 1)
	if _wins.has(key): return _wins[key]
	var ent: Dictionary = lib.meshes.get(key + "_v0", {})
	var out := []
	if not ent.has("chain"): push_error("no measured chain for %s: run tools/reef/measure_tiers.js" % key)
	else:
		var f := 2.0 * DRAW / maxf(float(ent.get("ref_w", ent.D)), 0.01)     # windows were measured on a colony drawn ref_w wide
		var ch: Array = ent.chain
		for k in ch.size():
			var to := float(ent.cull_m) if k == ch.size() - 1 else float(ch[k + 1].from_m)
			out.append(Vector3(float(ch[k].from_m) * f, to * f, 1.0 if k == ch.size() - 1 else 0.0))
	if RIDGED.has(key.get_slice("_t", 0) if not key.begins_with("soft_tree") else "soft_tree"):
		for k in range(1, out.size()): var x: float = out[k].x * RIDGED_K[mini(k, RIDGED_K.size()) - 1]; out[k].x = x; out[k - 1].y = x
	_wins[key] = out
	return out

## one colony's mesh and frame (SurfGrow axes), shared by the outline pass and the build: {} = skip (dropped by the outline pass, or no mesh)
func _place(idx: int, r: Array, sy: float) -> Dictionary:
	var kind := String(r[0]); var rad := float(r[7])
	if rad <= 0.0: return {}
	var p := Vector3(float(r[1]), float(r[3]) + sy, -float(r[2]))
	if args.fault == "seat_up": p.y += 0.10          # planted fault: every colony 10 cm off its seat (R1 must catch it)
	var n_sg := Vector3(float(r[4]), float(r[5]), float(r[6])).normalized()
	var tilt := _tilt(n_sg.z)
	var hv := _hash(int(roundf(p.x * 100.0)), int(roundf(p.z * 100.0)) ^ idx)
	var wkey := "%s_t%d" % [kind, tilt]
	var name := ""
	if lib.has("classes"):     # the size class nearest the colony's drawn width, then one of its seeds
		var cls: Array = lib.classes.get(wkey, [])
		if cls.is_empty(): push_warning("no classes " + wkey); return {}
		var kept: Array = lib.get("kept", {}).get(wkey, []) if r.size() > 16 and int(r[16]) == 1 else []      # a row that keeps the coral it had in the library before (kit/keep_shapes.py): a place that was judged better as it stood
		if not kept.is_empty(): cls = kept
		var wdr := 2.0 * DRAW * rad; var bj := 0
		for j in cls.size():
			if absf(log(wdr / float(cls[j].W))) < absf(log(wdr / float(cls[bj].W))): bj = j
		var pin := int(r[16]) if r.size() > 16 else 0      # 10 and more = the author chose this plant: number pin - 10 of the grown class, whatever its size
		if pin >= 10: bj = cls.size() - 1
		wkey += "_c%d" % bj
		var sd := (pin - 10) % int(cls[bj].seeds) if pin >= 10 else int(hv * int(cls[bj].seeds)) % int(cls[bj].seeds)
		name = "%s_v%d" % [wkey, sd] + ("k" if not kept.is_empty() else "")
	else:
		var nvar := int(lib.get("variants", 1))
		name = "%s_v%d" % [wkey, int(hv * nvar) % nvar]
	if not lib.meshes.has(name): push_warning("no mesh " + name); return {}
	var ent: Dictionary = lib.meshes[name]
	# SurfGrow frame (x east, y north, z up): turn the variant (grown with its normal tipped toward +x by the band) to face down
	# its seat's slope, then tip that normal onto the seat's own
	var a := deg_to_rad(float(tilt))
	var yaw := atan2(n_sg.y, n_sg.x) if tilt > 0 else _hash(idx, 77) * TAU
	var r1 := Basis(Vector3(0, 0, 1), yaw)
	var b1 := r1 * Vector3(sin(a), 0.0, cos(a))
	var r2 := Basis.IDENTITY
	var ax := b1.cross(n_sg)
	if ax.length() > 1e-5: r2 = Basis(ax.normalized(), b1.angle_to(n_sg))
	var rs := r2 * r1
	# a colony neither gravity, light nor current orients (heads, crusts, sponges, cups, lanterns) also turns about its own seat
	# normal by its own seed, so one face is not one heading (critique round 1)
	if kind in FREE_TURN: rs = Basis(n_sg, _hash(idx, 91) * TAU) * rs
	var s := 2.0 * DRAW * rad / maxf(float(ent.D), 0.01)     # drawn 1.17 x the grown disc, as World Sketch drew (the standoff 1.24 and the seat foot assume it)
	# 19 Dec (in-game critic gc087, gate "faceted grey colony" = leather 798 drawn 2.01x its largest grown class): a colony past its kind's
	# largest grown class is drawn at most STRETCH_MAX x that mesh, so the maker's folds and facets are never blown up into crumpled paper;
	# its radius follows (seat check, windows, outline all see the drawn size). Root of the gap: the maker's size ceiling per kind
	# (cups 3.4x, leather 2.0x); default 1.6 (in-game check c080s 19 Dec: correctness fix), --stretch_max 0 = off.
	var smax := float(args.get("stretch_max", "1.6"))
	if smax > 0.0 and s > smax:
		s = smax; rad = s * maxf(float(ent.D), 0.01) / (2.0 * DRAW); stretch_capped += 1
	return {"kind": kind, "rad": rad, "p": p, "n": n_sg, "tilt": tilt, "name": name, "wkey": wkey, "ent": ent, "rs": rs, "s": s, "a": a}

var outline_report := {}
## OUTLINE PASS (round 4, critique r3 fault 1 'the face is a lattice': a disc moat (standoff 1.17) kept every colony a ring of open rock from
## every other, whatever its shape): two colonies may stand as close as their grown outlines allow, height band by height band (library
## 'outline', bake_kinds.js); a same-kind clonal pair may overlap by its fuse share. A pair that crosses shrinks (both, by the same share) if it
## is short by at most 40 %, else the smaller goes, as SurfGrow's standoff pass. cols[i][7] = 0 marks a dropped colony (indices keep their seeds).
func _outline_pass(cols: Array, sy: float) -> void:
	var touched := 0; var shrunk := 0; var dropped := 0
	for it in 6:
		var P := []
		for i in cols.size(): P.append(_place(i, cols[i], sy))
		var grid := {}
		for i in P.size():
			if P[i].is_empty(): continue
			var gk := Vector3i(floori(P[i].p.x / 4.0), floori(P[i].p.y / 4.0), floori(P[i].p.z / 4.0))
			if not grid.has(gk): grid[gk] = []
			grid[gk].append(i)
		var F := PackedFloat32Array(); F.resize(P.size()); F.fill(1.0)
		var dead := {}; var any := false; touched = 0
		for i in P.size():
			var A: Dictionary = P[i]
			if A.is_empty(): continue
			var gk := Vector3i(floori(A.p.x / 4.0), floori(A.p.y / 4.0), floori(A.p.z / 4.0))
			for dx in range(-1, 2):
				for dy in range(-1, 2):
					for dz in range(-1, 2):
						for j in grid.get(gk + Vector3i(dx, dy, dz), []):
							if j <= i: continue
							var B: Dictionary = P[j]
							var fs := float(fuse.get(A.kind, 0.0)) if A.kind == B.kind else 0.0
							if (A.p as Vector3).distance_to(B.p) > DRAW * (A.rad + B.rad) * 1.6 + 0.5: continue
							var dn := ReefCell.pair_need(A, B, fs)
							var dist := dn.x; var need := dn.y
							if need <= 0.0: continue
							if dist < need * 1.15: touched += 1
							if dist >= need: continue
							any = true
							var f := dist / need
							if f < 0.6:
								dead[i if A.rad < B.rad else j] = true
							else:
								F[i] = minf(F[i], f); F[j] = minf(F[j], f)
		if not any: break
		for i in P.size():
			if P[i].is_empty(): continue
			if dead.has(i): cols[i][7] = 0.0; dropped += 1
			elif F[i] < 1.0: cols[i][7] = float(cols[i][7]) * F[i] * 0.999; shrunk += 1
	outline_report = {"touching_pairs": touched, "shrunk": shrunk, "dropped": dropped}

## SEAT CHECK (round 13, 12 Dec): the drawn ground (live 2 m mesh of the cell and its neighbours) and World Maker's rock (lod 0) as
## triangles in a 2 m hash, so each colony is checked the way tests/test_reef_cell.gd R1 checks it (7 rays down the seat normal, closest
## hit within 2 cm) and dropped if it would float. Root: SurfGrow seats on the reef skin, whose rock/ground can differ from the drawn
## surfaces by a few cm on steep faces; small colonies (6 cm cups, preset r13) showed it (2 of 4,821 in -4,1 floated 2-18 cm).
var _tri_hash := {}
var _rock_faces := PackedVector3Array()
var _rock_loaded := false
func _seat_hash(w: WorldHeight, x0: float, z0: float) -> void:
	_tri_hash = {}
	var add := func(a: Vector3, b: Vector3, c: Vector3) -> void:
		var lo := a.min(b).min(c); var hi := a.max(b).max(c)
		if hi.x < x0 - 4.0 or lo.x > x0 + 68.0 or hi.z < z0 - 4.0 or lo.z > z0 + 68.0: return
		for gx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
			for gz in range(floori(lo.z / 2.0), floori(hi.z / 2.0) + 1):
				var k := Vector2i(gx, gz)
				if not _tri_hash.has(k): _tri_hash[k] = []
				(_tri_hash[k] as Array).append_array([a, b, c])     # Array, not PackedVector3Array: a packed array in a dict is copied on read
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var m: Dictionary = _flat_mesh(x0 + dx * 64.0, z0 + dz * 64.0, 2.0) if _flat else TerrainMesher.build(w, x0 + dx * 64.0, z0 + dz * 64.0, 64.0, 2.0, 0.0, null)
			var v: PackedVector3Array = m.verts; var ix: PackedInt32Array = m.indices
			for i in range(0, ix.size(), 3): add.call(v[ix[i]], v[ix[i + 1]], v[ix[i + 2]])
	if not _rock_loaded:
		_rock_loaded = true
		if _flat: pass
		elif w.get("rock") is Dictionary and (w.get("rock") as Dictionary).has("file"):
			var rb := FileAccess.get_file_as_bytes(String(w.get("source_dir")).path_join(String(w.get("rock").file))); var o := 8
			var sky: bool = (load("res://tools/reef/reef_skin.gd") as Script).call("rock_has_sky", rb, String(w.get("rock").get("format", "")))
			for pc in rb.decode_u32(4):
				var lod := rb.decode_s32(o); var nv := int(rb.decode_u32(o + 12)); var nt := int(rb.decode_u32(o + 16)); o += 20
				var tail: int = nv + (4 - nv % 4) % 4 if sky else 0
				if lod != 0: o += nv * 24 + nt * 12 + tail; continue
				var vv := PackedVector3Array(); vv.resize(nv)
				for vi in nv: vv[vi] = Vector3(rb.decode_float(o + 12 * vi) + w.origin.x, w.surface_y + rb.decode_float(o + 12 * vi + 8), -rb.decode_float(o + 12 * vi + 4) + w.origin.y)
				o += nv * 24
				for t in nt * 3: _rock_faces.append(vv[int(rb.decode_u32(o + 4 * t))])
				o += nt * 12 + tail
	for i in range(0, _rock_faces.size(), 3): add.call(_rock_faces[i], _rock_faces[i + 1], _rock_faces[i + 2])

var _flat := false
## A flat ground cell at y 0 in TerrainMesher's shape (heights, n, verts, indices), for --world flat.
func _flat_mesh(x0: float, z0: float, step: float) -> Dictionary:
	var n := int(64.0 / step) + 1
	var h := PackedFloat32Array(); h.resize(n * n); h.fill(0.0)
	var v := PackedVector3Array(); var ix := PackedInt32Array()
	for j in n:
		for i in n: v.append(Vector3(x0 + i * step, 0.0, z0 + j * step))
	for j in n - 1:
		for i in n - 1:
			var a0 := j * n + i; ix.append_array([a0, a0 + 1, a0 + n, a0 + 1, a0 + n + 1, a0 + n])
	return {"heights": h, "n": n, "verts": v, "indices": ix}

## The skin's rock triangles (from rock_from) back in Godot coordinates, for the seat check of a dress place.
func _skin_rock(path: String) -> void:
	var sk = JSON.parse_string(FileAccess.get_file_as_string(path))
	var pos: Array = sk.pos; var idx: Array = sk.idx; var sy := float(sk.surface_y)
	for t in range(int(sk.rock_from) * 3, idx.size()):
		var o := int(idx[t]) * 3
		_rock_faces.append(Vector3(pos[o], float(pos[o + 2]) + sy, -float(pos[o + 1])))
	_rock_loaded = true

## ONE GLB OF THE GROWN REEF (lagoon v8, 13 Dec: the coherence lead's offline key-frame rig): --glb <path> [--glb_level 1]
## [--manifest <dress json>]: every drawn colony at detail level glb_level (clamped to its chain), vertex colours as baked, no collision,
## in the manifest's layout frame (DressCell.anchor_xform undone: glTF y up = layout z up, glTF -z = layout y forward; Blender's
## importer turns that into x right, y forward, z up).
var _glb_st: SurfaceTool = null
var _glb_n := 0
var _glb_row := []
var _glb_rows := []     # --glb_rows <json>: [cell, row, mesh, level, triangles] per colony in the GLB's triangle order (which colony is a triangle of)
var _glb_inv := Transform3D.IDENTITY
var _glb_cams: Array[Vector3] = []
var _glb_lv := {}
func _glb_add(name: String, xf: Transform3D, tone := 1.0, desat := 0.0, tint := Color(1, 1, 1)) -> void:
	if _glb_st == null:
		_glb_st = SurfaceTool.new(); _glb_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if String(args.get("manifest", "")) != "":
			var d := DressCell.new(); d.setup(String(args.manifest), ""); _glb_inv = d.anchor_xform.affine_inverse()
			for key in ["cams", "cams_v8"]:     # camera spots in the GLB frame: layout (x, y, z) -> (x, z, -y)
				for cn in (d.manifest.get(key, {}) as Dictionary).values(): _glb_cams.append(Vector3(cn.at[0], cn.at[2], -cn.at[1]))
			d.free()
	var ent: Dictionary = lib.meshes[name]
	var lv := String(args.get("glb_level", "1"))
	var want := 0
	if lv == "near":     # rig GLB (coherence lead r3: level 1 showed facets at 3-5 m): level 0 within 8 m of a manifest camera, 1 within 20 m, else 2
		var o: Vector3 = _glb_inv * xf.origin; var dmin := 1e9
		for c in _glb_cams: dmin = minf(dmin, o.distance_to(c))
		want = 0 if dmin < 8.0 else (1 if dmin < 20.0 else 2)
		_glb_lv[want] = int(_glb_lv.get(want, 0)) + 1
	else: want = int(lv)
	var l := mini(want, (ent.chain as Array).size() - 1)
	var m := _mesh(name, l)
	if m == null: return
	var dk := String(args.get("drape", "")).split(",", false)
	for k in dk:
		if name.begins_with(k + "_t"): m = _drape(m, xf); break
	if tone != 1.0 or desat != 0.0 or tint != Color(1, 1, 1): m = _toned(m, tone, desat, tint)
	for si in m.get_surface_count(): _glb_st.append_from(m, si, _glb_inv * xf)     # baked into the vertices (no node transform to honour)
	_glb_n += 1
	var nt := 0
	for si in m.get_surface_count(): nt += (m.surface_get_array_index_len(si) if m.surface_get_array_index_len(si) > 0 else m.surface_get_array_len(si)) / 3
	_glb_rows.append(_glb_row + [name, l, nt])

## TONE (optional row fields 9-10: value multiplier, desaturation 0-1; 11-13: RGB tint = colour variation within a species (lead v076 pair: one
## cluster toward violet, one toward teal); Reef life lagoon v8 14 Dec, lead v074 pair ask 2): photoacclimation. A colony
## in a niche or under a ledge holds more pigment per area (zooxanthellae and chlorophyll rise as light falls: Falkowski & Dubinsky 1981), so it
## reads darker and less bright than the same species in sun. GLB only; rows without the fields are untouched (byte-identical builds).
func _toned(m: Mesh, tone: float, desat: float, tint := Color(1, 1, 1)) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var a := m.surface_get_arrays(si)
		var cs = a[Mesh.ARRAY_COLOR]
		if cs is PackedColorArray and (cs as PackedColorArray).size() > 0:
			var c2 := PackedColorArray(); c2.resize(cs.size())
			for i in cs.size():
				var c: Color = cs[i]; var l := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
				c2[i] = Color(lerpf(c.r, l, desat) * tone * tint.r, lerpf(c.g, l, desat) * tone * tint.g, lerpf(c.b, l, desat) * tone * tint.b, c.a)
			a[Mesh.ARRAY_COLOR] = c2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out

## DRAPE (--drape "crust,cup_coral,wall_plates", lagoon v8 r7b, 13 Dec): an encruster grows over its host, it does not sit on it as a rigid
## disc; seated at the lowest rock under its foot, a rigid crust on a rounded tier rim had 41 % of its vertices inside the rock (buried bar 15 %).
## Here the rock under the colony is sampled on a 17 x 17 grid in its base plane (ray along the seat normal, the hit nearest the plane) and every
## vertex rides the rock offset at its footprint (bilinear; |offset| <= 0.3 m, holes take the mean): the sheet follows the host, its own
## thickness and relief kept. GLB only (the game cells keep the rigid mesh until the maker grows encrusters on the real host).
var _drape_n := 0
func _drape(m: ArrayMesh, xf: Transform3D) -> ArrayMesh:
	var s := xf.basis.y.length(); var n := xf.basis.y / s; var o := xf.origin
	var t := xf.basis.x.normalized(); var u := t.cross(n).normalized(); t = n.cross(u).normalized()
	var ab := m.get_aabb(); var rad := s * maxf(maxf(absf(ab.position.x), absf(ab.end.x)), maxf(absf(ab.position.z), absf(ab.end.z))) + 0.05
	var tris := []
	for gx in range(floori((o.x - rad - 0.6) / 2.0), floori((o.x + rad + 0.6) / 2.0) + 1):
		for gz in range(floori((o.z - rad - 0.6) / 2.0), floori((o.z + rad + 0.6) / 2.0) + 1):
			var tr = _tri_hash.get(Vector2i(gx, gz))
			if tr == null: continue
			var f: Array = tr
			for i in range(0, f.size(), 3):
				var cc: Vector3 = (f[i] + f[i + 1] + f[i + 2]) / 3.0
				if cc.distance_to(o) < rad + 0.8: tris.append_array([f[i], f[i + 1], f[i + 2]])
	if tris.is_empty(): return m
	const G := 16
	var off := PackedFloat32Array(); off.resize((G + 1) * (G + 1)); var ok := PackedByteArray(); ok.resize((G + 1) * (G + 1))
	var sum := 0.0; var cnt := 0
	for j in G + 1:
		for i in G + 1:
			var q := o + n * (ab.position.y * s) + t * (-rad + 2.0 * rad * i / G) + u * (-rad + 2.0 * rad * j / G)     # the mesh's lowest plane (its foot skirt) meets the rock
			var a := q + n * 0.4; var b := q - n * 0.4; var best := 1e9; var bo := 0.0
			for k in range(0, tris.size(), 3):
				var h = Geometry3D.segment_intersects_triangle(a, b, tris[k], tris[k + 1], tris[k + 2])
				if h == null: continue
				var d: float = (h - q).dot(n)
				if absf(d) < best: best = absf(d); bo = d
			var id := j * (G + 1) + i
			if best < 0.31: off[id] = bo; ok[id] = 1; sum += bo; cnt += 1
	if cnt < 4: return m
	for id in off.size():     # a hole takes its nearest sampled node (a mean-filled hole drew a flat dark square, r7f wide)
		if ok[id] == 1: continue
		var bi := -1; var bd := 1e9
		for jd in off.size():
			if ok[jd] == 0: continue
			var dd2 := float((id % (G + 1) - jd % (G + 1)) ** 2 + (id / (G + 1) - jd / (G + 1)) ** 2)
			if dd2 < bd: bd = dd2; bi = jd
		off[id] = off[bi]
	var inv_s := 1.0 / s
	var out := ArrayMesh.new()
	for si in m.get_surface_count():
		var arr := m.surface_get_arrays(si); var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for vi in v.size():
			var w := xf * v[vi] - o
			var fx := clampf((w.dot(t) + rad) / (2.0 * rad) * G, 0.0, G - 0.001); var fy := clampf((w.dot(u) + rad) / (2.0 * rad) * G, 0.0, G - 0.001)
			var i0 := int(fx); var j0 := int(fy); var ax := fx - i0; var ay := fy - j0
			var dd := lerpf(lerpf(off[j0 * (G + 1) + i0], off[j0 * (G + 1) + i0 + 1], ax), lerpf(off[(j0 + 1) * (G + 1) + i0], off[(j0 + 1) * (G + 1) + i0 + 1], ax), ay)
			v[vi] += Vector3(0.0, (dd + 0.004) * inv_s, 0.0)
		arr[Mesh.ARRAY_VERTEX] = v
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_drape_n += 1
	return out

func _glb_write(path: String) -> void:
	if _glb_st == null: return
	var mesh := _glb_st.commit()
	var root := Node3D.new(); root.name = "reef_v8"
	var mi := MeshInstance3D.new(); mi.name = "reef_colonies"; mi.mesh = mesh
	root.add_child(mi)
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_scene(root, st)
	var err := doc.write_to_filesystem(st, path)
	if String(args.get("glb_rows", "")) != "":
		var fr := FileAccess.open(String(args.glb_rows), FileAccess.WRITE); fr.store_string(JSON.stringify(_glb_rows)); fr.close()
	print("REEF_GLB %s colonies %d tris %d err %d levels %s draped %d" % [path, _glb_n, mesh.get_faces().size() / 3, err, JSON.stringify(_glb_lv), _drape_n])
	root.free()

## The test's R1 gap for one colony (1e9 = no surface met: the test skips those too).
## How a colony sits on its seat: rays along its seat normal (from 0.5 m out to 1 m in) at the centre and 6 points at 0.3 r round
## it, on the live ground + rock lod0. Returns [best gap (m, 1e9 = no surface under any ray), rays touching (|gap| <= tol)].
## 19 Dec (Gary: "why are the corals floating / and not rooted on surfaces"): the check used to keep the best ray only and kept a colony
## when NO ray hit anything (1e9 passed as "no data"): 125 of the v080 colonies had no surface under them at all, ~100 more touched
## with one ray on a lip. Now a colony needs most of its foot on the surface (_build_cell: SEAT_RAYS_MIN of 7).
func _seat_gap(p: Vector3, n: Vector3, r: float) -> Array:
	var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t)
	var best := 1e9; var touch := 0; var tol := 0.03 + 0.1 * r
	for q in 7:
		var o := p
		if q > 0: o += (t * cos(q * TAU / 6.0) + u * sin(q * TAU / 6.0)) * 0.3 * r
		var a := o + n * 0.5; var b := o - n * 1.0
		var lo := a.min(b); var hi := a.max(b); var dmin := 1e9
		for gx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
			for gz in range(floori(lo.z / 2.0), floori(hi.z / 2.0) + 1):
				var tr = _tri_hash.get(Vector2i(gx, gz))
				if tr == null: continue
				var f: Array = tr
				for i in range(0, f.size(), 3):
					var h = Geometry3D.segment_intersects_triangle(a, b, f[i], f[i + 1], f[i + 2])
					if h != null: dmin = minf(dmin, a.distance_to(h))
		if dmin < 1e8:
			best = minf(best, dmin - 0.5)
			if dmin - 0.5 <= tol: touch += 1      # sunk (negative gap) counts: SurfGrow buries up to .6 r on purpose
	return [best, touch]

## WHOLE FOOT (22 Dec, library entries with a "foot": the coral kit): how far the ground lies under the worst of 25 points of the foot (middle, 12 at half its radius, 12 at its
## rim), along the seat normal; 1e9 = a point with nothing under it. The foot reaches `depth` under the seat, so up to that the colony stands in the rock all round.
var _foot_mid := 0.0      # the middle one of those 25 (negative = the seat lies that deep IN the rock)
func _foot_gap(p: Vector3, n: Vector3, foot: float) -> float:
	var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t); var worst := -1e9; var mids := []
	for q in 25:
		var o := p if q == 0 else p + (t * cos(q * TAU / 12.0) + u * sin(q * TAU / 12.0)) * foot * (0.5 if q < 13 else 1.0)
		var h = _surface_hit(o, n, foot + 0.05, foot + 0.1)
		if h == null: return 1e9
		worst = maxf(worst, (o - h).dot(n)); mids.append((o - h).dot(n))
	mids.sort(); _foot_mid = mids[12]
	return worst

const RESEAT_UP_MIN := 0.94      # cos 20 deg
const RESEAT_LEDGE_NY := 0.7
var _hit_n := Vector3.UP
var _bare := []        # --bare <file.json>: where the game's own ground left a part of a foot bare (tests/test_lagoon_reef.gd --bare_out), in metres; those colonies are left out
var _dropped := []     # --dropped_out <file.json>: [cell, row] of every colony the foot check dropped (compose tools re-place them)

## The surface point under o along -n (segment o + 0.5 n .. o - 1 n on the seat hash), or null.
func _surface_hit(o: Vector3, n: Vector3, up := 0.5, down := 1.0):
	var a := o + n * up; var b := o - n * down
	var lo := a.min(b); var hi := a.max(b); var best = null; var dmin := 1e9
	for gx in range(floori(lo.x / 2.0), floori(hi.x / 2.0) + 1):
		for gz in range(floori(lo.z / 2.0), floori(hi.z / 2.0) + 1):
			var tr = _tri_hash.get(Vector2i(gx, gz))
			if tr == null: continue
			var f: Array = tr
			for i in range(0, f.size(), 3):
				var h = Geometry3D.segment_intersects_triangle(a, b, f[i], f[i + 1], f[i + 2])
				if h != null and a.distance_to(h) < dmin:
					dmin = a.distance_to(h); best = h
					_hit_n = (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).normalized()
	return best

## A seat near p (same surface, along the seat plane) where the colony's whole foot passes _seat_gap, or null (see _build_cell).
func _reseat(p: Vector3, n: Vector3, r: float, gap: float):
	# gc096 (20 Dec, lost): unrestricted re-seat kept lip colonies leaning out over water and wall colonies that read as stickers.
	# Only an upright colony (axis within ~20 deg of up) moves, and only onto a ledge top (surface normal y > .7).
	if n.y < RESEAT_UP_MIN: return null
	var t := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized(); var u := n.cross(t)
	var sink := minf(gap, 0.0)     # keep the colony's own burial (SurfGrow sinks up to .6 r)
	for step in [0.25, 0.5, 0.75]:
		for k in 8:
			var o: Vector3 = p + (t * cos(k * TAU / 8.0) + u * sin(k * TAU / 8.0)) * float(step) * r
			var h = _surface_hit(o, n)
			if h == null or absf(_hit_n.y) < RESEAT_LEDGE_NY: continue
			var q: Vector3 = h + n * sink
			var sg := _seat_gap(q, n, r)
			if float(sg[0]) <= 0.02 and int(sg[1]) >= SEAT_RAYS_MIN: return q
	return null

func _build_cell(key: String, cols: Array, w: WorldHeight) -> Dictionary:
	var c := CellStreamer.coords(key)
	var x0 := c.x * 64.0; var z0 := c.y * 64.0
	var live: Dictionary = _flat_mesh(x0, z0, 2.0) if _flat else TerrainMesher.build(w, x0, z0, 64.0, 2.0, 0.0, null)
	_seat_hash(w, x0, z0)
	var coarse: Dictionary = _flat_mesh(x0, z0, 8.0) if _flat else TerrainMesher.build(w, x0, z0, 64.0, 8.0, 0.0, null)
	var sy := w.surface_y
	var cen_c := Vector3(x0 + 32.0, sy, z0 + 32.0)     # every MultiMesh of the cell sits here; instance rows are relative to it
	var root := Node3D.new(); root.name = "Reef_%s" % key.replace(",", "_")
	root.set_script(load("res://world_dress/reef_cell.gd"))
	var shapes: Array[Shape3D] = []; var shape_of := {}
	var unit := SphereShape3D.new(); unit.radius = 1.0; shapes.append(unit)
	var hard_by := {}; var soft_by := {}      # 16 m chunk -> rows (ReefCell fills the chunks nearest the eye first)
	var groups := {}     # tier|mesh -> {t, name, ids}
	var pos := PackedVector3Array(); var nrms := PackedVector3Array(); var rads := PackedFloat32Array(); var kids := PackedInt32Array(); var fzs := PackedFloat32Array(); var knames := []; var feet := PackedVector2Array(); var rows := []; var seen := PackedInt32Array(); var any_col := false; var ol_mesh := PackedInt32Array(); var ol_rs := PackedFloat32Array(); var ol_s := PackedFloat32Array(); var ol_names := []   # the cell's colonies: seat, radius, buffer row
	var lib2: bool = lib.has("classes")
	var nvar := int(lib.get("variants", 1))
	counts_stretch = [0, 0, 0]
	var tris := [0, 0, 0, 0, 0]
	var counts := {"colonies": cols.size(), "rigid": 0, "soft": 0, "tiers": [0, 0, 0, 0, 0], "dy_max": 0.0, "on_rock": 0}
	if args.get("outline", "1") != "0" and lib.has("classes"): _outline_pass(cols, sy)
	stretch_capped = 0
	for idx in cols.size():
		var r: Array = cols[idx]
		var pl := _place(idx, r, sy)
		if pl.is_empty(): continue
		var kind: String = pl.kind; var rad: float = pl.rad; var p: Vector3 = pl.p; var n_sg: Vector3 = pl.n
		var name: String = pl.name; var wkey: String = pl.wkey; var ent: Dictionary = pl.ent; var rs: Basis = pl.rs; var s: float = pl.s
		counts_stretch[0] += 1
		if absf(log(s)) > log(1.25): counts_stretch[1] += 1
		if s > 1.6: counts_stretch[2] += 1
		# to Godot (x, z, -y)
		var gx := _g(rs * Vector3(1, 0, 0)); var gy := _g(rs * Vector3(0, 0, 1)); var gz := _g(rs * Vector3(0, -1, 0))
		var basis := Basis(gx, gy, gz).scaled(Vector3.ONE * s)
		var ly := _tri_y(live.heights, live.n, 2.0, x0, z0, p.x, p.z)
		# round 5: a colony seated on World Maker's 3-D rock (its seat clear of the drawn live ground) does not ride the ground's morph: rock does not morph
		var dy := 0.0 if absf(p.y - ly) > ROCK_CLEAR_M else _tri_y(coarse.heights, coarse.n, 8.0, x0, z0, p.x, p.z) - ly
		if absf(p.y - ly) > ROCK_CLEAR_M: counts.on_rock += 1
		counts.dy_max = maxf(counts.dy_max, absf(dy))
		var ng := _g(n_sg)
		var sg: Array = _seat_gap(p, ng, rad) if args.get("seatcheck", "1") != "0" else [0.0, 7]
		var sgap: float = sg[0]
		if (sgap > 0.02 or int(sg[1]) < SEAT_RAYS_MIN) and args.get("reseat", "0") == "1" and sgap < 1e8:
			# 20 Dec (engine gap: gate coral 54 % of Blender; 18 % of the gate's visible reef area was dropped, ~90 % of it "on a lip":
			# seated, but fewer than 4 of 7 foot rays on rock): slide the colony back onto its surface instead of dropping it. Up to
			# 0.75 r in 8 directions along its seat plane, re-seated on the surface under the new spot with the same sink; the first
			# spot whose whole foot passes the same check wins. Orientation and size stay.
			var p2 = _reseat(p, ng, rad, sgap)
			if p2 != null:
				p = p2; sg = _seat_gap(p, ng, rad); sgap = sg[0]; counts.reseated = int(counts.get("reseated", 0)) + 1
		if sgap > 0.02 or int(sg[1]) < SEAT_RAYS_MIN:     # off its seat, nothing under it, or hanging off a lip
			counts.dropped_floating = int(counts.get("dropped_floating", 0)) + 1
			if String(args.get("dropped_out", "")) != "": _dropped.append([key, idx])
			continue
		if ent.has("foot") and args.get("seatcheck", "1") != "0":
			var fd := float(ent.foot[1]) * s; var fw := _foot_gap(p, ng, float(ent.foot[0]) * s)
			if fw > fd:
				counts.dropped_foot = int(counts.get("dropped_foot", 0)) + 1
				if String(args.get("dropped_out", "")) != "": _dropped.append([key, idx])
				continue
			# not drowned (v113: a tenth of the colonies stood half to a whole foot radius under the stone, so stems came out of bare rock like pegs): raised along its normal until
			# the middle of the foot is level with the stone and its flare shows, as far as the foot's lowest side stays in the rock
			# (an 18th value in the row = stand.py has looked at the real mesh there and says how far to raise it, less than nothing = deeper)
			p += ng * (float(r[17]) if r.size() > 17 else maxf(0.0, minf(-_foot_mid, 0.9 * fd - fw)))
			if _bare.any(func(b): return p.distance_to(Vector3(b[0], b[1], b[2])) < 0.002):
				counts.dropped_bare = int(counts.get("dropped_bare", 0)) + 1
				if String(args.get("dropped_out", "")) != "": _dropped.append([key, idx])
				continue
		var me := pos.size()
		# --lift_skirt 1 (lagoon v8, 13 Dec): the maker's mesh reaches below its origin (a foot skirt, ~4 cm on a 17 cm brain = 23 % of its height)
		# and the seat sinks 1 cm, so a low dome had ~30 % of its vertices in the rock (coherence lead: <= 15 %). Lifted along the seat normal by
		# the skirt less 1 cm; the seat (collision, checks) stays where SurfGrow put it. Never for a mesh with a foot of its own (the coral kit): its foot belongs IN the rock,
		# and this lift, measured straight down on a tilted mesh, had raised every sloping colony clear off its seat (v112, 'cut stumps hang over the shoulder').
		var pd := p
		if String(args.get("lift_skirt", "0")) == "1" and not ent.has("foot"):
			var m0 := _mesh(name, 0)
			if m0: pd = p + ng * maxf(0.0, -m0.get_aabb().position.y * s - 0.01)
		var xf := Transform3D(basis, pd - cen_c)
		pos.append(p); rads.append(rad); nrms.append(ng); feet.append(Vector2(ent.foot[0], ent.foot[1]) * s if ent.has("foot") else Vector2.ZERO)
		if String(args.get("glb", "")) != "":
			_glb_row = [key, idx]
			_glb_add(name, Transform3D(basis, pd), float(r[8]) if r.size() > 8 else 1.0, float(r[9]) if r.size() > 9 else 0.0, Color(float(r[10]), float(r[11]), float(r[12])) if r.size() > 12 else Color(1, 1, 1))
		seen.append(int(r[15]) if r.size() > 15 else ReefCell.ALL_ROUND)
		if not kind in knames: knames.append(kind)
		kids.append(knames.find(kind)); fzs.append(float(fuse.get(kind, 0.0)))
		if not name in ol_names: ol_names.append(name)
		ol_mesh.append(ol_names.find(name)); ol_s.append(s)
		for q in [rs.x, rs.y, rs.z]: ol_rs.append_array([q.x, q.y, q.z])
		# 18 Dec: the row's TONE x RGB tint (fields 9, 11-13) rides as the MultiMesh instance colour (Godot multiplies it into COLOR), so game
		# cells draw the colours the blind rounds judged on the GLB (cells_v080 drew raw lib blue: in-game critic "near-black clumps").
		# Desaturation (field 10) has no per-instance slot left in the cells (custom = r, dy, tone, light): GLB only.
		var tn := float(r[8]) if r.size() > 8 else 1.0
		var tc := Color(float(r[10]), float(r[11]), float(r[12])) if r.size() > 12 else Color(1, 1, 1)
		if r.size() > 8 and (tn != 1.0 or tc != Color(1, 1, 1)): any_col = true
		rows.append(PackedFloat32Array([xf.basis.x.x, xf.basis.y.x, xf.basis.z.x, xf.origin.x, xf.basis.x.y, xf.basis.y.y, xf.basis.z.y, xf.origin.y,
			xf.basis.x.z, xf.basis.y.z, xf.basis.z.z, xf.origin.z, tn * tc.r, tn * tc.g, tn * tc.b, 1.0, rad, dy, (50.0 if lib.get("stone_feet", false) else 10.0) + float(r[13]) if r.size() > 13 else 0.0, float(r[14]) if r.size() > 14 else 1.0]))     # colour; custom: r, morph dy, 10 + tone, 50 + tone from a library with stone feet (look/coral_tones.gdshaderinc), how light
		var wins := _wins_of(wkey)
		for t in wins.size():
			var wd := ReefCell.window(wins[t], rad)
			if wd.y <= wd.x: continue
			# the last two levels (a few px, past the density row) draw the class's first seed: every seed there would be one more draw
			# call per level and one more node per cell (round 2: 1,528 MultiMeshes = 4 ms to add a cell)
			# The coral kit (entries with a foot) has levels of its own for every seed and only 2-3 seeds, so it keeps them: a young finger drawn as another one was the last loss made_vs_drawn found (22 Dec)
			var mname := name if t < wins.size() - 2 or ent.has("foot") else "%s_v0" % wkey
			var ck := "%d|%s" % [t, mname]
			if not groups.has(ck): groups[ck] = {"t": t, "name": mname, "ids": PackedInt32Array(), "win": wins[t]}
			groups[ck].ids.append(me)
			counts.tiers[t] += 1
		# collision from the colony's own form
		if rad < RIGID_R or kind in NO_HULL: continue
		if kind in SOFT:
			var cc := p + _g(n_sg) * float(ent.H) * s * 0.5
			var sk := Vector2i(floori(p.x / FILL_M), floori(p.z / FILL_M))
			if not soft_by.has(sk): soft_by[sk] = PackedFloat32Array()
			soft_by[sk].append_array([cc.x, cc.y, cc.z, maxf(rad * DRAW * 0.8, 0.05), 0.0]); counts.soft += 1
		else:
			var hname := "%s_v0" % wkey      # one hull per size class (its first seed's far form): fewer shapes for the physics server to build
			if not shape_of.has(hname):
				_mesh(hname, (lib.meshes[hname].chain as Array).size() - 1)
				var cv := ConvexPolygonShape3D.new(); cv.points = hulls[hname]; shape_of[hname] = shapes.size(); shapes.append(cv)
			var hk := Vector2i(floori(p.x / FILL_M), floori(p.z / FILL_M))
			if not hard_by.has(hk): hard_by[hk] = PackedFloat32Array()
			hard_by[hk].append_array([basis.x.x, basis.x.y, basis.x.z, basis.y.x, basis.y.y, basis.y.z, basis.z.x, basis.z.y, basis.z.z, p.x, p.y, p.z, float(shape_of[hname])])
			counts.rigid += 1
	var hard_xf := PackedFloat32Array(); var soft_xf := PackedFloat32Array(); var fill_chunks := PackedFloat32Array()
	var keys := {}
	for k2 in hard_by: keys[k2] = true
	for k2 in soft_by: keys[k2] = true
	for k2 in keys:     # chunk centre x z, then where its hard and soft rows end
		hard_xf.append_array(hard_by.get(k2, PackedFloat32Array())); soft_xf.append_array(soft_by.get(k2, PackedFloat32Array()))
		fill_chunks.append_array([(k2.x + 0.5) * FILL_M, (k2.y + 0.5) * FILL_M, hard_xf.size() / 13, soft_xf.size() / 5])
	var nmmi := 0
	var d_mm: Array[MultiMesh] = []; var d_ids: Array[PackedInt32Array] = []; var d_src: Array[PackedFloat32Array] = []
	var d_win := PackedVector3Array(); var d_tier := PackedInt32Array(); var d_tsq := PackedVector2Array()
	for ck in groups:
		var gr: Dictionary = groups[ck]
		var t: int = gr.t
		var mesh := _mesh(gr.name, t)
		var src := PackedFloat32Array()
		for q in (gr.ids as PackedInt32Array):     # 20 floats a row with colours (a cell with any toned row), else the 16 of before (byte-identical cells)
			var rw: PackedFloat32Array = rows[q]
			src.append_array(rw if any_col else rw.slice(0, 12) + rw.slice(16, 20))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = any_col; mm.use_custom_data = true; mm.mesh = mesh
		mm.instance_count = 0      # ReefCell sizes it and fills only the instances in range (its worker picks them)
		d_mm.append(mm); d_ids.append(gr.ids); d_src.append(src); d_win.append(gr.win); d_tier.append(t); nmmi += 1
		tris[t] += mesh.get_faces().size() / 3 * gr.ids.size()
		# sqrt(triangles) of this level and the next (0 = last): ReefCell's shading floor (19 Dec), baked so adding a cell reads no mesh
		var tn := 0.0 if (gr.win as Vector3).z > 0.5 else sqrt(_mesh(gr.name, t + 1).get_faces().size() / 3.0)
		var fk := FORM_K if lib.meshes[gr.name].has("foot") else 1.0      # the coral kit measures every level's ROUNDNESS against its fine skin (kit_library.py FORM), so ReefCell's guess from the triangle count may be that much looser
		d_tsq.append(Vector2(sqrt(mesh.get_faces().size() / 3.0), tn) * fk)
	root.set("seat", pos); root.set("seat_n", nrms); root.set("radius", rads); root.set("seen_from", seen); root.set("foot", feet); root.set("kind", kids); root.set("fuse", fzs); root.set("ol_mesh", ol_mesh); root.set("ol_rs", ol_rs); root.set("ol_s", ol_s); root.set("ol_names", PackedStringArray(ol_names))
	root.set("draw_mm", d_mm); root.set("draw_ids", d_ids); root.set("draw_src", d_src); root.set("draw_win", d_win); root.set("draw_tier", d_tier); root.set("draw_tsq", d_tsq); root.set("centre", cen_c)
	root.set("shapes", shapes); root.set("hard_xf", hard_xf); root.set("soft_xf", soft_xf); root.set("fill_chunks", fill_chunks)
	for nd in root.find_children("*", "", true, false): nd.owner = root
	var ps := PackedScene.new(); ps.pack(root)
	var path := String(args.out).path_join("%s.scn" % key.replace(",", "_"))     # binary: the instance buffers in text were 8 MB a cell
	var err := ResourceSaver.save(ps, path)
	root.free()
	counts.mmi = nmmi; counts.tris_if_all_shown = tris; counts.file = path; counts.err = err
	counts.outline = outline_report; counts.colonies = pos.size(); counts.stretch_capped = stretch_capped; counts.seat_rays_min = SEAT_RAYS_MIN if args.get("seatcheck", "1") != "0" else 0
	counts.stretch = {"colonies": counts_stretch[0], "outside_0_8_1_25": counts_stretch[1], "over_1_6": counts_stretch[2]}     # critique r2 checks: <= 10 % outside, none over 1.6x
	counts.bytes = FileAccess.get_file_as_bytes(path).size()
	print("REEF_CELL ", key, " ", JSON.stringify(counts))
	return counts

static func _g(v: Vector3) -> Vector3: return Vector3(v.x, v.z, -v.y)
