## Sun map (adapters/godot/sun_map.gd): one picture lights what lies under water and the shafts in it. Flat sand 2.4 m down at noon, one bright
## place on it (twice the sun, half elsewhere) and later a wide flat mover over it. Read back from drawn frames:
##   U1 the sand at the place takes 4 times the sun of the sand round it, and the bright patch lies on the thing named, not beside it
##   U2 the shafts' sum looking across at mid depth is highest where the sun's ray to that patch passes at that depth (within 0.35 m: the noon sun does
##      not stand straight overhead, so the shaft leans), and next to nothing 4 m beside it
##   U3 a mover overhead takes the light from the patch and from the shaft alike
##   U5 the long waves' beams move light, they add none: over the whole open water their sum is next to nothing (beams alone lit it up and down
##      as waves passed, 22 Dec). --fault lights all the water 1.3 x: must fail
##   U4 with no place and no waves nothing is drawn and the sand takes plain sun (the look of a level without "sun")
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sun_map.gd
extends SceneTree
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/mover_shade.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() { ALBEDO = vec3(0.2 * caustic_sun(wp, water_y - wp.y, water_sun_w, 0.01, TIME, 0.0) * mover_shade(wp, TIME)); }
"""
const SPOT := Vector3(1.5, 0.0, -6.0)
var wr: WorldRoot; var cam: Camera3D; var n := 0; var step := 0; var bad := 0; var mover: MeshInstance3D; var got := {}

func _initialize() -> void:
	root.size = Vector2i(320, 180); root.use_taa = true
	WorldRoot.GOD_WIDE = 5.0; WorldRoot.ROCK_SHADE = 1.0
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sh := Shader.new(); sh.code = CODE; var m := ShaderMaterial.new(); m.shader = sh
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(200, 200); sand.mesh = pm; sand.material_override = m; sand.position.y = wr.water.level - 2.4; root.add_child(sand)
	mover = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(3, 0.1, 3); mover.mesh = b; mover.position = SPOT + Vector3(-0.2, sand.position.y + 2.0, 0); mover.visible = false
	root.add_child(mover); SeaFloorMap.mark_mover(mover)
	SunMap.set_level({"base": 0.5, "waves": 0.0, "places": [{"at": [SPOT.x, -SPOT.z, sand.position.y], "r": 0.9, "k": 2.0}]}, Transform3D.IDENTITY, self)

func _plain() -> void:   # the picture as it is written: no film curve, no water over it
	wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false
	wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0

func _down(p: Vector3) -> void: cam.look_at_from_position(p + Vector3(0, 0.6, 0), p, Vector3.FORWARD)
func _across() -> void: cam.look_at_from_position(Vector3(SPOT.x, wr.water.level - 1.3, 0.0), Vector3(SPOT.x, wr.water.level - 1.3, -8.0))

func _lum(x0: float, x1: float, y0 := 0.45, y1 := 0.55) -> float:
	var im := root.get_texture().get_image(); var s := 0.0; var k := 0
	for y in range(int(y0 * im.get_height()), int(y1 * im.get_height())):
		for x in range(int(x0 * im.get_width()), int(x1 * im.get_width())): s += im.get_pixel(x, y).srgb_to_linear().g; k += 1
	return s / k

func _ok(id: String, what: String, yes: bool, m: Dictionary) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what, " ", m); if not yes: bad += 1

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(1.0); _plain()
	var floor_y := wr.water.level - 2.4; var at := Vector3(SPOT.x, floor_y, SPOT.z)
	match step:
		0: _down(at); if n > 24: got.on = _lum(.45, .55); step = 1; n = 3
		1: _down(at + Vector3(3, 0, 0)); if n > 12: got.off = _lum(.45, .55); step = 2; n = 3
		2: _down(at + Vector3(0.9, 0, 0)); if n > 12: got.rim = _lum(.45, .55); step = 3; n = 3
		3: _down(at); mover.visible = true; if n > 12: got.under = _lum(.45, .55); mover.visible = false; step = 4; n = 3
		4:
			wr.under_mat.set_shader_parameter("god_k", 2.0); _across()
			if n > 40:
				var im := root.get_texture().get_image(); var w := im.get_width(); var best := -1.0; var row := []
				for x in range(4, w - 4): row.append(_lum(float(x - 3) / w, float(x + 4) / w)); best = maxf(best, row[-1])
				var half := (best + _lum(.02, .10)) * 0.5; var sum := 0.0; var k := 0      # the middle of its brighter half: its flat top has no one highest column
				for i in row.size(): if row[i] > half: sum += i + 4.5; k += 1
				got.beam_x = 6.0 * tan(deg_to_rad(30.0)) * im.get_width() / im.get_height() * (2.0 * sum / k / w - 1.0)
				got.beam = (best - 0.5) * 4.0; got.beside = (_lum(.02, .10) - 0.5) * 4.0; step = 5; n = 3
		5: mover.visible = true; if n > 40: got.beam_cut = (_lum(.45, .55) - 0.5) * 4.0; got.beam_mid = got.beam; mover.visible = false; step = 6; n = 3
		6:
			SunMap.level = {}; wr.under_mat.set_shader_parameter("god_k", 1.0); _down(at)
			if n > 12: got.plain = _lum(.45, .55); got.none = wr.sun_map.vp.render_target_update_mode == SubViewport.UPDATE_DISABLED; step = 7; n = 3
		7, 8:   # the same water without and with the long waves, looked across, over 6 s of them
			wr.under_mat.set_shader_parameter("god_k", 2.0); _across()
			if n == 4: SunMap.set_level({"waves": 0.0001 if step == 7 else 0.4, "wave_m": 2.7, "haze": 0.0, "places": [{"at": [0, 0, 0], "r": 90.0, "k": 1.3}] if step == 8 and "--fault" in OS.get_cmdline_user_args() else []}, Transform3D.IDENTITY, self)
			var key := "calm" if step == 7 else "sum"
			if n > 30 and n % 10 == 0: got[key] = got.get(key, 0.0) + (_lum(.05, .95, .1, .8) - 0.5) * 4.0 / 9.0
			if n >= 120: step += 1; n = 3
		9:
			_ok("U1", "the named spot takes 4 x the sun of the sand round it, falling off at its rim", absf(got.on / got.off - 4.0) < 0.3 and got.rim < 0.6 * got.on, {"on": got.on, "off": got.off, "rim": got.rim})
			var lean := wr._sun_w.x / wr._sun_w.y * (2.4 - 1.3)      # from the patch up toward the sun, to the eye's depth
			_ok("U2", "the shaft stands over its patch and nowhere else (against the water 4 m beside it)", absf(got.beam_x - lean) < 0.35 and got.beam - got.beside > 0.6, {"x_m": got.beam_x, "the ray's": lean, "sum_m": got.beam, "beside_m": got.beside})
			_ok("U3", "a mover overhead takes both", got.under < 0.45 * got.on and got.beam_cut - got.beside < 0.5 * (got.beam - got.beside), {"sand": got.under / got.on, "shaft_m": got.beam_cut - got.beside, "of_m": got.beam - got.beside})
			_ok("U4", "no places: plain sun, no map drawn", absf(got.plain - 0.2) < 0.01 and got.none, {"sand": got.plain})
			_ok("U5", "the waves' beams add no light on the whole", absf(got.sum - got.calm) < 0.1, {"added_m": got.sum - got.calm, "calm_m": got.calm})
			print("sun map: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
	return false
