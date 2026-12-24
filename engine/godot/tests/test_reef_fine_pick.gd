## Reef fine pick 0.1.0 (60 fps thread, 23 Dec 2026): the GPU is given fewer corals, and never misses one the shader would draw.
##   FP1 stills, every camera of the dress manifest: nothing the exact window draws is missing, and the fine pass gives fewer triangles than the wide pass alone.
##   FP2 a swim through the reef at 1.2 and 3 m/s, 60 frames a second, the cells' own _process: nothing missing on any frame. Planted fault inside: the same
##       rows held against an eye 30 cm further on must be caught.
##   FP3 the same swim while the engine's helper threads are busy with other low jobs, as when Godot builds shaders (film of 24 Dec: a table coral a metre wide
##       stood missing for two seconds, then popped in): the pick has priority, nothing missing.
## Headless, no pictures, at the real clock (no --fixed-fps: the worker's delay is part of what is tested). Run:
##   godot --headless --path . --script res://tests/test_reef_fine_pick.gd        (AO_REEF_FINE=0 = the wide pass only)
extends SceneTree

const CELLS := TestLevel.DEFAULT_REEF_DIR      # the game's own reef, whichever it is
const MAT := TestLevel.DEFAULT_REEF_LIB + "/reef.tres"
var fails := 0
var tris := {}
var cells: Array[ReefCell] = []

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

static func to_world(v: Array) -> Vector3:   # as tests/test_lagoon_reef.gd: key-frame layout frame -> world
	var c := cos(-0.92806851863861); var s := sin(-0.92806851863861)
	var u := float(v[0]); var w := -float(v[1])
	return Vector3(24.0 + c * u - s * w, float(v[2]), 20.0 + s * u + c * w)

func _init() -> void:
	ReefCell.MATS = [MAT]
	_run.call_deferred()

func _tris(m: Mesh) -> int:
	if not tris.has(m): tris[m] = m.surface_get_array_index_len(0) / 3
	return tris[m]

func _given() -> int:
	var n := 0
	for c in cells:
		for m in c.draw_mm.size(): n += int(c._picked[m][1]) * _tris(c.draw_mm[m].mesh)
	return n

## Colonies whose window at this eye holds, in view, but whose level was not given.
## snap = per cell [what it had given, the eyes its last wide passes ran at]; empty = now.
func _missing(eye: Vector3, view: Array, snap := []) -> int:
	var lost := 0
	for ci in cells.size():
		var c := cells[ci]; var picked: Array = snap[ci][0] if not snap.is_empty() else c._picked
		var hid_eyes: Array = [eye] + (snap[ci][1] if not snap.is_empty() else [])
		var cand := {}
		for i in c.seat.size():
			var v := c.seat[i] - eye; var z := v.dot(view[2])
			if v.length() < 14.0 and z > 0.0 and absf(v.dot(view[0])) < view[3] * z and absf(v.dot(view[1])) < view[4] * z:
				if c.seen_from.size() == c.seat.size() and v.length() > ReefCell.HID_FROM - 0.5 and hid_eyes.any(func(e: Vector3) -> bool: return not (c.seen_from[i] >> ReefCell.side_of(e - c.seat[i])) & 1): continue   # rock hides it (now, or at the wide pass's eye): left out on purpose
				cand[i] = v.length()
		for m in c.draw_mm.size():
			var ids := c.draw_ids[m]; var given := {}
			for j in picked[m][3]: given[ids[j]] = true
			for i in ids:
				if not cand.has(i) or given.has(i): continue
				var wd := ReefCell.window(c._win[m], c.radius[i])
				if cand[i] >= wd.x and cand[i] < wd.y: lost += 1
	return lost

## Waits until every cell has made its pick. A cell that never gets there ends the test, not the night's run.
func _settled() -> bool:
	var till := Time.get_ticks_msec() + 60000
	while Time.get_ticks_msec() < till:
		if cells.all(func(c: ReefCell) -> bool: return c.idle()): return true
		await process_frame
	check("the cells come to rest", false, "still picking after a minute"); quit(1); return false

func _run() -> void:
	if not DirAccess.dir_exists_absolute(CELLS): print("SKIP no reef cells (tools/fetch_assets.py)"); quit(0); return
	if not ResourceLoader.exists(MAT): print("FAIL  the cells are here but their library is not: %s" % MAT); quit(1); return      # (a library the game had left behind hung the whole nightly, 24 Dec)
	for f in DirAccess.get_files_at(CELLS):
		if not f.ends_with(".scn"): continue
		var c := (load(CELLS.path_join(f)) as PackedScene).instantiate() as ReefCell
		root.add_child(c); cells.append(c)
	var man: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/lagoon_v8.json"))
	var cams: Dictionary = man.get("cams", {}).duplicate()
	for k in man.get("cams_v8", {}): cams[k] = man.cams_v8[k]
	var cam := Camera3D.new(); cam.fov = 60.0; root.add_child(cam); cam.make_current()
	var lost := 0; var worse := 0; var game := ReefCell.fine_pick
	for k in cams:
		var cd: Dictionary = cams[k]; var p := to_world(cd.at)
		cam.fov = float(cd.get("vfov", 50.0)); cam.look_at_from_position(p, to_world(cd.look), Vector3.UP)
		var n := []
		for fine in [false, true]:
			ReefCell.fine_pick = fine
			for c in cells: c.pick_now(p, ReefCell.view_of(cam, ReefCell.TURN_DEG))
			n.append(_given())
		lost += _missing(p, ReefCell.view_of(cam, 0.0))
		if n[1] >= n[0]: worse += 1
		print("  cam %-9s given %8d wide only, %8d with the fine pass (%+.0f %%)" % [k, n[0], n[1], 100.0 * (float(n[1]) / n[0] - 1.0)])
	check("FP1 stills: no coral missing, fewer triangles at every camera", lost == 0 and worse == 0, "missing %d, cameras not better %d" % [lost, worse])
	ReefCell.fine_pick = game      # AO_REEF_FINE=0 swims with the wide pass only
	var a := to_world(cams.key.at); var b := to_world(cams.key.look); cam.fov = 60.0
	var dir := ((b - a) * Vector3(1, 0.3, 1)).normalized()
	for speed in [1.2, 3.0]:
		cam.look_at_from_position(a, a + dir, Vector3.UP)
		await process_frame; await process_frame
		if not await _settled(): return
		var gone := 0; var ahead := 0; var frames := 180; var jobs0 := 0; var log := []; var eyes := []
		for c in cells: jobs0 += c.picks; eyes.append([c._last_eye])
		for q in frames:      # at the game's own pace, so that the worker's delay counts; judged afterwards
			var t0 := Time.get_ticks_usec()
			cam.global_position += dir * speed / 60.0 * (1.0 if q < 90 else -1.0); cam.rotate_y(deg_to_rad(20.0 / 60.0))
			await process_frame
			var snap := []
			for ci in cells.size():
				if eyes[ci][-1] != cells[ci]._last_eye: eyes[ci].append(cells[ci]._last_eye)
				snap.append([cells[ci]._picked.duplicate(), (eyes[ci] as Array).slice(-3)])
			log.append([cam.global_position, ReefCell.view_of(cam, 0.0), snap])
			OS.delay_usec(maxi(0, 16600 - (Time.get_ticks_usec() - t0)))
		for q in range(0, frames, 3):
			gone += _missing(log[q][0], log[q][1], log[q][2])
			if q % 30 == 0: ahead += _missing(log[q][0] + dir * 0.3, log[q][1], log[q][2])
		var jobs := -jobs0
		for c in cells: jobs += c.picks
		check("FP2 swim at %.1f m/s: no coral missing on any of %d frames" % [speed, frames], gone == 0, "missing %d; %d picks" % [gone, jobs])
		check("FP2 planted fault: an eye 30 cm further on is caught", ahead > 0, "%d" % ahead)
	cam.look_at_from_position(a, a + dir, Vector3.UP)
	await process_frame; await process_frame
	if not await _settled(): return
	var busy := []; for i in 60: busy.append(WorkerThreadPool.add_task(func(): OS.delay_msec(250)))      # low priority, as Godot's own shader jobs
	var most := 0; var p0 := 0; var p1 := 0; var seen := []
	for c in cells: p0 += c.picks; seen.append([c._last_eye])
	for q in 60:
		cam.rotate_y(deg_to_rad(1.0)); await process_frame; OS.delay_msec(12)
		var snap := []
		for ci in cells.size():
			if seen[ci][-1] != cells[ci]._last_eye: seen[ci].append(cells[ci]._last_eye)
			snap.append([cells[ci]._picked.duplicate(), (seen[ci] as Array).slice(-3)])
		most = maxi(most, _missing(cam.global_position, ReefCell.view_of(cam, 0.0), snap))
	for c in cells: p1 += c.picks
	check("FP3 helper threads busy, she turns 60 degrees: no coral missing", most == 0 and p1 > p0, "at most %d missing; %d picks" % [most, p1 - p0])
	for t in busy: WorkerThreadPool.wait_for_task_completion(t)
	print("REEF FINE PICK %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
