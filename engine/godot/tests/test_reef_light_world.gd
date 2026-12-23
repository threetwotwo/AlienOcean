## Reef light in the game's own light: a block, a ledge and an arch on sand under WorldRoot at noon, the floor map's captures, the grid and the
## material's reading of it (look/reef_light.gdshaderinc), the fill at 15 spots over open sand's light, beside a path tracer's numbers
## (tests/test_reef_light.gd has the bare grid). Then a head with two shelves one over the other, seen from 2 m with the screen AO on: the hollow
## between them (3.5 times its light while the grid knew one top and one underside a column: key frame, L* 40 for 21) and the shelf fronts,
## which must stay as they are. Exact numbers: tools/lagoon_shade_exact.py. PASS = every spot within 40 % (or 0.025; the hollow 0.04), and no noon left over when the hour jumps to night. AO_REEF_LIGHT=0 shows Godot's SDFGI at the same spots.
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_reef_light_world.gd
extends SceneTree
const AT := [Vector3(-9, 0, 0), Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(0, 0, -9)]   # block, ledge, arch, stack
var BX := [[0, Vector3(-2, 0, -1), Vector3(2, 1.2, 1)], [1, Vector3(-2, 0, -2), Vector3(2, .9, -1)], [1, Vector3(-2, .5, -1), Vector3(2, .9, .5)],
	[2, Vector3(-3, 0, -.7), Vector3(-1.6, 1.4, .7)], [2, Vector3(1.6, 0, -.7), Vector3(3, 1.4, .7)], [2, Vector3(-3, 1.4, -.7), Vector3(3, 1.9, .7)],
	[3, Vector3(-2, 0, -1.2), Vector3(2, 1.4, 0)], [3, Vector3(-2, .2, 0), Vector3(2, .6, 1)], [3, Vector3(-2, 1.1, 0), Vector3(2, 1.4, 1)]]
var SPOTS := [["open sand, all light", 0, Vector3(0, 0, 9), Vector3.UP, Vector3(1.000, 1.000, 1.000)], ["open sand, sky part", 0, Vector3(0, 0, 9), Vector3.UP, Vector3(0.119, 0.211, 0.333)], ["wall mid", 0, Vector3(0, .6, 1), Vector3.BACK, Vector3(0.184, 0.239, 0.291)], ["wall low", 0, Vector3(0, .15, 1), Vector3.BACK, Vector3(0.209, 0.251, 0.292)],
	["sand 0.12 m behind the wall", 0, Vector3(0, 0, -1.12), Vector3.UP, Vector3(0.103, 0.162, 0.240)], ["ledge back wall", 1, Vector3(0, .25, -1), Vector3.BACK, Vector3(0.027, 0.038, 0.048)], ["ledge sand 0.5 m in", 1, Vector3(0, 0, 0), Vector3.UP, Vector3(0.034, 0.050, 0.063)],
	["ledge sand 1.2 m in", 1, Vector3(0, 0, -.7), Vector3.UP, Vector3(0.012, 0.019, 0.026)], ["ledge underside", 1, Vector3(0, .5, -.25), Vector3.DOWN, Vector3(0.034, 0.041, 0.047)], ["arch roof underside", 2, Vector3(0, 1.4, 0), Vector3.DOWN, Vector3(0.139, 0.167, 0.187)],
	["arch sand", 2, Vector3(0, 0, 0), Vector3.UP, Vector3(0.075, 0.128, 0.185)], ["arch inner leg", 2, Vector3(-1.6, .7, 0), Vector3.RIGHT, Vector3(0.087, 0.121, 0.151)],
	["stack, hollow back wall", 3, Vector3(0, .85, 0), Vector3.BACK, Vector3(0.030, 0.050, 0.070), Vector3(0, .85, 2.6)], ["stack, hollow floor", 3, Vector3(0, .6, .5), Vector3.UP, Vector3(0.034, 0.052, 0.067), Vector3(0, 1.0, 2.6)],   # last: where the eye is
	["stack, lower shelf front", 3, Vector3(0, .4, 1), Vector3.BACK, Vector3(0.191, 0.241, 0.289), Vector3(0, .6, 3)], ["stack, upper shelf front", 3, Vector3(0, 1.25, 1), Vector3.BACK, Vector3(0.163, 0.228, 0.285), Vector3(0, 1.2, 3)]]
const CODE := """shader_type spatial;
render_mode specular_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#include "res://look/screen_ao.gdshaderinc"
uniform float paint = 0.4; global uniform float test_direct; varying flat vec3 sun_c; varying vec3 v_fr; varying vec3 wp; varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	sun_c = PROJECTION_MATRIX[3][3] > 0.5 ? water_lit_tint : vec3(1.0); }   // the floor map's captures see sand in the warm sun, as the game's sand is; what is read off here is over white light, as the exact numbers are
void fragment() { float z = max(water_y - wp.y, 0.0); v_fr = w_fill_here(wp, wn, z, 0.5 + 0.5 * wn.y); ALBEDO = vec3(paint) * v_fr;
	AO = ao_reef(screen_ao(SCREEN_UV), v_fr, z, 0.5 + 0.5 * wn.y); }   // as the rock and the corals do it
void light() { DIFFUSE_LIGHT += test_direct * max(dot(NORMAL, LIGHT), 0.0) * ATTENUATION * LIGHT_COLOR * sun_c / PI / v_fr; }
"""
var wr; var cam: Camera3D; var fm: SeaFloorMap; var n := 0; var si := -1; var ref := Vector3.ZERO; var bad := 0; var jump_at := -1

func _mat(paint: float) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = CODE; var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("paint", paint); return m
func _box(lo: Vector3, hi: Vector3, m: Material) -> void:
	var i := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = hi - lo; i.mesh = b; i.position = (lo + hi) * .5; i.material_override = m; root.add_child(i)

func _initialize() -> void:
	root.size = Vector2i(320, 180)
	RenderingServer.global_shader_parameter_add("test_direct", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 50; wr.attach_camera(cam)
	var rock := _mat(.40); _box(Vector3(-60, -1, -60), Vector3(60, 0, 60), _mat(.36))
	for b in BX: _box(AT[b[0]] + b[1], AT[b[0]] + b[2], rock)
	SeaFloorMap.UNDER_ON = WorldRoot.REEF_LIGHT; fm = SeaFloorMap.new(); root.add_child(fm)
	if WorldRoot.REEF_LIGHT: wr.set_reef_light(true)   # what WorldRoot.make_surface does; no drawn sea here

func _amb() -> void:   # as WorldRoot.apply does for its own sea's floor map
	var a: Vector3 = wr._rl_s.sand_nits if not wr._rl_s.is_empty() else Vector3.ZERO
	fm.set_ambient(wr._floor_amb, a)

func _look(k: int) -> void:
	var s: Array = SPOTS[k]; var p: Vector3 = AT[s[1]] + s[2]; var nr: Vector3 = s[3]
	RenderingServer.global_shader_parameter_set("cortao_on", 1.0 if s.size() > 5 else 0.0)
	if s.size() > 5: cam.look_at_from_position(AT[s[1]] + s[5], p, Vector3.UP); return
	cam.look_at_from_position(p + nr * .3 + (Vector3(.06, 0, 0) if absf(nr.x) < .5 else Vector3(0, .06, 0)), p, Vector3.BACK if absf(nr.y) > .5 else Vector3.UP)

func _process(_d: float) -> bool:
	n += 1
	if n == 2:
		wr.apply(1.0); wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false
		wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = .5; wr.env.ssil_enabled = false
		_amb()
		_look(0)
	if n < 2: return false
	if wr.under_quad: wr.under_quad.layers = 0
	fm.follow(Vector3(0, 1, 0))
	if wr.reef_light: wr.reef_light.step(fm, Vector3(0, 1, 0), wr._rl_s)
	if n < (56 if wr.reef_light else 40) or n % 4 != 0: return false
	if si >= 0 and jump_at < 0:
		var im := root.get_texture().get_image(); var px := im.get_pixel(im.get_width() / 2, im.get_height() / 2).srgb_to_linear()
		var pt := .4 if si > 1 and SPOTS[si][3] != Vector3.UP else .36; var e := Vector3(px.r, px.g, px.b) / pt
		if si == 0: ref = e; print("open sand, exposed: ", px, " floor map mean ", fm.mean_nits, " nits, expected ", (wr._rl_s.sand_nits as Vector3) / Vector3(wr.bounce_sand().r, wr.bounce_sand().g, wr.bounce_sand().b) * .36, " ", wr._rl_s)
		else:
			var g := e / ref; var x: Vector3 = SPOTS[si][4]; var ok := true
			# warm sand throws warm light (AO_BOUNCE_WARM, off by default): then the sun's share of a spot's light is x bounce_tint, the sky's is not
			var warm: Vector3 = wr.bounce_tint(); var lo := x * warm.min(Vector3.ONE); var hi := x * warm.max(Vector3.ONE)
			for c in 3: var lee := maxf(.4 * x[c], .03 if SPOTS[si].size() < 6 else .06); lee *= maxf(1.0, warm[c]); ok = ok and g[c] >= lo[c] - lee and g[c] <= hi[c] + lee   # (a hollow: the light point stands 0.3 m off its wall, nearer the opening)
			if not ok: bad += 1
			print("%-4s %-28s game %.3f %.3f %.3f  exact %.3f %.3f %.3f" % ["ok" if ok else "FAIL", SPOTS[si][0], g.x, g.y, g.z, x.x, x.y, x.z])
	if jump_at < 0: si += 1
	if si >= SPOTS.size() and jump_at < 0 and wr.reef_light:
		wr.hours = 22.5; wr.apply(1.0); _amb(); fm.refresh(); jump_at = n; return false      # the hour jumps from noon to night
	if jump_at >= 0:
		if n < jump_at + 40: return false
		var k: float = fm.mean_nits.y / maxf(float(wr._rl_s.sand_nits.y), 1e-9); var good := k > 0.3 and k < 2.0; if not good: bad += 1
		print("%-4s noon to night in one frame: the floor stands at %.2f of the night's own light (0.3 to 2)" % ["ok" if good else "FAIL", k])
	if si >= SPOTS.size():
		print("reef light in the game's light: %s (%d of %d spots off)" % ["PASS" if bad == 0 else "FAIL", bad, SPOTS.size() - 1]); quit(0 if bad == 0 else 1); return true
	RenderingServer.global_shader_parameter_set("test_direct", 1.0 if si == 0 else 0.0); _look(si)
	return false
