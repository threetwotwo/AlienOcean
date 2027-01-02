## M35 Lives, the passer 0.1.0 (ecosystem thread, 2 Jan 2027): one large, slow animal that crosses far out while she is on a long, empty way: a manta on its round between two reefs.
##   it comes     once each time she swims that stretch, never on the same line: a few dozen lines are drawn by lot, each is swum in thought beside her, and the one is taken that is free of
##                rock, begins and ends where she cannot see it, and stays longest in her picture
##   it passes    a few slow strokes, then a glide; it leans into its turns, so the turn away from her shows the pale belly
##   it looks     if she stops and hangs still, it comes and goes round her once, out of reach, and then on its way
##   she hunts it if she swims at it, it turns off and keeps its distance; it never flees like a small fish
## Real: reef mantas travel between reefs at about 1 to 2 m/s, glide between strokes and go round a diver who keeps still (Manta Trust's code for divers: stay still, let it come). Numbers marked DEFAULT are our estimate.
## Engine-free, seeded, fixed step. Axes of the engine: y is up. free(from, to, wide): a ball so wide gets through.
## shown(point), if given: would any of it be seen there, by the real camera (it comes and goes only where not).
## Use: setup(way, free, surface, seed, params); step(dt, her, her_v, gaze). Read: state, pos, fwd, bank, beat (how far its stroke has gone), seen_s.
## sight: how far off the water still lets a grey back read as an animal, m (film of 2 Jan: a hint at 36, a ghost at 30, a manta from 26 on); beyond it time in her picture does not count as seen.
extends RefCounted

const DEF := {"sight": 28.0, "half": 2.2, "long": 2.2, "speed": 1.9, "turn": 0.42, "near": [10.0, 20.0], "keep": 7.5, "shy": 4.4, "top": 2.3, "deep": 9.0, "picture": 0.72, "tall": 0.46, "tries": 220, "least_s": 3.5, "her_speed": 1.3, "ahead_s": [9.0, 17.0],
	"rest_s": 120.0, "gone_m": 46.0, "still_v": 0.35, "still_s": 2.5, "ring": [5.5, 9.0], "strokes": 3, "stroke_s": 2.9, "glide_s": 4.0, "lean": 5.0}
enum {AWAY, PLAN, PASS, LOOK}
const DOING := ["away", "away", "on its round between the reefs", "coming round to look at her"]
var p := {}
var state := AWAY
var pos := Vector3(0, -900, 0); var fwd := Vector3.FORWARD; var vel := Vector3.ZERO; var bank := 0.0; var beat := 0.0; var push := 1.0
var line := PackedVector3Array()              # where it means to swim, a point a metre
var events: Array = []                        # [t, what]
var t := 0.0; var seen_s := 0.0; var passes := 0
var way := PackedVector3Array(); var free: Callable; var shown: Callable; var surface := 0.0
var _rng := RandomNumberGenerator.new(); var _on := false; var _sign := 1.0; var _last := -1e9; var _tries := 0; var _best := {}; var _i := 0; var _still := 0.0; var _looked := false; var _look := 0.0; var _old: Array = []; var _dodge := Vector3.ZERO; var _asked := 0; var _again := 0; var why := {"line": 0, "turn": 0, "near": 0, "unseen": 0}; var _was := Vector3.INF; var _yaw := 0.0; var _full := 0.0

func setup(way_: PackedVector3Array, free_: Callable, surface_: float, seed_: int, params := {}) -> void:
	p = DEF.duplicate(); p.merge(params, true); free = free_; surface = surface_; _rng.seed = seed_; way.clear()
	for i in way_.size() - 1:                 # a point a metre, so that a place on it is a number of metres
		var n := maxi(1, roundi(way_[i].distance_to(way_[i + 1])))
		for k in n: way.append(way_[i].lerp(way_[i + 1], float(k) / n))
	way.append(way_[-1])

func _nearest(q: Vector3) -> int:
	var b := 0; var d := INF
	for i in way.size():
		var l := way[i].distance_squared_to(q)
		if l < d: d = l; b = i
	return b
## Where she will be in s seconds, if she goes on along her way.
func _her_at(i0: int, s: float) -> Vector3: return way[clampi(roundi(i0 + _sign * s * float(p.her_speed)), 0, way.size() - 1)]
func _room(a: Vector3, b: Vector3) -> bool:   # its body and both wings get through
	var x := (b - a).cross(Vector3.UP).normalized() * float(p.half) * 0.8
	return free.call(a, b, 1.2) and free.call(a + x, b + x, 0.8) and free.call(a - x, b - x, 0.8)
## The same for a body that leans into its bend: each wing where it really is.
func _fits(a: Vector3, b: Vector3, lean: float) -> bool:
	var x := (b - a).cross(Vector3.UP).normalized(); x = (x * cos(lean) + Vector3.UP * sin(lean)) * float(p.half) * 0.8
	return free.call(a, b, 1.0) and free.call(a + x, b + x, 0.8) and free.call(a - x, b - x, 0.8)
## Would it pass her too near if it went that way?
func _at_her(her: Vector3, d: Vector3) -> bool: return Geometry3D.get_closest_point_to_segment(her, pos + d, pos + d * 9.0).distance_to(her) < float(p.shy)
## Can she see that point: in her picture (a wide one, and not very tall: what swims high over a swimmer who looks down is out of it), near enough for the water, and no rock between.
func _sees(eye: Vector3, gaze: Vector3, q: Vector3) -> bool:
	var d := q - eye; var l := d.length(); var flat := Vector2(d.x, d.z); var g := Vector2(gaze.x, gaze.z)
	return l < float(p.gone_m) and absf(flat.angle_to(g)) < float(p.picture) and absf(atan2(d.y, flat.length()) - atan2(gaze.y, g.length())) < float(p.tall) and free.call(eye, q, 0.05)
func _watched(her: Vector3, gaze: Vector3, q: Vector3) -> bool: return shown.call(q) if shown.is_valid() else _sees(her, gaze, q)
## The way she will look in s seconds: along her way, as much up or down as she looks now, but not only at the sand before her (a camera that follows a diver looks 20 degrees down; who looks for something looks up).
func _gaze_at(i0: int, s: float, gaze: Vector3) -> Vector3:
	var g := _her_at(i0, s + 3.0) - _her_at(i0, s); g.y = 0.0
	return gaze if g.length() < 0.5 else (g.normalized() * Vector2(gaze.x, gaze.z).length() + Vector3.UP * clampf(gaze.y, -0.12, 0.2)).normalized()

## One line by lot, swum in thought beside her. {} if it will not do.
func _try(i0: int, her: Vector3, gaze: Vector3) -> Dictionary:
	var at := _rng.randf_range(p.ahead_s[0], p.ahead_s[1]); var h := _her_at(i0, at); var on := (_her_at(i0, at + 5.0) - h); on.y = 0.0
	if on.length() < 0.5: on = gaze
	on = on.normalized(); var sd := 1.0 if _rng.randf() < 0.5 else -1.0
	var out := _rng.randf_range(p.near[0], p.near[1]); var mid := h + on.rotated(Vector3.UP, _rng.randf_range(-0.55, 0.55)) * out; mid.y = clampf(h.y + 0.7 + out * _rng.randf_range(-0.05, 0.34), surface - float(p.deep), surface - float(p.top))      # as high as her picture reaches there
	var dir := on.rotated(Vector3.UP, sd * _rng.randf_range(0.35, 2.3)); var v := float(p.speed)
	var bend := signf(dir.cross(Vector3.UP).dot(mid - h)) * _rng.randf_range(-0.2, 0.9)                  # mostly it turns away from her, so that the belly shows
	var a := mid - dir.rotated(Vector3.UP, bend * 0.5) * (at * v * _rng.randf_range(0.8, 1.1)); var b := mid + dir.rotated(Vector3.UP, -bend * 0.5) * _rng.randf_range(24.0, 38.0)
	a.y = clampf(mid.y + _rng.randf_range(-2.0, 3.0), surface - float(p.deep), surface - float(p.top)); b.y = clampf(mid.y + _rng.randf_range(-1.5, 3.0), surface - float(p.deep), surface - float(p.top))
	var c := mid * 2.0 - (a + b) * 0.5; c.y = minf(c.y, surface - float(p.top)); var l := PackedVector3Array(); var n := int(a.distance_to(mid) + mid.distance_to(b))
	for i in n + 1: var k := float(i) / n; l.append(a.lerp(c, k).lerp(c.lerp(b, k), k))
	if _watched(her, gaze, a): return {}
	var seen := 0.0; var near := INF; var dt := 3.0 / v; var turned := 0.0
	for i in range(0, n - 2, 3):
		if not _room(l[i], l[mini(i + 3, n)]): return {}
		var s := i / v; var e := _her_at(i0, s); var g := _gaze_at(i0, s, gaze); var d := l[i].distance_to(e); near = minf(near, d)
		if d < float(p.keep): return {}
		if d < float(p.sight) and _sees(e, g, l[i]): seen += dt; turned += dt * clampf((26.0 - d) / 12.0, 0.15, 1.0)
	if _sees(_her_at(i0, n / v), _gaze_at(i0, n / v, gaze), l[n]): return {}
	if seen < float(p.least_s): return {}
	for o: PackedVector3Array in _old:        # never as one of the last three times
		var d := 0.0; for i in range(0, n, 4): d += l[i].distance_to(o[mini(i, o.size() - 1)])
		if d / ceilf(n / 4.0) < 5.0: return {}
	return {"line": l, "worth": turned * _rng.randf_range(0.6, 1.4), "seen": seen, "near": near}

func step(dt: float, her: Vector3, her_v: float, gaze: Vector3) -> void:
	t += dt; var i0 := _nearest(her); var on := way[i0].distance_to(her) < 9.0
	if _was == Vector3.INF or not on: _sign = 1.0 if gaze.dot(way[mini(i0 + 3, way.size() - 1)] - way[maxi(i0 - 3, 0)]) >= 0.0 else -1.0      # which way along it she means to go
	else:
		var s := float(_nearest(her) - _nearest(_was)); if s != 0.0: _sign = signf(s)
	if _was == Vector3.INF or her.distance_to(_was) > 2.0: _was = her
	_still = _still + dt if her_v < float(p.still_v) else 0.0
	match state:
		AWAY:
			if not on: _on = false
			elif not _on and t - _last > float(p.rest_s): _on = true; state = PLAN; _tries = 0; _best = {}
			elif _on and t - _last > float(p.rest_s) * 2.0: _on = false
		PLAN:
			for k in 2:
				_tries += 1; var q := _try(i0, her, gaze); if not q.is_empty() and (_best.is_empty() or q.worth > _best.worth): _best = q
			if _tries < int(p.tries): return
			if _best.is_empty() or _watched(her, gaze, _best.line[0]):
				if _tries > 4 * int(p.tries): state = AWAY; _on = false; _last = t - float(p.rest_s) + 3.0; events.append([t, "no way"])      # no line from here: again when she is a little farther on
				return
			line = _best.line; _old.append(line); _old = _old.slice(-3); _i = 0; pos = line[0]; fwd = (line[3] - line[0]).normalized(); vel = fwd * float(p.speed); bank = 0.0; state = PASS; seen_s = 0.0; passes += 1; _looked = false; _asked = 0; _full = _rng.randf() * 6.0; events.append([t, "comes", _best.seen, _best.near])
		PASS, LOOK: _swim(dt, her, her_v, gaze)

func _swim(dt: float, her: Vector3, her_v: float, gaze: Vector3) -> void:
	var off := pos.distance_to(her); var seen := off < float(p.sight) and _sees(her, gaze, pos); seen_s += dt * float(seen)
	var end := _follow()
	if state == LOOK and end: state = PASS; events.append([t, "goes on"]); _leave(her)
	elif end:
		if not _watched(her, gaze, pos):
			state = AWAY; pos = Vector3(0, -900, 0); vel = Vector3.ZERO; _last = t; events.append([t, "gone", seen_s])
			if seen_s < float(p.least_s) * 0.9: _on = false; _last = t - float(p.rest_s) + 6.0      # she did other things than it thought, and nobody saw it: then it was not here yet
			elif not _looked and _still > float(p.still_s) and _again < 2: _again += 1; _on = false; _last = t - float(p.rest_s) + 5.0      # she waits for it: once more
			else: _again = 0
			return
		_leave(her)
	if state == PASS and not _looked and _still > float(p.still_s) and off < 42.0:
		for k in 3: _looked = _looked or _round(her, gaze)
	var want := (line[_i] - pos).normalized()
	if her_v > 0.5 and off < float(p.keep) + 2.0: want = (want + (pos - her).normalized() * 1.5 * (1.0 - clampf((off - 3.0) / (float(p.keep) - 1.0), 0.0, 1.0))).normalized()      # she comes at it: it turns off
	_look += dt                               # it feels what is before it, and bends off in time: whatever it meant to do, its body cannot turn on the spot
	if state == LOOK and her_v < 0.5: _dodge = Vector3.ZERO      # that way it has swum in thought already, with its own bends: it keeps to it
	elif _look > 0.12:
		_look = 0.0; _dodge = Vector3.ZERO
		if _at_her(her, fwd) or not _room(pos + fwd * 0.5, pos + fwd * 7.0):
			var side := signf(want.cross(fwd).y); side = 1.0 if side == 0.0 else -side
			for d: Vector3 in [Vector3(fwd.x, 0.45, fwd.z), fwd.rotated(Vector3.UP, 0.6 * side), fwd.rotated(Vector3.UP, -0.6 * side), fwd.rotated(Vector3.UP, 1.1 * side), fwd.rotated(Vector3.UP, -1.1 * side)]:
				if pos.y + d.y * 4.0 < surface - float(p.top) + 0.3 and not _at_her(her, d.normalized()) and _room(pos + d * 0.5, pos + d.normalized() * 6.5): _dodge = d.normalized(); break
		elif want.dot(fwd) < 0.98 and not _room(pos + want * 0.5, pos + fwd * 2.0 + want * 4.0): _dodge = fwd      # where it wants to turn there is rock beside it: straight on, until there is room
	if _dodge != Vector3.ZERO: want = _dodge
	_glide(dt, want, float(p.speed) * (1.0 if off > float(p.keep) or her_v < 0.5 else 1.35)); pos += vel * dt

## A heavy body: it turns slowly, and begins and ends a turn softly.
func _glide(dt: float, want: Vector3, speed: float) -> void:
	var a := atan2(-fwd.x, -fwd.z); var da := wrapf(atan2(-want.x, -want.z) - a, -PI, PI); _yaw = move_toward(_yaw, clampf(da * 0.8, -float(p.turn), float(p.turn)) * (1.3 if _dodge != Vector3.ZERO else 1.0), (0.6 if _dodge != Vector3.ZERO else 0.35) * dt); a += _yaw * dt
	var up := move_toward(asin(clampf(fwd.y, -1, 1)), clampf(asin(clampf(want.y, -1, 1)), -0.5, 0.5), 0.14 * dt); fwd = Vector3(-sin(a) * cos(up), sin(up), -cos(a) * cos(up))
	bank = lerpf(bank, clampf(_yaw * float(p.lean), -0.7, 0.7), 1.0 - exp(-1.1 * dt))
	_full = fmod(_full + dt, float(p.strokes) * float(p.stroke_s) + float(p.glide_s)); push = lerpf(push, 1.0 if _full < float(p.strokes) * float(p.stroke_s) else 0.12, 1.0 - exp(-1.6 * dt)); beat += dt * push
	vel = fwd * lerpf(vel.length(), speed * lerpf(0.86, 1.06, push), 1.0 - exp(-0.7 * dt))
func _follow() -> bool:                       # the next point of its line; true at the end of it
	while _i < line.size() - 1 and (line[_i].distance_to(pos) < 4.0 or (line[_i] - pos).dot(line[mini(_i + 1, line.size() - 1)] - line[_i]) < 0.0): _i += 1
	return _i >= line.size() - 1

## A way past her face, if the water there is free: once round her, or else by in front of her in one wide bend. A few lines a tick, until one fits.
func _round(her: Vector3, gaze: Vector3) -> bool:
	var y := clampf(her.y + 0.9, surface - float(p.deep) - 3.0, surface - float(p.top)); var flat := Vector3(gaze.x, 0, gaze.z).normalized(); _asked += 1
	if _asked % 4 != 0:                        # in along the edge of a circle round her, some way or all the way round it, and straight off again: the bends a heavy body can swim
		var r: float = _rng.randf_range(p.ring[0], p.ring[1]); var sd := 1.0 if _rng.randf() < 0.5 else -1.0; var lift := _rng.randf_range(0.0, 4.0); var d := pos - her; d.y = 0.0; var far := d.length(); d = d.normalized()
		if far < r + 2.0: return false
		var sweep := _rng.randf_range(1.0, 5.2); var n := int(sweep / 0.25); var l := PackedVector3Array(); var at0 := acos(r / far)
		for i in n + 1: var q := her + d.rotated(Vector3.UP, sd * (at0 + sweep * i / n)) * r; q.y = minf(y + lift + 0.4 * sin(i * 0.5), surface - float(p.top)); l.append(q)
		var off := (l[n] - l[n - 1]).normalized(); off.y = 0.0; for i in 3: l.append(l[n + i] + off * 3.0)
		return _take(l, "round", r, her, gaze)
	var r1 := _rng.randf_range(5.5, 9.0); var mid := her + flat.rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6)) * r1; mid.y = minf(y + _rng.randf_range(-0.3, 4.5), surface - float(p.top)); var in_ := mid - pos; in_.y = 0.0; in_ = in_.normalized()
	var on := in_.rotated(Vector3.UP, _rng.randf_range(-1.5, 1.5)); var out := mid + on * _rng.randf_range(7.0, 12.0); out.y = minf(mid.y + _rng.randf_range(-0.5, 1.5), surface - float(p.top))
	if Geometry3D.get_closest_point_to_segment(her, pos, mid).distance_to(her) < 4.0 or Geometry3D.get_closest_point_to_segment(her, mid, out).distance_to(her) < 4.0: return false      # never over her head
	return _take(PackedVector3Array([mid - in_ * 2.0, mid, mid + on * 3.0, mid + on * 5.0, out]), "by", r1, her, gaze)
## Would its own body, which cannot turn on the spot, get along that line, stay off her, and be seen? Swum in thought; if so, it goes.
func _take(l: PackedVector3Array, what: String, r: float, her: Vector3, gaze: Vector3) -> bool:
	for i in l.size() - 1:
		if not _room(l[i], l[i + 1]): why.line += 1; return false
	var old := [pos, fwd, vel, bank, beat, push, line, _i, _yaw, _full]; var ok := true; var seen := 0.0; var k := 0; var was := pos; var eye := her - gaze * 2.6
	line = PackedVector3Array(); var m := maxi(1, int(pos.distance_to(l[0])))
	for i in m: var q := pos.lerp(l[0], float(i) / m); q.y = lerpf(minf(surface - float(p.top), pos.y + i * 0.4), l[0].y, smoothstep(0.55, 1.0, float(i) / m)); line.append(q)      # up over the rocks first, and down to her at the end
	line.append_array(l); _i = 0; var new := line
	while ok and not _follow() and k < 400:
		_glide(0.1, (line[_i] - pos).normalized(), float(p.speed)); pos += vel * 0.1; k += 1
		if k % 5 != 0: continue
		if not _fits(was, pos, bank): ok = false; why.turn += 1
		elif pos.distance_to(her) < float(p.shy) or pos.distance_to(eye) < float(p.shy): ok = false; why.near += 1
		was = pos; seen += 0.5 * float(pos.distance_to(her) < 14.0 and Vector2(pos.x - her.x, pos.z - her.z).normalized().dot(Vector2(gaze.x, gaze.z).normalized()) > 0.5 and free.call(her, pos, 0.05))      # (who sees it come follows it with her eyes: only what is behind her does not count)
	why.unseen += int(ok and seen < 2.4); ok = ok and k < 400 and seen >= 2.4
	pos = old[0]; fwd = old[1]; vel = old[2]; bank = old[3]; beat = old[4]; push = old[5]; line = old[6]; _i = old[7]; _yaw = old[8]; _full = old[9]
	if ok: line = new; _i = 0; state = LOOK; events.append([t, "looks", what, r, seen])
	return ok

## On and away from her, the freest way out of her sight.
func _leave(her: Vector3) -> void:
	var best := PackedVector3Array(); var far := -INF
	for k in 72:
		if k >= 24 and not best.is_empty(): break
		var wide := 1.6 if k < 24 else 2.8; var d := fwd.rotated(Vector3.UP, _rng.randf_range(-wide, wide)); d.y = 0.0; var q := pos + d.normalized() * _rng.randf_range(14.0, 30.0); q.y = surface - _rng.randf_range(float(p.top), p.deep if k < 24 else float(p.top) + 1.5)
		var c := pos + fwd * (5.0 if k < 48 else 3.0); var l := PackedVector3Array(); for i in 21: var u := i / 20.0; l.append(pos.lerp(c, u).lerp(c.lerp(q, u), u))
		var ok := true; for i in range(0, 20, 2): ok = ok and _room(l[i], l[i + 2])
		var w := q.distance_to(her) + 3.0 * d.normalized().dot(fwd); if ok and w > far: far = w; best = l
	if best.is_empty(): best = PackedVector3Array([Vector3(pos.x, surface - float(p.top), pos.z) + fwd * 4.0]); events.append([t, "no way out"])
	line = best; _i = 0
