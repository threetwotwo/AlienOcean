## Sleep fade 0.2.0 (sky thread, 28 Dec 2026): she falls asleep under one sky and wakes under another. Gary's card, 28 Dec: "Fade, then wake".
## The picture goes down the way light goes, bright things last; in the full dark the hour, the sky, the sea and the light change at once; the eyes open only when the new picture stands.
## WHEN she sleeps, and to which mood, the game decides (gameplay thread); how it looks is decided here:
##   var s := SleepFade.begin(game, "moon_night")      # a name of world_dress/sky/moods.json, "" = the place's own plain sky; hour = another hour than the mood's own
##   s.dark.connect(...)      # nobody sees anything now: move her, the animals, the ship
##   s.woke.connect(...)      # the picture is open, she may be steered again
## The clock only ever goes forward: to the next time the day has that hour. begin() while she sleeps already gives the running one back. A GameRoot, or anything with world_root and clock.
class_name SleepFade
extends CanvasLayer

signal dark
signal woke
const CLOSE_S := 2.4; const DARK_S := 1.2; const OPEN_S := 3.6      # s
const FRAMES := 75           # pictures drawn in the dark at the least: the reef's soft light and the eye settle in them
const STEADY := 8            # so many quick pictures in a row before the eyes open (programs and maps are built in the dark)
const LONGEST_S := 9.0       # s in the dark at the most, whatever is still being built
enum {CLOSING, DARK, OPENING}
var game: Object; var mood := ""; var hour := -1.0
var state := CLOSING; var k := 0.0      # k: 0 the picture, 1 the dark
var _t := 0.0; var _n := 0; var _quick := 0; var _usual := 0.0; var _last := 0; var _since := 0
var _veil := ColorRect.new(); var _mat := ShaderMaterial.new()

## big = a night the story makes special: the sky passes over her instead (adapters/godot/sky_pass.gd; .woke, but no .dark). It runs from one mood to another; from or to the plain sky it is the fade after all.
static func begin(g: Object, mood_name: String, at_hour := -1.0, big := false) -> Node:
	var w: WorldRoot = g.world_root
	for s in w.get_tree().get_nodes_in_group(&"sleep_fade"): return s
	if mood_name != "" and SkyMap.named(mood_name).is_empty(): push_error("no sky mood " + mood_name); return null
	if big and mood_name != "" and not w.sky_mood.is_empty(): return SkyPass.begin(g, mood_name)
	var f := SleepFade.new(); f.game = g; f.mood = mood_name; f.hour = at_hour; w.get_parent().add_child(f); return f

func _init() -> void:
	name = "SleepFade"; layer = 60; add_to_group(&"sleep_fade")
	_mat.shader = load("res://look/sleep_fade.gdshader"); _veil.material = _mat; _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; _veil.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(_veil)

## The next time, from now on, that the day has this hour
static func next(now: float, h: float) -> float:
	var t := 24.0 * floorf(now / 24.0) + h
	return t if t > now + 1e-4 else t + 24.0

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec(); var took := (now - _last) * 1e-6 if _last > 0 else 0.0; _last = now
	_t += minf(dt, 0.1)      # a long picture (something was built) never jumps the fade
	match state:
		CLOSING:
			k = smoothstep(0.0, CLOSE_S, _t); _usual = maxf(took, _usual * 0.9)
			if _t >= CLOSE_S: k = 1.0; state = DARK; _t = 0.0; _n = -1
		DARK:
			_n += 1
			if _n == 1: _change(); _since = now      # (a picture after the last of the light was drawn)
			elif _n > 1:
				_quick = _quick + 1 if took < 1.6 * _usual + 0.004 else 0
				if _t >= DARK_S and _n > FRAMES and _quick >= STEADY or (now - _since) * 1e-6 > LONGEST_S and _n > STEADY: state = OPENING; _t = 0.0
		OPENING:
			k = 1.0 - smoothstep(0.0, OPEN_S, _t)
			if _t >= OPEN_S: woke.emit(); queue_free(); remove_from_group(&"sleep_fade")
	_mat.set_shader_parameter("shut", k)

func _change() -> void:
	var w: WorldRoot = game.world_root; var h := hour
	w.set_sky_mood(mood, false)
	if h < 0.0 and mood != "": h = float(w.sky_mood.get("hour", fposmod(w.hours, 24.0)))
	if h >= 0.0: game.clock.set_hours(next(game.clock.hours, h))
	w.hours = game.clock.hours; w.lit_anew.emit()
	dark.emit()
