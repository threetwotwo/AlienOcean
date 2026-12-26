## Corals behind stones 0.1.0 (speed thread, 26 Dec 2026): the eye is not given the corals that a stone hides (ReefCell._is_behind), and the picture must not change.
##   BH1 the calm garden as distances (every coral its own grey, stones and sand black) from eyes along its ways and at its views, with and without what lies behind the stones: the same pixels.
##   BH2 the same with the eye moved HOLD_M up, down, to both sides, ahead and aslant since the job looked (the farthest it may be used from; swimming, a new one comes after LOOK_M): at most 4 of 578,000 pixels, a rim peeping out between the lines looked along (26 Dec: 2, in one picture of 133; the fault below 600).
##   BH3 it is worth it: at the pink ledge and at her start at least 5 % of the coral triangles in view are left out.
##   BH4 shadows and the mirror keep every coral: only the eye's own batches lose rows.
##   --fault = the boxes shrunk to a tenth (corals whose rims look out past the stone are left out): BH1 or BH2 must fail.
## Needs a renderer (lavapipe will do), six minutes, or three as two halves side by side (--part=0/2, --part=1/2). Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_reef_behind.gd [-- --fault]
extends SceneTree

const DIR := "res://sandboxes/calm_garden/"
var fails := 0
var cell: ReefCell; var vp := SubViewport.new(); var cam := Camera3D.new(); var flat := ShaderMaterial.new()

func check(name: String, ok: bool, detail: String) -> void:
	print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", name, detail])
	if not ok: fails += 1

func _init() -> void: _run.call_deferred()

func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])


func _aim(eye: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(eye, to)
	for m in ReefCell._mats + [flat]: m.set_shader_parameter("morph_eye", eye)

## The picture with the corals `hid` leaves out
func _shot(hid: PackedByteArray) -> PackedByteArray:
	cell._hid = hid; cell._pick(cam.global_position, cell.view_of(cam, ReefCell.TURN_DEG)); cell._apply()
	for k in 2: await process_frame
	await RenderingServer.frame_post_draw
	var im := vp.get_texture().get_image(); im.convert(Image.FORMAT_L8); return im.get_data()

func _run() -> void:
	if not FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"): print("SKIP no garden (tools/fetch_assets.py)"); quit(0); return
	var fault := "--fault" in OS.get_cmdline_user_args()
	vp.size = Vector2i(960, 602); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.own_world_3d = true; root.add_child(vp)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color.BLACK; vp.add_child(env)
	cam.fov = 74.0; cam.far = 200.0; cam.cull_mask = 1 | 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); vp.add_child(cam)      # what the eye sees: not the copies for the mirror and the maps
	cam.make_current()
	var place := ScenePlace.new(); vp.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); cell = place.cell; cell.set_process(false)
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()      # (its answer has to be taken: the next pick only hands over what changed since)
	for q in place.find_children("*", "MeshInstance3D", true, false):
		var black := StandardMaterial3D.new(); black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; black.albedo_color = Color.BLACK; q.material_override = black; if String(q.name) == "Copy_shadow": q.visible = false
	if place.soft: place.soft.visible = false
	if place.bodies: place.bodies.visible = false; place.bodies.set_process(false)
	cell.make_draws(-1.0)      # all of them now: the cell makes them in small steps in _process, which is off here
	flat.shader = load("res://look/reef_mask.gdshader"); flat.set_shader_parameter("mode", 1); flat.set_shader_parameter("depth_m", 40.0); cell.set_override(func(_k): return flat)
	if fault:
		for i in cell.seat.size():
			var mid := (cell.corners[i * 8] + cell.corners[i * 8 + 7]) * 0.5
			for k in 8: cell.corners[i * 8 + k] = mid + (cell.corners[i * 8 + k] - mid) * 0.1
	var eyes := []; var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "profile.json"))
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): var a := _p(v[1]); var b := _p(v[2]); eyes.append([v[0], a - (b - a).normalized() * 2.0 + Vector3.UP * 0.4, b])
	for w in ["in", "out"]:
		var c := Curve3D.new(); for q in rec.ways[w]: c.add_point(_p(q))
		var n := 7 if w == "in" else 3
		for i in n:
			var s := c.get_baked_length() * (i + 0.5) / n * (1.0 if w == "in" else 0.5); var at := c.sample_baked(s); eyes.append(["%s %d m" % [w, s], at, c.sample_baked(s + 5.0)]); if w == "in": eyes.append(["%s %d m, aside" % [w, s], at, at + (c.sample_baked(s + 5.0) - at).rotated(Vector3.UP, 1.5 if i % 2 else -1.5)])
	for q in OS.get_cmdline_user_args(): if q.begins_with("--only="): eyes = eyes.filter(func(e): return String(e[0]).begins_with(q.trim_prefix("--only=")))      # (one eye again, after a fault)
	for q in OS.get_cmdline_user_args():
		if q.begins_with("--part="): var kn := q.trim_prefix("--part=").split("/"); eyes = range(eyes.size()).filter(func(i): return i % int(kn[1]) == int(kn[0])).map(func(i): return eyes[i])      # (0/2 and 1/2 side by side: half the time)
	var still := [0, "", 0]; var moved := [0, "", 0]; var saves := {}; var ms := []; var kept := true
	for e in eyes:
		_aim(e[1], e[2]); await process_frame
		var view := cell.view_of(cam, ReefCell.TURN_DEG); var hid := cell.look_behind(e[1], view); ms.append(cell.behind_ms)
		print("  eye %s: %.0f ms, %d corals behind stones (%.0f s)" % [e[0], cell.behind_ms, hid.count(1), Time.get_ticks_msec() / 1000.0])
		var none := PackedByteArray(); var steps := [Vector3.ZERO, view[0], -view[0], view[1], -view[1], view[2], (view[0] + view[1]).normalized(), (view[1] - view[0]).normalized()] if hid.count(1) > 0 else []
		for k in steps.size():
			var off: Vector3 = steps[k] * ReefCell.HOLD_M; _aim(e[1] + off, e[2] + off)
			var a := await _shot(none); var b := await _shot(hid); var bad := 0; var into: Array = still if k == 0 else moved
			if a != b: for x in a.size(): if a[x] != b[x]: bad += 1
			into[2] += 1; if bad > 0: print("    step %d: %d pixels differ" % [k, bad])
			if bad > 0 and into[0] < bad: into[1] = "%s, step %d" % [e[0], k]
			into[0] = maxi(into[0], bad)
			if k > 0: continue
			var all := 0; var seen := 0
			for m in cell.draw_mm.size():
				var t: int = cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3; all += t * cell._rows[m].size(); seen += t * cell._eye_rows[m].size()
				if cell._mi_mm.has(m) and cell._mi_mm[m].visible_instance_count != cell._rows[m].size(): kept = false
				if cell._sh_mm.has(m * ReefCell.BANDS):
					var n := 0
					for q in ReefCell.BANDS: n += cell._sh_mm[m * ReefCell.BANDS + q].visible_instance_count
					if n != cell._rows[m].size(): kept = false
			saves[e[0]] = [all, seen]
	ms.sort()
	print("BEHIND given and seen, thousand triangles: ", ", ".join(saves.keys().map(func(k): return "%s %d -> %d" % [k, saves[k][0] / 1000, saves[k][1] / 1000]))); print("BEHIND the job takes %.0f ms in the middle, %.0f at most" % [ms[ms.size() / 2], ms[-1]])
	check("BH1 the same picture without the corals behind stones", still[0] == 0, "%d pictures, at most %d pixels differ %s" % [still[2], still[0], still[1]])
	check("BH2 and with the eye %.1f m from where the job looked" % ReefCell.HOLD_M, moved[0] <= 4, "%d pictures, at most %d pixels differ %s" % [moved[2], moved[0], moved[1]])
	var share := func(k: String) -> float: return 1.0 if not saves.has(k) else 1.0 - float(saves[k][1]) / saves[k][0]
	check("BH3 it leaves out enough", share.call("ledge") > 0.05 and share.call("start") > 0.05, "ledge %.0f %%, start %.0f %%" % [share.call("ledge") * 100.0, share.call("start") * 100.0])
	check("BH4 shadows and mirror keep every coral", kept, "every batch, every eye")
	print("REEF BEHIND ", "GREEN" if fails == 0 else "RED"); quit(1 if fails else 0)
