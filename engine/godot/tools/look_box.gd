## Look box 1.0.0 (water and light thread, 22 Dec): the game's own water, light and sea (WorldRoot) over a stand-in reef of boxes and balls,
## many settings in one run. Loads in about a minute and takes ~20 s a picture in the cloud, where the lagoon takes ~30 min and ~4 min, so a
## lever is tried here first and then judged in the lagoon (tools/water_lab.gd).
## BOX="new;before:BEFORE;pale:scat=3"   levers: tools/water_levers.gd        OUT=dir   W=640 HH=360 (picture size)   HOURS=12   DEEP=9 (m of water over the sand; 2.4)
## LIGHT=sunny_garden   a ready light of world_dress/light, over these DEEP metres; single settings of it as levers: BOX="now;teal:level.cdom=.04"
## CAMS=side,over,arch,sun,air   side = along the reef, over = the ceiling, arch = undersides and shade, sun = into the light, air = from above, top = straight down, window = from below up into the sky, rays = into the sun past a head, for the shafts, lens = 1 cm over the still level (in or out of a wave, by the lever clock)
## SCALE=.67   drawn smaller and enlarged (FSR 1), as the game does on the Mac (FSR=2: FSR 2). SMAA=1 smooths the steps of edges before the enlarging
## Run: GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/look_box.gd
extends SceneTree

const CAMS := {       # from, to, field of view
	"side": [Vector3(0, 1.1, 9), Vector3(0, 1.25, 0), 62.0], "over": [Vector3(-1.5, 0.7, 7), Vector3(0, 2.2, 0), 70.0],
	"arch": [Vector3(4.6, 0.7, 3.4), Vector3(6.6, 0.95, -1), 60.0], "sun": [Vector3(6.4, 0.5, -4.2), Vector3(6.6, 1.5, 0), 65.0],
	"air": [Vector3(0, 4.6, 9), Vector3(0, 1.0, -2), 62.0], "top": [Vector3(1.5, 6.0, 5.0), Vector3(1.5, 0.0, 4.5), 55.0], "sky": [Vector3(0, 4.6, 9), Vector3(0, 9.6, -2), 70.0],
	"window": [Vector3(0, 0.9, 9), Vector3(0, 4.9, 5.2), 75.0], "rim": [Vector3(0, 2.6, 9), Vector3(0, 2.6, 0), 62.0], "lens": [Vector3(0, 2.41, 9), Vector3(0, 2.41, 0), 62.0], "rays": [Vector3.ZERO, Vector3.UP, 75.0], "row": [Vector3(0, 1.15, 14), Vector3(0, 1.15, 20), 62.0]}
## FALLS=15   the sand falls away by so many metres behind the reef, 14 to 40 m from the rim camera: the water overhead and the water under eye level must meet in one colour
## CAMS=row   what the water leaves of a thing's contrast with distance: boards half pale, half dark, all as large in the picture, 2 to 32 m away on the empty side; printed as KEPT (L* between the
## halves in % of the nearest board's, then the halves' own L* and the open water's beside them), over 4 s, because the light net wanders. Far reef in other games: 23 to 43 %, ours 57 to 66 (plans/look/subnautica2_dec23/GAPS.md, point 4)
const ROW := [2.0, 4.0, 6.0, 9.0, 13.0, 18.0, 24.0, 32.0]
const HEADS := [[-3, 0.5, -1, 2.4, 1.3, 1.8], [-3.1, 1.25, -1, 3.2, 0.45, 2.4], [-6, 0.4, -6, 3, 1.6, 2], [1, 0.3, -4, 1.6, 1.4, 1.6],
	[0.9, 0.95, -4, 2.5, 0.35, 2.2], [-1, 0.4, -11, 3.6, 1.8, 2.4], [9, 0.5, -9, 4, 1.7, 3], [3, 0.4, -14, 4, 1.6, 2]]      # x y z, size
const ARCH := [[5.3, 0.7, 0, 0.9, 1.5, 1.2], [8.1, 0.7, 0, 0.9, 1.5, 1.2], [6.7, 1.65, 0, 4.2, 0.45, 1.6]]
const CORAL := [[-2.6, 1.6, -0.6, 0.9, 0.35, 0.8], [0.7, 1.25, -3.7, 0.8, 0.3, 0.8]]

var wr: WorldRoot
var cam: Camera3D
var levers := WaterLevers.new()
var variants: Array
var cams := _env("CAMS", "side,over,arch").split(",")
var drop := float(_env("DEEP", "2.4")) - 2.4     # DEEP=9: the same reef with 9 m of water over its sand
var vi := -1            # variant
var ci := 0             # camera
var wait := 3

static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "640")), int(_env("HH", "360"))); root.use_taa = _env("TAA", "1") == "1"
	if _env("SMAA", "") == "1": root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	if _env("SCALE", "") != "": root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if _env("FSR", "1") == "2" else Viewport.SCALING_3D_MODE_FSR; root.scaling_3d_scale = float(_env("SCALE", "1")); if _env("FSR", "1") == "2": root.use_taa = false
	variants = WaterLevers.parse(_env("BOX", "new;before:BEFORE"))
	wr = WorldRoot.new(); wr.floor_y = -drop; root.add_child(wr); wr.hours = float(_env("HOURS", "12")); wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam)
	root.add_child(wr.make_surface()); levers.wr = wr
	var rock := _mat(Color(0.30, 0.28, 0.27)); var red := _mat(Color(0.62, 0.20, 0.08)); var pale := _mat(Color(0.62, 0.55, 0.42))
	_add(_sand(), Vector3.ZERO, _mat(Color(0.50, 0.44, 0.33)))
	var box := BoxMesh.new(); var ball := SphereMesh.new(); ball.radial_segments = 48; ball.rings = 24
	for b in HEADS: _add(ball, Vector3(b[0], b[1], b[2]), rock, Vector3(b[3], b[4], b[5]))
	for b in ARCH: _add(box, Vector3(b[0], b[1], b[2]), rock, Vector3(b[3], b[4], b[5]))
	for b in CORAL: _add(ball, Vector3(b[0], b[1], b[2]), red, Vector3(b[3], b[4], b[5]))
	SunMap.set_level({"base": 1.0, "waves": 0.4, "wave_m": 2.7, "places": [{"at": [-2.6, 0.6, 1.7], "r": 0.9, "k": 1.6}, {"at": [6.7, 0.2, 0.0], "r": 1.1, "k": 1.6}, {"at": [0.7, 3.7, 1.3], "r": 0.8, "k": 1.6}]}, Transform3D(Basis.IDENTITY, Vector3(0, -drop, 0)), self)
	if _env("LIGHT", "") != "": WorldRoot.set_light({"light": _env("LIGHT", ""), "water": {"depth": 2.4 + drop}}, Transform3D(Basis.IDENTITY, Vector3(0, -drop, 0)), self)
	if _env("RAY", "") != "": var big := _add(ball, Vector3(-2.9, 2.0, 1.6), rock, Vector3(2.6, 0.2, 1.5)); SeaFloorMap.mark_mover(big)      # a wide flat animal overhead: it must cut the shafts and the light on the sand alike
	if "row" in cams:
		for i in ROW.size():
			for h in 2: _add(box, _board(i) + Vector3(0, drop, 0) + Vector3(cos(deg_to_rad(-35.0 + 10.0 * i)), 0, sin(deg_to_rad(-35.0 + 10.0 * i))) * ROW[i] * 0.0175 * (1 if h else -1), _mat(Color(0.62, 0.60, 0.56) if h else Color(0.08, 0.075, 0.07)), Vector3(ROW[i] * 0.035, ROW[i] * 0.07, 0.02), -deg_to_rad(-35.0 + 10.0 * i))
	for i in 7: _add(box, Vector3(-1.2 + 0.17 * i, 0.35 + 0.05 * (i % 3), 3.2 + 0.2 * (i % 2)), pale, Vector3(0.07, 0.7 + 0.1 * (i % 3), 0.07), i * 0.7)

func _board(i: int) -> Vector3:      # its middle
	var a := deg_to_rad(-35.0 + 10.0 * i); return Vector3(-sin(a), 0, cos(a)) * float(ROW[i]) + (CAMS["row"][0] as Vector3) - Vector3(0, drop, 0)

func _light(im: Image, at: Vector2, half: Vector2) -> Vector3:      # the mean light of a patch
	var c := Vector3.ZERO; var n := 0
	for y in range(int(at.y - half.y), int(at.y + half.y) + 1, 2):
		for x in range(int(at.x - half.x), int(at.x + half.x) + 1, 2): var p := im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1)).srgb_to_linear(); c += Vector3(p.r, p.g, p.b); n += 1
	return c / n

func _lab(c: Vector3) -> Vector3:
	var f := func(t: float) -> float: return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var X: float = f.call(c.dot(Vector3(0.4124, 0.3576, 0.1805)) / 0.9505); var Y: float = f.call(c.dot(Vector3(0.2126, 0.7152, 0.0722))); var Z: float = f.call(c.dot(Vector3(0.0193, 0.1192, 0.9505)) / 1.089)
	return Vector3(116.0 * Y - 16.0, 500.0 * (X - Y), 200.0 * (Y - Z))

var _sum: Array = []      # the row's patches, summed over several seconds: the light net wanders over the boards
var _sums := 0
func _row(im: Image) -> void:
	if _sums == 0: _sum = []; for i in ROW.size() * 3: _sum.append(Vector3.ZERO)
	_sums += 1
	for i in ROW.size():
		var c := _board(i); var r: Vector3 = cam.global_basis.x * float(ROW[i]) * 0.0175; var px := absf(cam.unproject_position(c + r).x - cam.unproject_position(c).x)
		for k in 3: _sum[i * 3 + k] += _light(im, cam.unproject_position(c + r * [-1.0, 1.0, 5.0][k]), Vector2(px * 0.6, px * 1.2))

func _kept(v: String) -> void:
	var first := 0.0; var o := ""
	for i in ROW.size():
		var pale := _lab(_sum[i * 3] / _sums); var dark := _lab(_sum[i * 3 + 1] / _sums); var open := _lab(_sum[i * 3 + 2] / _sums)
		var d := absf(pale.x - dark.x); if i == 0: first = maxf(d, 0.1)
		o += "  %d m %d %% (%d %d w%d)" % [ROW[i], roundi(100.0 * d / first), roundi(pale.x), roundi(dark.x), roundi(open.x)]
	var w := _lab(_sum[3 * 4 + 2] / _sums); _sums = 0
	print("KEPT ", v, o, "   open water L* %d, chroma %d, hue %d" % [roundi(w.x), roundi(Vector2(w.y, w.z).length()), posmod(roundi(rad_to_deg(atan2(w.z, w.y))), 360)])

func _mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader")
	m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(c.r, c.g, c.b)); m.set_shader_parameter("roughness_base", 0.9)
	return m

func _sand() -> Mesh:   # 400 m of low rolling sand
	var pl := PlaneMesh.new(); pl.size = Vector2(400, 400); pl.subdivide_width = 400; pl.subdivide_depth = 400
	var st := SurfaceTool.new(); st.create_from(pl, 0)
	var am := st.commit(); var md := MeshDataTool.new(); md.create_from_surface(am, 0)
	for i in md.get_vertex_count():
		var v := md.get_vertex(i)
		v.y = 0.07 * sin(v.x * 0.9 + 1.3 * sin(v.z * 0.4)) + 0.05 * sin(v.z * 1.1 + v.x * 0.3); v.y -= float(_env("FALLS", "0")) * smoothstep(5.0, 31.0, -v.z); md.set_vertex(i, v)
	am.clear_surfaces(); md.commit_to_surface(am); st.create_from(am, 0); st.generate_normals()
	return st.commit()

func _add(mesh: Mesh, at: Vector3, m: Material, size := Vector3.ONE, turn := 0.0) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.material_override = m
	i.position = at - Vector3(0, drop, 0); i.scale = size; i.rotation.y = turn; root.add_child(i)
	return i

func _process(_d: float) -> bool:
	if ci < cams.size() and cams[ci] == "lens" and is_instance_valid(wr._surface): wr.set_eye_wave(wr._surface.fft.height_at(cam.global_position.x, cam.global_position.z)); wr.apply(cam.global_position.y - wr._eye_wave)
	if wait > 0:
		wait -= 1
		if vi >= 0 and cams[ci] == "row" and wait < 72 and wait % 6 == 0: _row(root.get_texture().get_image())
		return false
	if vi >= 0:
		var im := root.get_texture().get_image(); im.save_png("%s/%s__%s.png" % [_env("OUT", "user://"), cams[ci], variants[vi][0]])
		if cams[ci] == "row": _kept(variants[vi][0])
		print("BOX ", cams[ci], " ", variants[vi][0], " ", Time.get_ticks_msec() / 1000, " s, hour ", snappedf(wr.hours, 0.001), ", in full sun ", snappedf(wr._sunny, 0.001), ", the wave at the eye ", snappedf(wr._eye_wave, 0.001), " m")
	vi += 1
	if vi >= variants.size(): vi = 0; ci += 1
	if ci >= cams.size(): quit(); return true
	wait = (48 if vi == 0 else 24) + (60 if cams[ci] == "row" else 0)      # the light and the anti-aliasing settle
	levers.use(variants, vi)
	var c: Array = CAMS[cams[ci]]
	if cams[ci] == "rays":      # toward the sun past the first head, wherever the hour puts it
		var h := Vector3(wr._sun_w.x, 0, wr._sun_w.z).normalized(); var e := Vector3(-3.1, 1.0, -1) - 5.0 * h; c = [e, e + h + 0.45 * Vector3.UP, 75.0]
	cam.look_at_from_position(c[0] - Vector3(0, drop, 0), c[1] - Vector3(0, drop, 0), Vector3.UP); wr.set_fov(c[2]); wr.apply(cam.global_position.y)
	return false
