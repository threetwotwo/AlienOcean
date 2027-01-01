## The water at eye level (look/underwater_view.gdshader, look/water_physics.gdshaderinc w_glow_by): over a reef whose sand falls away, the water
## overhead and the water just under eye level are one water and meet in one colour. Until 24 Dec a line of sight was coloured by how deep it ENDED,
## so just under eye level a bright blue band stood against the green above it.
##   E1 between two rows of the open water 12 pixels apart, from over eye level to the near sand's edge, no colour steps by more than LIMIT of 255
##   E2 where nothing is drawn under eye level (28 Dec 2026, Gary: "a very dark band in the horizon"), the ground the water assumes there looks like
##      drawn ground lying as low: with the ground 1 + 10 x share m under the level's floor, drawn and not drawn differ by no more than LIMIT.
##      It was a flat sheet just under her with its light lost, and stood as a dark band between the horizon and the last drawn ground
##   E3 with her eye a hand over the level's floor and a slope ahead that ends (29 Dec 2026, rock thread: "a pale strip on the horizon" on her way to the Canyons), no
##      bright sheet of sand stands under eye level: the ray that came past all drawn ground does not end on sand a few metres off
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_eye_level.gd [-- --fault] [--last: E3 alone]
##   --fault: the ray's end again: E1 must fail; and the sand's light lost over the long way: E2 must fail; and the near sheet: E3 must fail
extends SceneTree
const LIMIT := 12.0
const DEEP := 9.0             # m of water over the reef's sand
const FALLS := 15.0           # m, from 14 to 40 m away
const FALLEN: Array[float] = [0.2, 0.5, 0.9]
var wr: WorldRoot; var cam: Camera3D; var n := 0; var sand: MeshInstance3D; var code := ""; var failed := false; var _rows := []; var gaps := []

func _initialize() -> void:
	root.size = Vector2i(960, 540)
	wr = WorldRoot.new(); wr.floor_y = LagoonWaterField.SURFACE_Y - DEEP; root.add_child(wr); wr.hours = 15.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	WorldRoot.set_light({"light": "calm_garden", "water": {"depth": DEEP}}, Transform3D(Basis.IDENTITY, Vector3(0, wr.floor_y, 0)), self)
	var pl := PlaneMesh.new(); pl.size = Vector2(1000, 1000); pl.subdivide_width = 250; pl.subdivide_depth = 250   # past the far plane: the ground goes on to the horizon
	var a := pl.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y = -FALLS * smoothstep(14.0, 40.0, -v[i].z)
	a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33))
	sand = MeshInstance3D.new(); sand.mesh = am; sand.material_override = m; sand.position.y = wr.floor_y; root.add_child(sand)
	cam.position = Vector3(0, wr.floor_y + 2.6, 0); wr.set_fov(62.0)

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(cam.position.y)
		if "--fault" in OS.get_cmdline_user_args():
			var sh := Shader.new(); sh.code = wr.under_mat.shader.code.replace("sea = w_sea_share(d, z0, L, none);", "sea = max(clamp((z0 - d.y * L - (water_y - water_floor_y)) / 10.0, 0.0, 1.0), none);")
			if sh.code == wr.under_mat.shader.code: print("FAIL the fault could not be planted")
			wr.under_mat.shader = sh
	if "--last" in OS.get_cmdline_user_args() and _done2 == 0:      # E3 alone
		if n < 4: return false
		code = wr.under_mat.shader.code; _done2 = n
	elif n < 60: return false
	if _done2 > 0: return _past_the_last()
	if n > 60: return _half_fallen()
	var im := root.get_texture().get_image(); var mid := im.get_height() / 2
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/eye_level.png")
	var step := 0.0; var at := 0
	for y in range(mid - 30, mid + 72, 6):      # from the water overhead down over eye level and the far ground, to just over the near sand's edge
		var a := _band(im, y - 6); var b := _band(im, y + 6); var d := maxf(absf(a.x - b.x), maxf(absf(a.y - b.y), absf(a.z - b.z))) * 255.0
		if d > step: step = d; at = y - mid
	var ok := step <= LIMIT
	print("PASS" if ok else "FAIL", " E1 the largest step in the water round eye level is %.0f of 255, %d pixels under it (limit %.0f)" % [step, at, LIMIT])
	failed = not ok; code = wr.under_mat.shader.code
	return false

## E2: flat ground as low as each share says, drawn and then not drawn, SHOTS frames each
func _half_fallen() -> bool:
	const SHOTS := 6
	var k := (n - 61) / SHOTS; var part := (n - 61) % SHOTS; var fell: float = FALLEN[k / 2]
	if part == 0:
		if k == 0:
			var flat := PlaneMesh.new(); flat.size = Vector2(1000, 1000); sand.mesh = flat
			if "--fault" in OS.get_cmdline_user_args():      # the flat sheet just under her, its light lost
				var sh := Shader.new(); sh.code = code.replace("fell = w_fell(d)", "fell = 0.0").replace("Lt = min(fd, L); Lg = Lt;", "Lg = min(fd, L); Lt = mix(Lg, L, w_open(d));")
				if sh.code == code: print("FAIL the second fault could not be planted")
				wr.under_mat.shader = sh
		wr._surface.floor_map._tops = PackedFloat32Array()      # (its own word on the ground is not asked)
		RenderingServer.global_shader_parameter_set("water_open", Vector3(fell, 0, 0))
		sand.position.y = wr.floor_y - 1.0 - 10.0 * fell; sand.visible = k % 2 == 0
	if part < SHOTS - 1: return false
	var im := root.get_texture().get_image(); var mid := im.get_height() / 2; var gap := 0.0
	var rows := []; for y in range(mid + 6, mid + 90, 12): rows.append(_band(im, y) * 255.0)
	if k % 2 == 0: _rows = rows; return false
	for r in rows.size(): var q: Vector3 = (rows[r] - _rows[r]).abs(); gap = maxf(gap, maxf(q.x, maxf(q.y, q.z)))
	gaps.append(roundi(gap)); print("   share ", fell, " drawn ", _rows.map(func(v: Vector3) -> Vector3: return v.round()), " not drawn ", rows.map(func(v: Vector3) -> Vector3: return v.round()))
	if k / 2 < FALLEN.size() - 1: return false
	var ok: bool = gaps.max() <= LIMIT
	print("PASS" if ok else "FAIL", " E2 assumed ground against drawn ground as low, at shares ", FALLEN, ": they differ by ", gaps, " of 255 (limit %.0f)" % LIMIT)
	failed = failed or not ok; _done2 = n; return false

var _done2 := 0
## E3: ground a hand under her that falls 12 m ahead and ends inside the map
func _past_the_last() -> bool:
	var t := n - _done2
	if t == 1:
		var pl := PlaneMesh.new(); pl.size = Vector2(90, 90); pl.subdivide_width = 90; pl.subdivide_depth = 90; var a := pl.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		for i in v.size(): v[i].y = -12.0 * smoothstep(-2.0, 7.0, -v[i].z)
		a[Mesh.ARRAY_VERTEX] = v; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); sand.mesh = am; sand.position.y = wr.floor_y; sand.visible = true
		cam.position.y = wr.floor_y + 0.4; wr.apply(cam.position.y); RenderingServer.global_shader_parameter_set("water_open", Vector3(0.0, 0, 0))
		var sh := Shader.new(); sh.code = code if not "--fault" in OS.get_cmdline_user_args() else code.replace("k < 4; k++", "k < 0; k++"); wr.under_mat.shader = sh
	if t < 40: return false
	var im := root.get_texture().get_image(); var mid := im.get_height() / 2; var most := 0.0
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/last_ground.png")
	for y in range(mid - 24, mid + 48, 6):      # down to the near sand's edge, about 75 pixels under eye level
		var d := (_band(im, y) - _band(im, y + 12)).abs() * 255.0; most = maxf(most, maxf(d.x, maxf(d.y, d.z)))
	var ok := most <= LIMIT
	print("PASS" if ok else "FAIL", " E3 past the last ground, an eye 40 cm over the level's floor: the largest step from over eye level to the near sand's edge is %.0f of 255 (limit %.0f)" % [most, LIMIT])
	quit(1 if failed or not ok else 0); return true

func _band(im: Image, y: int) -> Vector3:      # the mean of six rows
	var s := Vector3.ZERO; var k := 0
	for r in 6:
		for x in range(0, im.get_width(), 3): var p := im.get_pixel(x, y + r); s += Vector3(p.r, p.g, p.b); k += 1
	return s / k
