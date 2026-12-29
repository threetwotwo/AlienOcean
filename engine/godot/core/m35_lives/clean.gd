## M35 Lives, the cleaner 0.1.0 (ecosystem thread, 28 Dec 2026; Gary's find, two morays and a shrimp): the fish of a shade (shade.gd) and one cleaner shrimp on its ledge. Nobody orders them. Each knows:
##   the itch      it grows in every fish, faster in the lively; the one that has borne it longest comes when the shrimp calls and nobody is there
##   the guest     comes round into open water, slides up beside the ledge, hangs still, mouth and gill covers open; when it has had enough it closes them, waits until the shrimp is off, and goes home
##   the shrimp    calls from its ledge, wider when a guest comes; looks it over; hops across; walks from place to place round the eye, picks at each as long as it finds something; hops home
##   her           calm: they go on; nearer than `ends_m` it ends in good order; a rush: the fish is gone, the shrimp has let go in the same breath, is back on its ledge, and stays low for a while
## Real: a guest stops and holds still, the shrimp rocks and lashes its feelers (PMC6769148). ESTIMATES: how long a stay, how many places. Numbers and checks: sandboxes/grey_cleaner/PASS.md. Metres, engine-free, seeded, fixed step.
## The shrimp's places on a fish are (x: lengths ahead of its middle, a: radians round from the ridge of its back), + = the side it turns to the ledge (fish/fish_skin.gd); where that is in the world the plug knows (blockout/blockout_cleaner.gd).
extends "res://core/m35_lives/shade.gd"

enum Shrimp {CALL, GO, HOP, WALK, PICK, HOME, LET_GO, HIDE}
const SHRIMP_DOING := ["calling its guests", "looking its guest over", "hopping over to its guest", "walking over its guest", "picking its guest clean", "hopping home", "letting go", "keeping low on its ledge"]
const CLEAN := {"itch_s": 520.0, "calls_s": [20.0, 60.0], "ends_m": 0.85, "walk": 0.030, "pick_s": [1.6, 6.0], "places": [3, 7], "hop_v": 0.10, "low_s": [6.0, 14.0]}
## Its way round the eye of a fish and back: over the lip, snout, brow, nape, gill cover, cheek: x, degrees round, and what it picks at from there (the open mouth, the eye's rim, the cover's edge). None on the jaws, they move; none that lays the shrimp across the eye, which would hide the fish's face.
const ROUND := [[0.420, 48.0, 0.480, 86.0], [0.360, 20.0, 0.450, 50.0], [0.265, 32.0, 0.345, 66.0], [0.205, 46.0, 0.17, 80.0], [0.165, 84.0, 0.23, 100.0], [0.255, 116.0, 0.325, 96.0]]

var hold := Vector3.ZERO; var look := Vector3.RIGHT; var before := Vector3.ZERO; var side := 1.0      # where a guest's middle hangs, which way it looks, where it comes from; side: which of its flanks (its own right = +1) is toward the ledge
var guest := -1; var over := false; var itch := PackedFloat32Array(); var next := 8.0; var stays: Array = []; var still := 0.0; var p2 := {}
# the shrimp
var s := 0; var st := 0.0; var q := Vector2.ZERO; var goal := Vector2.ZERO; var head := 0.0; var left := 0; var way_on := 1; var at_ := 0; var pick := 2.0; var want := 0.0; var shift := 1.0; var tended := false; var back := false; var hop := 0.0; var hop_s := 0.6; var called := 0.0; var longer := 1.0; var _shy := 5.0; var _r2 := RandomNumberGenerator.new()

func open_house(hold_: Vector3, look_: Vector3, before_: Vector3, side_: float) -> void:
	hold = hold_; look = look_.normalized(); before = before_; side = signf(side_); p2 = CLEAN.duplicate(); p2.merge(p, true); _r2.seed = 991 + int(_rng.seed)
	spots = spots.filter(func(k): return (k.p as Vector3).distance_to(hold) > 1.3 * float(p.len))
	for f: One in fish: f.spot = -1
	for f: One in fish: f.spot = _best(f, false); f.body.place(spots[f.spot].p, _nose(f)); f.pos = f.body.pos; f.face = f.body.fwd(); f.glide.place(f.pos, f.face); itch.append(_r2.randf())

func on_guest() -> bool: return s in [Shrimp.WALK, Shrimp.PICK]
func _turn(k: int) -> void: s = k; st = 0.0; events.append([snappedf(t, 0.01), "shrimp", Shrimp.find_key(k).to_lower()])

func step(dt: float, her: Vector3, her_v: float) -> void:
	super.step(dt, her, her_v); _shrimp(dt)
	for i in itch.size(): itch[i] += dt / float(p2.itch_s) * lerpf(0.7, 1.4, fish[i].lively) if i != guest else 0.0

func _call() -> void:
	var best := -1; var most := 0.0
	for f: One in fish:
		if f.state in [State.FLEE, State.BACK] or f.quiet < 25.0: continue
		var v: float = itch[f.i] + 0.08 * _r2.randf() - 0.04 * f.pos.distance_to(before)
		if v > most and way.call(f.pos, before): most = v; best = f.i
	if best < 0: next = 4.0; return
	guest = best; over = false; still = 0.0; _to(fish[best], State.COME)

func _flee(f: One, k: float) -> void:
	if f.i == guest: _gone(true)
	super._flee(f, k)
func _gone(scared: bool) -> void:      # the guest is no guest any more
	itch[guest] = 0.0 if not scared else 0.5; guest = -1; over = false; next = _r2.randf_range(p2.calls_s[0], p2.calls_s[1]) + (20.0 if scared else 0.0)
	if s in [Shrimp.HOP, Shrimp.WALK, Shrimp.PICK]: hop = 0.0; hop_s = 0.34; _turn(Shrimp.LET_GO)
	elif s == Shrimp.GO: _turn(Shrimp.HIDE if scared else Shrimp.CALL)

func _mind(f: One, dt: float) -> bool:
	if f.i != guest: return super._mind(f, dt)
	var knows := f.sees or f.far < 0.8
	if knows and f.far < reach_of(f) and _her_v > float(p.calm_v): _flee(f, 1.0); return true
	if knows and f.far < float(p2.ends_m): over = true
	if f.state == State.COME:
		if f.t > 25.0 or over: _gone(false); f.spot = _best(f, false); _to(f, State.SHIFT)
		elif f.pos.distance_to(hold) < 0.045 and f.vel.length() < 0.05: _to(f, State.POSE); feels.append([f.i, "clean", 1.0, Vector3.ZERO])
	elif f.state == State.POSE:
		still += dt; if tended: tended = false; feels.append([f.i, "tended", 1.0, Vector3.ZERO])
		if fmod(f.t, 2.2) < dt and not (over and not _busy()): feels.append([f.i, "clean", 1.0, Vector3.ZERO])
		if over and not _busy() and f.t > 1.0: stays.append([f.i, snappedf(f.t, 0.1)]); f.spot = _best(f, false); f.stay = _stay(f); f.off = _rng.randf_range(-0.5, 0.5); _gone(false); _to(f, State.SHIFT)
	else: _gone(false)
	return false
func _busy() -> bool: return s in [Shrimp.HOP, Shrimp.WALK, Shrimp.PICK, Shrimp.HOME]

func _swim(f: One, dt: float, until: float) -> void:
	if f.i != guest: super._swim(f, dt, until); return
	var v := float(p.cruise) * Nature.pace_k(f.lively); var near := f.state == State.POSE or f.pos.distance_to(before) < 0.12 or f.body.has_meta("in"); if near: f.body.set_meta("in", true)
	var wob := Vector3(sin(0.55 * t + f.ph), 0.7 * sin(0.7 * t + 2.0 * f.ph), cos(0.45 * t + f.ph)) * 0.004
	f.body.step(dt, (hold if near else before) + wob, v * (0.6 if near else 1.0), floor_y, [], look, 0.10 if near else 0.0, false)
	f.vel = f.body.vel; f.glide.to(f.body.pos, f.body.fwd(), f.vel, dt, until)
func _to(f: One, k: int) -> void:
	if f.body.has_meta("in") and k != State.POSE: f.body.remove_meta("in")
	super._to(f, k)

func _aim() -> void: var o := Vector2(ROUND[at_][2], side * deg_to_rad(ROUND[at_][3])) - q; want = atan2(o.y * 0.085, o.x) + _r2.randf_range(-0.35, 0.35)
func _place(k: int) -> Vector2: return Vector2(ROUND[k][0] + _r2.randf_range(-0.012, 0.012), side * deg_to_rad(ROUND[k][1] + _r2.randf_range(-7.0, 7.0)))
func _shrimp(dt: float) -> void:
	st += dt; called = move_toward(called, 1.0 if guest >= 0 and s in [Shrimp.CALL, Shrimp.GO] else 0.0, dt * 0.8)
	match s:
		Shrimp.CALL:
			if guest < 0:
				next -= dt
				if next <= 0.0 and _her.distance_to(hold) > 1.0: _call()
			elif fish[guest].state == State.POSE: pick = _r2.randf_range(0.8, 2.4); _turn(Shrimp.GO)
		Shrimp.GO:
			if guest < 0: _turn(Shrimp.CALL)
			elif over: _turn(Shrimp.CALL)
			elif st > pick:
				at_ = [0, 1, 1, 2][_r2.randi() % 4]; way_on = 1 if _r2.randf() < 0.5 else -1; left = _r2.randi_range(p2.places[0], p2.places[1]); q = _place(at_); hop = 0.0; hop_s = 0.0; _aim(); head = want; _turn(Shrimp.HOP)
		Shrimp.HOP:
			hop += dt / maxf(hop_s, 0.3)
			if hop >= 1.0: pick = _r2.randf_range(p2.pick_s[0], p2.pick_s[1]) * 1.4; goal = q; tended = true; _turn(Shrimp.PICK)
		Shrimp.PICK:      # it turns to what it picks at, and shifts its feet now and then
			head += clampf(wrapf(want - head, -PI, PI), -1.3 * dt, 1.3 * dt); q = q.move_toward(goal, 0.05 * dt); shift -= dt
			if shift <= 0.0: shift = _r2.randf_range(0.7, 2.2); goal = q + Vector2(_r2.randf_range(-0.012, 0.012), _r2.randf_range(-0.10, 0.10)); goal = Vector2(clampf(goal.x, ROUND[at_][0] - 0.02, ROUND[at_][0] + 0.02), side * clampf(side * goal.y, deg_to_rad(ROUND[at_][1] - 11.0), deg_to_rad(ROUND[at_][1] + 11.0))); _aim()
			if st > pick or over and st > 0.4:
				left -= 1
				if left <= 0 or over: hop = 0.0; hop_s = 0.0; over = true; _turn(Shrimp.HOME)
				else:
					if _r2.randf() < 0.22: way_on = -way_on
					if at_ + way_on < 0 or at_ + way_on >= ROUND.size(): way_on = -way_on      # (back the way it came, or it would walk over the eye)
					at_ += way_on; goal = _place(at_); _turn(Shrimp.WALK)
		Shrimp.WALK:
			var d := (goal - q) * Vector2(1.0, 0.085) * float(p.len); var run := d.length(); var go := float(p2.walk) * smoothstep(0.0, 0.25, st) * clampf(run / 0.008, 0.25, 1.0) * (0.75 + 0.35 * sin(3.1 * t + q.x * 40.0)); var ang := atan2(d.y, d.x)
			if st <= dt * 1.5: back = absf(wrapf(ang - head, -PI, PI)) > 1.75      # (a place behind it: it walks there backwards, as shrimps do; turned about, its tail would sweep over the eye)
			if back: ang += PI
			head += clampf(wrapf(ang - head, -PI, PI), -2.4 * dt, 2.4 * dt); q += (goal - q) * minf(go * dt * maxf(cos(wrapf(ang - head, -PI, PI)), 0.15) / maxf(run * longer, 1e-5), 1.0)      # (longer: how much more skin lies under its way than q tells, where the head bulges; whoever knows the skin says so, or it would hurry there)
			if run < 0.002 or st > 9.0: pick = _r2.randf_range(p2.pick_s[0], p2.pick_s[1]) * (1.7 if at_ == 0 or _r2.randf() < 0.2 else 1.0); goal = q; shift = 1.0; tended = _r2.randf() < 0.6; _aim(); _turn(Shrimp.PICK)
			elif over: goal = q; want = head; _turn(Shrimp.PICK)
		Shrimp.HOME:
			hop += dt / maxf(hop_s, 0.3); if hop >= 1.0: _turn(Shrimp.CALL)
		Shrimp.LET_GO:
			hop += dt / hop_s; if hop >= 1.0: _shy = _r2.randf_range(p2.low_s[0], p2.low_s[1]); _turn(Shrimp.HIDE)
		Shrimp.HIDE:
			if st > _shy and (_her_v < 1.0 or _her.distance_to(hold) > 4.0): _turn(Shrimp.CALL)
