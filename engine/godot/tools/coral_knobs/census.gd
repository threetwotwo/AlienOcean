## Where the calm garden's coral triangles are: per kind of coral, what the eye is given at each view, by level (ReefCell.pick_now: frustum and stones taken off). Headless, half a minute.
##   godot --headless --path . --script res://tools/coral_knobs/census.gd [-- view ...]      (views of tools/perf_runner/views_calm_garden.json; AO_CENSUS=file = by file, not by kind)
extends SceneTree
const DIR := "res://sandboxes/calm_garden/"
func _init() -> void: _run.call_deferred()
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])
func _run() -> void:
	WorldRoot.declare_globals(); var cam := Camera3D.new(); cam.fov = 74.0; cam.far = 200.0; root.add_child(cam); cam.make_current()
	var place := ScenePlace.new(); root.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); var cell := place.cell; cell.set_process(false); Graphics.canvas(root, "quality")
	var want := OS.get_cmdline_user_args(); if want.is_empty(): want = PackedStringArray(["start", "arrival", "ledge", "way_in"])
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")):
		if not v[0] in want: continue
		cam.look_at_from_position(_p(v[1]), _p(v[2])); var view: Array = cell.view_of(cam, ReefCell.TURN_DEG); view = view.slice(0, 5) + [540.0 / tan(deg_to_rad(37.0))] if view.size() < 6 else view
		cell._fpx = 0.0; cell.pick_now(cam.position, view)
		var by := {}; var sum := 0
		for m in cell.draw_mm.size():
			var n: int = cell.draw_mm[m].visible_instance_count; if n <= 0 or cell.draw_mm[m].mesh == null: continue
			var f: String = cell._file(m); var k := f.trim_prefix("kf_").trim_prefix("kit_").get_slice("_", 0) if OS.get_environment("AO_CENSUS") != "file" else f; var t: int = cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3
			var e: Dictionary = by.get_or_add(k, {"tris": 0, "levels": {}}); var l: Array = e.levels.get_or_add(cell.draw_tier[m], [0, 0]); l[0] += n; l[1] += n * t; e.tris += n * t; sum += n * t
		var ks := by.keys(); ks.sort_custom(func(a, b): return by[a].tris > by[b].tris); print("CENSUS %s: %d thousand coral triangles" % [v[0], sum / 1000])
		for k in ks.slice(0, 24): print("  %-34s %5d k   level [corals, thousand triangles]: %s" % [k, by[k].tris / 1000, by[k].levels.keys().map(func(l): return "%d %s" % [l, [by[k].levels[l][0], by[k].levels[l][1] / 1000]])])
		if OS.get_environment("AO_NEAR") != "": for m in cell.draw_mm.size(): for id in cell.draw_ids[m]:      # AO_NEAR=dome,plate: each colony within 8 m, which level it wears
			var d: float = cell.seat[id].distance_to(cam.position); var r: float = cell.radius[id]
			if d < 8.0 and cell._win[m].x * r <= d and d < cell._win[m].y * r and Array(OS.get_environment("AO_NEAR").split(",")).any(func(q): return q in cell._file(m)) and cell._may_show(id, cam.position, view): print("  NEAR %s level %d, %.1f m off (foot), radius %.2f m, seat %s" % [cell._file(m), cell.draw_tier[m], d, r, cell.seat[id]])
	quit()
