## Sand marks (28 Dec 2026, sand thread): the sand of look/sand_marks_step.gdshader and adapters/godot/sand_marks.gd as numbers, on a flat floor without sea or light. Half a minute; needs a renderer (lavapipe will do).
##   SM1 what is taken is put: a press, a drag and a blow lose or win under 2 % of the sand they move (the plan's SP1)      SM2 a press leaves a pit with a rim
##   SM3 four seconds later nothing is steeper than its angle of rest      SM4 the marks heal: half a minute takes a tenth off, not a half
##   SM5 untouched sand costs nothing: no tile, no pass, nothing drawn; a mark at rest is only worked out at its heartbeat      SM6 a mark across a tile's border is the same sand on both sides
##   SB sand on a back (adapters/godot/sand_back.gd): SB1 a bare back costs nothing      SB2 what settles on a level back stays, and once still it is not worked out      SB3 tipped and swum with, it comes off      SB4 the number kept beside the
##      map is close to the map      SB5 what fell off lies on the ground again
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
	await _back(); print("SAND_MARKS ", "ok" if bad == 0 else "FAILED %d" % bad); quit(1 if bad else 0)

func _on(b: SandBack) -> float:      # mm on it, on average, as the card has it
	var im := RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(b._vp[1])); var o := 0.0; var n := 0
	for j in SandBack.N: for i in SandBack.N: if Vector2(i - 47.5, j - 47.5).length() < 40.0: o += im.get_pixel(i, j).r; n += 1
	return o / n

func _back() -> void:
	var im := Image.create_empty(SandBack.N, SandBack.N, false, Image.FORMAT_RGF); for j in SandBack.N: for i in SandBack.N: if Vector2(i - 47.5, j - 47.5).length() < 40.0: im.set_pixel(i, j, Color(0, 1, 0))
	var fall := SandFall.new(); root.add_child(fall); var b := SandBack.new(im, 0.3, marks, fall); b.flap = Vector4(0, 0, 1, 1); var at := Transform3D(Basis(), Vector3(-1.0, 0.1, -1.0)); var dt := 1.0 / 60.0
	await _wait(0.5, func(_s: float): b.tick(dt, at, 0.0, 0.0)); _ok("SB1 a bare back costs nothing", b.steps == 0 and not fall.visible)
	await _wait(1.0, func(_s: float): b.rain(2.0 * dt); b.tick(dt, at, 0.0, 0.0))
	await _wait(3.0, func(_s: float): b.tick(dt, at, 0.0, 0.0)); var lay := _on(b); var s0 := b.steps; await _wait(1.0, func(_s: float): b.tick(dt, at, 0.0, 0.0))
	_ok("SB2 it stays on a level back, and still sand is not worked out", absf(lay - 2.0) < 0.3 and b.steps == s0, "%.2f of 2.00 mm, %d passes in a second" % [lay, b.steps - s0])
	var ground := _sum(); var worst := [0.0]; var had := b.load
	for k in 6:
		await _wait(0.25, func(_s: float): at.basis = Basis(Vector3.RIGHT, minf(0.6, at.basis.get_euler().x + 0.02)); at.origin.z -= 0.6 * dt; b.tick(dt, at, 0.6, 0.2); fall.tick(dt)); worst[0] = maxf(worst[0], absf(_on(b) - b.load) / had)
	var left := _on(b); _ok("SB3 tipped and swum with, it comes off", left < 0.6 * lay, "%.2f mm left" % left); _ok("SB4 the number is close to the map", worst[0] < 0.25, "at worst %.0f %% of the load apart" % (worst[0] * 100.0))
	await _wait(1.0); var now := _sum(); var fell := (had - b.load) * 0.001 * b._area * 1e6; _ok("SB5 what fell off lies on the ground", absf(now.net - ground.net - fell) < 0.15 * fell + 3.0, "%.0f of %.0f ml" % [now.net - ground.net, fell])
