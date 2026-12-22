## The sand's close-up grain must not change the sand's colour, only its texture (22 Dec 2026, lagoon floor thread). The grain tile fades in
## where a pixel is finer than 2 to 3 mm (about 1.5 m from the eye), so a wrong mean shows as dark, brown sand round the swimmer with a
## straight edge at the fade. G1 = the mean of grain / mGrain over the whole tile is 1 within 2 % in every channel, with the material's own
## mGrain and the shader's own formula (look/world_surface.gdshaderinc "grains"). Planted fault: the tile's stored mean (until 22 Dec).
## Run: godot --headless --path . --script res://tests/test_sand_grain.gd [-- <worldtex dir>]
extends SceneTree

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var dir: String = ProjectSettings.globalize_path(a[0] if a.size() > 0 else "res://assets/world/worldtex")
	var bc := Image.load_from_file(dir.path_join("T_Sand_Fine_BC.jpg")); var mk := Image.load_from_file(dir.path_join("T_Sand_Fine_M.png"))
	if bc == null or mk == null: print("SKIP  G1 sand grain tiles absent"); quit(0); return
	var src := FileAccess.get_file_as_string("res://look/world_surface.gdshaderinc")
	var rc := 0
	var same := src.contains("hg = sat(Wg_, (gm.r - 0.25)*2.), cv = (0.5 + 0.5*hg)*lerp(1., gm.b, 0.5); sand *= lerp(f3(Wg_, 1.), gc*lerp(1., cv, 0.6)/0.86, gk)")
	print("%s  G0 the shader's grain formula is the one this test measures" % ("PASS" if same else "FAIL")); if not same: rc = 1
	var m: Vector3 = WorldTextures.make_material(dir).get_shader_parameter("mGrain")
	var t := _grain(bc, mk)
	var r := t / m
	var ok := maxf(absf(r.x - 1.0), maxf(absf(r.y - 1.0), absf(r.z - 1.0))) <= 0.02
	print("%s  G1 the grain keeps the sand's colour  (mean of grain / mGrain %s, 1 +- 0.02)" % ["PASS" if ok else "FAIL", r]); if not ok: rc = 1
	var f := t / WorldTextures.mean_lin(bc, false)
	var caught := absf(f.x - 1.0) > 0.02
	print("%s  G1 planted fault: the tile's stored mean is caught  (%s)" % ["PASS" if caught else "FAIL", f]); if not caught: rc = 1
	quit(rc)

func _grain(bc: Image, mk: Image) -> Vector3:
	var w := mk.get_width(); var h := mk.get_height(); var b: Image = bc.duplicate()
	if b.get_size() != mk.get_size(): b.resize(w, h, Image.INTERPOLATE_LANCZOS)
	var s := Vector3.ZERO; var n := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := b.get_pixel(x, y); var g := mk.get_pixel(x, y)
			var cv := (0.5 + 0.5 * clampf((g.r - 0.25) * 2.0, 0.0, 1.0)) * lerpf(1.0, g.b, 0.5)
			s += Vector3(pow(c.r, 2.2), pow(c.g, 2.2), pow(c.b, 2.2)) * lerpf(1.0, cv, 0.6) / 0.86; n += 1
	return s / n
