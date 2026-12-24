## The water at eye level (look/underwater_view.gdshader, look/water_physics.gdshaderinc w_glow_by): over a reef whose sand falls away, the water
## overhead and the water just under eye level are one water and meet in one colour. Until 24 Dec a line of sight was coloured by how deep it ENDED,
## so just under eye level a bright blue band stood against the green above it.
##   E1 between two rows of the open water 12 pixels apart, from over eye level to the near sand's edge, no colour steps by more than LIMIT of 255
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_eye_level.gd [-- --fault]
##   --fault: the ray's end again: E1 must fail
extends SceneTree
const LIMIT := 12.0
const DEEP := 9.0             # m of water over the reef's sand
const FALLS := 15.0           # m, from 14 to 40 m away
var wr: WorldRoot; var cam: Camera3D; var n := 0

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
	var sand := MeshInstance3D.new(); sand.mesh = am; sand.material_override = m; sand.position.y = wr.floor_y; root.add_child(sand)
	cam.position = Vector3(0, wr.floor_y + 2.6, 0); wr.set_fov(62.0)

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(cam.position.y)
		if "--fault" in OS.get_cmdline_user_args():
			var sh := Shader.new(); sh.code = wr.under_mat.shader.code.replace("max(-d.y, 0.0) * min(L, w_glow_reach());", "max(-d.y, 0.0) * L;")
			if sh.code == wr.under_mat.shader.code: print("FAIL the fault could not be planted")
			wr.under_mat.shader = sh
	if n < 60: return false
	var im := root.get_texture().get_image(); var mid := im.get_height() / 2
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT") + "/eye_level.png")
	var step := 0.0; var at := 0
	for y in range(mid - 30, mid + 72, 6):      # from the water overhead down over eye level and the far ground, to just over the near sand's edge
		var a := _band(im, y - 6); var b := _band(im, y + 6); var d := maxf(absf(a.x - b.x), maxf(absf(a.y - b.y), absf(a.z - b.z))) * 255.0
		if d > step: step = d; at = y - mid
	var ok := step <= LIMIT
	print("PASS" if ok else "FAIL", " E1 the largest step in the water round eye level is %.0f of 255, %d pixels under it (limit %.0f)" % [step, at, LIMIT])
	quit(0 if ok else 1); return true

func _band(im: Image, y: int) -> Vector3:      # the mean of six rows
	var s := Vector3.ZERO; var k := 0
	for r in 6:
		for x in range(0, im.get_width(), 3): var p := im.get_pixel(x, y + r); s += Vector3(p.r, p.g, p.b); k += 1
	return s / k
