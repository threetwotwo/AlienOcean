## M35 Lives, the shade 0.1.1 (ecosystem thread, 26 Dec 2026): a few large-eyed fish that shun the light and hang under a roof by day (squirrelfish). Nobody orders them. Each knows:
##   the room      its front, from where it sees the water, and the back, where nobody finds it
##   the dark      where under the roof how much light comes in; its place is dark, and it would not go where it is brighter than `most`
##   the way out   it hangs with its nose to where the light comes from
##   the others    a body's length and more to the next; now and then one changes its place
##   her           calm and near, it turns its eye to her and backs off to a darker place on the far side; when she hangs still they come forward again and look; a rush sends them all to the back, and a fright runs from one to the next
## They never leave the roof for her, nor come out to greet her. By night they would hunt (core/m35_lives/shift.gd); here is only their day.
## Real and ours: sandboxes/grey_dwell/PASS.md. `feels` as in family.gd. Metres, engine-free, seeded, fixed step.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Turns := preload("res://core/m35_lives/turns.gd")
enum State {HANG, SHIFT, LOOK, BACK, FLEE, COME, POSE}      # (the last two: guests of a cleaner, clean.gd)
const DOING := ["hanging in the shade", "moving to another place in the shade", "looking at you", "backing into the dark", "fled into the dark", "on its way to the cleaner", "holding still for the cleaner"]
const DEF := {"fid_m": 1.2, "calm_v": 1.5, "still_k": 0.85, "rush_k": 2.6, "trust_k": 0.95, "trust_s": 30.0, "notice_m": 5.0, "trust_loss": 0.45, "sees_m": 6.0, "len": 0.30, "most": 0.20, "stay_s": [25.0, 80.0], "cruise": 0.22, "apart": 1.25}

const LOOKS := 48

class One:
	extends RefCounted
	var i := 0; var len := 0.3; var state := 0; var t := 0.0; var pos := Vector3.ZERO; var vel := Vector3.ZERO; var face := Vector3.RIGHT; var quiet := 99.0; var body = Body.new(); var glide = Turns.new()
	var spot := 0; var stay := 30.0; var ph := 0.0; var push := 0.0; var off := 0.0; var sees := false; var far := 1e6; var last := 0.0
	var bold := 0.5; var lively := 0.5; var curious := 0.5

var p := {}; var fish: Array = []; var spots: Array = []         # spots: [{p, open, out, front: where they hang while nothing worries them}]
var trust := 0.0; var t := 0.0; var events: Array = []; var feels: Array = []
var clear := func(_a: Vector3, _b: Vector3) -> bool: return true      # does it see from here to there
var way := func(_a: Vector3, _b: Vector3) -> bool: return true        # does its body fit through from here to there
var night := 0.0; var floor_y := func(_x: float, _z: float) -> float: return -1e6
var _rng := RandomNumberGenerator.new(); var _n := 0; var _her := Vector3(0, 1e6, 0); var _her_v := 0.0; var _still := 0.0; var _reach := 0.0

func setup(places: Array, n: int, seed_: int, params := {}) -> void:
	p = Wariness.DEFAULTS.duplicate(); p.merge(DEF, true); p.merge(params, true); _rng.seed = seed_; spots = places; var g := Nature.group(seed_, n, p.get("named", {}))
	for i in n:
		var f := One.new(); f.i = i; f.bold = g.bold[i]; f.lively = g.lively[i]; f.curious = g.curious[i]; f.len = float(p.len) * _rng.randf_range(0.88, 1.08); f.ph = _rng.randf() * TAU; f.off = _rng.randf_range(-0.5, 0.5)
		f.spot = -1; fish.append(f); f.spot = _best(f, false); f.stay = _stay(f) * _rng.randf()
		f.body.half = 0.12; f.body.gap = 0.0; f.body.turn = 2.2; f.body.arrive = 2.0; f.body.trail_len = 0.1; f.body.place(spots[f.spot].p, _nose(f)); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face)

func _say(i: int, what: String) -> void: events.append([snappedf(t, 0.01), i, what])
func _to(f: One, s: int) -> void: f.state = s; f.t = 0.0; _say(f.i, State.find_key(s).to_lower())
func _stay(f: One) -> float: return _rng.randf_range(p.stay_s[0], p.stay_s[1]) * Nature.rest_k(f.lively)
func _nose(f: One) -> Vector3: return (spots[f.spot].out as Vector3).rotated(Vector3.UP, f.off)
func reach_of(f: One) -> float: return _reach * Nature.mine(trust, float(p.trust_k), f.bold, f.curious)

## The place it would rather have: dark, a body and more from the others, and if she is about, not toward her. hide: as far from her as the roof goes.
func _best(f: One, hide: bool) -> int:
	var about := _her.distance_to(f.pos) < float(p.sees_m) and f.spot >= 0; var own := float(p.apart) * float(p.len) * (0.75 if hide else 1.0); var good := []
	for i in (LOOKS if f.spot >= 0 else spots.size()):      # it looks at some of them, not at all
		var k := _rng.randi() % spots.size() if f.spot >= 0 else i; var s: Dictionary = spots[k]; if s.open > float(p.most) or not hide and not s.get("front", true): continue
		var near := INF
		for g: One in fish: if g != f and g.spot >= 0: near = minf(near, (spots[g.spot].p as Vector3).distance_to(s.p))
		if near < own or about and hide and Geometry3D.get_closest_point_to_segment(_her, f.pos, s.p).distance_to(_her) < f.far - 0.1: continue      # (nor past her to get there)
		var v := -2.0 * float(s.open) - 0.25 * maxf(1.6 * float(p.len) - near, 0.0) + 0.45 * _rng.randf()
		if f.spot >= 0: v -= 0.12 * f.pos.distance_to(s.p)
		if about: v += (1.0 if hide else 0.35) * minf(_her.distance_to(s.p), 5.0)
		good.append([v, k])
	good.sort_custom(func(u, w): return u[0] > w[0])
	for q in good.slice(0, 4): if f.spot < 0 or way.call(f.pos, spots[q[1]].p): return q[1]
	return maxi(f.spot, 0)

func step(dt: float, her: Vector3, her_v: float) -> void:
	t += dt; _n += 1; feels.clear(); _her = her; _her_v = her_v; _reach = Wariness.reach(her_v, trust, p); _still = _still + dt if her_v < 0.3 else 0.0; var nearest := INF; var scared := 0
	for f: One in fish:
		f.t += dt; f.quiet += dt; f.far = f.pos.distance_to(her); if (_n + f.i * 3) % 15 == 0: f.sees = f.far < float(p.sees_m) and clear.call(f.pos, her)
		if f.sees or f.far < 0.8: nearest = minf(nearest, f.far)
	var n := 1 if nearest < 5.0 else 5             # nobody near: they think a few times a second
	for f: One in fish:
		if f.push > 0.0: f.push -= dt; if f.push <= 0.0 and f.state != State.FLEE: _flee(f, 0.7)
		if (_n + f.i) % n != 0: f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face; continue
		var owed := t - f.last; f.last = t; scared += int(_mind(f, owed)); _swim(f, owed, n * dt); f.glide.on(dt); f.pos = f.glide.at; f.face = f.glide.face
	trust = Wariness.company(trust, nearest, her_v, 0.0, dt, p) if nearest < float(p.notice_m) else maxf(trust - dt / 400.0, 0.0)
	if scared > 0: trust = maxf(trust - float(p.trust_loss) * minf(1.0, 0.5 * scared), 0.0)

func _flee(f: One, k: float) -> void:
	f.quiet = 0.0; f.spot = _best(f, true); _to(f, State.FLEE); feels.append([f.i, "fright", k, _her])
	for g: One in fish: if g != f and g.state != State.FLEE and g.push <= 0.0 and g.pos.distance_to(f.pos) < 2.0: g.push = _rng.randf_range(0.06, 0.25)

func _mind(f: One, dt: float) -> bool:
	var knows := f.sees or f.far < 0.8; var r := reach_of(f) if knows else 0.0
	if knows and f.far < r and _her_v > float(p.calm_v) and f.state != State.FLEE: _flee(f, 1.0); return true
	match f.state:
		State.FLEE:
			if f.quiet > 7.0 + 8.0 * (1.0 - f.bold) and (not knows or _her_v < float(p.calm_v)): f.stay = 2.0 + 4.0 * f.lively; _to(f, State.HANG)
		State.HANG:
			f.stay -= dt
			if knows and f.far < float(p.notice_m) * (0.75 + 0.5 * f.curious): _to(f, State.LOOK); feels.append([f.i, "her", 0.6 + 0.3 * f.curious, _her])
			elif f.stay <= 0.0: f.stay = _stay(f); var k := _best(f, false); if k != f.spot: f.spot = k; f.off = _rng.randf_range(-0.5, 0.5); _to(f, State.SHIFT)
		State.SHIFT:
			if f.pos.distance_to(spots[f.spot].p) < 0.08 or f.t > 8.0: _to(f, State.HANG)
		State.LOOK:
			if f.far < r and f.t > 0.6:            # she is too near: into the dark, its eye on her
				var k := _best(f, true); if k != f.spot: f.spot = k; _to(f, State.BACK); return false
			if not knows and f.t > 2.0 or f.far > float(p.notice_m) * 1.4: _to(f, State.HANG)
			elif fmod(f.t, 6.0) < dt: feels.append([f.i, "her", 0.4 + 0.4 * trust, _her])
		State.BACK:
			if f.pos.distance_to(spots[f.spot].p) < 0.10 or f.t > 6.0: f.stay = 8.0 + 10.0 * (1.0 - f.bold); _to(f, State.LOOK)
	return false

func _swim(f: One, dt: float, until: float) -> void:
	var s: Dictionary = spots[f.spot]; var v := float(p.cruise) * Nature.pace_k(f.lively); var face := _nose(f); var wob := Vector3(sin(0.55 * t + f.ph), 0.6 * sin(0.8 * t + 2.0 * f.ph), cos(0.5 * t + f.ph)) * 0.025
	var hurry := f.state == State.FLEE and (f.quiet < 0.8 or f.vel.length() > 0.4)      # it brakes as hard as it started: let go at full speed after .8 s it glided 19 cm past its place, into the coral (27 Dec)
	if hurry: v = 1.5
	elif f.state == State.BACK: v *= 1.4
	if f.state in [State.LOOK, State.BACK] and f.far > 0.3:      # not nose on: half turned, one large eye on her
		var o := _her - f.pos; o.y = 0.0; var side := 1.0 if o.cross(face).y > 0.0 else -1.0; face = o.normalized().rotated(Vector3.UP, side * 0.7)
	f.body.step(dt, s.p + wob, v, floor_y, [], face, 0.0, hurry); f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, until)
