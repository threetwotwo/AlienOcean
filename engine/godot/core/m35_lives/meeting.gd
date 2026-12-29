## M35 Lives, the meeting 0.3.0 (ecosystem thread, 24 Dec 2026): a loose group of fish that hang over one place, and the one among them that comes to look at her. Nobody tells it to. It knows:
##   its eyes      it sees her from sees_m; then it stops, turns to her and looks before it does anything
##   its distance  reach() of core/m08_wary: how near she may come, by how fast she moves and how well it knows her; it hangs a little outside that, side-on, and comes round her in a bend
##   her calm      with calm company its distance shrinks; when she hangs still and it knows her it comes round to her face and stays a while
##   the others    a fright sends it back among them, and so does having seen enough
##   its neighbours  it stays out of keep_off (a clownfish family drives others from its anemone): while she is in there it waits outside, and comes to her face when she is out again
## Weight: the one she is meeting thinks at every step while she is within ALONE_M; the others, and it too when she is farther off, take turns (turns.gd); a fright is felt at once.
## Which one comes is the group's boldest and most curious (core/m36_individual), or the first of a record's "named". `feels` as in family.gd. Real and ours: sandboxes/grey_meeting/PASS.md. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
const FAR_M := 14.0                              # and from here on they are a finger long in her view and only hang there: a turn every .4 s, glided over
const ALONE_M := 9.0                             # she is farther than this: nobody has company
enum State {HANG, SEE, COME, BESIDE, GREET, LEAVE, HIDE}
const DOING := ["hanging with the others", "looking at you", "coming to look at you", "keeping you company", "looking you in the face", "on its way back", "fled to the others"]
const DEF := {"fid_m": 1.6, "calm_v": 1.5, "still_k": 0.3, "rush_k": 2.6, "trust_k": 0.35, "trust_s": 40.0, "notice_m": 7.0, "trust_loss": 0.45, "sees_m": 6.0, "far_m": 1.9, "near_m": 0.75, "face_m": 0.52, "stay_s": 13.0, "shy_s": 20.0, "again_s": 35.0, "leash_m": 9.0, "len": 0.24}

class One:
	extends RefCounted
	var i := 0; var len := 0.24; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 9.0; var body = Body.new(); var at := Vector3.ZERO; var ph := 0.0; var glide = Turns.new()
	var bold := 0.5; var lively := 0.5; var curious := 0.5

var p := {}; var fish: Array = []; var home := Vector3.ZERO; var who := 0; var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []; var met := 0
var look := Vector3.ZERO                         # set from outside: which way her face points (ZERO: not known, it takes the side it is on)
var floor_y := func(_x: float, _z: float) -> float: return -1e6
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true      # is the water between two points free of stone
var keep_off: Array = []                         # [[middle, m], ...]
var studied := -1                                # the one that is being looked at closely (Atlas scans it): it hangs still an arm and a half from her, its side to her, one eye on what looks at it, until that is over or it takes fright
var _stay := Vector3.INF; var _broad := Vector3.RIGHT
var heading := Vector3.RIGHT                     # the group's nose: into the current
var _side := 1.0; var _shy := 0.0; var _still := 0.0; var _stare := 0.0; var _ring := 2.0; var _az := 0.0; var _her := Vector3.INF; var _rng := RandomNumberGenerator.new(); var _was := Vector3.INF; var _way := Vector3.ZERO

func setup(home_: Vector3, n: int, heading_: Vector3, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); home = home_; heading = Vector3(heading_.x, 0, heading_.z).normalized(); _rng.seed = seed_; var g := Nature.group(seed_, n, p.get("named", {})); var best := -1.0
	for i in n:
		var f := One.new(); f.i = i; f.bold = g.bold[i]; f.lively = g.lively[i]; f.curious = g.curious[i]; f.len = float(p.len) * _rng.randf_range(0.9, 1.08); f.ph = _rng.randf() * TAU
		for tries in 60:                         # its own place, a body and a half from the next
			var a := _rng.randf() * TAU; var r := sqrt(_rng.randf()) * (0.35 + 0.11 * n); f.at = heading * cos(a) * r + heading.cross(Vector3.UP) * sin(a) * r * 0.8 + Vector3.UP * _rng.randf_range(-0.28, 0.28)
			if fish.all(func(o): return o.at.distance_to(f.at) > 1.75 * float(p.len)): break
		f.body.half = 0.10; f.body.turn = 2.4; f.body.trail_len = 0.1; f.body.place(home + f.at, heading); f.pos = f.body.pos; f.face = heading; f.glide.place(f.pos, heading); f.glide.last = -0.03 * i; fish.append(f)
		if f.bold + f.curious > best and p.get("named", {}).is_empty(): best = f.bold + f.curious; who = i
	fish[who].len = float(p.len) * 1.1

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
func _to(f: One, s: int) -> void: f.state = s; f.t = 0.0; _say(f.i, State.find_key(s).to_lower())
func _feel(f: One, why: String, k: float) -> void: feels.append([f.i, why, k, _her if why == "her" else Vector3.ZERO])
func _kept(q: Vector3, more := 0.0) -> bool: return keep_off.any(func(k): return q.distance_to(k[0]) < float(k[1]) + more)
func reach(v: float) -> float: return Wariness.reach(v, trust, p) * Nature.reach_k(fish[who].bold)

func study(i: int) -> void:
	if i == studied: return
	studied = i
	if i >= 0:
		var f: One = fish[i]; var o := f.pos - _her; var q := _her + o.normalized() * maxf(o.length(), STUDY_M)
		_broad = broadside(i); _stay = q if clear.call(f.pos, q) and not _kept(q) else f.pos
	elif fish[who].state in [State.COME, State.BESIDE, State.GREET]:
		_begin(fish[who]); _to(fish[who], State.BESIDE)
## its side to her, turned the shorter way
func broadside(i: int) -> Vector3:
	var o: Vector3 = fish[i].pos - _her; var s := Vector3(o.x, 0, o.z).normalized().cross(Vector3.UP); return s if s.dot(fish[i].face) >= 0.0 else -s
const STUDY_M := 0.9       # m from her eyes at least

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; feels.clear(); _her = her; var f: One = fish[who]; var d := f.pos.distance_to(her); var r := reach(her_v); _still = _still + dt if her_v < 0.25 else 0.0; _shy = maxf(_shy - dt, 0.0)
	_way = (her - _was) / dt if _was.is_finite() and her.distance_to(_was) < 1.0 else Vector3.ZERO; _was = her
	var near := d < float(p.sees_m) and f.state != State.HIDE; trust = Wariness.company(trust, d, her_v, 0.0, dt * (0.7 + 0.6 * f.curious), p) if near else maxf(trust - dt / 400.0, 0.0)
	for g in fish: g.t += dt; g.quiet += dt
	# a fright: hers, and it runs through the group
	if d < r and her_v > float(p.calm_v) and f.state != State.HIDE:
		trust = maxf(trust - float(p.trust_loss), 0.0); _shy = float(p.shy_s) * Nature.rest_k(f.bold); f.quiet = 0.0; _to(f, State.HIDE); _feel(f, "fright", 1.0)
	if her_v > float(p.calm_v):
		for g in fish: if g != f and g.quiet > 3.0 and g.pos.distance_to(her) < r * 0.9: g.quiet = 0.0; _feel(g, "fright", 0.8)
	match f.state if studied != who or f.state == State.HIDE else -1:
		State.HANG:
			if _shy == 0.0 and d < float(p.sees_m) and her_v < float(p.calm_v) * 1.6 and clear.call(f.pos, her): _to(f, State.SEE); _feel(f, "her", 0.6); _stare = lerpf(3.4, 1.6, f.bold)
		State.SEE:
			if d > float(p.sees_m) * 1.25: _to(f, State.HANG)
			elif f.t > _stare: _begin(f); _to(f, State.COME)
		State.COME, State.BESIDE:
			if f.state == State.COME and d < _ring + 0.25: _to(f, State.BESIDE); _feel(f, "her", 0.8)
			if f.pos.distance_to(home) > float(p.leash_m) or d > float(p.sees_m) * 1.5: _to(f, State.LEAVE)
			elif trust > 0.62 and _still > 1.2 and not _kept(her, 0.35) and f.state == State.BESIDE and f.t > 2.5: _to(f, State.GREET); _feel(f, "her", 1.0)
			elif f.state == State.BESIDE and fmod(f.t, 7.0) < dt and d < 2.0: _feel(f, "her", 0.6 + 0.4 * trust)
			elif f.state == State.BESIDE and f.t > 75.0: _to(f, State.LEAVE)      # it has seen enough
		State.GREET:
			if her_v > 0.45 or _kept(her): _begin(f); _to(f, State.BESIDE)                       # she moves: it gives her room again
			elif f.t > float(p.stay_s) * (0.8 + 0.4 * f.curious) + 3.0: met += 1; _say(who, "met"); _to(f, State.LEAVE); _shy = float(p.again_s) * Nature.rest_k(f.lively)
			elif fmod(f.t, 5.0) < dt: _feel(f, "her", 1.0)
		State.LEAVE:
			if f.pos.distance_to(home + f.at) < 0.3: _to(f, State.HANG)
		State.HIDE:
			if f.quiet > 2.5 and f.pos.distance_to(home + f.at) < 0.35 or f.quiet > 9.0 and her_v < float(p.calm_v): _to(f, State.HANG)      # (she may hang where its place is)
	var turn := 0.134 if d < 6.0 else (0.2 if d < FAR_M else 0.4)
	for g in fish:
		var now: bool = g.quiet < 4.0 or g == f and (g.state != State.HANG or d < ALONE_M); var owed: float = t - g.glide.last
		if now or owed > turn - 0.5 * dt: g.glide.last = t; _swim(g, owed, her, her_v); g.glide.to(g.body.pos, g.body.fwd(), g.body.vel, owed, dt if now else turn)
		if g.glide.on(dt): g.pos = g.glide.at; g.vel = g.body.vel; g.face = g.glide.face

## From where it is it crosses before her at its distance and hangs beside her on the far side: she sees all of it on the way.
func _begin(f: One) -> void:
	var o := f.pos - _her; _az = atan2(o.z, o.x); var way := look if look != Vector3.ZERO else -o; var to := wrapf(atan2(way.z, way.x) - _az, -PI, PI); _side = -signf(to) if absf(to) > 0.05 else (1.0 if f.ph > PI else -1.0); _ring = float(p.far_m)

func _swim(f: One, dt: float, her: Vector3, her_v: float) -> void:
	var goal: Vector3 = home + f.at + Vector3(0.10 * sin(0.31 * t + f.ph), 0.05 * sin(0.43 * t + 2.0 * f.ph), 0.10 * cos(0.27 * t + f.ph)); var face := heading.rotated(Vector3.UP, 0.25 * sin(0.17 * t + f.ph)); var v := 0.30 * Nature.pace_k(f.lively); var hurry := false
	if f.i != who and f.quiet < 4.0: goal += (home - her).normalized() * 0.8; v = 1.6 if f.quiet < 0.8 else 0.5; hurry = f.quiet < 0.8
	if f.i == who:
		var to := her - f.pos; var flat := Vector3(to.x, 0, to.z).normalized(); var side := flat.cross(Vector3.UP) * _side
		match f.state:
			State.SEE: goal = f.pos; face = to
			State.COME, State.BESIDE:
				# a ring round her that shrinks with trust; it hangs on it side-on, ahead of her shoulder, and shifts now and then
				_ring = move_toward(_ring, maxf(lerpf(float(p.far_m), float(p.near_m), smoothstep(0.05, 0.75, trust)), reach(her_v) * 1.3), 0.5 * dt)
				var ahead := look if look != Vector3.ZERO else -flat; var want := atan2(ahead.z, ahead.x) - _side * (0.75 + 0.22 * sin(0.21 * t + f.ph)); var o := f.pos - her; var now := atan2(o.z, o.x); var turn := wrapf(want - now, -PI, PI)
				_az = now + clampf(turn, -0.7, 0.7); var out := maxf(_ring, o.length() * (0.88 if absf(turn) > 0.35 else 0.6)) if f.state == State.COME else _ring; goal = her + Vector3(cos(_az), 0, sin(_az)) * out + Vector3.UP * (0.02 + 0.10 * sin(0.33 * t + f.ph)) + _way * 0.5
				if not clear.call(f.pos, goal): goal = her + o.normalized() * _ring
				face = flat * 0.35 + side * 0.94; v = (0.42 + 0.40 * smoothstep(3.0, 5.0, to.length())) * Nature.pace_k(f.lively) if f.state == State.COME else 0.30 + minf(_way.length(), 1.0) * 1.1
			State.GREET:
				var ahead := look if look != Vector3.ZERO else -flat; var q := her + ahead * float(p.face_m) + ahead.cross(Vector3.UP) * 0.10 * _side + Vector3.UP * (-0.03 + 0.02 * sin(0.9 * t)); goal = q if clear.call(f.pos, q) else f.pos
				face = to; v = 0.24
			State.LEAVE: v = 0.42 * Nature.pace_k(f.lively)
			State.HIDE:
				hurry = f.quiet < 0.7 or f.quiet < 4.0 and to.length() < 1.2 and her_v > float(p.calm_v); v = 4.2 if hurry else 1.9      # 17 of its lengths a second for a moment, as a startled fish of this size can
				if hurry and (goal - f.pos).normalized().dot(-to.normalized()) < 0.5: goal = f.pos - flat * 1.2 + side * 1.2
	if f.i == who and f.i != studied and f.state in [State.LEAVE, State.HIDE]:      # home is behind her: round her, not past her ear
		var on := Geometry3D.get_closest_point_to_segment(her, f.pos, goal); var off := on - her
		if off.length() < 0.8 and on.distance_to(f.pos) > 0.05:
			var n := (goal - f.pos).cross(Vector3.UP).normalized(); goal = her + n * (1.0 if off.dot(n) >= 0.0 else -1.0) * 1.1 + Vector3.UP * 0.1
	# room: she has it, and the others
	if f.i != who or f.state != State.GREET:
		var o := f.pos - her; var most := 0.55 if f.i == who else 0.9
		if o.length() < most: goal += o.normalized() * (most - o.length()) * 2.0; v = maxf(v, 0.6)
	for k in keep_off:
		var o: Vector3 = goal - k[0]; if o.length() < float(k[1]): goal = k[0] + (o.normalized() if o.length() > 0.05 else Vector3.UP) * float(k[1])
		var on := Geometry3D.get_closest_point_to_segment(k[0], f.pos, goal); o = on - k[0]      # and its way does not lead through
		if o.length() < float(k[1]) * 0.85 and on.distance_to(f.pos) > 0.05 and on.distance_to(goal) > 0.05: goal = k[0] + (o.normalized() if o.length() > 0.05 else Vector3.UP) * float(k[1]) * 1.15
	for g in fish:
		if g == f: continue
		var o: Vector3 = f.pos - g.pos; var room: float = 1.5 * float(p.len)
		if o.length() < room and o.length() > 1e-4: goal += o.normalized() * (room - o.length()) * (1.0 if f.i != who else 0.6)
	if f.i == studied and f.quiet > 4.0 and f.state != State.HIDE: goal = _stay + Vector3.UP * 0.012 * sin(0.9 * t); face = _broad; v = 0.24; hurry = false      # (after all that pushes it about)
	f.body.step(dt, goal, v, floor_y, [], face, 0.0, hurry)
