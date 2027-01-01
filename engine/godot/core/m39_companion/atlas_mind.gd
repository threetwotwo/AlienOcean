## M39 Atlas's mind 0.1.0 (companions thread, 26 Dec 2026): what he looks at, how he holds his blades and when his arms come out. Engine-free; it steers companion_flight.gd
## and gives the drawn body (adapters/godot/atlas.gd) its pose. His first task is scouting: he notices, looks close, shows her, and never touches a living thing.
## step(dt, flight, her, finds): her as in companion_flight.gd; finds = [{id, pos, study, r}]: what is worth seeing near her; study = it stands still and may be looked at from close by, r = its own size (m)
##   calls = m: something happens there right now and is noticed from so far; he turns to it at once, one time for each event (as long as it says so)
## GAZE: ahead with her; now and then a look at her, or at the nearest find. While she swims he turns to a thing only as far as he can and still swims straight.
## STUDY: she lingers near a find: he goes there, blades up, arms out, looks close (GO, OPEN, WORK), turns to her with what he learnt (SHOW), tucks in (CLOSE). When she leaves he drops it at once.
extends RefCounted
const Ears := preload("res://core/m39_companion/atlas_ears.gd")

enum {WITH, GO, OPEN, WORK, SHOW, CLOSE}
const NEAR := 0.62              # m from a find to his middle while he looks close: his hand ends a good 0.2 m before it
const CLEAR := 0.52              # m of open water he asks for where he stops: his widest blade is 0.4 m from his middle
const REACH_FIND := 2.6         # m: so far he leaves his place for a find
const LINGER := 1.0             # s she must have been slow
const SLOW := 0.45; const LEAVES := 0.85      # m/s
const REST := 24.0              # s between two studies
const ARMS_OUT := 2.2; const ARMS_IN := 1.5; const WORK_S := 3.2; const SHOW_S := 2.6      # s
const HANG := Vector2(0, 0); const BACK := Vector2(25, 62); const LISTEN := Vector2(70, -8); const CURIOUS := Vector2(38, -4); const SMILE := Vector2(52, 4)
const TUCK_S := 1.50      # s to fold his wings once he sits on a ship (Gary 26 Dec 17:26Z: "Atlas wings should be tucked in when docked"); the pose itself: atlas_rig.gd TUCK
const LIDS := {"ease": Vector2(8, 4), "curious": Vector2(3, 4), "happy": Vector2(22, 26)}      # eyelids: upper down, lower up, degrees (his moods: adapters/godot/atlas_rig.gd MOODS)
const SHUT := Vector2(74, 22); const BLINK := 0.16      # s from open to open
const SEES := 5.0               # m: a find he turns his eye to

const SEES_SHIP := 14.0         # m: the same from a ship, before it or on its lid: he is its eyes, and his lens zooms
const HOLDS := 2.4; const HOLDS_SHIP := 4.0      # s he stays on a find; with a ship long enough for her to look at her screen

const BACKS := 0.35; const BACKS_ON := 0.15; const BACKS_OFF := 1.0      # m/s the ship goes backwards, s until he turns round on its lid and looks where it goes, s until he lets it be again (Thalassa: docked he was its mirror to the rear)
const REAR := Vector2(10.0, 2.5)      # m behind him, m down: the horizon near the upper edge of his picture, the stern under the lower one

const CALLED := 3.5             # s he stays on a thing that called him

var state := WITH; var t := 0.0; var rest := 6.0; var slow := 0.0
var find := {}                  # what he studies
var gaze := "ahead"; var gaze_t := 3.0; var turns := 0; var seen := {}      # find id -> s since he last looked at it
var arms := 0.0                 # 0 tucked in, 1 out
var work := 0.0; var show_ := 0.0      # share of the reaching pose, of the pose that holds something up
var blade := [Vector2.ZERO, Vector2.ZERO]; var blade_v := [Vector2.ZERO, Vector2.ZERO]      # left, right: up, back in degrees, and their speed
var eye := Vector2.ZERO         # yaw, pitch of the eye in its socket (rad)
var feels := "ease"; var lids := Vector2(8, 4); var bend := [0.0, 0.0]; var blink := 3.0      # what he shows; eyelids; the wings' second joints, + = tip outward; s to the next blink
var perch := "away"           # away, down, sits, up: on a ship's lid (atlas_perch.gd sets it): no studies, wings up, and once he sits he turns all the way round
var gripped := false            # the dock's arms are on him (atlas_perch.gd): his wings may fold
var dish := {}                  # the ship's place for him from the last 0.7 m of his way down (atlas_perch.gd: at, free)
var tuck := 0.0; var laid := 0.0      # 0 wings free, 1 tucked in along his flanks: by time, and eased
var ears := Ears.new(); var now := Vector3.ZERO      # his ears at work in the water; the current where he is (m/s): atlas.gd tells it
var spin := 0.0                 # rad/s of his props
var along := Vector3.FORWARD    # the way he looks when he looks at nothing
var back_t := 0.0; var fore_t := 9.0      # s the ship has gone backwards; s since it last did
var sees = null                 # the point he looks at now (world), null while he looks straight ahead: others may turn to it too, he is the ship's eyes

## Is what he looks at important, not only worth a glance (Gary, 29 Dec: the ship's display is a map, and goes over to him "only when something important catches her eye")? 0 .. 1
##   1: a species he does not know (find.new), a thing that happens now (find.calls), what lies behind while the ship backs up. A new species is told once, then not for TOLD s: a display that keeps leaping to him tells nothing.
var big := 0.0; var told := {}      # species -> s since he looked at it as something new
const TOLD := 180.0; const HOLDS_BIG := 5.0      # s; he stays on it so long (she has to find it on the glass first)
func _news(q: Dictionary) -> bool: return q.get("new", false) and told.get(q.get("species", ""), TOLD) >= TOLD

static func _soft(x: float, goal: float, half: float, dt: float) -> float: return goal + (x - goal) * exp(-0.6931 * dt / half)

func _to(s: int) -> void: state = s; t = 0.0

func step(dt: float, f, her: Dictionary, finds: Array = [], world = null) -> void:
	t += dt; rest = maxf(0.0, rest - dt); var v: float = her.vel.length(); slow = slow + dt if v < SLOW else 0.0
	for k in seen.keys(): seen[k] += dt
	for k in told.keys(): told[k] += dt
	var leaves: bool = v > LEAVES or f.pos.distance_to(her.pos) > 4.5 or perch != "away"
	match state:
		WITH:
			if slow > LINGER and rest <= 0.0 and not her.get("busy", false) and perch == "away":
				var best := REACH_FIND
				for q in finds:
					if q.get("study", false) and f.pos.distance_to(q.pos) < best: best = f.pos.distance_to(q.pos); find = q
				if best < REACH_FIND: _to(GO); _place(f, her, world)
		GO:
			if f.pos.distance_to(f.errand) < 0.22 and f.vel.length() < 0.35 or t > 4.0: _to(OPEN)
		OPEN: if arms >= 1.0: _to(WORK)
		WORK: if t > WORK_S: _to(SHOW)
		SHOW: if t > SHOW_S: _to(CLOSE)
		CLOSE: if arms <= 0.0: _to(WITH)
	if state in [GO, OPEN, WORK, SHOW] and leaves: _to(CLOSE)
	if state in [WITH, CLOSE] and perch == "away": f.errand = null
	if state == CLOSE and t <= dt * 1.5: rest = REST; seen[find.id] = 0.0
	arms = clampf(arms + dt / ARMS_OUT, 0.0, 1.0) if state in [OPEN, WORK, SHOW] else maxf(0.0, arms - dt / ARMS_IN)
	work = _soft(work, 1.0 if state == WORK else 0.0, 0.22, dt); show_ = _soft(show_, 1.0 if state == SHOW else 0.0, 0.22, dt)
	_look(dt, f, her, finds, v); _blades(dt, f, v); _face(dt)
	spin = _soft(spin, 5.0 + 5.5 * f.push.length() if perch != "sits" else 0.0, 0.12 if perch != "sits" else 0.5, dt)

## The place to look at a thing from: a little above it, round it where the water is open, the nearest such place to him that is not in front of her eyes. None: he leaves it be.
func _place(f, her: Dictionary, world) -> void:
	var away: float = NEAR + find.get("r", 0.0); var best := INF; var at = null
	for i in 16:
		var a := TAU * i / 16.0; var q: Vector3 = find.pos + Vector3(sin(a) * away, 0.20, cos(a) * away)
		if world != null and (not world.nearest_surface(q, CLEAR).is_empty() or not world.ray(f.pos, q).is_empty()): continue
		var sight := Geometry3D.get_closest_point_to_segment(q, her.pos, find.pos).distance_to(q)
		var cost: float = q.distance_to(f.pos) + 2.0 * maxf(0.0, 0.6 - sight) + 3.0 * maxf(0.0, 1.0 - q.distance_to(her.pos))
		if cost < best: best = cost; at = q
	if at == null: rest = 8.0; _to(WITH)
	f.errand = at

## Before a ship under way he turns only so far (`most` below): what lies farther round he can't get into his picture.
func _can_turn(p: Vector3, f, her: Dictionary, v: float, most: float) -> bool:
	if not her.has("hull") or perch == "sits" or v < 0.3: return true
	return Vector2(p.x - f.pos.x, p.z - f.pos.z).angle_to(Vector2(her.vel.x, her.vel.z)) > -most and Vector2(p.x - f.pos.x, p.z - f.pos.z).angle_to(Vector2(her.vel.x, her.vel.z)) < most

## From a ship's lid the ship's own body hides what is close below it. Seen = the whole height of his long lens is clear over the edge there (`more`: degrees to spare).
const LENS_HALF := 9.0
func _over_edge(p: Vector3, f, more := 0.0) -> bool:
	var free: Array = dish.get("free", []); if free.is_empty(): return true
	var l: Vector3 = (dish.at as Transform3D).basis.inverse() * (p - f.pos); var k := fposmod(atan2(-l.x, -l.z), TAU) / TAU * free.size(); var i := int(k)
	return rad_to_deg(atan2(-l.y, Vector2(l.x, l.z).length())) + LENS_HALF + more < lerpf(free[i % free.size()], free[(i + 1) % free.size()], k - i)

func _look(dt: float, f, her: Dictionary, finds: Array, v: float) -> void:
	var at = null
	if state in [GO, OPEN, WORK]: at = find.pos
	elif state == SHOW: at = her.pos + Vector3.UP * 0.05
	else:
		var ship: bool = her.has("hull") or perch == "sits"; gaze_t -= dt
		if gaze_t <= 0.0:
			turns += 1; big = 0.0
			if gaze != "ahead": gaze = "ahead"; gaze_t = (2.6 + 1.7 * fposmod(turns * 0.618, 1.0)) * (0.4 if ship else 1.0)
			else:
				gaze = "her"; gaze_t = 1.5; var best := -1.0
				if turns % 8 != 1:      # three looks at the world for one at her; what he has not seen for longest comes first
					for q in finds:
						if q.pos.distance_to(f.pos) < (SEES_SHIP if ship else SEES) and (perch == "sits" or (q.pos - her.pos).normalized().dot(her.look) > -0.2) and seen.get(q.id, 60.0) - q.pos.distance_to(f.pos) + 200.0 * float(_news(q)) > best and _over_edge(q.pos, f, 2.0) and _can_turn(q.pos, f, her, v, 1.15): best = seen.get(q.id, 60.0) - q.pos.distance_to(f.pos) + 200.0 * float(_news(q)); find = q; gaze = "find"; gaze_t = HOLDS_SHIP if ship else HOLDS
				if gaze == "find":
					seen[find.id] = 0.0
					if _news(find): big = 1.0; told[find.species] = 0.0; gaze_t = maxf(gaze_t, HOLDS_BIG if ship else 0.0)
				elif ship and turns % 8 != 1: gaze = "ahead"; gaze_t = 1.2; turns += 1      # beside a ship he keeps watch: his picture stands still while he looks at her
		var backs: bool = perch == "sits" and Vector2(her.vel.x, her.vel.z).dot(Vector2(her.look.x, her.look.z).normalized()) < -BACKS
		back_t = back_t + dt if backs else 0.0; fore_t = 0.0 if back_t > BACKS_ON else fore_t + dt
		if perch == "sits" and fore_t < BACKS_OFF: gaze = "behind"
		elif gaze == "behind": gaze = "ahead"; gaze_t = 0.6
		if gaze != "behind": _called(f, her, finds)
		if gaze == "find":
			for q in finds: if q.id == find.id: find = q      # it swims on
			at = find.pos
			if not _over_edge(at, f) or not _can_turn(at, f, her, v, 1.35): at = null; gaze = "ahead"; gaze_t = 0.6      # the ship has moved on over it
		elif gaze == "behind": at = f.pos - Vector3(her.look.x, 0, her.look.z).normalized() * REAR.x + Vector3.DOWN * REAR.y
		elif gaze == "her": at = her.pos + Vector3.UP * 0.05
	if pass_t < PASS_S:      # he passes a call on: nothing else matters for that moment
		pass_t += dt; at = pass_at
	sees = at
	if gaze == "behind": big = 1.0
	elif gaze != "find" or at == null or pass_t < PASS_S or state in [GO, OPEN, WORK, SHOW]: big = 0.0
	# the eye turns first and a little; the body follows, while they travel only so far that he still swims straight
	var way: Vector3 = her.vel if v > 0.3 else her.look
	along = way
	var full := Vector3.ZERO if at == null else (at - f.pos) as Vector3
	if at != null and full.length() > 0.05 and state in [WITH, CLOSE]:
		var most := lerpf(1.9, 0.60, clampf((v - 0.2) / 0.8, 0.0, 1.0)) if perch != "sits" and pass_t >= PASS_S else PI; var a := atan2(-full.x, -full.z); var b := atan2(-way.x, -way.z); var c := b + clampf(wrapf(a - b, -PI, PI), -most, most)
		var flat := Vector2(full.x, full.z).length(); f.look_at = f.pos + Vector3(-sin(c) * flat, clampf(full.y, -(0.7 if perch != "sits" else 1.7) * flat, 0.7 * flat), -cos(c) * flat)
	else: f.look_at = at
	var l: Vector3 = (f.basis() as Basis).inverse() * (full if at != null else way); var e := Vector2.ZERO
	if at == null and l.length() > 0.05: l = l.normalized() + Vector3(0.075 * Ears.wander(ears.t * 0.8, 31.0), 0.035 * Ears.wander(ears.t * 0.6, 32.0), 0)      # with nothing to look at his eye still wanders a little
	if l.length() > 0.05: e = Vector2(clampf(atan2(-l.x, -l.z), -0.20, 0.20), clampf(asin(clampf(l.normalized().y, -1.0, 1.0)), -0.16, 0.16))
	eye = Vector2(_soft(eye.x, e.x, 0.07, dt), _soft(eye.y, e.y, 0.07, dt))

## She calls the ship through him: he turns to where it is, wings up, and winks twice at it, slowly. The ship wakes at the second one (PASS_S in all).
const PASS_S := 2.0; const WINKS := [0.95, 1.40]; const WINK_S := 0.30
var pass_t := PASS_S; var pass_at := Vector3.ZERO
func pass_on(p: Vector3) -> void: pass_at = p; pass_t = 0.0

## A thing that calls comes before the others and does not wait for his next look round.
var heard := {}                 # find id -> true, from when he turned to it until it is over
func _called(f, her: Dictionary, finds: Array) -> void:
	var now := {}
	for q in finds: if q.get("calls", 0.0) > 0.0: now[q.id] = q
	for k in heard.keys(): if not now.has(k): heard.erase(k)
	for q in now.values():
		if heard.has(q.id) or q.pos.distance_to(f.pos) > q.calls or not (perch == "sits" or (q.pos - her.pos).normalized().dot(her.look) > -0.2) or not _over_edge(q.pos, f, 2.0): continue
		if gaze == "ahead": turns += 1      # (an odd count is a look, an even one the way ahead)
		heard[q.id] = true; seen[q.id] = 0.0; find = q; gaze = "find"; gaze_t = maxf(CALLED, HOLDS_BIG if her.has("hull") or perch == "sits" else 0.0); big = 1.0; return

## His face: wide awake for what he looks at, a smile when he shows her what he learnt, and a blink now and then, sooner when his eye leaps.
var lid := Vector2(8, 4); var _eye0 := Vector2.ZERO; var _n := 0.4; var _lift := 1.0
func _face(dt: float) -> void:
	feels = "happy" if state == SHOW else ("curious" if state in [GO, OPEN, WORK] or gaze in ["find", "behind"] or pass_t < PASS_S else "ease")
	var g: Vector2 = LIDS[feels]; lid = Vector2(_soft(lid.x, g.x, 0.12, dt), _soft(lid.y, g.y, 0.12, dt))
	blink -= dt * (1.0 + (6.0 * smoothstep(1.0, 3.0, (eye - _eye0).length() / maxf(dt, 1e-6)) if blink > 0.0 else 0.0)); _eye0 = eye      # (a leap of his eye brings the blink sooner, it doesn't make it faster: his lids shut and opened within two steps)
	if blink < 0.0 and _lift > 0.0: blink = -minf(-blink, dt); _lift = 0.0      # it always begins at its beginning
	elif blink > 0.0: _lift = 1.0
	if blink < -BLINK: blink = 3.2 + 2.6 * absf(sin(_n)); _n += 1.7
	if pass_t < PASS_S: blink = maxf(blink, 0.5)      # no blink of his own among the winks
	lids = (lid + Vector2(1.6 * Ears.wander(ears.t * 0.9, 33.0), 1.0 * Ears.wander(ears.t * 0.7, 34.0))).lerp(SHUT, sin(PI * clampf(-blink / BLINK, 0.0, 1.0)))
	for w: float in WINKS: lids = lids.lerp(SHUT, sin(PI * clampf((pass_t - w) / WINK_S, 0.0, 1.0)))
	for i in 2: bend[i] = _soft(bend[i], (-30.0 if feels == "happy" else 6.0) * smoothstep(14.0, 44.0, blade[i].x), 0.10, dt) if blade[i].x > 14.0 else _soft(bend[i], 0.0, 0.05, dt)      # tips only turn in once the wing is up, clear of his cheeks

func _blades(dt: float, f, v: float) -> void:
	var goal := HANG.lerp(BACK, smoothstep(0.9, 2.6, maxf(v, f.vel.length())))
	if state in [GO, OPEN, WORK] or perch != "away" or pass_t < PASS_S: goal = LISTEN
	elif state == SHOW: goal = SMILE
	elif gaze == "find" and v < 1.4: goal = CURIOUS
	tuck = clampf(tuck + (dt if gripped else -dt) / TUCK_S, 0.0, 1.0); laid = smoothstep(0.0, 1.0, tuck)
	var m := ceili(dt * 120.0 - 1e-6); var h := dt / maxi(m, 1)
	var free := 1.0 if perch == "away" else 0.30; ears.step(dt, f, now, free, laid)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		# the water has its say: sinking lifts them, swimming ahead lays them back, a turn swings the outer one
		var g: Vector2 = goal + ears.lean[i] + Vector2(0.0, clampf(f.yaw_v * s * 5.0, -7.0, 7.0) * (1.0 - laid))
		g.x = lerpf(0.5 * (g.x + 1.0 + sqrt((g.x - 1.0) * (g.x - 1.0) + 12.0)), g.x, laid)      # hanging plumb they would touch him: he slows before it, never stops dead
		for j in m: blade_v[i] += ((g - blade[i]) * 38.0 - blade_v[i] * 9.5) * h; blade[i] += blade_v[i] * h      # a soft spring: they come a little late and swing once
		blade[i] = Vector2(clampf(blade[i].x, -3.0, 72.0), clampf(blade[i].y, -12.0, 70.0)); ears.trail(dt, i, blade[i], free * (1.0 - laid))
	f.lift = ears.lift if goal.x < 30.0 else 0.0; f.tip = ears.tip if goal.x < 30.0 else 0.0      # (raised to say something they do not swim)
