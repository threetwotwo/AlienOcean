## The light shafts (look/god_rays.gdshaderinc, god_beams.glsl, god_rays_effect.gd, rock_shade.gd). Flat sand under 9 m of water, the sun at 3 in the afternoon:
##   G1 they are strong toward the sun and faint from the side, as water throws light forward: their own light (the picture with them less without) swings at least 4 x as much, 40 to 60 degrees off the sun
##   G2 the streaks are as strong as an exact sum has them, within 20 %: 48 narrow reads a step instead of 3 swing .0822 x the water's own light toward the sun and .0199 from the side (27 Dec). Until then
##      this said "from the side under 1.2 %", a limit found on a picture whose reads were too wide: it held half of the true streaks toward the sun and two fifths from the side. (The spotlights of
##      24 Dec were metres broad at 1.3 %; the true ones are a hand or two wide.)
##      Those numbers are of a white sun and read in green: times the green share of the sun's colour the rays carry (28 Dec, 1.8.0)
##   G3 no grain and no crawl: with the sea's clock stopped two frames differ by less than .15 of 255, per pixel, anti-aliasing off
##   G4 a roof with a hole makes its beam by itself, where the sun's ray through the hole passes (within .5 m), and shade beside it, with steep edges: the mean of four moments of the sea, as in any one a
##      streak may cross an edge (a single moment gave .0185 for one edge, the next .0238; the limit is .02)
##   G5 a level's even haze gives the open water the light it had before (sunny_garden's .15: measured on main 0923d36f), and there is none in the shade
##   G6 the sun traced through the waves to the sand (look/god_beams.glsl) makes and loses no light (mean 1) and gathers as sunlight does in this sea: .40 of itself over looks .4 m wide (root mean square,
##      this sea's own slopes traced outside the game with 1,300 rays a patch of that size; the estimate from the surface's curvature of 24 Dec gave about .18)
##   G7 a rock's shade gets softer the farther it falls: the edge is as wide as this sea's slopes make it (2 x the spread one way, .032 m a metre), and a rougher sea (.3) melts the steep edge of the hole's beam
##   G8 gliding past that beam, its soft edges change evenly from frame to frame (at most .05 of 255 more than the same glide without rays, 1 more at 999 points of 1000)
##   G9 the shares of the sand's net are kept while the eye moves up to 32 texels: the same as drawn anew (.01 x plain sun); the brightest spot of the traced rays is under half of what a word holds (127 x)
##   G10 a level that makes its water glow 7.5 x (the Coral Trees) without naming "glow_beams" gets the same shafts toward the sun as with a glow of 1 (within 15 %), not 7.5 x: a beam keeps water's
##      true strength (it burned white patches onto the trunk that stands before the sun, 27 Dec)
##   G11 the same in a place with its own light grid: what the sun brings over the grid is that beam too, so it does not grow with "glow" either (a gap between the Coral Trees' branches stood as a white
##      cone 7.5 x too bright, and no streak showed in it, 27 Dec)
##   G12 the rays' light turns with the sun's, as the light on things does (light_color): red over blue at half past five is at least 1.3 x what it is at three, and its luminance stays 1
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_god_rays.gd
extends SceneTree
var wr: WorldRoot; var cam: Camera3D; var n := 0; var step := 0; var bad := 0; var roof: Array[MeshInstance3D] = []; var got := {}; var keep: Image
const DEEP := 9.0
const HOLE := 2.0
const HAZE := 0.423      # the haze of .15 x the water's own light, green, looked across at 9 m, on main 0923d36f, G5

func _initialize() -> void:
	root.size = Vector2i(960, 540); root.use_taa = false; root.use_debanding = false
	wr = WorldRoot.new(); wr.floor_y = 2.4 - DEEP; root.add_child(wr); wr.hours = 15.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.5, 0.44, 0.33)
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(300, 300); sand.mesh = pm; sand.material_override = m; sand.position.y = wr.floor_y; root.add_child(sand)
	for k in 4:      # a roof 20 m wide with a hole of 2 m in its middle, 3 m under the surface
		var b := BoxMesh.new(); b.size = Vector3(9, 0.5, 20) if k < 2 else Vector3(HOLE, 0.5, 9); var i := MeshInstance3D.new(); i.mesh = b; i.material_override = m
		i.position = Vector3([-5.5, 5.5, 0, 0][k], -100, [0, 0, -5.5, 5.5][k]); i.visible = false; root.add_child(i); roof.append(i)

func _plain() -> void:   # the picture as it is written: no film curve
	wr.agx_fx.enabled = false; wr.env.glow_enabled = false; wr.env.adjustment_enabled = false; wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR

func _eye(to_sun: bool) -> void:
	var s := Vector3(wr._sun_w.x, 0, wr._sun_w.z).normalized(); var d := s if to_sun else s.cross(Vector3.UP); var at := Vector3(0, wr.water.level - 7.0, 0)
	cam.look_at_from_position(at, at + d + Vector3.UP * (0.55 if to_sun else 0.25), Vector3.UP); wr.apply(at.y)

func _grab() -> Image: var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); return im
func _lin(im: Image, x: int, y: int) -> float: return im.get_pixel(x, y).srgb_to_linear().g

## the shafts' own light, column by column over the rows of open water: its swing (root mean square) x the water's own light
func _swing(a: Image, b: Image) -> Vector2:      # x the water's own light, and plain
	var q := 0.0; var k := 0; var mean := 0.0; var ground := 0.0; var v := []
	for y in range(240, 380, 12):
		for x in range(8, 940, 16):
			var d := 0.0; var g := 0.0
			for i in 4: d += _lin(a, x + 2 * (i % 2), y + 2 * (i / 2)) - _lin(b, x + 2 * (i % 2), y + 2 * (i / 2)); g += _lin(b, x + 2 * (i % 2), y + 2 * (i / 2))
			v.append(d / 4.0); mean += d / 4.0; ground += g / 4.0; k += 1
	for d in v: q += (d - mean / k) ** 2
	return Vector2(sqrt(q / k) / (ground / k), sqrt(q / k))

## how much brighter or darker the shafts make a column of rows y0 to y1, x the water's own light
func _column(a: Image, b: Image, x: int, y0: int, y1: int) -> float:
	var d := 0.0; var g := 0.0
	for y in range(y0, y1, 2):
		for i in range(-3, 4): d += _lin(a, x + i, y) - _lin(b, x + i, y); g += _lin(b, x + i, y)
	return d / g

func _ok(id: String, what: String, yes: bool, m: Dictionary) -> void:
	print("PASS " if yes else "FAIL ", id, " ", what, " ", m); if not yes: bad += 1

func _sun_side() -> Vector3: return Vector3(wr._sun_w.x, 0, wr._sun_w.z).normalized()
## under the roof, 7 m from the beam, looking level across the sun's way
func _under_roof() -> void:
	var at := Vector3(0, wr.water.level - 7.0, 0) + _sun_side().cross(Vector3.UP) * -7.0
	cam.look_at_from_position(at, at + _sun_side().cross(Vector3.UP), Vector3.UP); wr.apply(at.y)

## the beam's rise and fall, x the water's own light over 24 pixels: [up, down, its middle's column]
func _edges(row: Array) -> Array:
	var up := 0.0; var down := 0.0; var at := 3; var end := 3
	for i in range(3, row.size()): if row[i] - row[i - 3] > up: up = row[i] - row[i - 3]; at = i
	for i in range(at + 3, row.size()): if row[i - 3] - row[i] > down: down = row[i - 3] - row[i]; end = i
	return [up, down, 120.0 + 8.0 * (0.5 * (at + end) - 1.5)]

func _next() -> void: step += 1; n = 10

## the colour of the sun in the rays (look/god_rays): the hour's x the place's
func _hue() -> Vector3:
	var h: Vector3 = wr.sun_hue * wr.lit_tint(); return h / h.dot(Vector3(0.2126, 0.7152, 0.0722))

func _process(_d: float) -> bool:
	n += 1
	if step == 0:
		if n == 2: wr.apply(wr.water.level - 7.0); _plain(); wr.set_fov(60.0)
		if n < 24: return false
		_eye(true); Engine.time_scale = 0.0; got.hue = _hue(); _next(); return false      # every pair below is of one moment
	if n < 22: return false
	match step:
		1: keep = _grab(); _next()
		2:
			var im := _grab(); var worst := 0.0
			for y in range(0, 540, 6):
				for x in range(0, 960, 6): worst = maxf(worst, 255.0 * absf(im.get_pixel(x, y).g - keep.get_pixel(x, y).g))
			got.crawl = worst; wr.god_rays = false; _next()
		3: RenderingServer.call_on_render_thread(_read_beams); got.ahead = _swing(keep, _grab()); _save("ahead", keep); _eye(false); _next()
		4: keep = _grab(); wr.god_rays = true; _next()
		5:
			var im := _grab(); got.side = _swing(im, keep); _save("side", im)
			SunMap.set_level({"base": 1.0, "waves": 0.0001, "haze": 0.15}, Transform3D.IDENTITY, self); _next()
		6: keep = _grab(); SunMap.level.haze = 0.0; _next()
		7:
			var im := _grab(); got.haze = _column(keep, im, 480, 280, 380); SunMap.level = {}
			for r in roof: r.position.y = wr.water.level - 3.0; r.visible = true
			_under_roof(); _next()
		8:
			if n < 24: Engine.time_scale = 1.0      # another moment of the sea
			if n < 60: return false      # (the shade's picture is drawn again when the eye has moved or the floor's map has)
			Engine.time_scale = 0.0
			if n < 66: return false
			keep = _grab(); wr.god_rays = false; _next()
		9:
			var none := _grab(); _save("roof", keep); var best := -9.0; var at := 0.0; var row := []
			for x in range(120, 840, 8): row.append(_column(keep, none, x, 262, 278))
			for i in row.size(): best = maxf(best, row[i])
			var low: float = row.min(); var e := _edges(row); at = e[2]; got.edges = e; got.none = none; got.soft = wr.god_fx.soft      # its middle: halfway between its two edges
			got.moments = got.get("moments", []); got.moments.append([e[0], e[1], at])
			if got.moments.size() < 4: wr.god_rays = true; step = 8; n = 22; return false
			var four := [0.0, 0.0, 0.0]
			for q in got.moments: for i in 3: four[i] += q[i] / 4.0
			at = four[2]
			var m := (at - 480.0) / 270.0 * 7.0 * tan(deg_to_rad(30.0))      # m to the right of the hole
			var lean := Vector2(wr._sun_w.x, wr._sun_w.z).length() / wr._sun_w.y * 4.0 * signf(cam.global_basis.x.dot(-_sun_side()))      # away from the sun
			_ok("G1", "strong toward the sun, faint from the side", got.ahead.y > 4.0 * got.side.y and got.ahead.x > 0.012, {"ahead": got.ahead, "side": got.side})
			_ok("G2", "the streaks are as strong as the exact sum's, toward the sun and from the side", absf(got.ahead.x / (0.0822 * got.hue.y) - 1.0) < 0.2 and absf(got.side.x / (0.0199 * got.hue.y) - 1.0) < 0.2, {"ahead": got.ahead.x, "side": got.side.x, "green of the sun": got.hue.y})
			_ok("G3", "no grain, no crawl", got.crawl < 0.15, {"of_255": got.crawl})
			_ok("G4", "a hole in a roof makes its beam where the sun's ray passes, shade beside it", absf(m - lean) < 0.5 and best - low > 0.1 and minf(four[0], four[1]) > 0.02, {"x_m": m, "edges": [four[0], four[1]], "the ray's": lean, "beam": best, "shade": low})
			_ok("G5", "a level's haze as before", absf(got.haze - HAZE) < 0.25 * HAZE, {"haze": got.haze, "before": HAZE})
			_ok("G6", "waves gather the sun as traced light", absf(got.beams.x - 1.0) < 0.05 and got.beams.y > 0.33 and got.beams.y < 0.47, {"mean": got.beams.x, "swing": got.beams.y})
			wr.god_rays = true; wr._soft.w = 0.3; _next()
		10:
			var im := _grab(); var row := []
			for x in range(120, 840, 8): row.append(_column(im, got.none, x, 262, 278))
			var e := _edges(row)
			_ok("G7", "a shade softens with the way it falls, as the sea's slopes spread the sun", absf(got.soft.x - 0.032) < 0.004 and got.soft.y > 0.0 and e[0] < 0.6 * got.edges[0], {"a metre": got.soft, "edge": got.edges[0], "in a rougher sea": e[0]})
			wr._soft.w = got.soft.x; got.film = []; _next()
		11, 12:
			cam.global_position += _sun_side() * 0.02 * (1.0 if step == 11 else -1.0)      # the eye glides past the beam, a metre in 50 frames, and the sea stands: whatever then jumps is the shade's own looks
			for q in ["Motes", "SnowFar"]: if wr.has_node(q): wr.get_node(q).visible = false      # (specks drift and shine in the beams, since 2 Jan 2027 by the beams' own light: a bright speck that moves on is no jump of a shade)
			if n < 30: return false
			var im := _grab(); im.convert(Image.FORMAT_RF); got.film.append(im.get_data().to_float32_array())
			if got.film.size() < 9: return false
			var all := []; var sum := 0.0
			for f in range(1, 8):
				for y in range(200, 380, 6):
					for x in range(120, 840, 3): var o := y * 960 + x; var d := 255.0 * absf(got.film[f][o] - 0.5 * (got.film[f - 1][o] + got.film[f + 1][o])); all.append(d); sum += d
			all.sort(); got["glide%d" % step] = Vector3(sum / all.size(), all[int(0.99 * all.size())], all[int(0.999 * all.size())]); got.film = []
			if step == 11: wr.god_rays = false; _next(); return false
			var w: Vector3 = got.glide11; var o: Vector3 = got.glide12      # without the rays: the roof's rim jumps by itself
			for q in ["Motes", "SnowFar"]: if wr.has_node(q): wr.get_node(q).visible = true
			_ok("G8", "a soft shade's edge glides with the eye, without jumps or grain", w.x < o.x + 0.05 and w.y < o.y + 1.01 and w.z < o.z + 1.01, {"mean, 99 %, 99.9 % of 255": w, "without the rays": o})
			wr.god_rays = true; wr.god_fx.patches_drawn = 1; _next()
		13:
			cam.global_position += _sun_side() * 0.9; got.kept_n = wr.god_fx.patches_drawn; _next()      # nearer than the kept shares' rim
		14: RenderingServer.call_on_render_thread(_keep_beams.bind("kept")); _next()
		15: got.kept_n = wr.god_fx.patches_drawn - got.kept_n; wr.god_fx.patches_drawn = 0; _next()
		16: RenderingServer.call_on_render_thread(_keep_beams.bind("anew")); _next()
		17:
			var off := 0.0
			for o in range(0, got.kept.size(), 34): off = maxf(off, absf(got.kept.decode_half(o) - got.anew.decode_half(o)))
			_ok("G9", "what is kept while the eye moves is what it would draw anew, and no ray's light runs over", got.kept_n == 0 and off < 0.01 and got.peak < 60.0, {"off": off, "drawn_again": got.kept_n, "brightest_spot": got.peak})
			for r in roof: r.visible = false
			wr.rock_shade._at = Vector3.INF      # (its picture still held the roof)
			_near_sun(1.0); _next()
		18:
			if n < 90: return false
			keep = _grab(); wr.god_rays = false; _next()
		19: got.near1 = _swing(keep, _grab()); wr.god_rays = true; _near_sun(7.5); _next()
		20: keep = _grab(); _save("near_sun", keep); wr.god_rays = false; _next()
		21:
			got.near7 = _swing(keep, _grab())
			_ok("G10", "a level's glow leaves the shafts toward the sun at water's own strength", got.near1.y > 0.002 and got.near7.y > 0.85 * got.near1.y and got.near7.y < 1.15 * got.near1.y, {"glow 1": got.near1.y, "glow 7.5": got.near7.y})
			wr.god_rays = true; _dim_place(); _near_sun(1.0); _next()
		22: keep = _grab(); wr.god_rays = false; _next()
		23: got.gap1 = _more(keep, _grab()); wr.god_rays = true; _near_sun(7.5); _next()
		24: keep = _grab(); wr.god_rays = false; _next()
		25:
			got.gap7 = _more(keep, _grab()); PlaceLight.off()
			_ok("G11", "nor does it make the light in a place's gaps brighter than its beams", got.gap1 > 0.002 and got.gap7 > 0.85 * got.gap1 and got.gap7 < 1.15 * got.gap1, {"glow 1": got.gap1, "glow 7.5": got.gap7})
			wr.hours = 17.5; wr.apply(wr.water.level - 7.0); var low := _hue(); var day: Vector3 = got.hue; var lum := Vector3(0.2126, 0.7152, 0.0722)
			_ok("G12", "the rays' colour follows the sun's", low.x / low.z > 1.3 * day.x / day.z and absf(low.dot(lum) - 1.0) < 0.01 and absf(day.dot(lum) - 1.0) < 0.01, {"at three": day, "half past five": low})
			print("== GOD RAYS: ", "ALL GREEN" if bad == 0 else "%d FAILURES" % bad); quit(bad); return true
	return false

## a place's grid that lets a fifth of open water's light in everywhere, while the sun itself is not cut: all water here is one lit gap
func _dim_place() -> void:
	var im := Image.create(8, 8, false, Image.FORMAT_RGBAF); im.fill(Color(0.2, 0.2, 0.2, 1.0)); var t := ImageTexture3D.new(); t.create(Image.FORMAT_RGBAF, 8, 8, 8, false, [im, im, im, im, im, im, im, im]); got.grid = t; var rs := RenderingServer
	PlaceLight.on = true; rs.global_shader_parameter_set("place_glow_tex", t); rs.global_shader_parameter_set("reef_light_org", Vector4(0, 0, 100, 1)); rs.global_shader_parameter_set("reef_light_lay", Vector4(wr.floor_y, 4, 8, 8)); rs.global_shader_parameter_set("reef_light_k", Vector4(1, 1, 1, 0))
## what the shafts add to the water's light, mean over the open water
func _more(a: Image, b: Image) -> float:
	var d := 0.0; var k := 0
	for y in range(240, 380, 6): for x in range(8, 940, 8): d += _lin(a, x, y) - _lin(b, x, y); k += 1
	return d / k

func _near_sun(glow: float) -> void:
	WorldRoot.level_water = {"glow": glow}; wr.env.tonemap_exposure = 0.03; var at := Vector3(0, wr.water.level - 7.0, 0); var side := _sun_side().cross(Vector3.UP)
	cam.look_at_from_position(at, at + wr._sun_w.normalized().rotated(side, -deg_to_rad(16.0)), Vector3.UP); wr.apply(at.y)

func _keep_beams(what: String) -> void: got[what] = RenderingServer.get_rendering_device().texture_get_data(wr.god_fx._beam, 0)

## the traced sun in the middle of the picture of the light at the surface: its mean, and its swing over looks four texels wide
func _read_beams() -> void:
	var rd := RenderingServer.get_rendering_device(); var px := GodRaysEffect.PX; var raw := rd.texture_get_data(wr.god_fx._beam, 0); var sum := 0.0; var sq := 0.0; var k := 0
	var peak := 0.0
	for o in range(6, raw.size(), 8): peak = maxf(peak, raw.decode_half(o))
	got.peak = peak
	for y in range(px / 5, px - px / 5, 4):
		for x in range(px / 5, px - px / 5, 4):
			var v := 0.0
			for i in 16: v += raw.decode_half(((y + i / 4) * px + x + i % 4) * 8 + 6) / 16.0
			sum += v; sq += v * v; k += 1
	got.beams = Vector2(sum / k, sqrt(maxf(sq / k - (sum / k) ** 2, 0.0)))

func _save(nm: String, im: Image) -> void:
	if OS.get_environment("OUT") != "": var c := im.duplicate(); c.convert(Image.FORMAT_RGB8); c.save_png(OS.get_environment("OUT").path_join("god_%s.png" % nm))
