## Shell mind 0.1.0 (crab and shrimp movement thread, 28 Dec 2026): how a crab or a shrimp spends its seconds, and where it goes. One act after another by weight (fish/shell_ways.json `acts`), as core/m31_school/journey.gd does for fish;
## each act says how it gets about (stand, walk ahead, backward or sideways, swim, sink) and what its limbs do meanwhile (fish/shell_ways.gd). She, food, a rival and fright break in; each kind answers in its own way.
## step(dt) then pose(): the body stands where the mind is. Floor and up come from outside, metres, seeded.
class_name ShellMind
extends RefCounted

var b: ShellAnimal; var ways: ShellWays; var acts := {}; var says := {}      # says: what it does for "her", "rival", "fright", "food"
var floor_at := func(p: Vector3) -> Vector3: return Vector3(p.x, 0.0, p.z)
var up_at := func(_p: Vector3) -> Vector3: return Vector3.UP
var home := Vector3.ZERO; var roam := 0.20; var leash := INF; var pos := Vector3.ZERO; var high := 0.0; var face := Vector3.FORWARD; var up := Vector3.UP; var vel := Vector3.ZERO; var rise := 0.0
var act := ""; var t := 0.0; var long := 1.0; var bl := 0.07; var flips := 0; var flip_t := -1.0; var _side := 1.0; var _turn := 0.0; var _v := 0.0; var _pitch := 0.0; var _rng := RandomNumberGenerator.new(); var _last := ""; var _why := ""; var _pulse := 0.0; var _air := 0.0; var _quiet := 0.0; var _away := Vector3.ZERO; var _bank := 0.0
var _facing := false; var _swing := 0.0      # its eyes go first; the body follows only when they no longer reach
var her := Vector3.INF; var her_v := 0.0; var rival := Vector3.INF; var food := Vector3.INF
signal blew(at: Vector3, way: Vector3, strength: float)

func _init(b_: ShellAnimal, seed_ := 1) -> void:
	b = b_; ways = b.ways; acts = ways.rec.acts; says = ways.rec.get("says", {}); _rng.seed = seed_ * 104729 + 7; _side = 1.0 if _rng.randf() < 0.5 else -1.0
	var box := AABB(b.rest.thorax, Vector3.ZERO); for n in ["tail", "leg2d_l", "leg2d_r", "eye_l"]: if b.id.has(n): box = box.expand(b.rest[n])
	bl = (box.size.z + 0.4 * b.unit if b.id.has("tail") else box.size.x * 0.55) * b.size
func start(at: Vector3, look: Vector3) -> void: home = at; pos = floor_at.call(at); up = up_at.call(pos); face = (look - up * look.dot(up)).normalized(); _next("")

func _in(q: Array) -> float: return _rng.randf_range(q[0], q[1])
func _next(want: String) -> void:
	var a: Dictionary = acts.get(act, {}); var to := want if want != "" else String(a.get("then", ""))
	if to == "":
		var all := 0.0; for w in acts: if w != act or acts.size() < 3: all += float(acts[w].get("w", 0.0))
		var q := _rng.randf() * all
		for w in acts: if w != act or acts.size() < 3: q -= float(acts[w].get("w", 0.0)); if q <= 0.0: to = w; break
	_last = act; act = to; t = 0.0; a = acts[act]; long = _in(a.s); _v = _in(a.get("v", [0, 0])); _side = -_side if a.has("alt") else (1.0 if _rng.randf() < 0.5 else -1.0); _turn = deg_to_rad(_in(a.get("turn", [0, 0]))) * _side; _air = _in(a.get("air", [0, 0])) * bl
	if a.has("flip"): flips = int(_in(a.flip) + 0.5); flip_t = 0.0; _away = -face
	var off := home - pos; off -= up * off.dot(up)      # near the end of its home it turns back
	if off.length() > 0.7 * roam and _v > 0.0 and not a.has("flip"):
		if a.get("way", "ahead") == "side": _side = 1.0 if off.dot(_right()) > 0.0 else -1.0
		elif a.get("way", "") == "ahead": _turn = clampf(face.signed_angle_to(off, up), -2.6, 2.6)
	ways.todo = {}; for w in a.get("do", {}): ways.todo[w] = float(a["do"][w])
	if ways.rec.has("always"): for w in ways.rec.always: ways.todo[w] = maxf(ways.todo.get(w, 0.0), float(ways.rec.always[w])) if not a.has("only") else ways.todo.get(w, 0.0)
func _right() -> Vector3: return face.cross(up)

## What breaks in on it
func _mind(dt: float) -> void:
	_quiet += dt; var h: Dictionary = says.get("her", {}); var far := her.distance_to(pos) if her != Vector3.INF else INF; var why := ""
	if far < float(h.get("shy", 1.4)) and her_v > float(h.get("rush", 1.6)): why = "fright"; _quiet = 0.0
	elif _why == "fright" and _quiet < float(h.get("hides", 5.0)): why = "fright"
	elif rival != Vector3.INF and rival.distance_to(pos) < 0.35: why = "rival"
	elif far < float(h.get("sees", 2.2)): why = "her"
	elif food != Vector3.INF and food.distance_to(pos) < 0.12: why = "food"
	ways.look_at = her if why in ["her", "fright"] else rival if why == "rival" else Vector3.INF
	if why == _why: return
	var was := _why; _why = why
	if why == "": if was == "fright": _next(says.get("after", "")); return
	var to: String = says.get(why, {}).get("act", ""); if to != "" and not _flying(): _next(to)
	elif to != "" and why == "fright": _next(to)
func _flying() -> bool: return flip_t >= 0.0 or high > 0.004

func step(dt: float) -> void:
	_mind(dt); t += dt; var a: Dictionary = acts[act]
	if t >= long and flip_t < 0.0 and not (_why == "fright" and acts[act].has("hold")):
		var again: String = says.get(_why, {}).get("act", "") if _why != "" and String(a.get("then", "")) == "" else ""; _next(again if again != "" and _rng.randf() < 0.75 else ""); a = acts[act]
	var dir := Vector3.ZERO; var way: String = a.get("way", "stand"); var ground := high < 0.003 and _air <= 0.0; var top := b.top_speed()
	var go := _v; var e := smoothstep(0.0, 0.15, t / long) * (1.0 - smoothstep(0.88, 1.0, t / long))
	if a.has("pulse"): _pulse += dt; go *= clampf(1.6 * sin(TAU * _pulse / float(a.pulse)) + 0.35, 0.0, 1.15)      # (it steps, stops, steps)
	match way:
		"ahead": dir = face
		"back": dir = -face
		"side": dir = _right() * _side
		"round": dir = _right() * _side      # sideways with its face to you
	if _why in ["her", "rival", "fright"] and says.get(_why, {}).get("faces", false):
		var to := (her if _why != "rival" else rival) - pos; to -= up * to.dot(up); if to.length() > 0.02: var ang := face.signed_angle_to(to, up); _facing = absf(ang) > (0.12 if _facing else 0.65); _swing = lerpf(_swing, clampf(ang * 4.0, -2.0, 2.0) if _facing else 0.0, 1.0 - exp(-dt * 9.0)); face = face.rotated(up, _swing * dt); if way == "ahead" and to.length() < float(says.her.get("near", 0.3)): go = 0.0
	elif absf(_turn) > 0.0 and t < long: face = face.rotated(up, _turn / long * 0.5 * PI * sin(PI * t / long) * dt)
	# --- a tail flip: a clap of the whole tail, thrown backward, a glide while it opens again, and once more
	if flip_t >= 0.0: _flip(dt, a); return
	ways.curl_now = lerpf(ways.curl_now, 0.0, 1.0 - exp(-dt * 12.0))
	var want := dir * go * (bl if a.has("air") else top) * e; vel = vel.lerp(want, 1.0 - exp(-dt / float(a.get("up", 0.14))))
	if a.has("air"):      # it swims: up from the ground, at its own height, and down again at the end
		var left := long - t; var h := _air * smoothstep(0.0, 0.9, t) * smoothstep(0.0, 1.1, left) + (0.10 * bl * sin(TAU * t * 0.45) if a.has("bob") else 0.0) * smoothstep(0.5, 1.2, t) * smoothstep(0.4, 1.4, left); rise = (maxf(h, 0.0) - high) / maxf(dt, 1e-4); high = maxf(h, 0.0)
		if a.has("dance"): var g: Dictionary = ways.body.get("sway", {}); var w := TAU * float(g.get("hz", 0.9)) * ways.t; vel += _right() * cos(w) * w / maxf(ways.t, 1e-3) * float(g.get("side", 0.16)) * bl * smoothstep(0.6, 1.4, t) * smoothstep(0.5, 1.3, left) * (1.0 - exp(-dt / float(a.get("up", 0.14))))
		_pitch = lerpf(_pitch, clampf(float(a.get("nose", 0.0)) * PI / 180.0 + 0.5 * atan2(rise, vel.length() + 0.5 * bl), -0.22, 0.42), 1.0 - exp(-dt * 6.0))
	else: high = maxf(high - 1.4 * bl * dt, 0.0); _pitch = lerpf(_pitch, 0.0, 1.0 - exp(-dt * 8.0))
	_land(dt)

func _flip(dt: float, a: Dictionary) -> void:
	flip_t += dt; var one := 0.36 * (bl / 0.07) ** 0.5; var clap := 0.075; var cock: float = a.get("cock", 0.0); var f := flip_t - cock
	if cock > 0.0: ways.flap_now = smoothstep(-cock, -0.2 * cock, f) * (1.0 - smoothstep(0.0, clap, f))      # (a crab must let its tail down first)
	ways.curl_now = smoothstep(0.0, clap, f) * (1.0 - smoothstep(clap + 0.09, one, f))
	if f - dt < clap * 0.5 and f >= clap * 0.5: vel = _away * float(a.get("push", 8.0)) * bl; rise = 2.2 * bl * (1.0 if high < 1.5 * bl else 0.3); if high < 1.2 * bl: blew.emit(pos, -_away, clampf(1.0 - high / (1.2 * bl), 0.2, 1.0))
	vel *= exp(-dt / 0.16); rise = maxf(rise - dt * 14.0 * bl, -2.0 * bl); high = maxf(high + rise * dt, 0.0); _pitch = lerpf(_pitch, -float(a.get("dip", 0.35)) * ways.curl_now, 1.0 - exp(-dt * 20.0))
	if cock > 0.0: high = maxf(high, 0.35 * b.unit * b.size * ways.flap_now)      # (pushed off with its legs, held up by the opened tail: room for it to swing)
	if f >= one:
		flips -= 1; if flips > 0: flip_t = 0.0; _away = _away.rotated(up, _rng.randf_range(-0.5, 0.5))
		else: flip_t = -1.0; long = 0.0
	_land(dt)

func _land(dt: float) -> void:
	var p := pos + vel * dt; var off := p - home; off -= up * off.dot(up)
	if off.length() > leash: p -= off - off.limit_length(leash); var out := off.normalized(); vel -= out * maxf(vel.dot(out), 0.0)      # (its spot ends here: a ledge, a branch)
	pos = floor_at.call(p); up = up.slerp(up_at.call(pos), 1.0 - exp(-dt * 10.0)).normalized(); face = (face - up * face.dot(up)).normalized(); b.afloat = high > 0.10 * bl
	if b.afloat and flip_t < 0.0: ways.todo["swim"] = 1.0
	elif not acts[act].get("do", {}).has("swim"): ways.todo.erase("swim")

func pose(dt: float, light := false) -> void:
	var side := _right(); _bank = lerpf(_bank, clampf(-vel.dot(side) / (4.0 * bl), -0.35, 0.35) if b.afloat else 0.0, 1.0 - exp(-dt * 6.0)); var f := face.rotated(side, _pitch); var n := up.rotated(side, _pitch).rotated(f, -_bank)
	b.pose(pos + up * high, f, n, dt, light)
