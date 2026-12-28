## A close fish's fins let through what stands behind them (fish/creature_school.gdshader fin_through; 28 Dec 2026, Gary: "Fish fins. They should be somewhat see through yes, for some species").
## A sergeant major before a wall, pale and then dark. What of the wall's change reaches the eye through a dot of the picture is the share that shows there, in the
## colour that shows most (a blue web lets blue through): 1 beside the fish, 0 on its flank.
##   FT1 through the web of its fins the wall shows by 0.2 to 0.95 over a good part of them; with the switch off (planted) hardly anywhere but along the outlines (RIM dots wide)
##   FT2 before open water the clear fins look much as the painted ones do (the water's colour was right, only the wall was missing): they differ by less than two thirds of what the missing wall makes. (Over
##       the eye's height: under it the painted web shows the sand of the place, and this open water has none)
##   FT3 their rays are as smooth as the skin: the smoothing over time does not take a fin for the sea's surface. Dot by dot against the same picture drawn four times as fine (planted: water at every height)
##   FT4 a fish that swims past leaves no trail: at 0.5 m/s the wall round it is as clean as behind the painted fins
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tests/test_fins_through.gd [-- --out=DIR]
extends SceneTree
const CM := preload("res://fish/creature_school_mesh.gd"); const HeadMotion := preload("res://fish/head_motion.gd")
const WHO := "abudefduf_vaigiensis_nemo"; const SETTLE := 14; const SPEED := 0.5; const RIM := 3
## name, the wall (0 = none, 1 = pale, 2 = dark), the fish (0 = away), the switch, how it is smoothed (time = TAA, fine = four times the dots, all = TAA with water at every height), swims
const SHOTS := [["pale wall", 1, 0, 1, "time", 0], ["dark wall", 2, 0, 1, "time", 0], ["pale", 1, 1, 1, "time", 0], ["dark", 2, 1, 1, "time", 0], ["pale off", 1, 1, 0, "time", 0], ["dark off", 2, 1, 0, "time", 0],
	["water", 0, 1, 1, "time", 0], ["water off", 0, 1, 0, "time", 0], ["fine", 1, 1, 1, "fine", 0], ["all water", 1, 1, 1, "all", 0], ["swims", 2, 1, 1, "time", 1], ["dark again", 2, 1, 1, "time", 0], ["swims off", 2, 1, 0, "time", 1]]
var wr: WorldRoot; var cam: Camera3D; var fish: MultiMeshInstance3D; var wall: Array = []; var bl := 0.0; var at := Vector3.ZERO; var n := 0; var v := -1; var k := 0; var bad := 0; var pics := {}; var out := ""; var pad := SeaSurface.SIDE_PAD

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.trim_prefix("--out=")
	root.size = Vector2i(640, 360); wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; wr.god_rays = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var s: Dictionary = CM.load_species(WHO); bl = s.bl_m; at = Vector3(0, wr.water.level - 5.0, 0); cam.position = at + Vector3(0.12 * bl, 0, 1.3 * bl); wr.cam_attr.frustum_near = 0.02
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = s.meshes[3]; mm.instance_count = 1; mm.set_instance_custom_data(0, Color(0, 0, 0, 0)); fish = MultiMeshInstance3D.new(); fish.multimesh = mm
	var hm = HeadMotion.new(s.swim, 1, 1); hm.put_unpaired(0, 0, Color(0, 0, 0, 0)); hm.put(0, 0, Color(0, 0, 0, 0)); hm.flush(); CM.through_from(s.meshes[3], 60.0)
	for q in CM.materials(s.meshes[3]): q.set_shader_parameter("head_tex", hm.tex); q.set_shader_parameter("who_tex", CM.who_table(PackedInt64Array([0]), {}, 0.0))
	fish.custom_aabb = AABB(-Vector3.ONE * 9.0, Vector3.ONE * 18.0); fish.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(fish); set_meta("keeps", hm)
	for c in [0.55, 0.06]:
		var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(8, 6, 0.2); b.mesh = m; var p := ShaderMaterial.new(); p.shader = load("res://look/body_surface.gdshader"); b.material_override = p
		p.set_shader_parameter("masks_in_color", false); p.set_shader_parameter("tint", Vector3.ONE * c); p.set_shader_parameter("roughness_base", 0.95); p.set_shader_parameter("caustic_strength", 0.0); b.position = at + Vector3(0, 0, -0.8); b.visible = false; root.add_child(b); wall.append(b)

func _stand(x: float) -> void: fish.multimesh.set_instance_transform(0, Transform3D(Basis().scaled(Vector3.ONE * bl), at + Vector3(x, 0, 0)))

func _wear() -> void:
	var s: Array = SHOTS[v]; for j in 2: wall[j].visible = s[1] == j + 1
	fish.visible = s[2] == 1; for q in CM.materials(fish.multimesh.mesh): if q.get_shader_parameter("fin_through") != null: q.set_shader_parameter("fin_through", float(s[3]))
	root.use_taa = s[4] != "fine"; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = 2.0 if s[4] == "fine" else 1.0
	WaterlineEffect.hs = 1e6 if s[4] == "all" else 0.0

func _say(id: String, yes: bool, what: String) -> void: print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1
func _off(a: Image, b: Image, on: PackedInt32Array) -> float:
	var s := 0.0; for i in on: var p := a.get_pixel(i % a.get_width(), i / a.get_width()); var q := b.get_pixel(i % a.get_width(), i / a.get_width()); s += absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)
	return s * 85.0 / maxf(on.size(), 1.0)

func _steps(a: Image, b: Image, on: PackedInt32Array) -> float:      # what differs from dot to dot, not in broad tone: little steps along a thin ray
	var w := a.get_width(); var s := 0.0; var d := func(x: int, y: int) -> float: var c := a.get_pixel(x, y) - b.get_pixel(x, y); return (c.r + c.g + c.b) * 85.0
	for i in on:
		var x := i % w; var y := i / w; var m := 0.0
		for q in 9: m += d.call(x + q % 3 - 1, y + q / 3 - 1) / 9.0
		s += pow(d.call(x, y) - m, 2.0)
	return sqrt(s / maxf(on.size(), 1.0))

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(cam.position.y)
	if n < 12: return false
	if v < 0: v = 0; _wear()
	k += 1; var last := SETTLE + (16 if v < 3 else 0); _stand(float(SHOTS[v][5]) * SPEED * (k - last) / 60.0)
	if SHOTS[v][4] == "all": WaterlineEffect.hs = 1e6
	if k <= last: return false
	pics[SHOTS[v][0]] = root.get_texture().get_image(); if out != "": pics[SHOTS[v][0]].save_png(out.path_join("ft_%s.png" % String(SHOTS[v][0]).replace(" ", "_")))
	k = 0; v += 1
	if v < SHOTS.size(): _wear(); return false
	var w: int = pics.pale.get_width(); var share := func(a: String, b: String) -> Array:
		var got := []; for i in w * int(pics.pale.get_height()):
			var x := i % w; var y := i / w; var d: Color = pics[a].get_pixel(x, y) - pics[b].get_pixel(x, y); var all: Color = pics["pale wall"].get_pixel(x, y) - pics["dark wall"].get_pixel(x, y)
			got.append(maxf(d.r / maxf(all.r, 0.02), maxf(d.g / maxf(all.g, 0.02), d.b / maxf(all.b, 0.02))))
		return got
	var on: Array = share.call("pale", "dark"); var off: Array = share.call("pale off", "dark off"); var h: int = pics.pale.get_height(); var web := PackedInt32Array(); var high := PackedInt32Array(); var round_it := PackedInt32Array(); var was := 0; var body := 0
	for i in on.size():
		var x := i % w; var y := i / w; if x < RIM or y < RIM or x >= w - RIM or y >= h - RIM: continue
		if off[i] < 0.5: body += 1
		if on[i] > 0.2 and on[i] < 0.95 and off[i] < 0.1: web.append(i); if y < 0.47 * h: high.append(i)
		var least := 1.0; var most := 0.0; for j: int in [i - RIM, i + RIM, i - RIM * w, i + RIM * w]: least = minf(least, minf(off[j], on[j])); most = maxf(most, off[j])
		if off[i] > 0.2 and off[i] < 0.95 and most < 0.95: was += 1
		if off[i] > 0.97 and on[i] > 0.97 and least > 0.97: round_it.append(i)
	_say("FT1", web.size() > 0.03 * body and was < 0.15 * web.size(), "the wall shows through %d dots of fin, of %d of fish; painted as before: %d" % [web.size(), body, was])
	var d2 := _off(pics.water, pics["water off"], high); var p2 := _off(pics.pale, pics["pale off"], high); _say("FT2", d2 < 0.65 * p2 and high.size() > 0.25 * web.size(), "before open water %d of those dots differ by %.1f of 255 from the painted fins, before the wall by %.1f" % [high.size(), d2, p2])
	var d3 := _steps(pics.pale, pics.fine, web); var p3 := _steps(pics["all water"], pics.fine, web); _say("FT3", d3 < 0.88 * p3, "their finest grain stands %.2f of 255 from the picture drawn four times as fine, %.2f with the smoothing left out" % [d3, p3])
	var trail := func(a: Image, b: Image) -> int:
		var c := 0
		for i in round_it: c += int(_off(a, b, PackedInt32Array([i])) > 10.0)
		return c
	var d4: int = trail.call(pics.swims, pics["dark again"]); var p4: int = trail.call(pics["swims off"], pics["dark off"]); _say("FT4", d4 <= p4 + 40, "swimming it leaves %d dots of the wall unclean, with painted fins %d (of %d)" % [d4, p4, round_it.size()])
	print("fins through: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
