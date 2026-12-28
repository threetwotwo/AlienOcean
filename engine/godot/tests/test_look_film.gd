## The look's film (look/agx_post.glsl look_film, a level's "film"): the picture on the screen against the film's own formula, on cards of known light.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_look_film.gd   (-- --fault: a film with another contrast must fail F1; -- --fault-cut: light cut off at full must fail F5)
##   F1 share 1: every card within 1.5 of 255 of the locked picture's film (plans/look/dream_dec22/src/post.py film(), written again here)
##   F2 no step on the way in: at a share of nearly 0 the cards look as Godot's own film draws them, within 2 of 255
##   F3 the veil ("veil" .3, film off): one bright card on black keeps all its light (within 2 %), its middle loses some, the black round it gains some, softly
##   F4 the moons' discs are graded as sky only where the sky is seen: one behind a wall leaves no trace on it
##   F5 the brightest light pales and keeps its form: a turquoise sky from 3 to 8 times white gets steadily paler and is never flat; a sunlit yellow stays yellow
##   F7 a pixel that is no number (a material's power of a negative paint) leaves no trace: no white ball of glare round it, no black dot (28 Dec 2026, the First Cave's white dots)
##   F6 the night eye ("rods"): a dim red card turns blue, a red card far brighter stays red, and at a share of 0 nothing changes
extends SceneTree

const HUES := [Vector3(1, 1, 1), Vector3(1.0, 0.45, 0.3), Vector3(1.0, 0.8, 0.2), Vector3(0.2, 0.7, 0.8), Vector3(0.45, 0.35, 0.8), Vector3(0.05, 0.3, 0.5)]
const LIGHT := [0.01, 0.04, 0.1, 0.18, 0.35, 0.7, 1.4, 3.0]
const GRADE := {"tonemap_exposure": 0.76, "adjustment_contrast": 1.07, "adjustment_saturation": 1.45}
var bad := 0

func _init() -> void:
	root.size = Vector2i(320, 240); root.use_hdr_2d = true
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var fx := AgxEffect.new(); fx.mode = 3; fx.grade_far = -1.0; fx.exposure = 2e-4; fx.buf_scale = 2e-4; fx.film = 1.0; fx.film_ev = 0.1
	if "--fault" in OS.get_cmdline_user_args(): fx.film_con = 1.15
	var comp := Compositor.new(); comp.compositor_effects = [fx]
	var we := WorldEnvironment.new(); we.environment = env; we.compositor = comp; root.add_child(we)
	var cam := Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 6.0; root.add_child(cam); cam.position = Vector3(4, 3, 5); cam.make_current()
	var sh := Shader.new(); sh.code = "shader_type spatial; render_mode unshaded, fog_disabled; uniform vec3 c; void fragment() { ALBEDO = c; }"
	for i in LIGHT.size(): for j in HUES.size():
		var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; m.mesh = q; var mat := ShaderMaterial.new(); mat.shader = sh
		mat.set_shader_parameter("c", HUES[j] * LIGHT[i]); m.material_override = mat; m.position = Vector3(i + 0.5, j + 0.5, 0); root.add_child(m)
	AgxEffect.film_room = false      # F1 is the locked picture's own film, with its short shoulder; the room above it (28 Dec) has test_film_room.gd
	var a := await _look(); var worst := 0.0; var at := ""
	AgxEffect.film_room = true; var today := await _look()
	for i in LIGHT.size(): for j in HUES.size():
		var d := _off(a[i][j], _film(HUES[j] * LIGHT[i], 0.1))
		if d > worst: worst = d; at = "%s x %s: %s for %s" % [HUES[j], LIGHT[i], a[i][j], _film(HUES[j] * LIGHT[i], 0.1)]
	_say("F1 the film on the screen, worst card off by %.2f of 255 (limit 1.5)  %s" % [worst, at], worst < 1.5)
	# F5: the same cards again as light far over full: a patch of sky seen through the water, and a sunlit yellow suit
	var n := 0; var sky := Vector3(0.01, 0.52, 1.0); var suit := Vector3(1.0, 0.39, 0.02)   # as measured in the garden
	for m in root.get_children(): if m is MeshInstance3D: (m.material_override as ShaderMaterial).set_shader_parameter("c", (sky if n % HUES.size() == 0 else suit) * (2.0 + n / HUES.size())); n += 1
	var hot := await _look(); var red := []; var step := 999.0; var blue := 0.0
	for i in LIGHT.size():
		if "--fault-cut" in OS.get_cmdline_user_args(): hot[i][0] = _film(sky * (2.0 + i), 0.1, true)
		red.append(roundi(hot[i][0].x * 255.0)); if i: step = minf(step, (hot[i][0].x - hot[i - 1][0].x) * 255.0)
		if i < 3: blue = maxf(blue, absf(hot[i][1].z - _film(suit * (2.0 + i), 0.1, true).z) * 255.0)
	_say("F5 sky of 2 to 9 times white: its red goes %s, smallest step %.1f of 255 (at least 4), at the end %d (at least 140); a yellow of 2 to 4 times white keeps its blue within %.1f (limit 12)" % [red, step, red[-1], blue],
		step >= 4.0 and red[-1] >= 140 and blue < 12.0)
	for i in LIGHT.size(): for j in HUES.size(): ((root.get_children().filter(func(x): return x is MeshInstance3D)[i * HUES.size() + j] as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("c", HUES[j] * LIGHT[i])
	fx.rods = 0.85; var eye := await _look(); fx.rods = 0.0; var day := await _look(); var same := 0.0
	for i in LIGHT.size(): for j in HUES.size(): same = maxf(same, _off(day[i][j], today[i][j]))
	_say("F6 the night eye: a dim red card is %s (bluer than red), a bright one %s (red over blue), and without it no card moves (%.2f)" % [eye[1][1], eye[7][1], same], eye[1][1].z > eye[1][1].x and eye[7][1].x > eye[7][1].z and same < 0.5)
	var card := (root.get_children().filter(func(x): return x is MeshInstance3D)[3 * HUES.size() + 3] as MeshInstance3D).material_override as ShaderMaterial; var before := await _whole()
	var hole := Shader.new(); hole.code = "shader_type spatial; render_mode unshaded, fog_disabled; uniform vec3 c; uniform vec2 at; void fragment() { ALBEDO = c; if (ivec2(FRAGCOORD.xy) == ivec2(at)) ALBEDO.g = sqrt(-c.g); }"
	card.shader = hole; card.set_shader_parameter("at", root.get_camera_3d().unproject_position(Vector3(3.5, 3.5, 0)) / Vector2(root.get_visible_rect().size) * Vector2(before.get_size())); var after := await _whole(); var moved := 0.0
	for y in before.get_height(): for x in before.get_width():
		var u := before.get_pixel(x, y); var v := after.get_pixel(x, y); moved = maxf(moved, maxf(absf(u.r - v.r), maxf(absf(u.g - v.g), absf(u.b - v.b))) * 255.0)
	card.shader = sh; _say("F7 one pixel that is no number moves nothing in the picture: most %.2f of 255 (limit 1)" % moved, moved < 1.0)
	fx.film = 0.0001; fx.godot_film = Vector4(GRADE.tonemap_exposure, 1.4, GRADE.adjustment_contrast, GRADE.adjustment_saturation)
	var b := await _look()
	fx.film = 0.0; env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_agx_contrast = 1.4; env.adjustment_enabled = true
	for k in GRADE: env.set(k, GRADE[k])
	var c := await _look(); worst = 0.0; at = ""
	for i in LIGHT.size(): for j in HUES.size():
		var d := _off(b[i][j], c[i][j])
		if d > worst: worst = d; at = "%s x %s: %s for %s" % [HUES[j], LIGHT[i], b[i][j], c[i][j]]
	_say("F2 the first step of the way in against Godot's film, worst card off by %.2f of 255 (limit 2)  %s" % [worst, at], worst < 2.0)
	# F3: linear light, no film at all
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; env.tonemap_exposure = 1.0; env.adjustment_enabled = false
	for m in root.get_children(): if m is MeshInstance3D: m.visible = m.position.distance_to(Vector3(4.5, 2.5, 0)) < 0.1; m.position = Vector3(4, 3, 0) if m.visible else m.position
	var d0 := await _sum(); fx.veil = 0.3; var d1 := await _sum()
	_say("F3 the veil: all light %.4f before, %.4f with it; middle %.3f -> %.3f; one card away %.4f -> %.4f" % [d0[0], d1[0], d0[1], d1[1], d0[2], d1[2]],
		absf(d1[0] / d0[0] - 1.0) < 0.02 and d1[1] < 0.95 * d0[1] and d1[1] > 0.7 * d0[1] and d1[2] > 0.002 and d1[2] < 0.1 * d0[1])
	# F4: a coloured wall in front of a moon, in the game's own curve
	var fy := AgxEffect.new(); fy.exposure = 1.0; fy.buf_scale = 1.0; fy.moon_a = Vector4(0, 0, -1, 0.1); comp.compositor_effects = [fy]
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 40.0
	for m in root.get_children(): if m is MeshInstance3D and m.visible: m.scale = Vector3.ONE * 20.0; (m.material_override as ShaderMaterial).set_shader_parameter("c", Vector3(0.01, 0.1, 0.3))
	for k in 12: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); var mid := im.get_pixel(im.get_width() / 2, im.get_height() / 2); var side := im.get_pixel(im.get_width() / 2 + im.get_height() / 3, im.get_height() / 2)
	var off := _off(_srgb(Vector3(mid.r, mid.g, mid.b)), _srgb(Vector3(side.r, side.g, side.b)))
	_say("F4 a moon behind a wall (or behind the water) leaves no disc on it: off by %.2f of 255 (limit 0.5)  %s, beside it %s" % [off, mid, side], off < 0.5 and mid.b > 0.01)
	quit(1 if bad else 0)

func _whole() -> Image:
	for k in 12: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _sum() -> Array:   # all the picture's light, its middle's, and that one card's width beside the card
	for k in 12: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); var s := 0.0; var w := im.get_width(); var h := im.get_height()
	for y in h: for x in w: s += im.get_pixel(x, y).g
	return [s / (w * h), im.get_pixel(w / 2, h / 2).g, im.get_pixel(w / 2 + h / 6, h / 2).g]

func _look() -> Array:   # the middle of every card, display light, sRGB
	for k in 12: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image(); var out := []
	for i in LIGHT.size():
		var row := []
		for j in HUES.size():
			var at := root.get_camera_3d().unproject_position(Vector3(i + 0.5, j + 0.5, 0)) / Vector2(root.get_visible_rect().size) * Vector2(im.get_size()); var p := im.get_pixelv(Vector2i(at)); row.append(_srgb(Vector3(p.r, p.g, p.b)))
		out.append(row)
	return out

func _film(x: Vector3, ev: float, cut := false) -> Vector3:   # cut: light over full simply cut off, as it was before the shoulder
	x = x * Vector3(1.12, 1.0, 1.03) * pow(2.0, ev); var l := x.dot(Vector3(0.2126, 0.7152, 0.0722)); var o := Vector3.ZERO
	for k in 3: x[k] = maxf(l + (x[k] - l) * 1.13, 0.0) + [0.0035, 0.0042, 0.0077][k]
	var lo := x.dot(Vector3(0.25, 0.6, 0.15)); var f := func(v: float) -> float: return v * (1.0 + v / 25.0) / (1.0 + v)
	for k in 3: o[k] = 0.18 * pow(maxf(0.35 * x[k] / lo * f.call(lo) + 0.65 * f.call(x[k]), 1e-6) / 0.18, 1.3)
	if cut: return _srgb(o)
	# the shoulder: over .9 each layer fills softly, and what two full layers can't hold goes into the third
	var by := [o.x, o.y, o.z]; by.sort(); var over: float = maxf(by[1] - 1.0, 0.0)
	for k in 3: if o[k] > 0.9: o[k] = 0.9 + 0.1 * (1.0 - exp((0.9 - o[k]) / 0.1))
	return _srgb(o.lerp(Vector3.ONE * maxf(o.x, maxf(o.y, o.z)), over / (1.0 + over)))
func _srgb(v: Vector3) -> Vector3:
	for k in 3: v[k] = clampf(12.92 * v[k] if v[k] < 0.0031308 else 1.055 * pow(v[k], 1.0 / 2.4) - 0.055, 0.0, 1.0)
	return v
func _off(a: Vector3, b: Vector3) -> float: return maxf(absf(a.x - b.x), maxf(absf(a.y - b.y), absf(a.z - b.z))) * 255.0
func _say(what: String, ok: bool) -> void:
	print("PASS " if ok else "FAIL ", what); if not ok: bad += 1
