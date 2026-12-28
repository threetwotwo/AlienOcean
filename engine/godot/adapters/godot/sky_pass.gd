## Sky pass 0.1.0 (sky thread, 28 Dec 2026): the other way to sleep, for Gary to compare with adapters/godot/sleep_fade.gd: the hours run by over her in PASS_S seconds, sun, moons, stars, clouds and all the light
## under water with them, and she wakes under the new sky. NOT IN THE GAME: only tools/sky/sleep_film.gd shows it.
##   var s := SkyPass.begin(game, "trade_day"); s.woke.connect(...)
## The two moods' numbers run into each other while the sun is near the horizon, the old clouds thin away and the new ones gather. The whole sky is drawn anew in every picture meanwhile: not timed on the Mac.
class_name SkyPass
extends Node
signal woke
const PASS_S := 9.0          # s
const WIND := 260.0          # how many times as fast as in play the clouds go by at the fastest
const OWN := {"cover": 0.0, "true_air": 1.0, "rainbow": 0.0, "under": {"ev": 0.0, "dim": 1.0, "dull": 1.0, "glow": 1.0, "sun": 1.0, "top": 0.0, "sky": [1.0, 1.0, 1.0], "side": [0.0, 0.0, 0.0]},
	"air": {"haze": 1.0, "ozone": 1.0, "vivid": 1.0, "sight_km": 30.0, "no_green": 0.6, "light": 1.0, "tint": [1.0, 1.0, 1.0]}}      # what a mood that does not name them means
var game: Object; var a := {}; var b := {}; var h0 := 0.0; var h1 := 0.0; var p := 0.0; var w := 0.0; var t := 0.0; var late := false
var _turns := [0.0, 0.0]; var _day := 0.0; var _own_sea := {}; var _hours := []; var _change := 0.0; var _first := 0.0; var _low := {}; var _dusk := {}; var g := 0.0; var gb := 0.0; var e_ := 0.0

static func begin(g: Object, mood: String) -> SkyPass:
	var s := SkyPass.new(); s.game = g; s.b = SkyMap.named(mood); (g.world_root as Node).get_parent().add_child(s); return s
func _ready() -> void:
	var r: WorldRoot = game.world_root; a = r.sky_mood.duplicate(true); h0 = r.hours; h1 = SleepFade.next(h0, float(b.hour)); _day = 24.0 * SkyClock.START_DAY + float(b.hour) - h1
	var keep := r.sky_mood; r.sky_mood = {}; _own_sea = r.sea_params(); r.sky_mood = keep
	# each mood stands on the first game day's sky, so the moons must change days once on the way: while no moon is up, or by day, when they are faint
	var on := 24.0 * SkyClock.START_DAY - 24.0 * floorf(h0 / 24.0); _change = h1
	for i in 240:
		var h := lerpf(h0, h1, i / 239.0); var x := _state(h + on); var y := _state(h + _day)
		if x.sun.elev > 12.0 or maxf(maxf(x.A.elev, x.B.elev), maxf(y.A.elev, y.B.elev)) < -1.0: _change = h; break
	_first = on; _low = SkyMap.named("golden_hour"); _dusk = SkyMap.named("blue_hour")
	# the film's own time: dawn and dusk go by slowly, the hours without sun or moon quickly
	var sum := 0.0; _hours = [0.0]
	for i in 240:
		var st := _sky(lerpf(h0, h1, (i + 0.5) / 240.0)); var up: float = st.sun.elev; var moon: bool = maxf(st.A.elev, st.B.elev) > 0.0
		sum += 0.45 + 4.0 * exp(-pow((up - 1.0) / 9.0, 2.0)) + (0.5 if up > 12.0 else 0.35 if moon else 0.0); _hours.append(sum)
	r.sky_map.hold_turn = r.sky_map._sun_turn(); _turns = [r.sky_map.hold_turn, _turn_at(float(b.hour))]
func _state(h: float) -> Dictionary: return SkyClock.sky_state(h, float(SunMap.level.get("turn", (game.world_root as WorldRoot).noon_yaw)))
func _sky(h: float) -> Dictionary: return _state(h + (_first if h < _change else _day))
func _turn_at(h: float) -> float:
	var st := _state(24.0 * SkyClock.START_DAY + h); var k := "sun" if WorldRoot.to_godot(st.sun.dir).y > -.3 else ("B" if WorldRoot.to_godot(st.B.dir).y > WorldRoot.to_godot(st.A.dir).y else "A")
	var d := WorldRoot.to_godot(st[k].dir); return atan2(d.z, d.x)
## Numbers of x running into those of y; a number one of them lacks is what its absence means
static func blend(x: Variant, y: Variant, k: float) -> Variant:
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
		else: m[q] = blend(blend(a.get(q, OWN[q]), b.get(q, OWN[q]), w), _low.get(q, OWN[q]), maxf(g, gb))
	if a.has("sea") or b.has("sea"):
		m["sea"] = {}
		for z in a.get("sea", {}).merged(b.get("sea", {})): m.sea[z] = lerpf(float(a.get("sea", {}).get(z, _own_sea[z])), float(b.get("sea", {}).get(z, _own_sea[z])), p)
	return m
func _process(dt: float) -> void:
	var r: WorldRoot = game.world_root; var k: SkyMap = r.sky_map
	t = minf(t + minf(dt, 0.1), PASS_S); p = smoothstep(0.0, PASS_S, t); p = lerpf(t / PASS_S, p, 0.9); var at := 0
	while at < 239 and _hours[at + 1] < p * _hours[240]: at += 1
	var h := lerpf(h0, h1, (at + clampf(inverse_lerp(_hours[at], _hours[at + 1], p * _hours[240]), 0.0, 1.0)) / 240.0)
	var e0: float = _sky(h0).sun.elev; var e1: float = _sky(h1).sun.elev; var e: float = _sky(h).sun.elev
	e_ = e; var u := smoothstep(0.15, 0.85, p); g = 0.0; gb = 0.0
	if e0 * e1 < 0.0:      # through a dawn or a dusk: the sun just under the sea has the blue hour's mood, a low sun the golden hour's, and behind them the one becomes the other
		u = smoothstep(-6.0, 12.0, e); u = u if e1 > e0 else 1.0 - u; var mid := smoothstep(0.0, 0.15, p) * (1.0 - smoothstep(0.85, 1.0, p))
		g = smoothstep(-0.5, 4.0, e) * (1.0 - smoothstep(7.0, 24.0, e)) * mid; gb = smoothstep(-17.0, -9.0, e) * (1.0 - smoothstep(4.0, 8.0, e)) * mid
	w = maxf(w, u) if t < PASS_S else 1.0      # never back
	var was := late; late = p >= 0.5
	if late != was: k.wear(b); k.hold_turn = _turns[1]
	k.share = smoothstep(0.5, 0.88, p) if late else 1.0 - smoothstep(0.08, 0.45, p)
	var fast := WIND * p * (1.0 - p) * 4.0 / 2.6
	k.time_s = k.time_s + fast * dt if not late else -WIND * (1.0 - p) * (1.0 - p) * PASS_S * 0.5      # (the new clouds arrive where they were composed)
	var m := _mixed() if t < PASS_S else b
	r.sky_mood = m; k.mood = m; k._stale = true; r.sky_overcast = float(m.get("cover", 0.0)); r._take_sea()
	r.run_day = (h + (_first if h < _change else _day)) if t < PASS_S else NAN; game.clock.set_hours(h if t < PASS_S else h1); r.hours = game.clock.hours; r.lit_anew.emit()
	if t >= PASS_S: k.share = 1.0; k.hold_turn = NAN; k.time_s = 0.0; woke.emit(); queue_free()
