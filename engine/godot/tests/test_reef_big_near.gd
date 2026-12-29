## Corals that stand large in the picture take their coarser shape sooner (ReefCell.big_near, 29 Dec 2026). Asked of the calm garden, headless, half a minute:
##   BN1 it is on in both presets, and in Performance a large coral has the shape it has in Quality at the same distance
##   BN2 where one level of a coral ends the next begins: no gap (a coral that is not there) and no overlap (one drawn twice), in both presets
##   BN3 at the pink ledge the corals have at least a sixth fewer triangles than without it
##   BN4 the pink table corals, whose knobs are triangles alone, change where they did before
##   godot --headless --path . --script res://tests/test_reef_big_near.gd [-- --fault]      --fault: a level's end is moved, its beginning is not: BN2 must fail
extends SceneTree

const DIR := "res://sandboxes/calm_garden/"
var bad := 0; var cell: ReefCell
func _init() -> void: _run.call_deferred()
func _say(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _fit(view: Array) -> void: cell._fpx = 0.0; cell._set_fpx(view)
func _gaps() -> Array:
	var by := {}; var gap := 0; var joint := 0
	for m in cell.draw_mm.size(): for id in cell.draw_ids[m]: by.get_or_add(id, []).append(cell._win[m])
	for id in by:
		var w: Array = by[id]; w.sort_custom(func(a, b): return a.x < b.x if a.x != b.x else a.y < b.y); gap += int(w[0].x > 0.0)
		for k in w.size() - 1: joint += 1; gap += int(absf(w[k].y - w[k + 1].x) > 0.001)
	return [by.size(), joint, gap]

func _run() -> void:
	WorldRoot.declare_globals(); var cam := Camera3D.new(); cam.fov = 74.0; cam.far = 200.0; root.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); root.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	var near := {}; var gaps := {}; var at := {}
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): at[v[0]] = v
	cam.look_at_from_position(_p(at.ledge[1]), _p(at.ledge[2])); var view: Array = cell.view_of(cam, ReefCell.TURN_DEG)
	for preset in ["quality", "performance"]:
		Graphics.canvas(root, preset); near[preset] = ReefCell.big_near * ReefCell.detail; _fit(view)
		if "--fault" in OS.get_cmdline_user_args(): for m in range(0, cell._win.size(), 7): cell._win[m].y *= 0.9
		gaps[preset] = _gaps()
	_say("BN1", near.values().all(func(q): return is_equal_approx(q, ReefCell.BIG_NEAR)) and ReefCell.BIG_NEAR < 1.0, "a large coral changes at %.2f of its distance in Quality, %.2f in Performance" % [near.quality, near.performance])
	_say("BN2", gaps.values().all(func(q): return q[2] == 0 and q[1] > 1000), "corals, joints, gaps or overlaps: %s" % gaps)
	Graphics.canvas(root, "quality"); var n := {}; var pink := {}
	for q in [ReefCell.BIG_NEAR, 1.0]: ReefCell.big_near = q; _fit(view); n[q] = _tris(cam.position); pink[q] = range(cell.draw_mm.size()).filter(func(m): return ReefCell.knobbed(cell._file(m))).map(func(m): return cell._win[m])
	_say("BN3", n[ReefCell.BIG_NEAR] < n[1.0] * 5 / 6, "the ledge's corals within 15 m: %d thousand triangles, %d without it" % [n[ReefCell.BIG_NEAR] / 1000, n[1.0] / 1000])
	_say("BN4", pink[1.0].size() > 10 and pink[1.0] == pink[ReefCell.BIG_NEAR], "%d levels of pink table corals, all where they were: %s" % [pink[1.0].size(), pink[1.0] == pink[ReefCell.BIG_NEAR]])
	print("REEF_BIG_NEAR ", "ok" if bad == 0 else "FAILED"); quit(mini(bad, 1))

func _tris(eye: Vector3) -> int:      # every coral round her, not only those in the picture
	var sum := 0; var e := cell.global_transform.affine_inverse() * eye - cell.centre
	for m in cell.draw_mm.size():
		if cell.draw_mm[m].mesh == null: continue
		var src: PackedFloat32Array = cell.draw_src[m]; var c: int = cell.draw_ids[m].size(); var w: int = src.size() / maxi(c, 1); var t: int = cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3
		for k in c:
			var d := e.distance_to(Vector3(src[k * w + 3], src[k * w + 7], src[k * w + 11])); var r: float = src[k * w + w - 4]
			if d < 15.0 and d >= cell._win[m].x * r and d < cell._win[m].y * r: sum += t
	return sum
