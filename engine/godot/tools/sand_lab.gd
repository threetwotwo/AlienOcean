## Sand lab 0.1.0 (28 Dec 2026, sand thread): the touched sand (adapters/godot/sand_marks.gd) in the game's own sand, water and light, a picture in about a minute.
##   WHAT=shapes   a ball drawn through it, a hand's print, a blow, three small feet; AT="0.5,2,6" seconds to save; CAM=x,y,z,x,y,z,fov  HOURS=11  W HH  OUT=dir  NUMBERS=1 prints volume, slope, depth
## Run: GALLIVM_PERF=no_aos_sampling AO_SAND_MARKS=1 OUT=/tmp/s xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/sand_lab.gd
extends SceneTree
const DEEP := 6.0
var wr: WorldRoot; var cam: Camera3D; var marks: SandMarks; var t := 0.0; var wait := 12; var at: Array = []; var ground: ShaderMaterial; var shapes := Shapes.new()
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

## a piece of floor as the game's are: gentle swells, corners 14 cm apart, its collider its own triangles
static func floor_piece(size := 16.0, step := 0.14, y := -DEEP) -> MeshInstance3D:
	var n := int(size / step); var no := FastNoiseLite.new(); no.seed = 3; no.frequency = 0.16; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1: for i in n + 1: var x := (float(i) / n - 0.5) * size; var z := (float(j) / n - 0.5) * size; st.set_color(Color.WHITE); st.add_vertex(Vector3(x, y + 0.09 * no.get_noise_2d(x * 3.0, z * 3.0), z))
	for j in n: for i in n: var a := j * (n + 1) + i; for q in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]: st.add_index(q)
	st.generate_normals(); var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return mi

func _initialize() -> void:
	root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/sand")); Engine.physics_ticks_per_second = 60
	wr = WorldRoot.new(); wr.floor_y = -DEEP; root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	ground = WorldTextures.make_material("res://assets/world/worldtex")
	var far := floor_piece(200.0, 4.0, -DEEP - 0.12); far.material_override = ground; root.add_child(far)
	var fl := floor_piece(); fl.material_override = ground; root.add_child(fl); fl.create_trimesh_collision()
	marks = SandMarks.new(); root.add_child(marks); marks.join(fl, ground)
	for s in _env("AT", "0.5,2,6").split(",", false): at.append(float(s))
	_shoot_from.call_deferred()

func _shoot_from() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); var c := _env("CAM", "0.2,-5.1,1.25,0,-6.0,0,50").split_floats(",")
	cam.look_at_from_position(Vector3(c[0], c[1], c[2]), Vector3(c[3], c[4], c[5]), Vector3.UP); wr.set_fov(c[6]); wr.apply(cam.global_position.y)

func _y(x: float, z: float) -> float: var f := marks.floor_at(x, z, -DEEP + 1.0); return f[0] if not f.is_empty() else -DEEP

func _ball(who, x: float, z: float, r: float, deep: float) -> void: var y := _y(x, z); marks.press(who, Vector3(x, y + r, z), r, deep, y)

class Shapes:
	## ball(who, x, z, r, deep), blow(x, z, dir, r, pit, lifted)
	func play(t: float, dt: float, ball: Callable, blow: Callable, marks: SandMarks) -> void:
		if t < 1.6: var u := t / 1.6; ball.call("drag", -0.75 + 1.0 * u, -0.28 + 0.10 * sin(u * 5.0), 0.05, 0.020)
		else: marks.lift("drag")
		if t > 0.3 and t < 0.9:      # a hand: palm and five fingers
			var k := smoothstep(0.3, 0.5, t); ball.call("palm", 0.42, 0.16, 0.055, 0.014 * k); ball.call("heel", 0.42, 0.205, 0.045, 0.012 * k)
			for f in 5: var a := -0.95 + 0.42 * f; for j in 3: var l := 0.058 + 0.021 * j * (1.0 if f > 0 else 0.7); ball.call("f%d%d" % [f, j], 0.42 + sin(a) * l, 0.16 - cos(a) * l, 0.011, 0.007 * k)
		if absf(t - 0.5) < dt * 0.5: blow.call(-0.35, 0.2, Vector3(0.5, 0, 0), 0.05, 0.010, 0.010)
		if t > 0.2 and t < 1.4: for i in 8: if absf(t - 0.2 - 0.14 * i) < 0.03: ball.call("toe%d" % i, 0.05 + 0.045 * i, 0.42 + 0.02 * (i % 2), 0.008, 0.005)

func _physics_process(dt: float) -> bool:
	if wait > 0: return false
	if SandMarks.ON: shapes.play(t, dt, _ball, func(x, z, dir, r, pit, up): marks.blow(Vector3(x, _y(x, z), z), dir, r, pit, up), marks); marks.tick(dt)
	t += dt; return false

## between two pictures only the sand's own small pictures are drawn: the place and the sea wait
func _drawn(on: bool) -> void:
	root.disable_3d = not on; wr.set_process(on)
	var sea: FftSea = wr._surface.fft if is_instance_valid(wr._surface) else null
	if sea: sea.set_process(on)

func _numbers() -> void:
	var sum := 0.0; var air := 0.0; var up := 0.0; var low := 0.0; var high := 0.0; var steep := 0.0; var ab := 0.0
	for key in marks.tiles:
		var img := marks.read(key); if img == null: continue
		for j in range(8, 248): for i in range(8, 248):
			var c := img.get_pixel(i, j); sum += c.r; air += c.b; ab += absf(c.r); low = minf(low, c.r); high = maxf(high, c.r); steep = maxf(steep, maxf(absf(img.get_pixel(i + 1, j).r - c.r), absf(img.get_pixel(i, j + 1).r - c.r)))
	var ml := CELL_ML; print("SAND t %.2f  tiles %d  low %.1f mm  high %.1f mm  steepest %.0f deg  moved %.0f ml  net %.1f ml (in the water %.1f)  touches %d  steps %d" % [t, marks.tiles.size(), low, high, rad_to_deg(atan(steep / (SandMarks.CELL * 1000.0))), ab * ml * 0.5, (sum + air) * ml, air * ml, marks.touches, marks.steps])
const CELL_ML := SandMarks.CELL * SandMarks.CELL * 1000.0      # a millimetre on one cell

func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if at.is_empty(): quit(); return true
	_drawn(t >= at[0] - 0.06)
	if t >= at[0]: root.get_texture().get_image().save_png("%s/s_%05.2f.png" % [_env("OUT", "/tmp/sand"), at[0]]); if _env("NUMBERS", "1") == "1": _numbers()
	if t >= at[0] and _env("MAP", "") != "": var im := RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(marks._vp[1])); im.save_exr("%s/m_%05.2f.exr" % [_env("OUT", "/tmp/sand"), at[0]])
	if t >= at[0]: at.pop_front(); print("SAND LAB picture after ", Time.get_ticks_msec() / 1000, " s")
	return false
