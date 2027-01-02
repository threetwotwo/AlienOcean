## Sky pass 0.2.0 (sky thread, 29 Dec 2026): she sleeps and the hours run by over her in PASS_S seconds, sun, moons, stars, clouds and all the light under water with them, and she wakes under the new sky.
## Gary's card, 29 Dec: "Fade, sky for big moments": most nights are adapters/godot/sleep_fade.gd's, the nights the story makes special are this one: SleepFade.begin(game, "trade_day", -1.0, true).
## The two moods' numbers run into each other while the sun is near the horizon, by way of the blue and the golden hour; the old clouds thin away and the new ones gather.
## The light of so many hours goes up and down in leaps of two and three stops; an eye's does not. How far the eye is held back or helped at each height of the sun is the table LOW, measured on a passing from
## a moonlit night to a trade wind day (picture by picture, over and under the water) so that the light climbs evenly. A meter that looked at the last picture instead flickered. When a mood's light at the horizon
## changes, tests/test_sky_pass.gd says whether the table still holds.
## The whole sky is drawn anew in every picture meanwhile: not timed on the Mac.
class_name SkyPass
extends Node
signal woke
const PASS_S := 9.0          # s
## [the sun's height, degrees, stops over the water, stops under it]
const LOW := [[-15.0, 0.0, 0.0], [-13.0, -0.26, 0.55], [-11.0, -1.19, 0.53], [-9.5, -2.3, -0.17], [-8.0, -2.54, -1.01], [-6.8, -2.18, -1.01], [-5.6, -1.14, -0.12], [-4.6, 0.02, 0.81], [-3.7, 0.64, 1.41], [-2.9, 0.67, 1.25], [-2.1, 0.66, 0.98], [-1.3, 0.55, 0.62], [-0.6, 0.33, 0.25], [0.1, -0.82, -1.0], [0.8, -1.27, -1.17], [1.5, -1.37, -1.16], [2.2, -1.15, -1.12], [3.0, -0.77, -1.02], [4.4, -0.48, -0.99], [6.0, -0.17, -0.84], [8.0, 0.06, -0.6], [10.0, 0.14, -0.47], [13.0, 0.16, -0.26], [17.0, 0.07, -0.12], [21.0, 0.0, 0.0]]
const WIND := 260.0          # how many times as fast as in play the clouds go by at the fastest
const OWN := {"cover": 0.0, "rain": 0.0, "ev": 0.0, "sun_in_air": 0.0, "dull": 1.0, "true_air": 1.0, "rainbow": 0.0, "under": {"ev": 0.0, "dim": 1.0, "dull": 1.0, "glow": 1.0, "sun": 1.0, "top": 0.0, "sky": [1.0, 1.0, 1.0], "side": [0.0, 0.0, 0.0], "gold": [2.0, 0.9, 0.2, 0.0, 12.0], "rods": 0.0, "rim": 0.0},
	"haze": WorldRoot.HAZE_OWN, "motes": {"n": 1.0, "k": 1.0, "mm": 1.0, "far": 1.0, "churn": 1.0, "sink": 1.0, "glint": 1.0, "tint": [1.0, 1.0, 1.0]},
	"stars": StarField.WAYS, "moons": StarField.FACE,
	"air": {"haze": 1.0, "ozone": 1.0, "vivid": 1.0, "sight_km": 30.0, "no_green": 0.6, "light": 1.0, "tint": [1.0, 1.0, 1.0]}}      # what a mood that does not name them means
var game: Object; var a := {}; var b := {}; var h0 := 0.0; var h1 := 0.0; var p := 0.0; var w := 0.0; var t := 0.0; var late := false
var _turns := [0.0, 0.0]; var _day := 0.0; var _hours := []; var _change := 0.0; var _first := 0.0; var _low := {}; var _dusk := {}; var g := 0.0; var gb := 0.0; var e_ := 0.0
var _seas := []      # the sea at both ends
const BREAKS := ["breakers", "break", "foam_s", "spray_haze", "spray_much", "mist_s"]      # how a storm's waves break: a rule, not a number half way. If either end has it, the sea between wears the storm's dress all the way (a sea too low to break simply does not)

static func begin(g: Object, mood: String) -> SkyPass:
	var s := SkyPass.new(); s.game = g; s.b = SkyMap.named(mood); (g.world_root as Node).get_parent().add_child(s); return s
func _ready() -> void:
	add_to_group(&"sleep_fade")
	var r: WorldRoot = game.world_root; a = r.sky_mood.duplicate(true); h0 = r.hours; h1 = SleepFade.next(h0, float(b.hour)); _day = 24.0 * float(b.get("day", SkyClock.START_DAY)) + float(b.hour) - h1
	var keep := r.sky_mood; _seas = [_whole(r.sea_params())]; r.sky_mood = b; _seas.append(_whole(r.sea_params())); r.sky_mood = keep
	# each mood stands on its own day's sky ("day" and "tilt" in moods.json), so the moons must change days once on the way: while no moon is up, or by day, when they are faint
	var on := 24.0 * float(a.get("day", SkyClock.START_DAY)) - 24.0 * floorf(h0 / 24.0); _change = h1
	for i in 240:
		var h := lerpf(h0, h1, i / 239.0); var x := _state(h + on, a); var y := _state(h + _day, b)
		if x.sun.elev > 12.0 or maxf(maxf(x.A.elev, x.B.elev), maxf(y.A.elev, y.B.elev)) < -1.0: _change = h; break
	_first = on; _low = SkyMap.named("golden_hour"); _dusk = SkyMap.named("blue_hour")
	# the film's own time: dawn and dusk go by slowly, the hours without sun or moon quickly
	var sum := 0.0; _hours = [0.0]
	for i in 240:
		var st := _sky(lerpf(h0, h1, (i + 0.5) / 240.0)); var up: float = st.sun.elev; var moon: bool = maxf(st.A.elev, st.B.elev) > 0.0
		sum += 0.45 + 4.0 * exp(-pow((up - 1.0) / 9.0, 2.0)) + (0.5 if up > 12.0 else 0.35 if moon else 0.0); _hours.append(sum)
	r.sky_map.hold_turn = r.sky_map._sun_turn(); _turns = [r.sky_map.hold_turn, _turn_at(float(b.hour))]
## A sea with all its numbers, so that two seas can run into each other
static func _whole(sea: Dictionary) -> Dictionary: return {"cascades": SeaSpectrum.CASCADES, "ring_hi": SeaSpectrum.RING_HI, "heap": 1.0}.merged(sea, true)
## How far the eye is held back while the sun is at e degrees, stops: read off LOW between its rows
func _hold(e: float) -> float:
	var eye := (game.world_root as Node).get_viewport().get_camera_3d(); var col := 2 if eye != null and eye.global_position.y < game.world_root.water.level else 1; var i := 0
	while i < LOW.size() - 2 and e > LOW[i + 1][0]: i += 1
	return lerpf(LOW[i][col], LOW[i + 1][col], clampf(inverse_lerp(LOW[i][0], LOW[i + 1][0], e), 0.0, 1.0))
func _state(h: float, m: Dictionary) -> Dictionary: return SkyClock.sky_state(h, float(SunMap.level.get("turn", (game.world_root as WorldRoot).noon_yaw)), 24.0, SkyClock.MONTHS, {}, SkyMap.orbits_of(m))
func _sky(h: float) -> Dictionary: return _state(h + _first, a) if h < _change else _state(h + _day, b)
func _turn_at(h: float) -> float:
	var st := _state(24.0 * float(b.get("day", SkyClock.START_DAY)) + h, b); var k := "sun" if WorldRoot.to_godot(st.sun.dir).y > -.3 else ("B" if WorldRoot.to_godot(st.B.dir).y > WorldRoot.to_godot(st.A.dir).y else "A")
	var d := WorldRoot.to_godot(st[k].dir); return atan2(d.z, d.x)
## Numbers of x running into those of y; a number one of them lacks is what its absence means
static func blend(x: Variant, y: Variant, k: float) -> Variant:
	if x is Array and (x.size() != y.size() or not x.is_empty() and x[0] is Array):      # layers of light ("glow"): one that only the other side has comes up out of the dark, in its own place
		var out := []
		for i in maxi(x.size(), y.size()): out.append(blend(x[i] if i < x.size() else [0.0, 0.0, 0.0] + y[i].slice(3), y[i] if i < y.size() else [0.0, 0.0, 0.0] + x[i].slice(3), k))
		return out
	if x is Array: return range(x.size()).map(func(i: int) -> float: return lerpf(x[i], y[i], k))
	return lerpf(float(x), float(y), k)
func _mixed() -> Dictionary:
	var m := (b if late else a).duplicate(true)
	var low := 1.0 - smoothstep(-8.0, -2.5, e_)      # the water brightens sooner than the sky: there the blue hour ends before the sun is up, or its glow goes white
	for q in OWN:
		if OWN[q] is Dictionary:
			if not m.has(q): m[q] = {}
			for z in OWN[q]: m[q][z] = blend(a.get(q, {}).get(z, OWN[q][z]), b.get(q, {}).get(z, OWN[q][z]), w)
			for z in OWN[q]: m[q][z] = blend(blend(m[q][z], _dusk.get(q, {}).get(z, OWN[q][z]), gb * low if q == "under" else gb), _low.get(q, {}).get(z, OWN[q][z]), maxf(g, gb * (1.0 - low)) if q == "under" else g)
		else: m[q] = blend(blend(a.get(q, OWN[q]), b.get(q, OWN[q]), w), _low.get(q, OWN[q]), 0.0 if q == "ev" else maxf(g, gb))      # (how bright a low sun is seen on the way is LOW's to say: the golden hour's own "ev" on top of it made a dawn fall back by a stop)
	m.erase("open_sea"); m.erase("sea")
	if _seas[0].hash() != _seas[1].hash():
		m["sea"] = {}
		for z in _seas[0]: if not z in BREAKS: m.sea[z] = blend(_seas[0][z], _seas[1].get(z, _seas[0][z]), p)
		for z in BREAKS: for q: Dictionary in _seas: if q.has(z): m.sea[z] = q[z]
	return m
func _process(dt: float) -> void:
	var r: WorldRoot = game.world_root; var k: SkyMap = r.sky_map
	t = minf(t + minf(dt, 0.1), PASS_S); p = smoothstep(0.0, PASS_S, t); p = lerpf(t / PASS_S, p, 0.9); var at := 0
	while at < 239 and _hours[at + 1] < p * _hours[240]: at += 1
	var h := lerpf(h0, h1, (at + clampf(inverse_lerp(_hours[at], _hours[at + 1], p * _hours[240]), 0.0, 1.0)) / 240.0)
	var e0: float = _sky(h0).sun.elev; var e1: float = _sky(h1).sun.elev; var e: float = _sky(h).sun.elev
	e_ = e; var u := smoothstep(0.15, 0.85, p); g = 0.0; gb = 0.0
	if e0 * e1 < 0.0:      # through a dawn or a dusk: the sun just under the sea has the blue hour's mood, a low sun the golden hour's, and behind them the one becomes the other
		u = clampf(inverse_lerp(smoothstep(-6.0, 12.0, e0), smoothstep(-6.0, 12.0, e1), smoothstep(-6.0, 12.0, e)), 0.0, 1.0)      # (from where the sun stands: a dusk that begins with a low sun had a third of the night in its first picture, 1 Jan)
		var mid := smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.85, 1.0, p))
		g = smoothstep(-0.5, 4.0, e) * (1.0 - smoothstep(7.0, 24.0, e)) * mid; gb = smoothstep(-17.0, -9.0, e) * (1.0 - smoothstep(4.0, 8.0, e)) * mid
	w = maxf(w, u) if t < PASS_S else 1.0      # never back
	var was := late; late = p >= 0.5
	if late != was: k.wear(b); k.hold_turn = _turns[1]
	k.share = smoothstep(0.5, 0.88, p) if late else 1.0 - smoothstep(0.08, 0.45, p)
	k.veil = smoothstep(0.5, 0.75, p) if late else 1.0 - smoothstep(0.32, 0.5, p)
	var fast := WIND * p * (1.0 - p) * 4.0 / 2.6
	k.time_s = k.time_s + fast * dt if not late else -WIND * (1.0 - p) * (1.0 - p) * PASS_S * 0.5      # (the new clouds arrive where they were composed)
	var m := _mixed() if t < PASS_S else b
	if t < PASS_S: m["tilt"] = (a if h < _change else b).get("tilt", {})
	r.held_ev = _hold(e) if t < PASS_S and e0 * e1 < 0.0 else 0.0; r.sky_mood = m; r._set_motes(); r._set_haze(); k.mood = m; k._stale = true; r.sky_overcast = float(m.get("cover", 0.0)); r._take_sea()
	r.run_day = (h + (_first if h < _change else _day)) if t < PASS_S else NAN; game.clock.set_hours(h if t < PASS_S else h1); r.hours = game.clock.hours; r.lit_anew.emit()
	if t >= PASS_S: k.share = 1.0; k.veil = 1.0; k.hold_turn = NAN; k.time_s = 0.0; woke.emit(); remove_from_group(&"sleep_fade"); queue_free()
