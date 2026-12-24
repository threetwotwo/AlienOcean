## A soft animal that wears another colour wears it everywhere, on its polyps too (look/soft_life.gdshader `dye`). Two leather toadstools side by side under the same light,
## one dyed pink, one green, seen from above: the light cancels out, so how much redder the one is than the other must be what the two colours say.
## On 24 Dec 2026 the polyps, which cover almost all of a cap, kept their own pale green: pink dishes came out green.
## It also fails when the sun's glint is far too strong, which it was until the same day: a white shine over everything, whatever its colour.
##   --fault polyps | glint: the polyps keep their own colour / the glint takes the sun's own setting and the water's fill for the skin's gloss: must fail
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_soft_dye.gd
extends SceneTree
const PINK := Color("#ea8fa6"); const GREEN := Color("#94c8a6")
var wr: WorldRoot; var cam: Camera3D; var n := 0

func _initialize() -> void:
	root.use_debanding = false
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false; cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam)
	var y := wr.water.level - 2.0; var soft := SoftLife.new(); root.add_child(soft)
	for i in 2: soft.add("leather_toadstool", Transform3D(Basis(), Vector3(-0.5 + i, y, 0.0)), 0.0, [PINK, GREEN][i])
	var fault: Array = {"polyps": ["heads = dyed(heads);", ""], "glint": ["lit_ * gloss * 0.04", "lit_ / v_fr * SPECULAR_AMOUNT * 0.04"]}.get(" ".join(OS.get_cmdline_user_args()).get_slice(" ", 1), [])
	for m: ShaderMaterial in (SoftLife._mats["leather_toadstool"] if fault else []):
		var s := Shader.new(); s.code = m.shader.code.replace(fault[0], fault[1]); assert(s.code != m.shader.code); m.shader = s
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.0; cam.look_at_from_position(Vector3(0, y + 1.5, 0), Vector3(0, y, 0), Vector3.FORWARD)

func _plain() -> void:      # the light as it lands, no film
	wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.ssil_enabled = false; wr.env.sdfgi_enabled = false; wr.cortao_fx.enabled = false
	wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0
	wr.under_quad.visible = false; wr.under_quad.layers = 0

func _process(_d: float) -> bool:
	_plain(); n += 1
	if n < 12: return false
	var im := root.get_texture().get_image()
	var redder := []; var seen := []
	for i in 2:
		var c := Vector3.ZERO; var at := Vector2i(cam.unproject_position(Vector3(-0.5 + i, cam.position.y - 1.5, 0.0)) * (float(im.get_width()) / root.get_visible_rect().size.x))
		for x in range(-12, 12): for z in range(-12, 12): var p := im.get_pixel(at.x + x, at.y + z).srgb_to_linear(); c += Vector3(p.r, p.g, p.b) / 576.0
		redder.append(c.x / maxf(c.y, 1e-5)); seen.append(c)
	var p := PINK.srgb_to_linear(); var g := GREEN.srgb_to_linear(); var want := (p.r / p.g) / (g.r / g.g); var got: float = redder[0] / redder[1]
	var ok := got > 0.75 * want and got < 1.35 * want and maxf(seen[0].x, seen[1].y) < 0.98 and minf(seen[0].y, seen[1].x) > 0.005
	print("SOFT DYE ", "PASS" if ok else "FAIL", " a pink cap is %.2f times redder than a green one, their colours say %.2f; seen %s %s" % [got, want, seen[0], seen[1]])
	if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit(0 if ok else 1); return true
