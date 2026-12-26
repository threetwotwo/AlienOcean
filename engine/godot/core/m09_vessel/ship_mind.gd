## The ship's mind 0.1.0 (thread "Design and build the ships", 26 Dec 2026; Gary: "The ship is also a main character"): who the small sub is, shown by what it already has: the eye on the crown,
## the light that beats in it, the rotors' rings, the lamps and the way it holds its body. It never speaks and has no face. Who it is and why: project files plans/ships/SHIP_CHARACTER.md.
## Engine-free; adapters/godot/vessel_rig.gd gives it what it can know and draws what it wants. Order of every move: the eye first, then the rings, then the heavy body.
## step(dt, w): w = {frame: Transform3D of the hull, eye: Vector3 in it, her: Vector3 (her head), her_vel, her_face (where she looks, unit), aboard, boarding: bool, inside: Vector3 (her head in the cabin, hull frame),
##   aim: Vector2 (yaw, pitch the driver aims, from the nose), run: 0..1 (how much of its strength is spent), close: Vector2 (how near rock is 0..1, its direction from the nose), hurt: m/s of a knock in this tick,
##   balk: bool (it will not go on), seen: bool (nothing between them), others: [{id, pos}] what else moves near it}
extends RefCounted

enum {ASLEEP, WAKING, MEETS, WAITS, CARRIES}
const NOTICE := 26.0; const FORGET := 32.0; const LOST := 4.0      # m it notices her at, m it lets her go at, s it still looks after her
const NOD_AT := 9.5; const BYE_AT := 10.0      # m: it bows once as she comes, and blinks slowly once as she leaves
const HOLD := 3.4            # m: nearer than this the body does not turn: she may be at the door under it
const FACE := 0.55; const TURN := 0.62      # rad: it turns until she is this near its nose, a heavy body leaves the rest to the eye; rad/s at most
const LOOK_UP := 0.95; const LOOK_DOWN := -1.30; const EYE_V := 7.0      # rad, rad/s
const REST_BEAT := 6.0; const CALM_BEAT := 3.4; const RUN_BEAT := 1.1      # s from one beat of its light to the next: asleep, awake, after a sprint
const DROOP := -0.34; const PERK := 0.30      # rad of the rings
const LOW := 0.15; const BOWED := -0.055      # m, rad: how it hangs while it sleeps
const LOOKS_IN := 80.0      # s: so often it looks in at who it carries
const NOD_S := 1.5; const BLINK_S := 1.0; const FLINCH_S := 1.4; const BALK_S := 1.1

var state := ASLEEP; var t := 0.0
var look := Vector2(0, -0.5); var _look_v := Vector2.ZERO      # yaw, pitch of the eye from the nose
var open := 0.25             # the iris: 0 shut .. 1 wide
var ring := 0.1               # the light round the eye
var beat := 0.2; var _beat_a := 0.0; var _strong := 0.34      # the light on hatch and stern, 0..1
var breath := 0.0             # -1..1: the body goes up and down with it
var sway := 0.0              # the same without an end, for slow turns of the body
var ears := Vector2(DROOP, DROOP)      # left, right ring
var lamps := 0.08; var _lamp := 0.08; var beam := Vector2.ZERO
var turn := 0.0               # rad/s it wants to turn
var up := 0.0                 # 0 hangs asleep .. 1 stands
var pose := Vector3.ZERO; var heave := 0.0      # what is drawn on top: pitch, yaw, roll (rad), m
var door := 0.0               # the light in the ring she climbs in by
var what := "nothing"         # what it looks at: "her", "ahead", "within", "rock", "nothing" or an id of others
var met := false; var nods := 0; var byes := 0; var _gone := 0.0; var _away := 99.0; var _far := 0.0
var _nod := 9.0; var _blink := 9.0; var _hurt := 9.0; var _hit := 0.0; var _balk := 9.0; var _in := -1.0; var _glance := 6.0; var _glance_at = null; var _glance_t := 0.0; var _tilt := 0.0; var _still := 0.0; var _share := 0.0; var _seen := {}
var _rng := RandomNumberGenerator.new()

func _init() -> void: _rng.seed = 3
static func _k(rate: float, dt: float) -> float: return 1.0 - exp(-rate * dt)
static func _bump(x: float) -> float: return sin(PI * clampf(x, 0.0, 1.0))      # 0 .. 1 .. 0
func _to(s: int) -> void: state = s; t = 0.0
## the way to a point, from the nose: yaw, pitch
static func way(f: Transform3D, eye: Vector3, p: Vector3) -> Vector2: var d := f.affine_inverse() * p - eye; return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

func step(dt: float, w: Dictionary) -> void:
	var f: Transform3D = w.frame; var to_her: Vector3 = w.her - f.origin; var d := to_her.length(); var inside: bool = w.aboard
	t += dt; _nod += dt; _blink += dt; _hurt += dt; _balk += dt; _in = _in + dt if inside else -1.0
	for k in _seen: _seen[k] += dt
	var leaving: float = (w.her_vel as Vector3).dot(to_her / maxf(d, 0.1)); _still = _still + dt if (w.her_vel as Vector3).length() < 0.4 else 0.0
	if w.hurt > 0.5: _hurt = 0.0; _hit = clampf(w.hurt / 4.0, 0.35, 1.0)
	if w.balk and _balk > 3.0: _balk = 0.0
	# --- where it is in the meeting
	if inside or w.boarding:
		if state != CARRIES: _to(CARRIES); met = true
	else:
		match state:
			CARRIES: _to(WAITS); _glance = 8.0; _far = 0.0      # she has left it: it looks after her
			ASLEEP:
				_away += dt; if _away > 45.0: met = false
				if d < NOTICE and w.seen: _to(WAKING); _gone = 0.0; _far = d
			WAKING: if t > 1.3: _to(MEETS if not met else WAITS)
			MEETS: if d < NOD_AT and (absf(wrapf(way(f, w.eye, w.her).x, -PI, PI)) < FACE + 0.15 or d < HOLD): _nod = 0.0; nods += 1; met = true; _to(WAITS)
		if state != ASLEEP:
			_gone = _gone + dt if d > FORGET else 0.0
			if _gone > LOST: _to(ASLEEP); _away = 0.0
	if state == WAITS:
		if d < BYE_AT - 2.0: _far = 0.0
		elif d > BYE_AT and _far == 0.0 and leaving > 0.3: _far = d; _blink = 0.0; byes += 1
	# --- what it looks at: always something, and it is seen to look before anything else moves
	var goal := Vector2(look.x, -0.55); what = "nothing"
	if state == CARRIES:
		if not inside: goal = way(f, w.eye, w.her); what = "her"
		elif fmod(_in, LOOKS_IN) < 1.7 or (_hurt > 0.5 and _hurt < 2.3): goal = way(Transform3D(), w.eye, w.inside); what = "within"      # is she in? is she all right?
		elif (w.close as Vector2).x > 0.45: goal = Vector2(w.close.y, -0.25); what = "rock"
		else: goal = Vector2(clampf(w.aim.x * 1.2, -1.0, 1.0), clampf(w.aim.y * 1.2, -0.5, 0.35)); what = "ahead"
	elif state != ASLEEP:
		goal = way(f, w.eye, w.her); what = "her"; _wander(dt, w, d)
		if _glance_at != null: goal = way(f, w.eye, _glance_at.pos); what = _glance_at.id
	goal.y = clampf(goal.y, LOOK_DOWN, LOOK_UP); var stiff := 5.0 if state == ASLEEP else 15.0 if _hurt > 0.4 else 22.0
	var e := Vector2(wrapf(goal.x - look.x, -PI, PI), goal.y - look.y); _look_v += (e * stiff * stiff * 0.42 - _look_v * stiff * 1.05) * dt; _look_v = _look_v.limit_length(1.2 if state == ASLEEP else EYE_V)
	look += _look_v * dt; look.x = wrapf(look.x, -PI, PI); look.y = clampf(look.y, LOOK_DOWN, LOOK_UP)
	# --- its heart: slow asleep, calm awake, fast after a sprint and after a fright
	var run := maxf(w.run if inside else 0.0, 0.8 * (1.0 - smoothstep(0.0, 5.0, _hurt))); var every := lerpf(REST_BEAT if state == ASLEEP else CALM_BEAT, RUN_BEAT, clampf(run * 1.3, 0.0, 1.0))
	_beat_a = wrapf(_beat_a + TAU * dt / every, 0.0, TAU); sway = fmod(sway + TAU * dt / every, TAU * 100.0); breath = sin(_beat_a); _strong += ((0.34 if state == ASLEEP else 1.0) - _strong) * _k(1.2 if state == ASLEEP else 3.5, dt); beat = _strong * (0.30 + 0.70 * pow(0.5 + 0.5 * breath, 1.6))
	# --- the iris: wide for what it likes, narrow with care, shut to say yes and against a blow
	var wide := 0.12 if state == ASLEEP else 0.62; var her_err := absf(wrapf(way(f, w.eye, w.her).x - look.x, -PI, PI))
	if state != ASLEEP and what == "her" and her_err < 0.3: wide = 0.86 if d < NOD_AT else 0.72
	if what == "rock" or w.balk: wide = 0.30
	var shut := maxf(_bump((_blink - 0.3) / BLINK_S), maxf(0.75 * _bump(_nod / NOD_S), 1.0 if _hurt < 0.22 else 0.0)); wide *= 1.0 - shut
	open += (wide - open) * _k(9.0 if state != ASLEEP else 1.2, dt)
	var bright := 0.10 + 0.10 * beat if state == ASLEEP else 0.85 + 0.15 * beat
	if _hurt < 1.0: bright *= 0.15 + 0.85 * float(fmod(_hurt * 11.0, 1.0) > 0.45)      # the light stutters
	ring += (bright * (1.0 - 0.85 * shut) - ring) * _k(16.0 if _hurt < 1.0 else 5.0, dt)
	# --- the rings of the rotors: they go up a moment after the eye, the one on her side first; back from rock and blows
	var ear := DROOP if state == ASLEEP else 0.06; var l := ear; var r := ear
	if state in [WAKING, MEETS] and t > (0.45 if state == WAKING else 0.0): l = PERK; r = PERK
	if state == WAKING and t < 0.75:
		if look.x > 0.0: r = DROOP
		else: l = DROOP
	if what in ["her", "within"] and state == WAITS and _still > 1.0: l = PERK * (0.9 if look.x > 0.15 else 0.35); r = PERK * (0.9 if look.x < -0.15 else 0.35)      # it listens with the side she is on
	if state == CARRIES and inside: l = 0.0; r = 0.0
	if what == "rock" or _hurt < 1.2 or _balk < 1.5: l = -0.30; r = -0.30
	ears += (Vector2(l, r) - ears) * _k(1.6 if state == ASLEEP else 7.0, dt)
	# --- the lamps: they point where it looks; low asleep; one slow dip is its goodbye
	var lit := 0.08 if state == ASLEEP else 1.0 if inside else 0.30 if state == WAITS else 0.55
	_lamp = move_toward(_lamp, lit, dt / (2.5 if state == ASLEEP else 1.0)); lamps = _lamp * (1.0 - 0.85 * _bump((_blink - 0.3) / BLINK_S)) * (1.0 if _hurt > 0.5 else 0.3 + 0.7 * float(fmod(_hurt * 9.0, 1.0) > 0.5))
	beam += (Vector2(clampf(look.x, -0.62, 0.62), clampf(look.y, -0.45, 0.30)) * (0.0 if state == ASLEEP or absf(look.x) > 1.9 else 1.0) - beam) * _k(4.0, dt)
	# --- the body, last: it rises as it wakes, comes round to her, bows, starts back from a blow
	up += (float(state != ASLEEP and (state != WAKING or t > 0.6)) - up) * _k(0.8 if state == ASLEEP else 2.4, dt)
	var side := wrapf(way(f, w.eye, w.her).x, -PI, PI); var wish := 0.0
	if state in [MEETS, WAITS] and d > HOLD and absf(side) > FACE and d < FORGET: wish = signf(side) * TURN * smoothstep(0.0, 0.5, absf(side) - FACE)
	turn += (wish - turn) * _k(1.6, dt)
	_tilt += ((0.085 * signf(look.x if absf(look.x) > 0.05 else 1.0) if state == WAITS and what != "her" and _glance_at != null else 0.0) - _tilt) * _k(2.2, dt)      # it holds its head aslant for what it wonders about
	var n := clampf(_nod / NOD_S, 0.0, 1.0); var bow := sin(TAU * n) * (1.0 - n) * 1.25 if n < 1.0 else 0.0      # down, and a little past level on the way back
	var h := exp(-3.2 * _hurt) * sin(9.0 * _hurt) * _hit if _hurt < FLINCH_S and not inside else 0.0; var b := sin(TAU * 1.9 * _balk) * exp(-2.4 * _balk) if _balk < BALK_S * 1.5 else 0.0
	pose = Vector3(BOWED * (1.0 - up) - 0.15 * maxf(bow, bow * 0.5) + 0.10 * h, 0.045 * b, _tilt); heave = -LOW * (1.0 - up) + 0.10 * h
	door += ((0.0 if state == ASLEEP or (inside and not w.boarding) else clampf(1.0 - (d - 5.0) / 6.0, 0.0, 1.0) * (0.65 + 0.35 * breath) if not w.boarding else 1.0) - door) * _k(3.0, dt)

## While she is about, it now and then looks at what else lives there: first at what she looks at, else at the nearest thing it has not looked at lately. Never for long, and never while she comes or goes.
func _wander(dt: float, w: Dictionary, d: float) -> void:
	if _glance_at != null:
		_glance_t -= dt; var now = null
		for o in w.others: if o.id == _glance_at.id: now = o
		if _glance_t <= 0.0 or now == null or state != WAITS: _glance_at = null; _glance = _rng.randf_range(4.0, 8.0)
		else: _glance_at = now
		return
	if state != WAITS or _still < 1.5 or d > 12.0 or _nod < NOD_S + 1.0: return
	_glance -= dt; var hers = null; var best := 0.97; var near = null; var far := 11.0
	for o in w.others:
		var q: Vector3 = o.pos - w.her; if q.length() < 14.0 and q.normalized().dot(w.her_face) > best: best = q.normalized().dot(w.her_face); hers = o
		var m: float = (o.pos - (w.frame as Transform3D).origin).length(); if m < far and float(_seen.get(o.id, 99.0)) > 25.0: far = m; near = o
	_share = _share + dt if hers != null and float(_seen.get(hers.id, 99.0)) > 12.0 else 0.0
	if _share > 0.5: _glance = 0.0; near = hers; _share = 0.0
	if _glance <= 0.0 and near != null: _glance_at = near; _glance_t = _rng.randf_range(1.8, 3.2); _seen[near.id] = 0.0
