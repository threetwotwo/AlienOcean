## 0.2.0 (22 Dec, floating corals): R1g seats the layout as the game does (tools/reef/game_ground.gd) and measures every colony's foot against the drawn rock,
## plates and sand: a layout or floor change that moves the rocks fails here until the reef follows (tools/reef/ride.py). Planted fault inside: the
## reef lifted 10 cm must fail.
## Lagoon reef budget 0.1.0 (reef life thread, 18 Dec 2026; gap 6 of the in-game critique: the game lagoon is ~70 % bare sand, the lever is
## the v8 reef in the game). The flat-world reef cells (tools/reef/build_cells.gd --world flat --manifest lagoon_v8) drawn at the game's
## own budget rows of tests/test_reef_cell.gd, at every camera of the dress manifest (all cells at once: the lagoon is one place):
##   R6 triangles given <= 1.5M, drawn <= 700k, draw calls <= 450 (worst camera); R7 main-thread add <= 1 ms a cell, file <= 6 MB.
## R1 is the build's own seat check on the ground it was GIVEN (build_cells drops floaters); R1g is the ground the game draws.
## R1i (23 Dec): no coral reaches the water surface, which would slice its top flat (the blue fan of the girl's pictures, reef v113: 8 did).
## No game, no renderer frames: it runs without the 9-11 GB game render (cloud lavapipe OOMs with game + reef).
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_lagoon_reef.gd -- \
##        --cells res://assets/world/reef/cells_lagoon_v8 --lib res://assets/world/reef/lib_garden7 --manifest res://world_dress/lagoon_v8.json
extends SceneTree

const FLOAT_M := 0.03      # a foot this far over the ground reads as floating
const FLOAT_MAX := 0.01    # share of colonies allowed to
const UNDER := 0.10        # a coral's top stays this far under the still water: half the 9 cm swell and a hand's width, or the surface slices it flat (R1i)
const YAW := 0.92806851863861
const ANCHOR := Vector2(24.0, 20.0)
var args := {"cells": "res://assets/world/reef/cells_lagoon_v8", "lib": "res://assets/world/reef/lib_garden7", "manifest": "res://world_dress/lagoon_v8.json"}
var fails := 0

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

static func to_world(v: Array) -> Vector3:   # key-frame layout frame (x, y, z up) -> world (the anchor and yaw of the lagoon dressing)
	var c := cos(-YAW); var s := sin(-YAW)
	var u := float(v[0]); var w := -float(v[1])
	return Vector3(ANCHOR.x + c * u - s * w, float(v[2]), ANCHOR.y + s * u + c * w)

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	ReefCell.MATS = [String(args.lib).path_join("reef.tres")]
	_run.call_deferred()

func _grounded(cells: Array[ReefCell]) -> void:
	var g := await ReefGameGround.build(self, String(args.manifest), "res://assets/world/lagoon_keyframe")
	if g == null: check("R1g the game's ground builds", false, "see the error above"); return
	await g.solid(self)
	var space := root.get_world_3d().direct_space_state
	var n := 0; var over := 0; var lifted := 0; var worst := []; var feet := 0; var bare := []; var bare10 := 0; var bare_at := []; var deep := []; var deep_low := 0
	for c in cells:
		for i in c.seat.size():
			var p := c.global_transform * c.seat[i]; var nn := c.seat_n[i].normalized(); var r: float = c.radius[i]
			var d := g.gap(space, p, nn, r); n += 1
			if d > FLOAT_M: over += 1; worst.append([snappedf(d, 0.01), String(c.name), i])
			if g.gap(space, p + Vector3.UP * 0.10, nn, r) > FLOAT_M: lifted += 1
			var sand := g.buried(space, p + nn * 0.01)
			if sand > 0.03: deep.append([snappedf(sand, 0.01), String(c.name), i])
			if g.buried(space, p + nn * 0.01 + Vector3.DOWN) > 0.03: deep_low += 1
			if i < c.foot.size() and c.foot[i].x > 0.0:      # R1f the whole foot: rock under every part of it, nearer than the foot is deep
				feet += 1; var fg := g.foot_gap(space, p, nn, c.foot[i].x)
				if fg > c.foot[i].y + 0.01: bare.append([snappedf(fg - c.foot[i].y, 0.01), String(c.name), i]); bare_at.append([p.x, p.y, p.z])
				if g.foot_gap(space, p + nn * 0.10, nn, c.foot[i].x) > c.foot[i].y + 0.01: bare10 += 1
	worst.sort_custom(func(a, b): return a[0] > b[0])
	check("R1g colonies standing > 3 cm over the ground the game draws <= 1 %", n > 0 and over <= FLOAT_MAX * n, "%d of %d, worst [m, cell, row] %s" % [over, n, str(worst.slice(0, 5))])
	check("R1g planted fault: the reef lifted 10 cm is caught", lifted > FLOAT_MAX * n, "%d of %d" % [lifted, n])
	deep.sort_custom(func(a, b): return a[0] > b[0])
	check("R1h colonies seated under the sand: none", deep.is_empty(), "%d of %d, deepest [m, cell, row] %s" % [deep.size(), n, str(deep.slice(0, 5))])
	check("R1h planted fault: the reef sunk 1 m is caught", deep_low > n / 20, "%d of %d" % [deep_low, n])
	if args.has("bare_out"):      # for build_cells --bare: the game's ground has the last word on a foot (the skin's sand is coarser at a rock's foot)
		FileAccess.open(String(args.bare_out), FileAccess.WRITE).store_string(JSON.stringify(bare_at))
	if feet > 0:
		check("R1f colonies with a part of the foot over open water: none", bare.is_empty(), "%d of %d, worst [m, cell, row] %s" % [bare.size(), feet, str(bare.slice(0, 5))])
		check("R1f planted fault: the reef raised 10 cm off its seats is caught", bare10 > feet / 4, "%d of %d" % [bare10, feet])
	var tops := _tops(cells, g.dress, float(g.dress.manifest.get("water_z", 2.4)))
	var high := tops.filter(func(x): return x[0] > -UNDER)
	check("R1i corals reaching within %d cm of the water surface: none" % int(UNDER * 100), not tops.is_empty() and high.is_empty(), "%d of %d, highest [m over the water, mesh, place] %s" % [high.size(), tops.size(), str(tops.slice(0, 3))])
	check("R1i planted fault: the reef raised 10 cm is caught", tops.any(func(x): return x[0] + 0.10 > -UNDER), "%d" % tops.filter(func(x): return x[0] + 0.10 > -UNDER).size())
	g.lagoon.queue_free()

## R1i: the highest drawn point of every colony (its close mesh) and of every hand-placed coral, as [m over the still water, name, world position]
func _tops(cells: Array[ReefCell], dress: DressCell, surf: float) -> Array:
	var out := []
	for c in cells:
		for e in c.draw_mm.size():
			if c.draw_tier[e] != 0: continue
			var pts := PackedVector3Array(); var mesh := c.draw_mm[e].mesh
			for si in mesh.get_surface_count(): pts.append_array(mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX])
			var src := c.draw_src[e]; var ids := c.draw_ids[e]
			if ids.is_empty(): continue
			var w := src.size() / ids.size()                 # floats a colony; the first 12 are its 3 x 4 transform
			for k in ids.size():
				var o := k * w; var t := -INF
				for v in pts: t = maxf(t, src[o + 4] * v.x + src[o + 5] * v.y + src[o + 6] * v.z)
				out.append([snappedf(t + src[o + 7] + c.centre.y - surf, 0.01), mesh.resource_path.get_file(), (c.global_transform * c.seat[ids[k]]).snappedf(0.1)])
	for it in dress.items:
		if it.kind != "coral": continue
		var t := -INF
		for mi in (it.node as Node3D).find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = mi.global_transform
			for v in mi.mesh.get_faces(): t = maxf(t, (xf * v).y)
		if t > -INF: out.append([snappedf(t - surf, 0.01), String(it.p), (it.node as Node3D).global_position.snappedf(0.1)])
	out.sort_custom(func(a, b): return a[0] > b[0])
	return out

func _run() -> void:
	var cells: Array[ReefCell] = []
	var worst_add := 0.0; var worst_mb := 0.0; var cols := 0
	for f in DirAccess.get_files_at(args.cells):
		if not f.ends_with(".scn"): continue
		var p := String(args.cells).path_join(f)
		worst_mb = maxf(worst_mb, FileAccess.get_file_as_bytes(p).size() / 1048576.0)
		var c := (load(p) as PackedScene).instantiate() as ReefCell
		var t0 := Time.get_ticks_usec(); root.add_child(c); var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if not cells.is_empty(): worst_add = maxf(worst_add, ms)   # the first cell of a session also loads the material
		cells.append(c); cols += (c.get("seat") as PackedVector3Array).size()
	print("cells %d colonies %d" % [cells.size(), cols])
	check("R7 main thread add (enter tree + ready) <= 1 ms a cell", worst_add <= 1.0, "worst %.2f ms" % worst_add)
	check("R7 file <= 6 MB", worst_mb <= 6.0, "%.2f MB" % worst_mb)
	# R1 rooted (19 Dec, Gary "why are the corals floating"): every cell was built with the foot check on (build_cells _seat_gap: at
	# least 4 of 7 rays along the seat normal touch rock or sand; a colony with nothing under it is dropped, not kept)
	var rep: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(String(args.cells).path_join("cells_report.json"))) if FileAccess.file_exists(String(args.cells).path_join("cells_report.json")) else {}
	var unrooted := []
	for k in rep.get("cells", {}):
		if int(rep.cells[k].get("seat_rays_min", 0)) < 4: unrooted.append(k)
	check("R1 every cell built with the rooted-foot check (>= 4 of 7 seat rays touch)", not rep.is_empty() and unrooted.is_empty(), "cells without it: %s" % str(unrooted))
	# R0 locked (19 Dec nightly red: v092 cells used 3 staghorn meshes the asset lock lacked, so a fresh fetch had null meshes):
	# every lib mesh the cells reference, and every cell file, is in assets.lock.json (the lock is what a clean checkout gets)
	var lock_txt := FileAccess.get_file_as_string("res://../../assets.lock.json")
	var unlocked := []
	for f in DirAccess.get_files_at(args.cells):
		if not f.ends_with(".scn"): continue
		var p := String(args.cells).path_join(f)
		for dep in ResourceLoader.get_dependencies(p):
			var path := dep.get_slice("::", 2) if dep.contains("::") else dep
			if path.begins_with("res://assets/") and not lock_txt.contains("engine/godot/" + path.trim_prefix("res://")): unlocked.append(path)
		if String(args.cells).begins_with("res://assets/world/reef/cells_lagoon_v8") and not lock_txt.contains("engine/godot/" + p.trim_prefix("res://")): unlocked.append(p)
	check("R0 every mesh the cells use is in assets.lock.json", not lock_txt.is_empty() and unlocked.is_empty(), "%d unlocked: %s" % [unlocked.size(), str(unlocked.slice(0, 6))])
	await _grounded(cells)
	await physics_frame
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args.manifest))
	# and every hand-placed piece the layout names (kf_brain_2_v113 was named and not locked in PR 463: a clean checkout drew nothing there)
	var no_lock := []
	for it in man.items:
		var pc := String(it.get("p", ""))
		if pc != "" and not lock_txt.contains("/" + pc + ".glb\""): no_lock.append(pc)
	check("R0b every piece the layout places is in assets.lock.json", no_lock.is_empty(), str(no_lock.slice(0, 6)))
	var cams: Dictionary = man.get("cams", {}).duplicate()
	for k in man.get("cams_v8", {}): cams[k] = man.cams_v8[k]
	var cam := Camera3D.new(); cam.far = 200.0; root.add_child(cam)
	var worst := {"sub": 0, "drawn": 0, "calls": 0}
	for k in cams:
		var cd: Dictionary = cams[k]
		var p := to_world(cd.at); var look := to_world(cd.look)
		cam.fov = float(cd.get("vfov", 50.0)); cam.look_at_from_position(p, look, Vector3.UP)
		var sub := 0; var drawn := 0; var calls := 0; var by_t := [0, 0, 0, 0, 0]
		for c in cells:
			c.pick_now(p, ReefCell.view_of(cam, ReefCell.TURN_DEG))
			for mi in c.draws():
				if not mi.visible: continue
				var mm: MultiMesh = mi.mm
				if mm.visible_instance_count == 0: continue
				var gxf: Transform3D = mi.xf
				var tr := mm.mesh.get_faces().size() / 3; var t := int(mi.tier)
				calls += 1; sub += tr * mm.visible_instance_count; by_t[t] += tr * mm.visible_instance_count
				for i in mm.visible_instance_count:
					var o := (gxf * mm.get_instance_transform(i)).origin
					var wd := ReefCell.window(mi.win, mm.get_instance_custom_data(i).r)
					var dd := o.distance_to(p)
					if dd >= wd.x and dd < wd.y and cam.is_position_in_frustum(o): drawn += tr
		print("  cam %-9s given %8d (by tier %s) drawn %7d calls %4d" % [k, sub, str(by_t), drawn, calls])
		worst.sub = maxi(worst.sub, sub); worst.drawn = maxi(worst.drawn, drawn); worst.calls = maxi(worst.calls, calls)
	check("R6 reef triangles given <= 1.5M", worst.sub <= 1500000, str(worst))
	# 0.3.0 (22 Dec, the dense garden reef): key frame lead: "700,000 in the key view is the new bar; bring the measured number and change the test in the same pull request with my word quoted"
	# and "raise the draw call bar to 450 in the same pull request, and write beside it that it is untimed on the Mac". Neither number has been timed on the Mac.
	check("R6 reef triangles drawn <= 700k", worst.drawn <= 700000, str(worst))
	check("R6 reef draw calls <= 450", worst.calls <= 450, str(worst))
	print("LAGOON REEF %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	# everything goes while the renderer still runs: quitting with the reef and its worker jobs alive left the renderer waiting for them at shutdown (80 minutes in the nightly run of 23 Dec)
	cam.free()
	for c in cells: c.free()
	cells.clear()
	for i in 4: await process_frame
	quit(1 if fails > 0 else 0)
