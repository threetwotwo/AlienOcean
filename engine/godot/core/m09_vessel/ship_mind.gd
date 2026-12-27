## The ship's mind 0.2.0 (thread "Design and build the ships", 26 Dec 2026; Gary: "The ship is also a main character", then: "Ship doesn't need an eye. Atlas is its eyes if you read thalassa"): who the small sub is,
## shown by what a working boat has anyway: the rings of its rotors, its lamps, the light that beats in it and the way it holds its heavy body. No eye, no face, no voice: Atlas sees and speaks for it. It hears her swim, and it turns to
## what Atlas looks at. Prior work: Thalassa v20.19, vessel-descriptors.js companionSockets (his places on the sub), kora-feed.js. Who it is and why: project files plans/ships/SHIP_CHARACTER.md.
## Engine-free; adapters/godot/vessel_rig.gd gives it what it can know and draws what it wants. Order of every move: the rings first, then the lamps, then the heavy body.
## step(dt, w): w = {frame: Transform3D of the hull, her: Vector3 (her head), her_vel, aboard, boarding: bool, aim: Vector2 (yaw, pitch the driver aims, from the nose), run: 0..1 (how much of its strength is spent),
##   close: Vector2 (how near rock is 0..1, its direction from the nose), hurt: m/s of a knock in this tick, balk: bool (it will not go on), atlas: Vector3 or null (the thing Atlas looks at now), guest: 0, 1 = Atlas is called to the lid and on his way, 2 = he sits there,
##   called: 0, 1 = she has called it from outside and it looks for its way, 2 = it is on its way to her}   answers(), arrives(), refuses(): once each, by core/m09_vessel/ship_comes.gd's word
extends RefCounted

enum {ASLEEP, WAKING, MEETS, WAITS, CARRIES}
const NOTICE := 26.0; const FORGET := 32.0; const LOST := 4.0      # m it hears her at, m it lets her go at, s it still listens after her
const NOD_AT := 9.5; const BYE_AT := 10.0      # m: it bows once as she comes, and dips its lamps once as she leaves
const HOLD := 3.4            # m: nearer than this the body does not turn: she may be at the door under it
const FACE := 0.14; const TURN := 0.62      # rad: with no eye the whole boat has to look at her, so it comes round until its nose points at her; rad/s at most
const LOOK_UP := 0.95; const LOOK_DOWN := -1.30; const HEED_V := 4.0      # rad, rad/s
const REST_BEAT := 6.0; const CALM_BEAT := 3.4; const RUN_BEAT := 1.1      # s from one beat of its light to the next: asleep, awake, after a sprint
const DROOP := -0.34; const PERK := 0.40      # rad of the rings
const LOW := 0.15; const BOWED := -0.055      # m, rad: how it hangs while it sleeps
const LEAN := 0.35; const LEAN_UP := 0.13; const LEAN_DOWN := -0.17      # the share of her height it lifts or lowers its nose by, rad at most
const NOD_S := 1.5; const BYE_S := 1.2; const FLINCH_S := 1.4; const BALK_S := 1.1
const ANSWER_S := 1.3      # s: its answer to a call: both lamps flash twice
const SHARE_AFTER := 0.5; const SHARE_S := 4.0      # s until it follows Atlas's look, and until it has seen enough

var state := ASLEEP; var t := 0.0
var heed := Vector2(0, -0.5); var _heed_v := Vector2.ZERO      # yaw, pitch from the nose: where its attention is
var beat := 0.2; var _beat_a := 0.0; var _strong := 0.34      # the light on hatch and stern, 0..1
var breath := 0.0             # -1..1: the body goes up and down with it
var sway := 0.0              # the same without an end, for slow turns of the body
var ears := Vector2(DROOP, DROOP)      # left, right ring
var lamps := 0.08; var _lamp := 0.08; var beam := Vector2.ZERO
var turn := 0.0               # rad/s it wants to turn
var up := 0.0                 # 0 hangs asleep .. 1 stands
var pose := Vector3.ZERO; var heave := 0.0      # what is drawn on top: pitch, yaw, roll (rad), m
var door := 0.0               # the light in the ring she climbs in by
var what := "nothing"         # what it attends to: "her", "ahead", "rock", "atlas" (what Atlas looks at), "nothing"
var met := false; var nods := 0; var byes := 0; var _gone := 0.0; var _away := 99.0; var _far := 0.0
var _nod := 9.0; var _answer := 9.0; var _bye := 9.0; var _hurt := 9.0; var _hit := 0.0; var _balk := 9.0; var _tilt := 0.0; var _lean := 0.0; var _still := 0.0; var _share := 0.0; var _shown := Vector3.INF

static func _k(rate: float, dt: float) -> float: return 1.0 - exp(-rate * dt)
const ASK_S := 1.5; var ask := 0.0; var _ask := 0.0; var _guest := 0.0      # s from one call to the next: the landing light for Atlas, 0..1
static func _bump(x: float) -> float: return sin(PI * clampf(x, 0.0, 1.0))      # 0 .. 1 .. 0
func _to(s: int) -> void: state = s; t = 0.0
## she calls it from outside: awake at once, two flashes of its lamps for an answer; it bows when it is with her; where it finds no way it shakes its head
func answers() -> void: _answer = 0.0; if state == ASLEEP: _to(WAKING); _gone = 0.0
func arrives() -> void: _nod = 0.0; nods += 1; met = true; if state != CARRIES: _to(WAITS)
func refuses() -> void: _balk = 0.0
## does it make a gesture now, one that needs every moment to look smooth?
func lively() -> bool: return state == WAKING or _nod < NOD_S or _answer < ANSWER_S or _bye < BYE_S or _hurt < FLINCH_S or _balk < BALK_S * 1.5 or _perks > 0.12
var _perks := 0.0      # rad its rings still have to go
## the way to a point, from the nose: yaw, pitch
static func way(f: Transform3D, p: Vector3) -> Vector2: var d := f.affine_inverse() * p; return Vector2(atan2(-d.x, -d.z), atan2(d.y, Vector2(d.x, d.z).length()))

func step(dt: float, w: Dictionary) -> void:
	var f: Transform3D = w.frame; var to_her: Vector3 = w.her - f.origin; var d := to_her.length(); var inside: bool = w.aboard; var hers := way(f, w.her)
	var called := int(w.get("called", 0)) if not inside else 0; t += dt; _nod += dt; _answer += dt; _bye += dt; _hurt += dt; _balk += dt
	var leaving: float = (w.her_vel as Vector3).dot(to_her / maxf(d, 0.1)); _still = _still + dt if (w.her_vel as Vector3).length() < 0.4 else 0.0
	if w.hurt > 0.5: _hurt = 0.0; _hit = clampf(w.hurt / 4.0, 0.35, 1.0)
	if w.balk and _balk > 3.0: _balk = 0.0
	# --- where it is in the meeting
	if inside or w.boarding:
		if state != CARRIES: _to(CARRIES); met = true
	else:
		match state:
			CARRIES: _to(WAITS); _far = 0.0      # she has left it: it listens after her
			ASLEEP:
				_away += dt; if _away > 45.0: met = false
				if d < NOTICE: _to(WAKING); _gone = 0.0; _far = d
			WAKING: if t > 1.3: _to(WAITS if met or called > 0 else MEETS)
			MEETS: if d < NOD_AT and (absf(hers.x) < 0.7 or d < HOLD): _nod = 0.0; nods += 1; met = true; _to(WAITS)
		if state != ASLEEP:
			_gone = _gone + dt if d > FORGET and called == 0 else 0.0
			if _gone > LOST: _to(ASLEEP); _away = 0.0
	if state == WAITS:
		if d < BYE_AT - 2.0: _far = 0.0
		elif d > BYE_AT and _far == 0.0 and leaving > 0.3: _far = d; _bye = 0.0; byes += 1
	# --- what it attends to: her; aboard, the way she steers; rock that comes near; and what Atlas looks at, a moment after him and not for long
	var shown = w.get("atlas"); if shown == null: _share = 0.0; _shown = Vector3.INF
	else:
		if (shown as Vector3).distance_to(_shown) > 1.0 or _shown == Vector3.INF: _share = 0.0
		_shown = shown; _share += dt
	var goal := Vector2(heed.x, -0.55); what = "nothing"
	if state == CARRIES and inside:
		if (w.close as Vector2).x > 0.45: goal = Vector2(w.close.y, -0.25); what = "rock"
		else: goal = Vector2(clampf(w.aim.x * 1.2, -1.0, 1.0), clampf(w.aim.y * 1.2, -0.5, 0.35)); what = "ahead"
	elif state != ASLEEP: goal = hers; what = "her"
	if state in [WAITS, CARRIES] and what != "rock" and not w.boarding and _share > SHARE_AFTER and _share < SHARE_AFTER + SHARE_S: goal = way(f, shown); what = "atlas"
	goal.y = clampf(goal.y, LOOK_DOWN, LOOK_UP); var stiff := 4.0 if state == ASLEEP else 11.0
	var e := Vector2(wrapf(goal.x - heed.x, -PI, PI), goal.y - heed.y); _heed_v += (e * stiff * stiff * 0.42 - _heed_v * stiff * 1.05) * dt; _heed_v = _heed_v.limit_length(1.2 if state == ASLEEP else HEED_V)
	heed += _heed_v * dt; heed.x = wrapf(heed.x, -PI, PI); heed.y = clampf(heed.y, LOOK_DOWN, LOOK_UP)
	# --- its heart: slow asleep, calm awake, fast after a sprint and after a fright; the light stutters at a blow
	var run := maxf(w.run if inside else 0.0, 0.8 * (1.0 - smoothstep(0.0, 5.0, _hurt))); var every := lerpf(REST_BEAT if state == ASLEEP else CALM_BEAT, RUN_BEAT, clampf(run * 1.3, 0.0, 1.0))
	_beat_a = wrapf(_beat_a + TAU * dt / every, 0.0, TAU); sway = fmod(sway + TAU * dt / every, TAU * 100.0); breath = sin(_beat_a)
	_strong += ((0.34 if state == ASLEEP else 0.25 if _hurt < 0.5 else 1.0) - _strong) * _k(1.2 if state == ASLEEP else 6.0 if _hurt < 0.5 else 3.5, dt); beat = _strong * (0.30 + 0.70 * pow(0.5 + 0.5 * breath, 1.6))
	# --- a landing light: while Atlas is called and on his way the light on the lid beats twice and waits, brighter than its heart; when he sits it stays on, low
	_ask = fmod(_ask + dt, ASK_S) if int(w.get("guest", 0)) == 1 else 0.0; ask = maxf(_bump(_ask / 0.22), _bump((_ask - 0.30) / 0.22)) if int(w.get("guest", 0)) == 1 else 0.0
	_guest += (float(int(w.get("guest", 0)) > 0) - _guest) * _k(6.0, dt); beat = lerpf(beat, 0.12 + 1.25 * ask if int(w.get("guest", 0)) == 1 else 0.55, _guest)
	# --- the rings of the rotors, first of all: the one on her side goes up as it hears her, then the other; they listen with her side, sink once as she leaves, and lie back from rock and blows
	var ear := DROOP if state == ASLEEP else 0.06; var l := ear; var r := ear
	if state in [WAKING, MEETS]: l = PERK; r = PERK
	if state == WAKING and t < 0.45:
		if hers.x > 0.0: r = DROOP
		else: l = DROOP
	if state == WAITS and (_still > 1.0 or what == "atlas"): l = PERK * (0.9 if heed.x > 0.15 else 0.30); r = PERK * (0.9 if heed.x < -0.15 else 0.30)
	if called > 0 and state != WAKING: l = PERK; r = PERK      # all ears while it comes
	if _bye < BYE_S: l -= 0.42 * _bump(_bye / BYE_S); r -= 0.42 * _bump(_bye / BYE_S)
	if state == CARRIES and inside: l = 0.0; r = 0.0
	if what == "rock" or _hurt < 1.2 or _balk < 1.5: l = -0.30; r = -0.30
	_perks = (Vector2(l, r) - ears).length() if state != ASLEEP else 0.0; ears += (Vector2(l, r) - ears) * _k(1.6 if state == ASLEEP else 7.0, dt)
	# --- the lamps, a moment later: they brighten and swing to what it attends to; low asleep; one slow dip is its goodbye
	var lit := 0.08 if state == ASLEEP or (state == WAKING and t < 0.35) else 1.0 if inside or called > 0 or _answer < ANSWER_S else 0.45 if state == WAITS else 0.75
	_lamp = move_toward(_lamp, lit, dt / (2.5 if state == ASLEEP else 0.9)); var flash := maxf(_bump(_answer / 0.4), _bump((_answer - 0.55) / 0.4)) if _answer < ANSWER_S else 1.0
	lamps = _lamp * (1.0 - 0.9 * _bump(_bye / BYE_S)) * (1.0 if _hurt > 0.5 else 0.3 + 0.7 * float(fmod(_hurt * 9.0, 1.0) > 0.5))
	if _answer < ANSWER_S: _lamp = 1.0; lamps = flash
	beam += (Vector2(clampf(heed.x, -0.62, 0.62), clampf(heed.y, -0.45, 0.30)) * (0.0 if state == ASLEEP or absf(heed.x) > 1.9 else 1.0) - beam) * _k(4.0, dt)
	# --- the body, last: it rises as it wakes, comes round until it faces her, lifts or lowers its nose to her, bows, starts back from a blow
	up += (float(state != ASLEEP and (state != WAKING or t > 0.6)) - up) * _k(0.8 if state == ASLEEP else 2.4, dt)
	var wish := 0.0; if called < 2 and state in [MEETS, WAITS] and d > HOLD and absf(hers.x) > FACE and d < FORGET: wish = signf(hers.x) * TURN * smoothstep(0.0, 0.6, absf(hers.x) - FACE)
	turn += (wish - turn) * _k(1.6, dt)
	var lean := clampf(hers.y * LEAN, LEAN_DOWN, LEAN_UP) * (1.0 - smoothstep(0.5, 1.2, absf(hers.x))) if state in [MEETS, WAITS] and d > HOLD else 0.0; _lean += (lean - _lean) * _k(1.3, dt)
	_tilt += ((0.085 * signf(heed.x if absf(heed.x) > 0.05 else 1.0) if state == WAITS and what == "atlas" else 0.0) - _tilt) * _k(2.2, dt)      # it holds itself aslant for what Atlas has found
	var n := clampf(_nod / NOD_S, 0.0, 1.0); var bow := sin(TAU * n) * (1.0 - n) * 1.25 if n < 1.0 else 0.0      # down, and a little past level on the way back
	var h := exp(-3.2 * _hurt) * sin(9.0 * _hurt) * _hit if _hurt < FLINCH_S and not inside else 0.0; var b := sin(TAU * 1.9 * _balk) * exp(-2.4 * _balk) if _balk < BALK_S * 1.5 else 0.0
	pose = Vector3(BOWED * (1.0 - up) + _lean - 0.17 * maxf(bow, bow * 0.5) + 0.10 * h, 0.045 * b, _tilt); heave = -LOW * (1.0 - up) + 0.10 * h
	door += ((0.0 if state == ASLEEP or (inside and not w.boarding) else clampf(1.0 - (d - 5.0) / 6.0, 0.0, 1.0) * (0.65 + 0.35 * breath) if not w.boarding else 1.0) - door) * _k(3.0, dt)
