## What the underside of the sea mirrors (adapters/godot/sea_mirror.gd, look/sea_under.gdshader): a bright ball under water, marked as a thing that moves
## (as a fish or the girl), its image read back from drawn frames.
##   R1 the image stands where a mirror puts it: at the ball's place mirrored in the level, within 1.5 degrees, on a sea made nearly still,
##      from several places, one after the other. Read as the difference of a picture with the ball and one without
##   R2 the ball gone: the image is gone two pictures later
##   R3 a level's finest ripples ("ripple") make the image soft and lose none of its light: drawn out up and down by twice their slope over its
##      share of the way, less to the sides (a tilt across the view turns the ray by its slope times the sine of the view)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_true_mirror.gd [-- --fault]
##   --fault leaves the mirror camera off (the floor map alone knows no fish): R1 must fail
extends SceneTree
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
uniform float paint;
void fragment() { ALBEDO = vec3(paint); }     // nits: what the mirror camera keeps (its exposure is 1)
"""
const AT := [[1.0, 1.0, 3.0, 0.0], [1.0, 1.4, 5.0, 12.0], [0.5, 0.6, 2.0, -10.0], [1.5, 0.8, 4.0, 0.0], [1.2, 2.0, 8.0, 5.0]]      # eye depth, ball depth, how far (m), to the side (degrees)
var wr: WorldRoot; var cam: Camera3D; var ball: MeshInstance3D; var n := 0; var i := 0; var part := 0; var bad := 0; var worst := 0.0; var note := []; var bare: Image

func _paint(c: float) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = CODE; var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("paint", c); return m

func _initialize() -> void:
	root.size = Vector2i(640, 360); SeaMirror.ON = true
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 40.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	SeaMirror.SHOW = not "--fault" in OS.get_cmdline_user_args()
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); sand.mesh = pm; sand.material_override = _paint(300.0); sand.position.y = wr.water.level - 2.4; root.add_child(sand)
	ball = MeshInstance3D.new(); var s := SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 32; s.rings = 16; ball.mesh = s; ball.material_override = _paint(6e4); root.add_child(ball)
	SeaFloorMap.mark_mover(ball)

func _put(a: Array) -> Vector2:   # -> where its image should be seen: degrees over the horizon, degrees to the side
	var t := deg_to_rad(a[3]); cam.position = Vector3(0, wr.water.level - a[0], 0)
	ball.position = Vector3(a[2] * sin(t), wr.water.level - a[1], -a[2] * cos(t)); ball.scale = Vector3.ONE * (0.03 * a[2] + 0.06)
	var up := rad_to_deg(atan2(a[0] + a[1], a[2])); cam.rotation_degrees = Vector3(up, 0, 0); return Vector2(up, a[3])

func _see(over: float) -> Array:   # [middle of the bright spot: degrees up, degrees to the side, pixels]
	var im := root.get_texture().get_image(); var sum := Vector3.ZERO; var cnt := 0
	for y in im.get_height(): for x in im.get_width():
		if im.get_pixel(x, y).get_luminance() - bare.get_pixel(x, y).get_luminance() > 0.08:
			var d := cam.project_ray_normal(Vector2(x + 0.5, y + 0.5)); if rad_to_deg(asin(d.y)) > over: sum += d; cnt += 1
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT").path_join("tm_%d_%d.png" % [part, i]))
	if cnt < 6: return [Vector2(99, 99), cnt]
	var d := sum.normalized(); return [Vector2(rad_to_deg(asin(d.y)), rad_to_deg(atan2(d.x, -d.z))), cnt]

const SLOPE := 0.08
func _spread(over: float) -> Array:   # [light, its spread up and down, to the sides (degrees), the brightest pixel]
	var im := root.get_texture().get_image(); var s := 0.0; var m := Vector2.ZERO; var q := Vector2.ZERO; var top := 0.0
	for y in im.get_height(): for x in im.get_width():
		var c := im.get_pixel(x, y).srgb_to_linear().get_luminance(); var l := c - bare.get_pixel(x, y).srgb_to_linear().get_luminance(); top = maxf(top, c)
		if absf(l) < 0.002: continue
		var d := cam.project_ray_normal(Vector2(x + 0.5, y + 0.5)); var a := Vector2(rad_to_deg(asin(d.y)), rad_to_deg(atan2(d.x, -d.z)))
		if a.x > over: s += l; m += l * a; q += l * a * a
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT").path_join("tm_soft_%d.png" % n))
	if s <= 0.0: return [0.0, 0.0, 0.0, top]
	m /= s; q = q / s - m * m; return [s, sqrt(maxf(q.x, 0.0)), sqrt(maxf(q.y, 0.0)), top]

var _sharp := []; var _k := -1
func _end(id: String, what: String, yes: bool) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what, " ", note); if not yes: bad += 1
	note = []; part += 1

func _process(_d: float) -> bool:
	n += 1
	if n == 2:   # a nearly still sea: the ripples would scatter the image over some degrees
		var p: Dictionary = wr.sea_params(); p.swell_hs = 0.0; p.U10 = 0.3; p.fetch_km = 0.01
		wr._surface.fft.set_params(p); RenderingServer.global_shader_parameter_set("water_ripple_off", 1.0)
	if n == 2: wr.apply(-1.0); wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 0.05
	if n == 30: Engine.time_scale = 0.0      # both pictures of a pair see the same water
	if n < 36: return false
	match part:
		0:
			var want := _put(AT[i]); var at := n % 12; ball.visible = at >= 6
			if at == 5: bare = root.get_texture().get_image()
			elif at == 11 and bare != null:
				var g := _see(0.5 * want.x); worst = maxf(worst, (g[0] as Vector2).distance_to(want)); note.append("%.2f,%.2f of %.2f,%.2f (%d px)" % [g[0].x, g[0].y, want.x, want.y, g[1]]); i += 1
				if i == AT.size(): _end("R1", "the image stands where a mirror puts it, worst %.2f of 1.5 degrees" % worst, worst < 1.5); i = AT.size() - 1
		1:
			var want := _put(AT[i]); ball.visible = false
			if n % 12 == 5: var g := _see(0.5 * want.x); note.append("%d px" % g[1]); _end("R2", "gone with the ball", g[1] < 6)
		2:
			var a: Array = AT[1]; var want := _put([a[0], a[1], a[2], 0.0]); var at := n % 24; ball.visible = at >= 12; wr.env.tonemap_exposure = 0.15
			if at == 0: _k += 1; var r: float = [-1.0, SLOPE][mini(_k, 1)]; SeaMirrorEffect.soft = r >= 0.0; RenderingServer.global_shader_parameter_set("water_ripple", r if not "--fault" in OS.get_cmdline_user_args() else 0.0)
			elif at == 11 and _k >= 0: bare = root.get_texture().get_image()
			elif at == 23 and _k >= 0:
				var g := _spread(0.3 * want.x)
				if _k == 0: _sharp = g
				else:
					var up := rad_to_deg(2.0 * SLOPE * a[1] / (a[0] + a[1])); var side := up * sin(deg_to_rad(want.x)); var got := Vector2(sqrt(maxf(g[1] ** 2 - _sharp[1] ** 2, 0.0)), sqrt(maxf(g[2] ** 2 - _sharp[2] ** 2, 0.0)))
					note = ["light %.2f of the sharp image's" % (g[0] / maxf(_sharp[0], 1e-6)), "brightest %.2f, was %.2f" % [g[3], _sharp[3]]]
					_end("R3", "the finest ripples spread it by %.1f degrees up and down (should be %.1f), %.1f to the sides (%.1f)" % [got.x, up, got.y, side],
						absf(got.x / up - 1.0) < 0.35 and absf(got.y / side - 1.0) < 0.5 and absf(g[0] / maxf(_sharp[0], 1e-6) - 1.0) < 0.25)
					SeaMirrorEffect.soft = true; RenderingServer.global_shader_parameter_set("water_ripple", 0.0);
		3: print("true mirror: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
	return false
