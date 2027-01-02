## M35 Lives, the tempter 0.1.0 (thread "Grow a forest of kelp", 2 Jan 2027): one fish that waits where ways part, and goes home ahead of her down the one that leads nowhere.
## Gary's thumbs up, 30 Dec: "a fish that tempts her wrong". It tells no lie: it lives at the end of that way and always does the same, so who knows the maze knows it too.
##   WAITS    hangs at the parting, its broad side to the way she comes
##   MEETS    she is near: it swims out to her, a few metres
##   LOOKS    it hangs before her and looks at her, turning its broad side
##   LEADS    it goes, never farther ahead than she can see; when she hangs back it stops, side on, and looks round
##   HOME     it goes slow rounds over its garden; she may stay
##   a rush frightens it: it is off home, and there it comes round
## Once she is gone for a while it swims back to the parting. Engine-free, fixed step. Real: longfin batfish are slow, trusting, and come up to divers. Waiting at a parting is ours.
extends RefCounted

enum {WAITS, LOOKS, LEADS, HOME, BACK, MEETS}
const DOING := ["waiting where the ways part", "looking at you", "swimming ahead of you", "going round its garden", "going back", "coming to meet you"]
var p := {"see": 8.5, "meet": 2.8, "out": 3.0, "look_s": 0.9, "ahead": 2.5, "lose": 7.0, "pace": 0.55, "most": 3.0, "rush": 3.0, "rush_m": 3.0, "flee": 3.4, "wait_s": 12.0, "gone_s": 15.0, "gone": 11.0, "round_r": 1.3, "round_v": 0.28}
var way := PackedVector3Array(); var along := PackedFloat32Array(); var long := 0.0
var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var bolts := false
var state := WAITS; var state_t := 0.0; var s := 0.0; var t := 0.0; var from := Vector3.FORWARD; var turn := 0.0
var events: Array = []

## way_: from the parting to the middle of its garden. from_: which way she comes from, seen from the parting.
func setup(way_: PackedVector3Array, from_: Vector3, params := {}) -> void:
	p.merge(params, true); way = way_; from = from_.normalized(); along = PackedFloat32Array([0.0])
	for i in range(1, way.size()): long += way[i].distance_to(way[i - 1]); along.append(long)
	pos = way[0]; face = from.cross(Vector3.UP).normalized()
func at(q: float) -> Vector3:
	for i in range(1, way.size()): if q <= along[i]: return way[i - 1].lerp(way[i], clampf((q - along[i - 1]) / maxf(along[i] - along[i - 1], 1e-4), 0.0, 1.0))
	return way[-1]
func _near(q: Vector3) -> float:      # how far along its way q is
	var best := 0.0; var bd := INF
	for i in range(1, way.size()): var c := Geometry3D.get_closest_point_to_segment(q, way[i - 1], way[i]); var d := c.distance_squared_to(q); if d < bd: bd = d; best = along[i - 1] + c.distance_to(way[i - 1])
	return best
func _to(q: int) -> void: state = q; state_t = 0.0; events.append([snappedf(t, 0.01), DOING[q]])

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; state_t += dt; var d := pos.distance_to(her); var go := Vector3.ZERO; var look := face; var goal := pos
	if her_v > float(p.rush) and d < float(p.rush_m) and state != HOME: bolts = true; if state != LEADS: _to(LEADS)
	if bolts and (s > long - 0.5 or state_t > 4.0 and d > 4.0): bolts = false
	match state:
		WAITS:
			goal = way[0]; look = from.cross(Vector3.UP)
			if d < float(p.see): _to(MEETS)
		MEETS:      # out to her, but never far from its own way
			var to := her - way[0]; to.y = 0.0; goal = way[0] + to.normalized() * clampf(to.length() - float(p.meet), 0.0, float(p.out)); look = her - pos
			if d < float(p.meet) + 0.6 or state_t > 4.0: _to(LOOKS)
			elif d > float(p.see) + 2.0: _to(WAITS)
		LOOKS:
			goal = pos; look = (way[1] - way[0]).normalized() + (her - pos).normalized() * 0.5
			if state_t > float(p.look_s) or d < 2.2: _to(LEADS)
		LEADS:
			var lead := _near(her) + float(p.ahead) - s; var v := clampf(her_v * 1.05 + lead * 1.2, 0.0, minf(float(p.most), maxf(float(p.pace) * 1.5, her_v * 1.05 + 1.0))) if d < float(p.lose) else 0.0
			if bolts: v = p.flee
			s = minf(s + v * dt, long); goal = at(s); look = at(s + 0.6) - at(s - 0.1) if v > 0.08 else (her - pos).cross(Vector3.UP)
			if s >= long - 0.05: _to(HOME); turn = atan2(pos.z - way[-1].z, pos.x - way[-1].x)
			elif v < 0.05 and state_t > float(p.wait_s) and d > float(p.lose): _to(BACK)
			if v >= 0.05: state_t = minf(state_t, 4.0)
		HOME:
			turn += float(p.round_v) / float(p.round_r) * dt; goal = way[-1] + Vector3(cos(turn), 0.18 * sin(turn * 0.7), sin(turn)) * float(p.round_r); look = Vector3(-sin(turn), 0, cos(turn))
			if d < float(p.gone): state_t = 0.0
			elif state_t > float(p.gone_s): _to(BACK)
		BACK:
			s = maxf(s - float(p.pace) * dt, 0.0); goal = at(s); look = at(s - 0.6) - at(s + 0.1)
			if d < float(p.see) * 0.7 and s > 1.0: _to(LOOKS) if s < 1.5 else _to(LEADS)
			elif s <= 0.0: _to(WAITS)
	goal += Vector3(sin(t * 0.43), 0.8 * sin(t * 0.31 + 1.0), cos(t * 0.37 + 2.0)) * 0.07      # never quite still
	go = ((goal - pos) * (2.6 if state == LEADS else 1.6)).limit_length(float(p.flee) * 1.2 if bolts else float(p.most) * 1.1); vel = vel.lerp(go, 1.0 - exp(-(5.0 if bolts else 3.2) * dt)); pos += vel * dt
	look.y *= 0.4; if look.length() > 1e-3:
		look = look.normalized(); var y0 := atan2(face.x, face.z); var y1 := atan2(look.x, look.z); var y := y0 + clampf(wrapf(y1 - y0, -PI, PI) * (1.0 - exp(-3.0 * dt)), -2.6 * dt, 2.6 * dt); var u := lerpf(face.y, look.y, 1.0 - exp(-2.5 * dt)); face = Vector3(sin(y), u, cos(y)).normalized()
