## The sun under water once a pixel (adapters/godot/sun_screen_effect.gd, look/sun_screen.gdshaderinc). One material writes both answers for each
## pixel side by side: what the screen pass holds for it and what it works out itself, over sand 2.4 m down, boxes and a mover, the eye sliding and turning.
##   N1 nearly every solid pixel finds its own point in the pass's picture (the eye moves between frames: a pass one frame late would miss)
##   N2 the light net with the bright places is the same number as the material's own
##   N3 the movers' shade is the same shade (its search turns at random, so region by region)
##   N4 a see-through thing in front of the sand is not given the sand's light, and a small picture of another camera none of the eye's: they read
##      the net plainly (caustic_net_plain), as bright on the whole
##   N5 lever off: no pixel asks the pass, the light stays
##   N6 from the air, where things under the sea are drawn bent (look/port_view sea_seen): still each thing's own light, from 5 cm to 3 m over the water
##   N7 the water's mirror finds its own points in the pass too, and the eye's picture beside it still has all of its own (AO_MIRROR_SUN_ONCE=0: must fail)
##   N8 with the lines' red and blue parted (a level's "net_hue") the shade shares its channel with the hue: still the same shade
##   --fault late | shift | straight: the pass draws from where the eye was a frame ago / 6 pixels aside / takes bent things to lie where they are drawn: must fail
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sun_screen.gd
extends SceneTree
const CODE := """shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled%s;
#include "res://look/water_physics.gdshaderinc"
#include "res://look/caustics.gdshaderinc"
#include "res://look/sun_under.gdshaderinc"
#include "res://look/port_view.gdshaderinc"
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; PORT_VIEW(wp) }
void fragment() {
	vec4 s = SUN_SCREEN(wp);
	float px = sun_under_pixel_m(wp, INV_VIEW_MATRIX, PROJECTION_MATRIX, VIEWPORT_SIZE), d = water_y - wp.y;
	if (%s) ALBEDO = vec3(s.a, 0.4 * caustic_sun_seen(s, wp, d, water_sun_w, px, TIME, 1.0), 0.4 * caustic_sun(wp, d, water_sun_w, px, TIME, 1.0));
	else ALBEDO = vec3(s.a, mix(mover_shade(wp, TIME), sun_seen_shade(s.b), s.a), mover_shade(wp, TIME));
	%s
}
"""
var wr: WorldRoot; var cam: Camera3D; var n := 0; var step := 0; var bad := 0; var mats := []; var glass: MeshInstance3D; var small: SubViewport; var fault := ""; var parted := false

func _mat(net: bool, clear := false) -> ShaderMaterial:
	var sh := Shader.new(); sh.code = CODE % [", blend_mix" if clear else "", "true" if net else "false", "ALPHA = 0.999;" if clear else ""]
	var m := ShaderMaterial.new(); m.shader = sh; return m

func _thing(mesh: Mesh, at: Vector3, m: Material) -> MeshInstance3D:
	var t := MeshInstance3D.new(); t.mesh = mesh; t.material_override = m; t.position = at; root.add_child(t); return t

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if "--fault" in a: fault = a[a.find("--fault") + 1]
	root.size = Vector2i(480, 270); root.use_debanding = false      # (the last step's spread of the rounding is no light)
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 70.0; wr.attach_camera(cam)
	SunMap.set_level({"base": 0.5, "waves": 0.6, "places": [{"at": [1.5, 6.0, wr.water.level - 2.4], "r": 0.9, "k": 2.0}]}, Transform3D.IDENTITY, self)
	var y := wr.water.level - 2.4; mats = [_mat(true), _mat(false)]
	var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); pm.subdivide_width = 299; pm.subdivide_depth = 299;      # (40 cm, about as the lagoon's floor: the bend goes by the corners)
	var b := BoxMesh.new(); b.size = Vector3(0.8, 0.8, 0.8)
	var sand := _thing(pm, Vector3(0, y, 0), mats[0]); sand.add_to_group("probe")
	for i in 5: _thing(b, Vector3(-3.0 + 1.6 * i, y + 0.3, -5.0 - 0.7 * i), mats[0]).add_to_group("probe")
	var slab := BoxMesh.new(); slab.size = Vector3(2.5, 0.1, 1.5); var mover := _thing(slab, Vector3(-0.5, y + 1.4, -5.0), mats[0]); mover.add_to_group("probe"); SeaFloorMap.mark_mover(mover)
	var q := QuadMesh.new(); q.size = Vector2(0.5, 0.5); glass = MeshInstance3D.new(); glass.mesh = q; glass.material_override = _mat(true, true); glass.position = Vector3(0.6, -0.1, -1.5); glass.visible = false; cam.add_child(glass)
	small = SubViewport.new(); small.size = Vector2i(120, 68); small.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(small)
	var c2 := Camera3D.new(); small.add_child(c2); c2.compositor = Compositor.new(); c2.look_at_from_position(Vector3(3, y + 1.0, 0), Vector3(0, y, -6))
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; c2.environment = e

func _plain() -> void:
	wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.ssil_enabled = false; wr.env.sdfgi_enabled = false; wr.cortao_fx.enabled = false
	wr.env.background_mode = Environment.BG_COLOR; wr.env.background_color = Color.BLACK
	wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0; wr.under_quad.visible = false; wr.under_quad.layers = 0

func _ok(id: String, what: String, yes: bool, m: Dictionary) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what, " ", m); if not yes: bad += 1

const OVER := [0.05, 0.6, 3.0]      # N6: m over the water
func _look() -> void:      # sliding and turning: 3 cm and 0.6 degrees a frame
	var y: float = wr.water.level + (-0.6 if step == 7 else OVER[step - 4] if step >= 4 else -1.3); var p := Vector3(-0.6 + 0.03 * n, y, 0.0)
	cam.look_at_from_position(p, p + Vector3(sin(0.01 * n - 0.2), 0.0 if step == 7 else -0.28, -1.0), Vector3.UP)

func _read(im: Image, rect := Rect2(0, 0, 1, 1), hdr := false) -> Dictionary:
	var unit := 1.0
	if hdr:      # the mirror's picture is linear and carries the exposure: 1 = the brightest "own" in it
		unit = 1e-6
		for y in im.get_height(): for x in im.get_width(): unit = maxf(unit, im.get_pixel(x, y).r)
	var own := 0; var all := 0; var off := PackedFloat32Array(); var g := 0.0; var b := 0.0
	for y in range(int(rect.position.y * im.get_height()), int(rect.end.y * im.get_height())):
		for x in range(int(rect.position.x * im.get_width()), int(rect.end.x * im.get_width())):
			var c := im.get_pixel(x, y) / unit if hdr else im.get_pixel(x, y).srgb_to_linear()
			if c.b < 0.02: continue      # no thing there
			all += 1; own += int(c.r > 0.5); g += c.g; b += c.b; off.append(absf(c.g - c.b) / maxf(c.b, 0.05))
	off.sort()
	if OS.get_environment("AO_OUT") != "": im.save_png(OS.get_environment("AO_OUT").path_join("sun_screen_%d_%d.png" % [step, im.get_width()]))
	return {"solid": all, "own": snappedf(own / maxf(all, 1), 0.001), "off_p50": snappedf(off[off.size() / 2], 0.0001) if all else 1.0, "off_p99": snappedf(off[int(off.size() * 0.99)], 0.001) if all else 1.0, "seen": snappedf(g / maxf(all, 1), 0.0001), "self": snappedf(b / maxf(all, 1), 0.0001)}

func _process(_d: float) -> bool:
	n += 1
	if n == 2: wr.apply(1.0); _plain()
	_look()
	if wr.sun_fx: wr.sun_fx.fault = fault
	match step:
		0:
			if n > 40:
				var r := _read(root.get_texture().get_image())
				_ok("N1", "a solid pixel finds its own point while the eye moves", r.own > 0.985 and r.solid > 0.5 * root.get_texture().get_size().x * root.get_texture().get_size().y, r)
				_ok("N2", "the light net and the bright places are the material's own", r.off_p50 < 0.02 and r.off_p99 < 0.12 and absf(r.seen - r["self"]) < 0.01 * r["self"], r)
				var s := _read(small.get_texture().get_image()); _ok("N4a", "another camera's picture takes nothing from the eye's", s.own < 0.02 and s.solid > 2000 and absf(s.seen - s["self"]) < 0.05 * s["self"], s)
				glass.visible = true; step = 1; n = 41
		1:
			if n > 46:
				var r := _read(root.get_texture().get_image(), Rect2(0.72, 0.42, 0.2, 0.3)); _ok("N4b", "a see-through thing has its own light", r.own < 0.05 and absf(r.seen - r["self"]) < 0.25 * r["self"], r)
				glass.visible = false; step = 2; n = 47
				for m in get_nodes_in_group("probe"): m.material_override = mats[1]
		2:
			if n > 54:
				var im := root.get_texture().get_image(); var worst := 0.0; var dark := 1.0
				for ry in 4: for rx in 6:
					var r := _read(im, Rect2(rx / 6.0, 0.45 + ry * 0.13, 1 / 6.0, 0.13)); if r.solid < 500: continue
					worst = maxf(worst, absf(r.seen - r["self"])); dark = minf(dark, r["self"])
				_ok("N8" if parted else "N3", "the movers' shade is the same shade" + (", the lines' colours beside it" if parted else ""), worst < 0.03 and dark < 0.9 and (not parted or wr.sun_fx.net_hue > 1.0), {"worst_region": worst, "darkest_region": dark})
				if not parted:
					parted = true; n = 47; WorldRoot.set_light({"water": {"net_hue": 1.3}}, Transform3D.IDENTITY, self); wr.apply(1.0); _plain(); return false
				WorldRoot.drop_level_water(self)
				SunScreenEffect.ON = false; step = 3; n = 55
				for m in get_nodes_in_group("probe"): m.material_override = mats[0]
		3:
			if n > 60:
				var r := _read(root.get_texture().get_image()); _ok("N5", "off: nobody asks the pass, the light stays", r.own == 0.0 and r.off_p99 < 0.005, r)
				SunScreenEffect.ON = true; step = 4; n = 61
				var sea := wr.make_surface(); root.add_child(sea); sea.visible = false      # (it only says that there is an open sea)
		4, 5, 6:
			if n > 67:
				var r := _read(root.get_texture().get_image()); _ok("N6", "from the air, %.2f m over the water: the thing's own light" % OVER[step - 4], r.own > 0.9 and r.off_p50 < 0.02 and r.off_p99 < 0.12 and absf(r.seen - r["self"]) < 0.01 * r["self"], r)
				step += 1; n = 61
				if step == 7: n = 55
		7:
			if n > 67:
				var im: Image = wr._surface.mirror._vp.get_texture().get_image(); var r := _read(im, Rect2(0, 0, 1, 1), true)
				_ok("N7", "the water's mirror has the light of its own things", r.own > 0.97 and r.solid > 1500 and r.off_p50 < 0.02 and r.off_p99 < 0.12, r)
				r = _read(root.get_texture().get_image()); _ok("N7", "and the eye's picture beside it", r.own > 0.985 and r.off_p50 < 0.02 and r.off_p99 < 0.12, r)
				print("SUN_SCREEN ", "FAILURES" if bad else "ALL GREEN", " fault=", fault); quit(1 if bad else 0); return true
	return false
