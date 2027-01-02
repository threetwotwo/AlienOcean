## Water light table (adapters/godot/water_light_table.gd): what a creature reads out of the table is what the full maths gives (look/water_light_direct.gdshaderinc).
## 64 x 64 random cases a picture (direction, depth 0 to 12 m or 0 to 80 m), each drawn twice, once worked out and once read, by the lagoon's own water:
##   W1 the light from a direction, with the surface's own mirror: noon, a low sun, night
##   W2 the light on a surface, facing any way, with the bounce from below veiled
##   W3 the same two in deep water      W4 the sun that comes down to a depth
##   W6 what the albedo of a lit surface carries (w_fill_ratio)   W7 the light on it in nits (w_fill)   W8 the sun at a depth beside the sun lamp's own   W9 style A's sand bounce
##   W10 the table is ready in the frame in which the light changes: pictures that are taken once (the floor map) read it then
##   W11 where the ground falls away on one side, and over the drop-off: the open sea's water comes in   W12 with a level's even haze
##   W5 in the First Cave: the light from the six sides of a creature's corners (place_sides), mixed, is what a rock's face there gets (w_fill_here), at every spot with water all round
## Told in steps of lightness (L*, as the camera sees it, the worst of the three colours): one case in a hundred may be 1.5 off, the mean 0.2 (the most is 2.4, on the shaded underside of a thing 10 m below the floor its light comes from).
## W5 may be 8 off in one case in a hundred, the mean 0.5: close to a rock the two look 0.5 m past the spot in other directions, into the grid's 1.25 m steps, and neither is the truer.
## --fault reads the table 0.4 m too deep: must fail
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_water_light_table.gd
extends SceneTree
const CODE := """shader_type canvas_item;
render_mode unshaded, blend_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/water_light_%s.gdshaderinc"
#include "res://look/reef_light.gdshaderinc"
#define PLACE_P (vec3(reef_light_org.x, reef_light_lay.x, reef_light_org.y) + vec3(150.0 * (h(p + 3.0) - 0.5), 18.0 * h(p + 31.0), 60.0 * (h(p + 53.0) - 0.5)))      // somewhere in the First Cave
float wet(vec3 q) { vec3 s = vec3(textureSize(place_glow_tex, 0)); return textureLod(place_glow_tex, vec3((q.xz - reef_light_org.xy) / reef_light_org.z / s.xy + 0.5, ((q.y - reef_light_lay.x) / reef_light_lay.y + 0.5) / s.z), 0.0).a; }      // 1 = water at all eight corners of the grid's cell
uniform float what; uniform float deep; uniform float off; uniform float tell;
float h(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
void fragment() {
	vec2 p = floor(UV * 64.0); float z = 0.05 + deep * h(p), a = 6.2832 * h(p + 71.0), y = 2.0 * h(p + 137.0) - 1.0, k = h(p + 211.0);
	vec3 r = vec3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y)), c;
	%s
	if (what > 2.5 && what < 3.5 && wet(PLACE_P) < 0.98) c = vec3(0.0);      // in the rock no creature swims
	COLOR = vec4(c * (what < 1.5 ? water_exposure : 1.0), tell > 0.5 ? y : z);      // (the case itself beside its light)
}
"""
const FULL := """float mu = max(water_sun_w.y, 0.05);
	if (what < 0.5) c = wd_env(r, z, w_sun_phase(z, dot(r, water_sun_w), mu)) + k * wd_env_tir(r, z, w_sun_phase(0.0, dot(vec3(r.x, -r.y, r.z), water_sun_w), mu));
	else if (what < 1.5) c = max(wd_fill(z, 0.5 + 0.5 * y, k), vec3(1e-9)); else if (what < 2.5) c = w_Td(z); else if (what > 6.5) c = w_nemo_bounce(z, y) * water_exposure; else if (what > 5.5) c = w_Td(z) / w_Td(water_zref); else if (what > 4.5) c = w_fill(z, 0.5 + 0.5 * y) * water_exposure; else if (what > 3.5) c = w_fill_ratio(z, 0.5 + 0.5 * y); else c = w_fill_here(PLACE_P, r, max(water_y - PLACE_P.y, 0.0), 0.5 + 0.5 * y) * water_amb_ref * water_exposure;"""
const READ := """z += off; if (what < 0.5) c = creature_water_env_open(vec3(0.0, water_y - z, 0.0), r, k); else if (what < 1.5) c = creature_fill_open(z, 0.5 + 0.5 * y, k); else if (what < 2.5) c = wl_Td(z); else if (what > 6.5) c = w_bounce_at(z, y) * water_exposure; else if (what > 5.5) c = w_sun_at(z); else if (what > 4.5) c = w_fill_at(z, 0.5 + 0.5 * y) * water_exposure; else if (what > 3.5) c = w_ratio_at(z, 0.5 + 0.5 * y); else { vec3 e[6]; place_sides(PLACE_P + 3.0 * off, e); c = place_light_of(r, e[0], e[1], e[2], e[3], e[4], e[5]) * water_exposure; }"""
const CASES := [["W1 light from a direction, noon", 0, 12.0, 12.0], ["W1 light from a direction, low sun", 0, 12.0, 17.2], ["W1 light from a direction, night", 0, 12.0, 23.0],
	["W2 light on a surface, noon", 1, 12.0, 12.0], ["W2 light on a surface, low sun", 1, 12.0, 17.2], ["W3 deep: from a direction", 0, 80.0, 12.0], ["W3 deep: on a surface", 1, 80.0, 12.0], ["W4 the sun that comes down", 2, 12.0, 12.0],
	["W6 what the albedo carries, noon", 4, 12.0, 12.0], ["W6 what the albedo carries, low sun", 4, 12.0, 17.2], ["W6 deep: what the albedo carries", 4, 80.0, 12.0], ["W7 light on a lit surface, noon", 5, 12.0, 12.0], ["W7 light on a lit surface, night", 5, 12.0, 23.0],
	["W8 the sun beside the lamp's own", 6, 12.0, 12.0], ["W9 the sand's bounce", 7, 3.5, 12.0], ["W10 in the very frame the light changes", 5, 12.0, 17.2, 2],
	["W11 where the ground falls away to one side, over 9 m", 0, 9.0, 12.0, 6, {"water_eye_floor": 9.0, "water_open": Vector3(0.35, 0.3, -0.2)}], ["W11 over the drop-off, a low sun's bright side", 0, 30.0, 17.2, 6, {"water_eye_floor": 40.0, "water_open": Vector3(0.5, -0.5, 0.0), "water_sky_side": Vector3(3.0, 2.0, 1.0)}],
	["W12 a level's even haze", 0, 12.0, 12.0, 6, {"water_eye_floor": 9.0, "god_haze": 0.3}],
	["W5 a cave's own light from all sides", 3, 12.0, 12.0]]
var wr: WorldRoot; var vps := []; var n := 0; var i := 0; var bad := 0

func _initialize() -> void:
	root.size = Vector2i(64, 64)
	wr = WorldRoot.new(); root.add_child(wr); wr.tide_on = false
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 1.2, 0); wr.attach_camera(cam)
	for t in [["direct", FULL], ["read", READ]]:
		var sh := Shader.new(); sh.code = CODE % t; var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("off", 0.4 if "--fault" in OS.get_cmdline_user_args() else 0.0); m.set_shader_parameter("tell", float(t[0] == "read"))
		var vp := SubViewport.new(); vp.size = Vector2i(64, 64); vp.disable_3d = true; vp.use_hdr_2d = true; vp.transparent_bg = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var rect := ColorRect.new(); rect.size = Vector2(64, 64); rect.material = m; vp.add_child(rect); root.add_child(vp); vps.append(vp)

static func _l(v: float) -> float: return 116.0 * pow(maxf(v, 0.0), 1.0 / 3.0) - 16.0 if v > 0.008856 else 903.3 * v

func _process(_d: float) -> bool:
	if n == 0:
		wr.hours = CASES[i][3]; if CASES[i][1] == 3: wr.place_light = PlaceLight.from("res://assets/world/canyons/light.res"); wr.place_light.step(wr.place_light.ref); wr.env.sdfgi_enabled = false
		wr.apply(1.0)
		for vp in vps: vp.get_child(0).material.set_shader_parameter("what", float(CASES[i][1])); vp.get_child(0).material.set_shader_parameter("deep", CASES[i][2])
	if CASES[i].size() > 5: for k: String in CASES[i][5]: RenderingServer.global_shader_parameter_set(k, CASES[i][5][k])      # (after the world has set its own)
	elif i > 0 and CASES[i - 1].size() > 5: for k: String in CASES[i - 1][5]: RenderingServer.global_shader_parameter_set(k, {"water_eye_floor": 0.0, "water_open": Vector3.ZERO, "water_sky_side": Vector3.ZERO, "god_haze": 0.0}[k])
	n += 1
	if n < (CASES[i][4] if CASES[i].size() > 4 else 6): return false
	n = 0; var a: Image = vps[0].get_texture().get_image(); var b: Image = vps[1].get_texture().get_image(); var top := 0.0; var err := PackedFloat32Array(); var worst := ""
	for y in 64: for x in 64: var c := a.get_pixel(x, y); top = maxf(top, maxf(c.r, maxf(c.g, c.b)))
	var most := 0.0
	for y in 64: for x in 64:
		var c := a.get_pixel(x, y); var d := b.get_pixel(x, y); var e := 0.0
		for k in 3: e = maxf(e, absf(_l(c[k]) - _l(d[k])))
		if e > most: most = e; worst = "%.2f m deep, slope %.3f: %.4v read %.4v" % [c.a, d.a, Vector3(c.r, c.g, c.b), Vector3(d.r, d.g, d.b)]
		err.append(e)
	err.sort(); var mean := 0.0
	for e in err: mean += e / err.size()
	var cave: bool = CASES[i][1] == 3
	var ok := top > 0.0 and is_finite(mean) and err[int(err.size() * 0.99)] < (8.0 if cave else 1.5) and mean < (0.5 if cave else 0.2)
	print("%s %s: mean %.2f L*, one in a hundred %.2f, largest %.1f (%s), brightest %.3f" % ["PASS" if ok else "FAIL", CASES[i][0], mean, err[int(err.size() * 0.99)], most, worst, top])
	if not ok: bad += 1
	i += 1
	if i < CASES.size(): return false
	print("WATER_LIGHT_TABLE %s" % ("OK" if bad == 0 else "FAIL")); quit(mini(bad, 1)); return true
