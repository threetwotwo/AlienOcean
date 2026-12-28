## Sand marks (28 Dec 2026, sand thread): the sand of look/sand_marks_step.gdshader and adapters/godot/sand_marks.gd as numbers, on a flat floor without sea or light. Half a minute; needs a renderer (lavapipe will do).
##   SM1 what is taken is put: a press, a drag and a blow lose or win under 2 % of the sand they move (the plan's SP1)      SM2 a press leaves a pit with a rim
##   SM3 four seconds later nothing is steeper than its angle of rest      SM4 the marks heal: half a minute takes a tenth off, not a half
##   SM5 untouched sand costs nothing: no tile, no pass, nothing drawn; a mark at rest is only worked out at its heartbeat      SM6 a mark across a tile's border is the same sand on both sides
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 --script res://tests/test_sand_marks.gd [-- --fault]      --fault: what sinks back out of the water is not laid down: SM1 must fail
extends SceneTree

var marks: SandMarks; var bad := 0; var t := 0.0
func _ok(what: String, yes: bool, more := "") -> void:
	print(("PASS " if yes else "FAIL "), what, "  ", more); if not yes: bad += 1

func _initialize() -> void: _go.call_deferred()

func _wait(s: float, each := Callable()) -> void:
	for i in int(round(s * 60.0)):
		if each.is_valid(): each.call(t)
		marks.tick(1.0 / 60.0); t += 1.0 / 60.0; await process_frame

func _sum() -> Dictionary:      # ml, mm, degrees
	var o := {"net": 0.0, "moved": 0.0, "low": 0.0, "high": 0.0, "steep": 0.0, "seam": 0.0}; var im := {}; var ml := SandMarks.CELL * SandMarks.CELL * 1000.0
	for k in marks.tiles: im[k] = marks.read(k)
	for k: Vector2i in im:
		for j in range(8, 248): for i in range(8, 248):
			var c: Color = im[k].get_pixel(i, j); var r: float = im[k].get_pixel(i + 1, j).r; o.net += (c.r + c.b) * ml; o.moved += absf(c.r) * ml * 0.5; o.low = minf(o.low, c.r); o.high = maxf(o.high, c.r); o.steep = maxf(o.steep, absf(r - c.r))
		if im.has(k + Vector2i(1, 0)): for j in range(8, 248): o.seam = maxf(o.seam, absf(im[k].get_pixel(248, j).r - im[k + Vector2i(1, 0)].get_pixel(8, j).r))
	o.steep = rad_to_deg(atan(o.steep / (SandMarks.CELL * 1000.0))); return o

func _go() -> void:
	if "--fault" in OS.get_cmdline_user_args(): var sh := load("res://look/sand_marks_step.gdshader") as Shader; var was := sh.code; sh.code = was.replace("s.r += down;", ""); assert(sh.code != was); set_meta("keep", sh)
	root.size = Vector2i(64, 36); var cam := Camera3D.new(); root.add_child(cam); cam.look_at_from_position(Vector3(0, 1.5, 1.5), Vector3.ZERO)
	var st := SurfaceTool.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); st.create_from(pm, 0); var fl := MeshInstance3D.new(); fl.mesh = st.commit(); root.add_child(fl); fl.create_trimesh_collision()
	var look := ShaderMaterial.new(); look.shader = load("res://look/ground_surface.gdshader"); marks = SandMarks.new(); root.add_child(marks); marks.join(fl, look); await physics_frame; await physics_frame
	await _wait(0.5); _ok("SM5a untouched sand costs nothing", marks.tiles.is_empty() and marks.steps == 0 and not marks._mm[0].visible)
	await _wait(1.0, func(s: float):
		var u := s - 0.5; marks.press("ball", Vector3(0.3, 0.05, 0.3), 0.05, 0.015, 0.0)
		marks.press("drag", Vector3(0.42 + 0.35 * u, 0.02, 0.45), 0.02, 0.012, 0.0)      # over the border at x .6
		if absf(u - 0.5) < 0.008: marks.blow(Vector3(0.9, 0, 0.25), Vector3(1, 0, 0), 0.05, 0.008, 0.008))
	marks.lift("ball"); marks.lift("drag"); await _wait(1.0)
	var a := _sum(); await _wait(3.0); var b := _sum(); print("     ", a, "\n     ", b)
	_ok("SM1 what is taken is put", absf(b.net) < 0.02 * maxf(a.moved, b.moved), "net %.2f of %.0f ml" % [b.net, b.moved])
	_ok("SM2 a pit with a rim", a.low < -9.0 and a.high > 3.0, "%.1f and %.1f mm" % [a.low, a.high]); _ok("SM3 no slope over its rest", b.steep < 34.0, "%.0f degrees" % b.steep); _ok("SM6 no step at a tile's border", b.seam < 0.3, "%.2f mm" % b.seam)
	print("     cells worked out: %.0f thousand a picture while it was touched and settled" % (marks.cells / 1000.0 / (5.5 * 60.0)))
	var s0 := marks.steps; await _wait(5.0); var per := (marks.steps - s0) / 300.0; _ok("SM5b a mark at rest is worked out at its heartbeat alone", per < 0.1, "%.3f passes a picture" % per)
	await _wait(25.0); var c := _sum(); var left: float = c.moved / b.moved; _ok("SM4 it heals, slowly", left < 0.93 and left > 0.5, "%.0f %% left after half a minute" % (left * 100.0))
	print("SAND_MARKS ", "ok" if bad == 0 else "FAILED %d" % bad); quit(1 if bad else 0)
