## What Atlas's camera is given of the reef (world_dress/reef_second_eye.gd), in the calm garden's own reef. No picture is drawn.
##   SE1 every coral in his picture is there, each one time, wherever she is and looks       SE2 near ones fine, far ones light: few triangles for his small picture
##   SE3 while his eye is open her corals are hers alone, and shut again all is as before      SE4 a new choice only after he has moved or turned, and what it takes
## Run: godot --headless --path . --script res://tests/test_reef_second_eye.gd [-- --fault hers|coarse]      hers: he is given what she sees; coarse: levels for a picture a tenth as large
extends SceneTree
const DIR := "res://sandboxes/calm_garden/"
const MOST := 360000      # triangles of corals in one picture of his, the fullest view of the garden (the limit for all of it: half a million)
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)
func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var fault := OS.get_cmdline_user_args()[1] if OS.get_cmdline_user_args().size() > 1 else ""
	var place := ScenePlace.new(); root.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); var cell := place.cell; cell.set_process(false)
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	cell.make_draws(-1.0); var own := {}      # per coral: m per metre of its radius up to which it is drawn at all (small ones end nearer)
	for m in cell.draw_mm.size(): for j in (cell.draw_ids[m] as PackedInt32Array).size(): own[cell.draw_ids[m][j]] = maxf(own.get(cell.draw_ids[m][j], 0.0), cell.draw_win[m].y if cell.draw_win[m].z > 0.5 else 0.0)
	var e := ReefSecondEye.new(cell); var gone := 0; var twice := 0; var inside := 0; var most := [0, ""]; var worst := 0.0; var near := []; var heavy := []; var far := []
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		for turn: float in [0.0, PI * 0.5, PI, PI * 1.5]:
			for wide: float in [56.0, 30.0]:
				var at := _p(v[1]); var way := (_p(v[2]) - at).rotated(Vector3.UP, turn); var t := Transform3D(Basis.looking_at(way), at); var h := tan(deg_to_rad(wide) * 0.5); var tv := h * 204.0 / 330.0
				e._at = Vector3.INF; var u := Time.get_ticks_usec(); e.look(t, tv, h, 204.0 if fault != "coarse" else 20.0); worst = maxf(worst, (Time.get_ticks_usec() - u) / 1000.0)
				var n := PackedInt32Array(); n.resize(cell.seat.size()); var level := {}
				for m in e._sent.size(): for j: int in e._sent[m]: var i: int = cell.draw_ids[m][j]; n[i] += 1; level[i] = cell.draw_tier[m]
				if fault == "hers": for i in n.size(): n[i] = int(n[i] > 0 and turn == 0.0)
				var inv := cell.global_transform.affine_inverse() * t; inv = inv.affine_inverse()
				for i in n.size():
					var q := inv * cell.seat[i]; var d := q.length()
					if not own.has(i) or q.z > -0.2 or absf(q.x) > -q.z * h or absf(q.y) > -q.z * tv or d > minf(own[i] * cell.radius[i], ReefSecondEye.FAR) or d > 2.0 * ReefCell.DRAW_R * cell.radius[i] * 102.0 / tv / (ReefSecondEye.LEAST * pow(1.3, e.rounds)) - 0.01: continue
					inside += 1; gone += int(n[i] == 0); twice += int(n[i] > 1)
					if d < 2.0 and cell.radius[i] > 0.1 and level.has(i): near.append(level[i])
					if d > 12.0 and level.has(i): far.append(level[i])
				heavy.append(e.triangles / 1000)
				if e.triangles > most[0]: most = [e.triangles, "%s, turned %.0f, %.0f wide" % [v[0], rad_to_deg(turn), wide]]
	ok("SE1 every coral in his picture is there, once", inside > 500 and gone == 0 and twice == 0, "%d corals looked at, %d missing, %d twice" % [inside, gone, twice])
	print("  corals' ends: %.0f to %.0f m per metre of radius; heaviest %s, all %s" % [own.values().min(), own.values().max(), most, heavy])
	var mean := func(x: Array) -> float: return x.reduce(func(s, y): return s + y, 0.0) / maxi(x.size(), 1)
	ok("SE2 near ones fine, far ones light", near.size() > 5 and mean.call(near) < 3.0 and mean.call(far) > mean.call(near) + 0.8, "level %.1f within 2 m (%d corals), %.1f beyond 12 m" % [mean.call(near), near.size(), mean.call(far)])
	ok("SE2 light enough", most[0] < MOST, "%d thousand triangles at most, at %s" % [most[0] / 1000, most[1]])
	var hers := func() -> int: return int(cell._apart)
	var a: int = hers.call(); e.shut(); ok("SE3 hers alone while his eye is open", a == 1 and hers.call() == 0)
	var s := Transform3D(Basis.IDENTITY, _p([0.0, 0.0, -6.0])); e.look(s, 0.33, 0.53, 204.0); var was := e._at; e.look(s.translated(Vector3(0.1, 0, 0)), 0.33, 0.53, 204.0); var same := e._at == was and e._task < 0; e.look(s.translated(Vector3(0.6, 0, 0)), 0.33, 0.53, 204.0)
	ok("SE4 chosen anew only when he has moved", same and e._task >= 0, "a choice takes %.0f ms, on a worker" % worst)
	e.shut(); e = null; print("REEF SECOND EYE ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
