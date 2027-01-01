## M09 the small ship wakes up when she sits down 0.1.0 (thread "Design and build the ships", 29 Dec 2026; Gary: "Start up sounds. Engines. Displays. Start up animation for displays too."). Engine-free: one clock that the picture and the sound both follow.
## As a pilot starts a real boat: power first, then the left engine, then the right one, then the screens, last a test of the lamps beside the keys. She never waits for it: whatever she touches works at once, and an engine she pushes starts at once.
##   relay 0.0       the seam of light under the dashboard comes up; it dips as each engine starts, as lights do
##   engine_l, _r    its ring lifts, its screw runs up and settles
##   screen_l        the tube strikes; the map opens from the ship outward
##   screen_r        the tube strikes; the ship in small draws itself from the keel up; lines: the sea runs outward from it
##   bar, three times   the boost's lights fill, outside in the gills and on the display
##   ready           the pictures beside the four keys light one after the other and go out
## Back within SOON seconds everything is still warm: the same order in 1.2 s. When she gets up: off (the screens fall into a line), then engines_off.
## step(dt, w): w = {sits: she is in her seat, push: 0..1 how much is asked of the engines, itself: it comes to her with nobody in it}      did: what happened in this tick (adapters/godot/sub_sound.gd listens)
extends RefCounted
const WHOLE := {"relay": 0.0, "engine_l": 0.30, "engine_r": 0.60, "screen_l": 1.00, "screen_r": 1.40, "lines": 1.90, "bar": [2.00, 2.20, 2.40], "ready": 2.70, "all": 3.2}
const SHORT := {"relay": 0.0, "engine_l": 0.08, "engine_r": 0.20, "screen_l": 0.28, "screen_r": 0.40, "lines": 0.58, "bar": [0.64, 0.71, 0.78], "ready": 0.86, "all": 1.2}
const SOON := 30.0; const DOWN := 0.50      # s after which it is cold again; s from the screens going dark to the engines
const TUBE := 0.42; const OPENS := 1.25; const DRAWS := 0.45; const FALLS := 0.30      # s: a tube strikes, a picture opens, the small ship draws itself, a tube falls dark
const IDLE := 0.05; const REV := 0.34; const REV_S := 1.6      # share of full turns: waiting, at the top of its run-up; s until it has settled
const PUSH := 0.06; const SIGN_EACH := 0.065; const SIGN_OUT := 0.34

var t := -1.0; var all := 3.2; var did: Array[String] = []      # s since she sat down, below 0 = off; how long it takes
var power := 0.0; var runs := [false, false]; var since := [0.0, 0.0]      # the seam of light; left and right engine, and for how long
var tube := Vector2.ZERO; var open := Vector2.ZERO; var drawn := 0.0; var bars := 0; var filled := 1.0      # left and right screen: 0 dark .. 1 struck; how far the picture has opened; the small ship; how many thirds of the boost's lights are lit, and how far they have grown (an empty ship shows its store; as she sits down they sink, to fill again)
var fault := ""
var _n := WHOLE; var _off := -1.0; var _cold := SOON; var _alone := false

func on() -> bool: return t >= 0.0
func done() -> bool: return t >= all
func quick() -> float: return all / float(WHOLE.all)      # everything takes so much of its time
func has_been(what: String) -> bool: return t >= 0.0 and t >= float(_n[what])
func age(what: String) -> float: return t - float(_n[what]) if t >= 0.0 else -1.0

func step(dt: float, w: Dictionary) -> void:
	did.clear(); var sits: bool = w.sits
	if sits and t < 0.0: _begin()
	elif not sits and t >= 0.0: t = -1.0; _off = 0.0; _cold = 0.0; bars = 0; did.append("off")
	elif t >= 0.0: _go(dt)
	else: _cold += dt
	if t >= 0.0 and float(w.push) > PUSH and fault != "deaf": for i in 2: _engine(i)
	if _off >= 0.0:
		_off += dt
		if _off >= DOWN: _off = -1.0; if fault != "hums" and (runs[0] or runs[1]): _stop()
	var itself: bool = w.itself and t < 0.0 and _off < 0.0
	if itself and not _alone: _alone = true; for i in 2: _engine(i)
	elif _alone and not itself: _alone = false; if t < 0.0: _stop()
	for i in 2: since[i] = since[i] + dt if runs[i] else 0.0
	_show(dt)

func _begin() -> void:
	_n = SHORT if _cold < SOON and fault != "long" else WHOLE; all = _n.all; t = 0.0; bars = 0; _off = -1.0; did.append("relay")
	if not _alone and not (runs[0] and runs[1]): runs = [false, false]
func _go(dt: float) -> void:
	var was := t; t += dt
	var hit := func(at: float) -> bool: return was < at and t >= at
	for i in 2: if hit.call(float(_n[["engine_l", "engine_r"][i]])): _engine(i)
	for k in ["screen_l", "screen_r", "lines", "ready"]: if hit.call(float(_n[k])): did.append(k)
	for at in _n.bar: if hit.call(float(at)): bars += 1; did.append("bar")
func _engine(i: int) -> void: if not runs[i]: runs[i] = true; since[i] = 0.0; did.append(["engine_l", "engine_r"][i])
func _stop() -> void: runs = [false, false]; did.append("engines_off")

func _show(dt: float) -> void:
	var q := quick(); power = move_toward(power, 1.0 if t >= 0.0 else 0.0, dt / (0.45 * q if t >= 0.0 else 0.30))
	for i in 2:
		var up := has_been(["screen_l", "screen_r"][i]); tube[i] = move_toward(tube[i], 1.0 if up else 0.0, dt / (TUBE * lerpf(1.0, q, 0.6) if up else FALLS))
		var opens := tube[i] >= 0.8 if i == 0 else has_been("lines"); open[i] = move_toward(open[i], 1.0, dt / (OPENS * q)) if up and opens else open[i] if tube[i] > 0.0 else 0.0
	filled = move_toward(filled, bars / 3.0 if t >= 0.0 else 1.0, dt / (0.36 * q))
	drawn = move_toward(drawn, 1.0, dt / (DRAWS * q)) if has_been("screen_r") and tube.y > 0.35 else drawn if tube.y > 0.0 else 0.0

## the seam's light: it dips as an engine takes its first gulp, and swells once when all is ready
func seam() -> float:
	var k := smoothstep(0.0, 1.0, power)
	if t < 0.0 or done(): return k
	for i in 2: if runs[i]: k *= 1.0 - 0.60 * smoothstep(0.0, 0.07, since[i]) * exp(-since[i] * 7.0)
	var a := age("ready"); return k * (1.0 + 0.5 * smoothstep(0.0, 0.08, a) * (1.0 - smoothstep(0.10, 0.45 * lerpf(1.0, quick(), 0.5), a)))
## how fast engine i turns with nobody pushing: it runs up and settles; the screws of an empty ship stand still
func idle(i: int) -> float:
	if fault == "hums": return IDLE
	if not runs[i]: return 0.0
	var x: float = since[i] / REV_S
	return IDLE * smoothstep(0.0, 0.3, x) + (REV * smoothstep(0.0, 0.32, x) * (1.0 - smoothstep(0.36, 1.0, x)) if t >= 0.0 and x < 1.0 else 0.0)
## how far its ring has lifted from where it hangs: a little past, and back
func lift(i: int) -> float: var x: float = since[i]; return 0.0 if not runs[i] else smoothstep(0.0, 0.30, x) + 0.9 * smoothstep(0.05, 0.30, x) * (1.0 - smoothstep(0.35, 0.80, x))
## the depth runs up from nothing to what it is, as a needle does
func counts() -> float: return smoothstep(0.0, 0.75 * quick(), age("lines")) if t >= 0.0 else 1.0
## before its turn a picture beside a key tells nothing, whatever is on
func tells(i: int) -> float: return smoothstep(0.0, 0.05, age("ready") - i * SIGN_EACH * lerpf(1.0, quick(), 0.5)) if t >= 0.0 else 0.0
## the picture beside key i of four: 0 nothing, 1 lit for the test, over what it tells by itself
func sign_(i: int) -> float: var a := age("ready") - i * SIGN_EACH * lerpf(1.0, quick(), 0.5); var o := age("ready") - SIGN_OUT * lerpf(1.0, quick(), 0.5); return smoothstep(0.0, 0.05, a) * (1.0 - smoothstep(0.0, 0.15, o)) if t >= 0.0 and a > 0.0 else 0.0
