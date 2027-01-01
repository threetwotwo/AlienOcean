## The stars of a mood (adapters/godot/star_field.gd, look/star_field.gdshader), the sky alone, a minute:
##  SF1 the sea animals' figures keep out of each other's way, and none crosses the moons of the moonlit night
##  SF2 the figures' stars stand in the picture where figures.json puts them (seen under the moonless night)
##  SF3 the bright stars flash once in a while, one by one and never all together, while the sky as a whole keeps its light
##  SF4 no stars by day, none under the water, none with no mood asked for (the old ones are drawn then)
##  SF5 from under water (look/star_below.gdshader) the same stars stand where still water bends their light: all inside the round window, none outside it; none by day
##  SF6 a moon of a mood sits in the air: no step at its edge, its rim darker than its middle, its own light round it; one beside the set sun is a thin crescent with a dark side like the sky; by day, with no mood and in every mood that does not ask for it ("melt") it is drawn as before
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_star_field.gd
extends SceneTree
var w: WorldRoot; var cam := Camera3D.new(); var n := 0; var bad := 0; var pics := []; var at := []
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	SkyMap.DRAFTS = true; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(960, 540); root.use_taa = false
	w = WorldRoot.new(); w.tide_on = false; root.add_child(w); root.add_child(cam); w.attach_camera(cam)
	var F := StarField.figures(); var ks := F.keys(); var near := 999.0; var pair := ""
	for i in ks.size():
		var a: Dictionary = F[ks[i]]; var pa: Vector3 = StarField.frame_of(a)[0]
		for j in range(i + 1, ks.size()):
			var b: Dictionary = F[ks[j]]; var gap := rad_to_deg(pa.angle_to(StarField.frame_of(b)[0])) - 0.5 * (float(a.wide) + float(b.wide))
			if gap < near: near = gap; pair = "%s and %s" % [ks[i], ks[j]]
	_ok("SF1", near > 2.0, "nearest figures: %s, %.1f degrees between their edges" % [pair, near])
	var m := SkyMap.named("moon_night"); var st := SkyMap.with_night(SkyMap.state_of(m, float(m.hour)), m); near = 999.0
	for k in ks:
		var fr := StarField.frame_of(F[k])
		for s in F[k].stars: for q in ["A", "B"]: near = minf(near, rad_to_deg(((st.sky as Basis) * StarField.star_of(F[k], fr, s)).angle_to(WorldRoot.to_godot(st[q].dir))))
	var melts := SkyMap.moods().keys().filter(func(k: String) -> bool: return float(StarField.FACE.merged(SkyMap.moods()[k].get("moons", {}), true).melt) > 0.0); _ok("SF6", melts == ["blue_hour", "moon_night"], "moods whose moons sit in the air: %s" % [melts])
	_ok("SF1", near > 2.5, "no figure's star nearer to a moon than %.1f degrees" % near)
func _look(mood: String, y: float) -> void:
	w.set_sky_mood(mood); w.apply(y); var st := w.state; var to := Vector3(0.3, 0.6, 0.7).normalized()
	if mood == "star_night": var f: Dictionary = StarField.figures().whale; to = ((st.sky as Basis) * (StarField.frame_of(f)[0] as Vector3)).normalized()
	cam.look_at_from_position(Vector3(0, y, 0), Vector3(0, y, 0) + to, Vector3.UP); w.set_fov(60.0); w.apply(y)
	if mood == "star_night":
		var f: Dictionary = StarField.figures().whale; var fr := StarField.frame_of(f); at = []
		for s in f.stars: at.append(cam.unproject_position(cam.global_position + (st.sky as Basis) * StarField.star_of(f, fr, s) * 100.0))
func _process(_d: float) -> bool:
	n += 1
	if n == 3: _look("star_night", w.water.level + 1.8)
	if n >= 30 and n < 190 and n % 2 == 0: var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); pics.append(im)
	if n == 190: _judge(); _look("trade_day", w.water.level + 1.8)
	if n == 194: _ok("SF4", not w.star_field.visible, "by day no stars are drawn"); _ok("SF6", float(w.sky_mat.get_shader_parameter("moon_in_air")) == 0.0, "by day the moons as before"); _look("star_night", w.water.level - 3.0)
	if n == 198: _ok("SF4", not w.star_field.visible, "under the water the stars of the air are not drawn"); _from_below(); return false
	if n == 206: _judge_below(); _look("trade_day", w.water.level - 3.0)
	if n == 210: _ok("SF5", not w.stars_below.visible, "none by day"); w.set_sky_mood(""); w.apply(w.water.level + 1.8)
	if n == 214: _ok("SF4", not is_instance_valid(w.star_field) and float(w.sky_mat.get_shader_parameter("stars_apart")) == 0.0, "no mood: the old stars"); _ok("SF6", float(w.sky_mat.get_shader_parameter("moon_in_air")) == 0.0, "no mood: the moons as before"); _moon("B")
	if n == 220: _judge_moon("the cool moon"); _moon("A")
	if n == 226: _judge_moon("the warm moon"); _moon("A", "blue_hour")
	if n == 232: _judge_crescent(); print("star field: ", bad, " failed"); quit(1 if bad else 0); return true
	return false
func _moon(which: String, mood := "moon_night") -> void:
	var y := w.water.level + 1.8; w.set_sky_mood(mood); w.apply(y); var to := WorldRoot.to_godot(w.state[which].dir)
	cam.look_at_from_position(Vector3(0, y, 0), Vector3(0, y, 0) + to, Vector3.UP); w.set_fov(20.0); w.apply(y)
func _judge_moon(who: String) -> void:      # upward from its middle: the clouds of the horizon hide the lower half of the warm one
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); var r := 270.0 / tan(deg_to_rad(10.0)) * tan(deg_to_rad(SkyClock.MOONS[1 if who == "the cool moon" else 0].drawn_deg * WorldRoot.MOON_DRAWN_K * 0.5)); var line := []
	for y in range(270, 2, -1):
		var s := 0.0
		for x in range(-7, 8): s += _lum(im.get_pixel(480 + x, y)) / 15.0
		line.append(s)
	var at_ := func(k: float) -> float:
		var s := 0.0
		for i in range(-3, 4): s += line[clampi(int(k * r) + i, 0, line.size() - 1)] / 7.0
		return s
	var step_ := 0.0; for i in range(int(0.7 * r), int(1.3 * r)): step_ = maxf(step_, line[i] - line[i + 1])
	var full: float = line.slice(0, int(0.5 * r)).max() - at_.call(3.0); print("  ", who, ": middle %.2f, near its rim %.2f, close outside %.2f, three radii out %.2f, largest step %.3f, radius %.0f px" % [at_.call(0.25), at_.call(0.88), at_.call(1.12), at_.call(3.0), step_, r])
	if OS.get_environment("SHOW") != "": im.convert(Image.FORMAT_RGB8); im.save_png(OS.get_environment("SHOW") + who.right(4) + who.substr(4, 4) + ".png")
	_ok("SF6", float(w.sky_mat.get_shader_parameter("moon_in_air")) > 0.9 and step_ < 0.2 * full and at_.call(1.12) > at_.call(3.0) + 0.12 * full, "%s melts into the air: largest step at its edge %.0f %% of its light, close round it %.0f %%" % [who, 100.0 * step_ / full, 100.0 * (at_.call(1.12) - at_.call(3.0)) / full])
func _judge_crescent() -> void:      # the moon beside the set sun: only its lit edge shines, its dark side is hardly more than the sky it hangs in
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); var r := 270.0 / tan(deg_to_rad(10.0)) * tan(deg_to_rad(SkyClock.MOONS[0].drawn_deg * WorldRoot.MOON_DRAWN_K * 0.5)); var sky_ := 0.0; var dark := 0.0; var best := 0.0
	for i in 64:
		var a := TAU * i / 64.0; var d := Vector2(cos(a), sin(a)); sky_ += _lum(im.get_pixelv(Vector2i(Vector2(480, 270) + d * minf(3.0 * r, 262.0)))) / 64.0; dark += _lum(im.get_pixelv(Vector2i(Vector2(480, 270) + d * 0.25 * r))) / 64.0; best = maxf(best, _lum(im.get_pixelv(Vector2i(Vector2(480, 270) + d * 0.9 * r))))
	if OS.get_environment("SHOW") != "": im.convert(Image.FORMAT_RGB8); im.save_png(OS.get_environment("SHOW") + "crescent.png")
	_ok("SF6", absf(dark / sky_ - 1.0) < 0.15 and best > 1.6 * sky_, "blue hour's crescent: its lit edge %.2f, its dark side %.2f, the sky round it %.2f" % [best, dark, sky_])
func _from_below() -> void:
	var y := w.water.level - 3.0; w.set_sky_mood("star_night"); cam.look_at_from_position(Vector3(0, y, 0), Vector3(0, y + 1, 0), Vector3.BACK); w.set_fov(110.0); w.apply(y); at = []
	var f: Dictionary = StarField.figures().whale; var fr := StarField.frame_of(f)
	for s in f.stars: var d := (w.state.sky as Basis) * StarField.star_of(f, fr, s); var u := Vector3(d.x, 0, d.z) / 1.333; u.y = sqrt(1.0 - u.length_squared()); at.append(cam.unproject_position(cam.global_position + u * 2.0))
func _judge_below() -> void:
	var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGBF); var seen := 0; var out := 0; var white := 0
	for p: Vector2 in at:
		var best := 0.0; var ring := 0.0; var c := Color.BLACK
		for y in range(-5, 6): for x in range(-5, 6): var q := (Vector2i(p) + Vector2i(x, y)).clamp(Vector2i.ZERO, Vector2i(959, 539)); var l := _lum(im.get_pixelv(q)); ring += l / 121.0; if maxi(absi(x), absi(y)) <= 3 and l > best: best = l; c = im.get_pixelv(q)
		if best > ring + 0.01: seen += 1
		if c.r > 0.85 * c.b: white += 1
	var rim := 270.0 / tan(deg_to_rad(55.0)) * tan(asin(1.0 / 1.333))
	for y in range(1, 539): for x in range(1, 959):
		if Vector2(x - 480, y - 270).length() > rim + 6.0 and _lum(im.get_pixel(x, y)) > _lum(im.get_pixel(x - 1, y)) + 0.05: out += 1
	if OS.get_environment("SHOW") != "": im.convert(Image.FORMAT_RGB8); im.save_png(OS.get_environment("SHOW"))
	_ok("SF5", w.stars_below.visible and seen >= at.size() - 2 and out == 0 and white == 0, "from three metres down %d of the whale's %d stars stand where still water bends them, %d of them white (they take the blue of the water), %d points outside the window" % [seen, at.size(), white, out])
static func _lum(c: Color) -> float: return .2126 * c.r + .7152 * c.g + .0722 * c.b
func _judge() -> void:
	var seen := 0; var im: Image = pics[0]; var off := 0.0
	for p: Vector2 in at:
		var best := 0.0; var where := p; var ring := 0.0
		for y in range(-6, 7): for x in range(-6, 7):
			var q := Vector2i(p) + Vector2i(x, y); if q.x < 0 or q.y < 0 or q.x >= 960 or q.y >= 540: continue
			var l := _lum(im.get_pixelv(q)); ring += l / 169.0
			if maxi(absi(x), absi(y)) <= 3 and l > best: best = l; where = Vector2(q) + Vector2(.5, .5)
		if best > ring + 0.06: seen += 1; off = maxf(off, where.distance_to(p))
	_ok("SF2", seen >= at.size() - 1 and off < 4.0, "%d of the whale's %d stars shine where they should (%.1f px off at most)" % [seen, at.size(), off])
	var whole := []; var each := []; var all := []
	for i: Image in pics:
		var sum := 0.0
		for k in 3000: sum += _lum(i.get_pixel((k * 197) % 960, (k * 61) % 540))
		whole.append(sum)
	for p: Vector2 in at:
		var v := []
		for i: Image in pics:
			var s := 0.0
			for k in 25: s += _lum(i.get_pixelv(Vector2i(p).clamp(Vector2i(2, 2), Vector2i(957, 537)) + Vector2i(k % 5 - 2, k / 5 - 2)))
			v.append(s)
		var calm: Array = v.duplicate(); calm.sort(); var mid: float = calm[calm.size() / 2]; each.append(v.max() / mid - 1.0); all.append(v.map(func(q: float) -> int: return 1 if q > 1.12 * mid else 0))
	var most := 0
	for k in pics.size():
		var up := 0
		for v: Array in all: up += v[k]
		most = maxi(most, up)
	each.sort(); _ok("SF3", each[each.size() / 2] > .12 and most <= roundi(0.6 * at.size()) and (whole.max() - whole.min()) / whole.max() < .02, "in eleven seconds a star flashes %.0f %% over its calm light (middle one; the strongest %.0f %%), %d of %d at the same moment, the whole sky changes by %.2f %%" % [100 * each[each.size() / 2], 100 * each[-1], most, at.size(), 100 * (whole.max() - whole.min()) / whole.max()])
