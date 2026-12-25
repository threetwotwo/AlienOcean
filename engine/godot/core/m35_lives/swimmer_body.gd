## M35 Lives, a swimming body 0.1.1 (22 Dec 2026): a point with a heading that swims where it is told: speed and turn rate ease (critically
## damped, exact for any dt), it keeps off the ground and goes round or over what stands in its way. Also keeps the way it came, so a
## long body (an eel) can be laid along it. Engine-free.
## solids: [{c: Vector3 (foot), r: m, h: m}] upright cylinders. floor: Callable(x, z) -> y.
extends RefCounted

var pos := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var speed := 0.0
var vel := Vector3.ZERO
var turn := 1.6                         # rad/s, the most
var dash := 0.09                        # s: how soon it is up to speed in a hurry; a big one needs longer
var half := 0.25                        # m: how much room it needs
var gap := 0.25                         # m: how far it keeps off the floor ahead, over its own half; 0 to come down on it
var bend := 0.0                         # m: the tightest round a long body swims (a third of its length); 0 = it turns on the spot, as a small one does
var over := true                        # may it go over a low coral; an eel goes round
var through = null                      # the one solid it may enter (an eel in a coral), or null
var trail := PackedVector3Array()       # where its nose was, newest first, a point every STEP
const STEP := 0.05
var arrive := 1.1                       # 1/s: how briskly it closes the last bit to its place (m/s per m); a small one that picks at a stone: 4
var trail_len := 2.0                    # m kept
var _a := Vector3.ZERO
var _yv := 0.0
var _pv := 0.0
var _near: Array = []                   # the solids close enough to matter, in their order: found again every 2 m of way
var _near_at := Vector3(0, 1e6, 0)
var _near_of := -1

func fwd() -> Vector3: return Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))

func place(p: Vector3, facing: Vector3) -> void:
	pos = p; yaw = atan2(-facing.x, -facing.z); pitch = 0.0; speed = 0.0; vel = Vector3.ZERO; _a = Vector3.ZERO
	trail = PackedVector3Array()
	for i in int(trail_len / STEP) + 1: trail.append(p - facing.normalized() * STEP * i)

## goal: where to; v: how fast; face: a direction to look in once it hangs still (or ZERO); nose: extra pitch it holds (a headstand)
func step(dt: float, goal: Vector3, v: float, floor_y: Callable, solids: Array, face := Vector3.ZERO, nose := 0.0, hurry := false) -> void:
	if pos.distance_squared_to(_near_at) > 4.0 or _near_of != solids.size():
		_near_at = pos; _near_of = solids.size()
		_near = solids.filter(func(s): return Vector2(s.c.x - pos.x, s.c.z - pos.z).length() < float(s.r) + half + 5.5)      # 2.6 m of looking ahead, 2 m of way, and room
	solids = _near
	var to := goal - pos
	var d := to.length()
	var want := to / maxf(d, 1e-4)
	var room := half
	if d > 0.25: want = _clear(want, minf(d, 2.6), floor_y, solids)
	var v_want := minf(v, d * (6.0 if hurry else arrive))                                          # eases onto the place
	var look := want if v_want > 0.12 or face == Vector3.ZERO else face
	var y_goal := atan2(-look.x, -look.z) if Vector2(look.x, look.z).length() > 0.05 else yaw
	var p_goal := clampf(asin(clampf(look.normalized().y, -1.0, 1.0)), -0.6, 0.6) if v_want > 0.12 else 0.0
	if nose != 0.0: p_goal = nose
	var most := turn * (2.6 if hurry else 1.0)
	if bend > 0.0 and not hurry: most = minf(most, maxf(speed / bend, 0.22))
	var e := wrapf(y_goal - yaw, -PI, PI)
	var y0 := _yv
	_yv = lerpf(_yv, clampf(e * 3.2, -most, most), 1.0 - exp(-9.0 * dt)); yaw = wrapf(yaw + (y0 + _yv) * 0.5 * dt, -PI, PI)
	var p0 := _pv
	var tilt := 1.6 if bend <= 0.0 or hurry else clampf(speed / bend, 0.08, 1.6)      # a long body lifts its nose no faster than the rest can follow
	_pv = lerpf(_pv, clampf((p_goal - pitch) * 3.0, -tilt, tilt), 1.0 - exp(-9.0 * dt)); pitch += (p0 + _pv) * 0.5 * dt
	v_want *= clampf(1.25 - absf(e) / 1.6, 0.55 if hurry or bend > 0.0 else 0.12, 1.0)    # slows into a turn
	# it swims along its nose; slow, it sculls any way with its fins, which is how a fish hangs in front of something. Its velocity as a
	# whole eases (never its speed and direction apart: that shook when it hung on the spot)
	var side_ := (clampf(1.0 - speed / 1.2, 0.0, 1.0) if bend <= 0.0 else 0.08) if not hurry else 0.7
	var goal_v := (fwd().lerp(want, side_).normalized() if nose == 0.0 else want) * v_want
	var y := 2.7725887 / (dash if hurry else 0.6)
	if not hurry: _a = _a.limit_length(6.0)                                   # after a strike it glides out
	var j0 := vel - goal_v; var j1 := _a + j0 * y; var x := exp(-y * dt)
	vel = (j0 + j1 * dt) * x + goal_v; _a = (_a - j1 * y * dt) * x
	var p := pos + vel * dt
	var fl := 0.0
	var soft := 1.0 - exp(-16.0 * dt)                                         # a coral stops it within a hand's breadth, not at once
	for s in solids:
		if s == through: continue
		var q := Vector2(p.x - s.c.x, p.z - s.c.z); var r: float = float(s.r) + room * 0.6
		if q.length() < r and p.y < s.c.y + float(s.h) + room * 0.4 and p.y > s.c.y - 0.5 + float(s.get("lo", 0.0)):
			var roof: float = s.c.y + float(s.get("lo", 0.0))
			if float(s.get("lo", 0.0)) > 0.0 and pos.y < roof + 0.15:           # it is under a table: a roof
				fl = float(floor_y.call(p.x, p.z)) + room
				var tight := fl - (roof - room * 0.6)                              # the gap between ground and roof is too low for it: eased downhill, where the gap opens
				if tight > 0.0:
					var m := Vector2(float(floor_y.call(p.x - 0.2, p.z)) - float(floor_y.call(p.x + 0.2, p.z)), float(floor_y.call(p.x, p.z - 0.2)) - float(floor_y.call(p.x, p.z + 0.2))).normalized()
					if m == Vector2.ZERO: m = q.normalized() if q.length() > 0.01 else Vector2(1, 0)
					var i_ := vel.x * m.x + vel.z * m.y
					if i_ < 0.0: vel.x -= m.x * i_ * soft; vel.z -= m.y * i_ * soft
					var o_ := minf(tight, 1.2 * dt); p.x += m.x * o_; p.z += m.y * o_
				var down := p.y - maxf(roof - room * 0.6, fl)
				if down > 0.0: p.y -= minf(down, 1.2 * dt); vel.y -= maxf(vel.y, 0.0) * soft; _a.y = minf(_a.y, 0.0)
				continue
			var up_: float = s.c.y + float(s.h) + room * 0.4 - p.y
			if over and up_ < minf(0.3, r - q.length()) and vel.y <= 0.0:                                  # it came down on the top: that is a floor too
				p.y += minf(up_, 1.2 * dt); vel.y -= minf(vel.y, 0.0) * soft; _a.y = maxf(_a.y, 0.0)
				continue
			var n := q.normalized() if q.length() > 0.01 else Vector2(1, 0)
			var in_ := vel.x * n.x + vel.z * n.y
			if in_ < 0.0: vel.x -= n.x * in_ * soft; vel.z -= n.y * in_ * soft
			q = n * minf(r, q.length() + (9.0 if hurry else 1.2) * dt); p.x = s.c.x + q.x; p.z = s.c.z + q.y
	fl = float(floor_y.call(p.x, p.z)) + room
	if p.y < fl:                                                             # the ground has the last word; it turns it, softly: its fall is taken away, and it is lifted
		p.y = minf(fl, p.y + maxf(1.2, speed * 1.5) * dt)                    # as fast as it swims up the slope
		if vel.y < 0.0: vel.y = 0.0; _a.y = maxf(_a.y, 0.0)
	pos = p; speed = vel.length()
	if trail.is_empty(): trail.append(pos)
	while trail[0].distance_to(pos) >= STEP:
		trail.insert(0, trail[0].move_toward(pos, STEP))
		if trail.size() > int(trail_len / STEP) + 2: trail.resize(int(trail_len / STEP) + 2)

## A way on that is free: the wish, bent round the nearest thing ahead (over it when it is low), and up a rising floor.
func _clear(want: Vector3, look: float, floor_y: Callable, solids: Array) -> Vector3:
	var out := want
	for s in solids:
		if s == through: continue
		var c: Vector3 = s.c - pos; var r: float = float(s.r) + half + 0.25
		var flat := Vector2(c.x, c.z); var w := Vector2(want.x, want.z)
		if flat.length() > r + look or w.length() < 0.05: continue
		w = w.normalized()
		var top: float = s.c.y + float(s.h) + half; var low: float = s.c.y + float(s.get("lo", 0.0)) - 0.5
		if pos.y > top + 0.2 or pos.y < low: continue
		var along := flat.dot(w); var side := flat.x * w.y - flat.y * w.x
		if along < 0.0 or absf(side) > r: continue
		var k := clampf((r - absf(side)) / r, 0.0, 1.0) * clampf(1.4 - (flat.length() - r) / look, 0.0, 1.2)
		if over and top - pos.y < 0.9: out.y += 1.4 * k                               # low: over it
		else:
			var n := Vector2(w.y, -w.x) * (-1.0 if side > 0.0 else 1.0)       # away from its middle
			out.x += n.x * 1.7 * k; out.z += n.y * 1.7 * k
	var rise := -INF
	for a in [0.5, 1.3, 2.4]:
		if a > look + 0.4: break
		var q := pos + out.normalized() * float(a); rise = maxf(rise, (float(floor_y.call(q.x, q.z)) + half + gap - q.y) / float(a))
	if rise > 0.0: out.y += rise * 1.3
	return out.normalized()

## It has been moved as it lies: the way it came goes with it.
func shift(d: Vector3) -> void:
	for i in trail.size(): trail[i] += d

## The point s metres back along the way it came.
func back(s: float) -> Vector3:
	var u := clampf(s / STEP, 0.0, trail.size() - 1.001); var i := int(u)
	return trail[i].lerp(trail[mini(i + 1, trail.size() - 1)], u - i)
