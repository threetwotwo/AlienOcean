## Sky map (adapters/godot/sky_map.gd, look/sky_map.glsl), without a world, seconds:
##  SK1 before any mood is asked for the shared numbers are off: every shader that shows the sky takes its old way
##  SK2 each mood's air gives level ground the clock's light (within 4 %), so the eye's exposure fits
##  SK7 the night sky's own light in the map (Milky Way, glow) is what the world is told it gives, a third off at most in colour and within 8 % in strength
##  SK3 clouds stay in the back seat: a fair day covers 1.5 to 22 % of the sky, and no cloud of it is wider than 3 km
##  SK4 no broken number in any map, and none so bright that half floats run out
##  SK5 in play: the map drawn a piece a frame is the one drawn at once, and the picture shown never jumps between two frames, across the change from one map to the next too
##  SK6 a mood marked "draft" cannot be turned on in the game (take another name for the test once no mood is a draft)
##  SK8 a moon painted warm gives warm light: to its clouds, and as a path of its own on the sea; no such path by day, nor while that moon is down, nor in any other sky
##  SK9 the storm with low sun: its cloud ceiling is open on the sun's side only, and closed down to the horizon everywhere else
##   xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sky_map.gd
extends SceneTree
var bad := 0; var m: SkyMap; var n := 0; var todo: Array; var name_ := ""; var last := PackedFloat32Array(); var worst := 0.0; var turns := 0; var play := -1
func _ok(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += 0 if ok else 1
func _initialize() -> void:
	SkyMap.SIZE = Vector2i(512, 128)      # (WorldRoot declares the shared numbers)
	SkyMap.declare()
	var w := WorldRoot.new(); _ok("SK1", w.sky_map == null and SkyMap.OFF_K.x == 0.0 and SkyMap.OFF_UNIT.y == 0.0, "no mood, no sky map")
	SkyMap.DRAFTS = false; SkyMap.moods().blue_hour["draft"] = "for this check"; w.set_sky_mood("blue_hour"); SkyMap.moods().blue_hour.erase("draft"); _ok("SK6", w.sky_mood.is_empty() and w.sky_map == null, "a mood that is a draft stays out of the game"); w.free()
	var nm: Dictionary = SkyMap.moods().moon_night; var st := _st(nm); var two := SkyMap.second_moon(st, nm); var warm: Vector3 = two[1]; var cool := SkyMap.moon_hue(nm, "B"); var plain := SkyMap.moon_hue({}, "A"); var day: Array = SkyMap.second_moon(_st(SkyMap.moods().trade_day), SkyMap.moods().trade_day)
	var others := 0.0; for k in SkyMap.moods(): if k != "moon_night": others += SkyMap.second_moon(_st(SkyMap.moods()[k]), SkyMap.moods()[k])[0].w
	var low: Dictionary = st.duplicate(true); low[("A" if st.A.horiz < st.B.horiz else "B")].elev = -1.0
	_ok("SK8", SkyMap.moon_hue(nm, "A").r > 3.0 * SkyMap.moon_hue(nm, "A").b and warm.x > 1.5 * warm.y and cool.b > 1.5 * cool.r and plain.b > 1.5 * plain.r and two[0].w > .01 and two[0].w < .2 and day[0].w == 0.0 and others == 0.0 and absf(rad_to_deg(two[2]) - .5 * SkyClock.MOONS[0].drawn_deg * WorldRoot.MOON_DRAWN_K) < .01 and SkyMap.second_moon(low, nm)[0].w == 0.0, "the warm moon lights the sea with %.3f lux of %.2v, the cool one stays blue; by day %.3f, in all other skies together %.3f" % [two[0].w, warm, day[0].w, others])
	m = SkyMap.new(); m.setup(); todo = SkyMap.moods().keys() + ["night"]
func _st(mood: Dictionary) -> Dictionary: return SkyMap.with_night(SkyClock.overcast(SkyMap.state_of(mood, float(mood.hour)), float(mood.get("cover", 0.0))), mood)
func _map(layer: int) -> Image: return Image.create_from_data(SkyMap.SIZE.x, SkyMap.SIZE.y, false, Image.FORMAT_RGBAH, m.rd.texture_get_data(m._map, layer))
func _process(_d: float) -> bool:
	n += 1
	if m == null or m.rd == null and n > 5: print("FAIL no sky map"); quit(1); return true
	if n < 3: return false
	if play >= 0: return _play()
	if name_ != "": _judge()
	if todo.is_empty(): name_ = "trade_day"; var t := SkyMap.named(name_); m.still = false; m.light(_st(t), t); m.step(0.0); play = 0; return false
	name_ = todo.pop_front(); n = 0; var mood := _plain(SkyMap.named(name_)); m.still = true; m.light(_st(mood), mood); m.now(); return false
func _plain(mood: Dictionary) -> Dictionary:      # the air alone, without the night's own light; "night": that alone
	if name_ == "night": mood = SkyMap.named("star_night"); return mood
	mood["stars"] = {"milky": 0.0}; return mood
func _night() -> void:
	var air := Image.create_from_data(SkyMap.AIR.x, SkyMap.AIR.y, false, Image.FORMAT_RGBAH, m.rd.texture_get_data(m._air, 0)); var sum := Vector3.ZERO
	for y in SkyMap.AIR.y:
		var t := float(y) / (SkyMap.AIR.y - 1); var e := t * t * PI / 2
		for x in range(0, SkyMap.AIR.x, 4): var c := air.get_pixel(x, y); sum += Vector3(c.r, c.g, c.b) * m._unit * sin(e) * cos(e) * t * PI / (SkyMap.AIR.y - 1) * TAU / (SkyMap.AIR.x / 4.0)
	var lux := .2126 * sum.x + .7152 * sum.y + .0722 * sum.z; var h: Vector3 = sum / lux; var told: Vector3 = m._night[1]
	_ok("SK7", absf(lux / float(m._night[0]) - 1.0) < .08 and (h / told - Vector3.ONE).abs().length() < .33, "the night's own light: %.5f lux in the map, %.5f told; colour %s, %s told" % [lux, m._night[0], h, told])
func _judge() -> void:
	if name_ == "night": _night(); return
	var mood := SkyMap.named(name_); var k: float = m._gain; var lux := 0.0; var air := Image.create_from_data(SkyMap.AIR.x, SkyMap.AIR.y, false, Image.FORMAT_RGBAH, m.rd.texture_get_data(m._air, 0)); var ti: Array = mood.air.get("tint", [1, 1, 1]); var tl := float(mood.air.get("light", 1.0)); var broken := 0
	for y in SkyMap.AIR.y:
		var t := float(y) / (SkyMap.AIR.y - 1); var e := t * t * PI / 2
		for x in range(0, SkyMap.AIR.x, 4): var c := air.get_pixel(x, y); lux += (.2126 * c.r / ti[0] + .7152 * c.g / ti[1] + .0722 * c.b / ti[2]) / tl * sin(e) * cos(e) * t * PI / (SkyMap.AIR.y - 1) * TAU / (SkyMap.AIR.x / 4.0)
	lux *= m._unit
	if m._src[0][1] + m._src[1][1] + m._src[2][1] > 0.0: _ok("SK2", absf(lux / m._clear - 1.0) < .04 and k < 7.9 and k > .06, "%s: air gives %s lux, the clock says %s (mended x %.3f)" % [name_, String.num(lux, 5), String.num(m._clear, 5), k])
	var im := _map(0); var cover := 0.0; var all := 0.0; var most := 0.0
	for y in SkyMap.SIZE.y:
		var t := (y + .5) / SkyMap.SIZE.y; var w := cos(t * t * PI / 2) * t
		for x in range(0, SkyMap.SIZE.x, 2): var c := im.get_pixel(x, y); var s := c.r + c.g + c.b + c.a; broken += 0 if is_finite(s) and c.a <= 1.001 and c.a >= 0.0 and minf(c.r, minf(c.g, c.b)) >= 0.0 else 1; most = maxf(most, maxf(c.r, maxf(c.g, c.b))); cover += (1.0 - c.a) * w; all += w
	if name_ == "moon_night": var f := m._pack(2, SkyMap.SIZE).slice(32).to_float32_array(); _ok("SK8", f[16] > 2.0 * f[18] and f[22] > 1.3 * f[20], "its clouds get %.2f red to %.2f blue from the warm moon, %.2f to %.2f from the cool one" % [f[16], f[18], f[20], f[22]])
	if name_ == "storm_break":      # the closed layer with depth: open only on the sun's side, and it reaches the horizon everywhere else (1 Jan: clear sky shone through in patches, the march stopped too soon)
		var gap := 0.0; var open_ := 0.0; var of := 0
		for x in SkyMap.SIZE.x:
			var off := absf(wrapf((x + .5) / SkyMap.SIZE.x * TAU - PI - m._sun_turn(), -PI, PI))
			for y in range(2, 20): var c := im.get_pixel(x, y).a; gap = maxf(gap, c if off > deg_to_rad(115) else 0.0); if off < deg_to_rad(20) and y > 9 and y < 14: open_ += c; of += 1
		_ok("SK9", gap < .15 and open_ / of > .5, "the storm's ceiling: at most %.2f of the clear sky shows at the horizon away from the sun, %.2f under the break" % [gap, open_ / of])
	_ok("SK4", broken == 0 and most < 3e4, "%s: broken points %d, brightest %.1f" % [name_, broken, most])
	if name_ == "trade_day":
		var wide := 0.0
		for c in m._field: wide = maxf(wide, c.w)
		_ok("SK3", cover / all > .015 and cover / all < .22 and wide <= 3000.0, "clouds cover %.1f %% of the sky, the widest %.0f m" % [100.0 * cover / all, wide])
func _shown() -> PackedFloat32Array:      # what a shader reads, at 600 places, the drift left out: maps move with the wind by the same sum
	var a := _map(m._show.x); var b := _map(m._show.y); var k := smoothstep(0.0, 1.0, m._k); var o := PackedFloat32Array()
	for i in 600: var x := (i * 197) % SkyMap.SIZE.x; var y := (i * 61) % SkyMap.SIZE.y; o.append(lerpf(a.get_pixel(x, y).a, b.get_pixel(x, y).a, k))
	return o
func _play() -> bool:
	play += 1; var before := m._show; m.step(0.0 if turns == 0 else 0.05)
	if m._show != before:
		turns += 1
		if turns == 1:      # the wind stood still so far: the piecewise map must be the whole one
			var a := _map(0); var b := _map(m._show.y); var d := 0.0
			for i in 2000: var x := (i * 197) % SkyMap.SIZE.x; var y := (i * 61) % SkyMap.SIZE.y; d = maxf(d, absf(a.get_pixel(x, y).a - b.get_pixel(x, y).a))
			_ok("SK5", d < .002, "drawn a piece a frame = drawn at once (largest difference %.4f)" % d)
	var s := _shown()
	if not last.is_empty():
		for i in s.size(): worst = maxf(worst, absf(s[i] - last[i]))
	last = s
	if turns < 4: return false
	_ok("SK5", worst < .2, "over three changes of map no place jumps (largest step between two frames %.3f)" % worst); print("sky map: ", bad, " failed"); quit(1 if bad else 0); return true
