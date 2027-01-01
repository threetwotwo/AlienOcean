## The water overhead, drawn small and enlarged with smoothing over time, against the same water drawn in full (look/sea_fresh.glsl, look/still_lens.gdshaderinc, look/mip_bias.gdshaderinc):
## a dark slab over pale sand, its image in moving waves, at the scale the Mac plays at (0.42, FSR 1 and TAA).
##   F1 the image of the slab stays dark: big shapes as in the full picture. (A sampler's mip bias mixed the mirror's levels, the image went pale)
##   F2 ripples keep their fine shapes: what is smaller than 16 pixels goes with the full picture. (TAA mixed ripples with older ripples and melted them)
##   F3 waves held still: the water stands still too. (Without the still lens it takes TAA's little shifts raw)
##   F4 the slab's own edge before the water stays as calm as without the cure
##   F5 a clear blade that writes depth, as a close fish's fins do: its edge before the water is as smooth as any. (The water's pixel beside it took its newest frame, and the edge stood in steps)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tests/test_water_fresh.gd [-- --fault=smooth|jitter]
##   --fault=smooth leaves TAA on the water (F1 and F2 must fail), =jitter lets it shake the lens (F3 must fail)
extends SceneTree
const T0 := 600.0; const RUN := 20; const HELD := 16
## [name, scale, TAA, the cure]
const SHOW := [["full", 1.0, false, true], ["small", 0.42, true, true], ["melted", 0.42, true, false], ["blade", 1.0, true, true]]
var wr: WorldRoot; var cam: Camera3D; var fault := ""; var n := 0; var v := 0; var k := 0; var bad := 0; var pics := {}; var last: Image; var shake := {}

func _box(size: Vector3, at: Vector3, c: Vector3) -> void:
	var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = size; b.mesh = m; var p := ShaderMaterial.new(); p.shader = load("res://look/body_surface.gdshader"); b.material_override = p
	p.set_shader_parameter("masks_in_color", false); p.set_shader_parameter("tint", c); p.set_shader_parameter("roughness_base", 0.9); b.position = at; root.add_child(b)

func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args(): if a.begins_with("--fault="): fault = a.trim_prefix("--fault=")
	root.size = Vector2i(768, 448); SeaMirror.ON = true; SeaMirror.SHOW = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var y := wr.water.level; cam.position = Vector3(0, y - 1.6, 0); cam.rotation_degrees = Vector3(20, 0, 0)
	_box(Vector3(60, 0.2, 60), Vector3(0, y - 2.5, 0), Vector3(0.5, 0.44, 0.33)); _box(Vector3(2.4, 0.25, 1.6), Vector3(0.6, y - 1.1, -4.2), Vector3(0.03, 0.03, 0.03))

## a blade, nearly level, whose upper edge lies before the water
const BLADE := Vector3(-1.0, -1.1, -3.0)
func _blade() -> void:
	var b := MeshInstance3D.new(); var m := QuadMesh.new(); m.size = Vector2(1.4, 0.16); b.mesh = m; var p := ShaderMaterial.new(); p.shader = Shader.new()
	p.shader.code = "shader_type spatial; render_mode depth_draw_always, cull_disabled; void fragment() { ALBEDO = vec3(0.02); ROUGHNESS = 1.0; SPECULAR = 0.0; ALPHA = 0.97; }"
	b.material_override = p; b.position = BLADE + Vector3(0, wr.water.level, 0); b.rotation_degrees = Vector3(0, 0, 7); root.add_child(b)

## along the blade's upper edge: the share of columns with a pixel the edge runs through (between a quarter and three quarters covered). Steps = hardly any
func _through(im: Image) -> float:
	var n_ := Vector2.ZERO
	for j in 120:
		var at := cam.unproject_position(BLADE + Vector3(0, wr.water.level, 0) + Vector3(lerpf(-0.6, 0.6, j / 119.0), 0.08, 0).rotated(Vector3.BACK, deg_to_rad(7.0))); var x := int(at.x); var y := int(at.y)
		var w := im.get_pixel(x, y - 5).g; var b := im.get_pixel(x, y + 5).g; var mid := 0.0
		for q in range(y - 4, y + 5): var c := (im.get_pixel(x, q).g - b) / (w - b if absf(w - b) > 0.01 else 1.0); if c > 0.25 and c < 0.75: mid = 1.0
		n_ += Vector2(mid, 1)
	return n_.x / n_.y

func _wear() -> void:
	var s: Array = SHOW[v]; root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if s[1] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR; root.scaling_3d_scale = s[1]; root.use_taa = s[2]
	SeaFreshEffect.ON = s[3] and not (fault == "smooth" and v == 1)

## the picture's mean light (0 to 255) in blocks of 2^p pixels, the water's part of it only (the upper 60 %)
func _blocks(im: Image, p: int) -> PackedFloat32Array:
	var c := im.duplicate() as Image; c.convert(Image.FORMAT_L8); for j in p: c.shrink_x2()
	var out := PackedFloat32Array(); for y in int(c.get_height() * 0.6): for x in c.get_width(): out.append(c.get_pixel(x, y).r * 255.0)
	return out

func _fine(im: Image) -> PackedFloat32Array:   # what is smaller than 16 pixels, in blocks of 4
	var a := _blocks(im, 2); var w := im.get_width() / 4; var b := _blocks(im, 4); var out := PackedFloat32Array(); var bh := b.size() / (w / 4)
	for y in mini(a.size() / w, bh * 4): for x in w: out.append(a[y * w + x] - b[(y / 4) * (w / 4) + x / 4])
	return out

func _goes_with(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var s := Vector3.ZERO; for j in mini(a.size(), b.size()): s += Vector3(a[j] * b[j], a[j] * a[j], b[j] * b[j])
	return s.x / maxf(sqrt(s.y * s.z), 1e-6)

func _still(a: Image, b: Image) -> Vector2:   # the mean change between two pictures: the open water, the slab and its edge
	var w := Vector3.ZERO; var e := Vector2.ZERO
	for y in range(0, int(a.get_height() * 0.8), 2): for x in range(0, a.get_width(), 2):
		var d := absf(a.get_pixel(x, y).g - b.get_pixel(x, y).g) * 255.0; var u := cam.project_ray_normal(Vector2(x, y))
		var s := cam.unproject_position(Vector3(0.6, wr.water.level - 1.1, -4.2)); var q := (Vector2(x, y) - s).abs()
		if q.x < 240.0 and q.y < 36.0: e += Vector2(d, 1)
		elif u.y > 0.2: w += Vector3(d, 1, 0)
	return Vector2(w.x / maxf(w.y, 1), e.x / maxf(e.y, 1))

func _say(id: String, yes: bool, what: String) -> void: print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(cam.position.y)
	if n < 30: return false
	var fft = wr._surface.fft; fft.hold = true
	if n == 30: _wear()
	if fault == "jitter": RenderingServer.global_shader_parameter_set("lens_still", 0.0)
	k += 1; var first := 40 if v == 0 else 0      # (the first one waits for shaders and the mirror)
	fft.time_s = T0 + minf(float(k - first - RUN), 0.0) / 30.0
	if k == first + RUN + 1: pics[SHOW[v][0]] = root.get_texture().get_image()
	if k > first + RUN + HELD:
		var im := root.get_texture().get_image()
		if last: shake[SHOW[v][0]] = shake.get(SHOW[v][0], Vector2.ZERO) + _still(last, im) / 3.0
		last = im
	if k < first + RUN + HELD + 4: return false
	if OS.get_environment("OUT") != "": (pics[SHOW[v][0]] as Image).save_png(OS.get_environment("OUT").path_join("wf_%s.png" % SHOW[v][0]))
	pics[SHOW[v][0] + "_held"] = last; k = 0; last = null; v += 1
	if v == SHOW.size() - 1: _blade()
	if v < SHOW.size(): _wear(); return false
	var a := _blocks(pics.full, 4); var b := _blocks(pics.small, 4); var err := 0.0; var o := a.duplicate(); o.sort(); var low := o[o.size() / 10]; var dark := Vector2.ZERO
	for j in a.size(): err += absf(a[j] - b[j]) / a.size(); if a[j] < low: dark += Vector2(b[j] - a[j], 1)
	var m := _goes_with(_fine(pics.full), _fine(pics.small)); var m0 := _goes_with(_fine(pics.full), _fine(pics.melted))
	_say("F1", err < 2.0 and absf(dark.x / dark.y) < 2.0, "big shapes as drawn in full: %.1f of 255 off, the darkest tenth %+.1f (under 2)" % [err, dark.x / dark.y])
	_say("F2", m > 0.9 and 1.0 - m < 0.5 * (1.0 - m0), "ripples go with the full picture %.3f (over .9, and half as much lost as by smoothing over time, %.3f)" % [m, m0])
	_say("F3", shake.small.x < 1.2, "waves held: the water changes %.2f a frame (under 1.2), smoothed over time %.2f" % [shake.small.x, shake.melted.x])
	_say("F4", shake.small.y < shake.melted.y + 0.7, "the slab and its edge change %.2f a frame, smoothed over time %.2f" % [shake.small.y, shake.melted.y])
	var t := _through(pics.blade_held); _say("F5", t > 0.3, "a clear blade's edge runs through a pixel in %.2f of its columns (over .3; in steps hardly any)" % t)
	if OS.get_environment("OUT") != "": pics.blade_held.save_png(OS.get_environment("OUT").path_join("wf_blade_held.png"))
	print("water fresh: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
