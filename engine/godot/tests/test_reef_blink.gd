## No coral blinks 0.1.0 (speed thread, 29 Dec 2026): Gary on a film: "there were major coral popping ins". Whole table corals were gone for a picture or two each time the lens changed or the camera went
## from her eyes to behind her: ReefCell told the GPU the new viewing distances at once and the corals that fit them later. Here the cell runs by its own _process, picture by picture, its worker as slow as it likes,
## and in every picture each coral in view must have a level that the GPU draws (its row is there, and its distance lies in that level's window).
##   BL1 the lens opens and closes (the camera held up, zoomed, put away)      BL2 she swims and turns, 1.5 m/s and 90 degrees a second at 24 pictures a second
##   BL3 the eye jumps: from her eyes to 2.5 m behind her, a cut to another place, a look the other way      BL4 a jump is rare: none of BL2's pictures needs the pick at once
##   --fault = the windows at once and nothing done about jumps, as until 29 Dec: BL1 and BL3 must fail.
## No renderer needed, a minute, nearly all of it loading. godot --headless --path . --script res://tests/test_reef_blink.gd [-- --fault]
extends SceneTree
const DIR := "res://sandboxes/calm_garden/"
var bad := 0; var cell: ReefCell; var cam := Camera3D.new(); var ended := {}      # colony -> how far its last level reaches, m
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

## Corals in the picture now that no level draws
func _gone() -> int:
	var eye := cell._eye(); var v := cell.view_of(cam, 0.0); var drawn := {}; var there := {}
	for m in cell.draw_mm.size():
		var mm: MultiMesh = cell.draw_mm[m]; if mm.visible_instance_count <= 0: continue
		var b: PackedFloat32Array = cell._picked[m][5][0]; var st := 20 if mm.use_colors else 16; var win: Vector3 = cell._win_on[m]
		for k in mm.visible_instance_count:
			var at := Vector3(b[k * st + 3], b[k * st + 7], b[k * st + 11]); var r := b[k * st + st - 4]; var l := at.distance_to(eye); there[at.snapped(Vector3.ONE * 0.001)] = true
			if l >= minf(win.x * r, ReefCell.END) and l < minf(win.y * r, ReefCell.END): drawn[at.snapped(Vector3.ONE * 0.001)] = true
	var n := 0
	for i in ended:
		var w: Vector3 = cell.seat[i] - eye; var l := w.length(); var z := w.dot(v[2]); if l > ended[i] - 0.6 or z < 0.3 or absf(w.dot(v[0])) > v[3] * z or absf(w.dot(v[1])) > v[4] * z: continue
		if drawn.has(cell.seat[i].snapped(Vector3.ONE * 0.001)): continue
		if not cell._on.is_empty() and not cell._on[4].is_empty() and cell._on[4][i] == 1: continue      # (behind a stone: tests/test_reef_behind.gd)
		if cell.seen_from.size() == cell.seat.size() and [eye, cell._last_eye, cell._on[0] if not cell._on.is_empty() else eye].any(func(e: Vector3) -> bool: return e.distance_to(cell.seat[i]) > ReefCell.HID_FROM - 0.6 and not (cell.seen_from[i] >> ReefCell.side_of(e - cell.seat[i])) & 1): continue      # (behind its own rock)
		n += 1; if "--tell" in OS.get_cmdline_user_args(): print("    gone %d: %.2f m, z %.2f x %.2f, last level to %.1f, eye %.2f from the pick's, hid now %s" % [i, l, z, w.dot(v[0]) / (v[3] * z), ended[i], eye.distance_to(cell._on[0]), not cell._hid.is_empty() and cell._hid[i] == 1])
	return n

func _step(eye: Vector3, look: Vector3, fov: float) -> int:
	cam.fov = fov; cam.look_at_from_position(eye, eye + look)
	cell._process(1.0 / 24.0); var n := _gone()
	await process_frame; return n
func _rest() -> void:
	for k in 400:
		cell._process(1.0 / 24.0); await process_frame
		if cell.idle(): return
func _sum(a: Array) -> String: return "%d pictures, %d with corals missing, at most %d corals" % [a.size(), a.filter(func(n): return n > 0).size(), a.max()]

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var fault := "--fault" in OS.get_cmdline_user_args(); if fault: ReefCell.win_late = true; ReefCell.jumps = false
	WorldRoot.declare_globals(); root.add_child(cam); cam.make_current()      # (nothing is drawn: what the cell last gave the GPU is what counts)
	var place := ScenePlace.new(); root.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false); ReefCell._eye_owner = cell.get_instance_id()
	cell.make_draws(-1.0)
	for m in cell.draw_mm.size(): for i in cell.draw_ids[m]: if cell.draw_win[m].z > 0.5: ended[i] = minf(cell.draw_win[m].y * cell.radius[i], ReefCell.END)
	var v: Array = []; for q in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): if q[0] in ["ledge", "arrival"]: v.append([_p(q[1]), (_p(q[2]) - _p(q[1])).normalized()])
	var eye: Vector3 = v[0][0] + Vector3.UP * 0.4 - v[0][1] * 2.0; var look: Vector3 = v[0][1]
	cam.fov = 74.0; cam.look_at_from_position(eye, eye + look); await _rest(); print("  at rest: %d missing of %d, %d levels" % [_gone(), ended.size(), cell.draw_mm.size()]); var rest := _gone()
	var a := []; for k in 48: a.append(await _step(eye, look, lerpf(74.0, 32.0, smoothstep(0.0, 24.0, 24.0 - absf(24.0 - k)))))
	_ok("BL1", a.max() == 0 and rest == 0 and cell.at_once == 0, "the lens from 74 to 32 degrees and back: " + _sum(a))
	await _rest(); a = []; for k in 72: a.append(await _step(eye + look * 1.5 * k / 24.0, look.rotated(Vector3.UP, deg_to_rad(90.0 / 24.0 * (k - 36 if k > 36 else 0))), 74.0))
	_ok("BL2", a.max() == 0, "swimming and turning: " + _sum(a)); _ok("BL4", cell.at_once <= 1, "%d of those picks made at once" % cell.at_once)
	a = []; var ms := 0.0
	for j in [[eye, look, 32.0], [eye - look * 2.5 + Vector3.UP * 0.6, look, 74.0], [v[1][0], v[1][1], 74.0], [v[1][0], -v[1][1], 74.0], [eye, look, 74.0], [eye, look.rotated(Vector3.UP, 1.0), 60.0]]:
		for k in 4: a.append(await _step(j[0], j[1], j[2]))
		await _rest()
	var t0 := Time.get_ticks_usec(); cell._pick(eye, cell._view()); ms = (Time.get_ticks_usec() - t0) / 1000.0
	_ok("BL3", a.max() == 0, "six jumps, four pictures each: %s; a pick at once takes %.0f ms here, %d were made" % [_sum(a), ms, cell.at_once])
	print("REEF BLINK %s" % ("GREEN" if bad == 0 else "RED")); quit(mini(bad, 1))
