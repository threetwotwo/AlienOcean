## Shell ways 0.1.0 (crab and shrimp movement thread, 28 Dec 2026; Gary: "Crustaceans need their own motion ... Match fish motion/personality", "Eye stalks. Emote. Cleaning. Swimming.", "Feeding"): how a crab or a shrimp uses its limbs.
## A record a kind (fish/shell_ways.json) says what it does second by second (fish/shell_mind.gd) and how it carries itself; here is every thing such an animal can do, each once, for all kinds and bodies: wash an eye, comb a feeler, pick
## a grain and bring it to the mouth, beat its swimming limbs, rock, wave, punch. A doing swells and fades, several run at once. Hands go to places (fish/shell_limb.gd), so a new body needs no new movement.
## Feet stay ShellAnimal's. Pass numbers, sources, estimates: fish/SHELL_WAYS.md. Off: AO_SHELL_WAYS=0, or no record asked for (body.move_as()).
class_name ShellWays
extends RefCounted

const PATH := "res://fish/shell_ways.json"
static var on := OS.get_environment("AO_SHELL_WAYS") != "0"
static var in_levels := on      # the levels' own crabs and shrimps move by it (Gary's card, 28 Dec 10:57Z: "Yes, put it in"); AO_SHELL_WAYS=0 = as before
static var _file := {}
static func file() -> Dictionary:
	if _file.is_empty():
		_file = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for k in _file.kinds:      # ("like": another kind's record, but for what this one says itself: a mother is her kind, with eggs to look after. Word by word, and word by word within `body`)
			var q: Dictionary = _file.kinds[k]; if not q.has("like"): continue
			var of: Dictionary = _file.kinds[q.like].duplicate(true); of.body.merge(q.get("body", {}), true); q.erase("body"); of.merge(q, true); _file.kinds[k] = of
	return _file

const LAG := 0.17                     # of a beat: how much each swimming limb is behind the one behind IT (measured, four small shrimps: SHELL_WAYS.md)

var b: ShellAnimal; var rec := {}; var body := {}; var roles := {}; var u := 0.025; var o := Vector3.ZERO      # o: where the front part's bone rests
var limb := {}                        # "arm_l", "hand_r", "jaw_l" ... -> ShellLimb
var todo := {}                        # what it is to do now, and how much (0..1); the mind sets it
var k_of := {}                        # ... and how much it does it by now
var since := {}                       # s: how long each has been going on
var t := 0.0; var shift := Vector3.ZERO; var tilt := Vector3.ZERO; var curl := 0.0; var fan := 0.0; var row := 0.0; var churn := 0.0; var lash := 0.0; var stalk := [Vector3.ZERO, Vector3.ZERO]; var feel_ := [Vector3.ZERO, Vector3.ZERO]; var net_on := 0.0; var pinch := {}; var net_beat := 0.0
var keep_apart := true; var _kneel := 0.0; var _stood := Vector3.ZERO
var room := 0.5                       # how far its belly is off the ground as it stands
var fold := 0.0                       # eye stalks laid down into their sockets
var gaze := Vector3(0, 0, -1); var look_at := Vector3.INF; var _hold := [0.0, 0.0]; var _own := [Vector2.ZERO, Vector2.ZERO]; var _next_look := 0.0; var _wander := Vector3.FORWARD
var food_at := Callable()             # (hand 0/1, n) -> a place in the world to pick at; unset: the ground before it
var works_on := Vector3.INF           # a place it eats at (harlequin: the star)
var curl_now := 0.0                   # set by a tail flip, past every easing
var flap_now := 0.0; var flap := 0.0; var _flap := 0.0      # a tail folded under a crab: how far it is let down (0 shut, 1 out behind it); flap_now is set by a tail clap, past every easing
var _pick := {}; var _pts := {}; var _rng := RandomNumberGenerator.new(); var _tw := {"n": 0, "at": 0.0, "side": 0}; var _row_ph := 0.0; var _flick := [0.0, 0.0]; var _flick_at := [0.4, 0.9]; var _polyp := [Vector3.ZERO, Vector3.ZERO]; var _thorax := Basis.IDENTITY; var _w := {}
signal bit(at: Vector3)               # it has picked something up there

## What it stands on has moved (ShellAnimal.carry): the places its hands are at go along
func carried(by: Transform3D) -> void:
	_ride = 0.3
	for w in _pick: if _pick[w].at != Vector3.INF: _pick[w].at = by * (_pick[w].at as Vector3)
	if works_on != Vector3.INF: works_on = by * works_on

func _init(b_: ShellAnimal, kind: String, of_body: String, seed_ := 1) -> void:
	b = b_; rec = file().kinds.get(kind, {}); body = rec.get("body", {}); roles = file().bodies.get(of_body, {}); u = b.unit; o = b.rest.thorax; _rng.seed = seed_ * 7919 + 13; t = _rng.randf() * 50.0; _pts = b._skin_of(); room = 9.0
	for w in ["thorax", "a1", "a2", "a3", "eggsb", "eggsc", "eggsd"]:
		for q: Vector3 in _pts.get(w, PackedVector3Array()): room = minf(room, (b.rest[w].y + q.y) / u)
	room = clampf(room, 0.05, 3.0)
	for i in 6: if b.id.has("eggs" + "abcdef"[i]): _eggs.append("eggs" + "abcdef"[i])
	for role in ["arm", "hand", "jaw", "rear"]:
		if not roles.has(role): continue
		for s in ["_l", "_r"]:
			var bones: Array = roles[role].map(func(q): return q + s); if bones.any(func(q): return not b.id.has(q)): continue
			var last: String = bones[-1]; var tip_bone: String = roles.get("tip", {}).get(role, "") + s if roles.get("tip", {}).has(role) else last
			var L := ShellLimb.new(b.skel, bones, bones.map(func(q): return b.rest[q] - o), _tip(tip_bone, b.rest[last]) - o); L.omega = float(body.get("brisk", {}).get(role, 22.0)); limb[role + s] = L
			for l in b.legs: if l.bones[0] == bones[0]: L.leg = l
	for c in ["whipa", "whipb", "whipc", "whipd", "swim"]:
		_w[c] = []; for h in range(1, 7): if b.id.has("%s%d_l" % [c, h]): _w[c].append("%s%d" % [c, h])

## the far end of a bone's own skin
func _tip(bone: String, from: Vector3) -> Vector3:
	var at: Vector3 = b.rest[bone]; var best := at; var far := -1.0
	for q: Vector3 in _pts.get(bone, PackedVector3Array()): var d := (at + q).distance_to(from); if d > far: far = d; best = at + q
	return best

func at(name_: String) -> Vector3: return b.rest[name_] - o
func mouth(m := 0.0) -> Vector3: return Vector3(-0.05 * u * m, 0, 0) + 0.5 * (at("palp1_l") + at("palp1_r")) + Vector3(0, float(roles.get("mouth", [0, -0.12, -0.06])[1]), float(roles.get("mouth", [0, -0.12, -0.06])[2])) * u
func has(role: String) -> bool: return limb.has(role + "_l")
func k(what: String) -> float: return k_of.get(what, 0.0)
func drift(q: float, f := 0.3) -> float: return 0.6 * sin(t * f * TAU + q * 12.9) + 0.4 * sin(t * f * 1.73 * TAU + q * 78.2)
func _here() -> Transform3D: return b.global_transform * Transform3D(_thorax, b.rest.thorax + _stood * u)      # the front part, in the world, as it was last drawn (while a tick adds up its doings, shift is not finished)
func to_body(w: Vector3) -> Vector3: return _here().affine_inverse() * w

func act(dt: float) -> void:
	t += dt; for w in todo: if not k_of.has(w): k_of[w] = 0.0; since[w] = 0.0
	for w in k_of.keys():
		var want: float = todo.get(w, 0.0); k_of[w] = move_toward(k_of[w], want, dt / (0.10 if w in ["cower", "punch"] else 0.35)); since[w] += dt
		if k_of[w] <= 0.0 and want <= 0.0: k_of.erase(w); since.erase(w); _pick.erase(w)
	shift = Vector3.ZERO; tilt = Vector3.ZERO; curl = 0.0; fan = 0.0; row = 0.0; churn = 0.0; lash = 0.0; brood = 0.0; flap = 0.0; wag = 0.0; stalk = [Vector3.ZERO, Vector3.ZERO]; feel_ = [Vector3.ZERO, Vector3.ZERO]; fold = 0.0; net_on = 0.0; pinch = {}
	for L in limb.values(): L.there = false
	_carriage(dt)
	_owe += dt; _beat += 1; var every := (1 if b._walk > 0.1 or curl_now > 0.0 else 2) if b.seen_from < 1.2 else (2 if b.seen_from < 1.8 else 4)      # (from 2 m its limbs may cut 2 mm into each other within one dot of the picture)
	if b.turns > 1: every = maxi(every, 4)
	if keep_apart and _beat % every == 0: _apart(_owe); _owe = 0.0
	for w in k_of: call("_do_" + w, k_of[w], since[w], dt)
	_put(dt)

# ---------------------------------------------------------------- how it carries itself, always
func _carriage(_dt: float) -> void:
	var q: Array = body.get("stand", [0, 0]); shift.y += float(q[0]) - float(body.get("run", 0.0)) * b._walk - float(body.get("sit", 0.0)) * room * (1.0 - row); tilt.x += float(q[1]); var life := 1.0 - 0.7 * k("cower")
	var g_: float = body.get("life", 1.0); shift += Vector3(0.055 * drift(1, 0.16), 0.030 * drift(2, 0.24), 0.035 * drift(3, 0.13)) * life * g_; tilt += Vector3(0.035 * drift(4, 0.15), 0.055 * drift(5, 0.11), 0.040 * drift(6, 0.16)) * life * g_
	shift.y += 0.016 * sin(t * TAU * 0.9 + 0.8 * drift(9, 0.1)); shift.z += 0.010 * cos(t * TAU * 0.9); curl += 0.05 * sin(t * TAU * 0.9 - 1.2)      # (never completely still, Gary 28 Dec: the water always pulls at it a little, also when it hides)
	# each step is felt: the body dips and rolls a little toward the feet that are in the air
	var air := Vector2.ZERO; for l in b.legs: if l.k < 1.0: air += Vector2(signf(l.home.x), signf(l.home.z)) * sin(PI * l.k)
	var g: float = body.get("tread", 0.012); shift.y -= g * air.length(); tilt.z += -0.6 * g * air.x; tilt.x += 0.5 * g * air.y
	churn = maxf(churn, 0.12 + 0.12 * maxf(drift(7, 0.2), 0.0))
	for j in 2:
		var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j
		for role: String in ["arm", "hand", "jaw", "rear"]:
			var w: String = role + s; if not limb.has(w) or limb[w].leg != null: continue
			if _beat % 4 == 0 or not _sway.has(w): var q_ := role.length(); _sway[w] = Vector3(0.03 * drift(20 + 3 * j + q_, 0.16), 0.035 * drift(21 + 5 * j + q_, 0.13), 0.03 * drift(23 + 7 * j + q_, 0.15)) * u
			limb[w].by((_sway[w] as Vector3) * life)
		if limb.has("arm" + s) and body.has("arms"): var a: Array = body.arms; limb["arm" + s].by(Vector3(-m * float(a[0]), float(a[1]), float(a[2])) * u * (1.0 - k("probe")))      # (a hand that works goes to its place, not beside it)
	if body.has("run_arms") and has("arm"): var ra: Array = body.run_arms; for j in 2: _arm(j, Vector3(-(1.0 - 2.0 * j) * float(ra[0]), float(ra[1]), float(ra[2])) * b._walk)      # (as it runs its body dips between them: they are carried higher and wider, the face stays free)
	# a boxer's guard: one hand up and out, the other forward and lower, and every so often they change places
	if body.has("guard") and has("arm"):
		var gd: Array = body.guard; var turn_ := clampf(4.0 * sin(t * TAU * 0.045 + 0.8 * drift(46, 0.05)), -1.0, 1.0); var much := 1.0 - 0.6 * k("cower")      # (guard: [the high hand, the low hand], each out, up, back)
		for j in 2: var m := 1.0 - 2.0 * j; var hi := 0.5 + 0.5 * turn_ * m; _arm(j, Vector3(-m * lerpf(gd[1][0], gd[0][0], hi), lerpf(gd[1][1], gd[0][1], hi), lerpf(gd[1][2], gd[0][2], hi)) * much)

# ---------------------------------------------------------------- moods
## You are worth a look: it rises on its legs, leans in, feelers forward, stalks up
func _do_curious(q: float, _s: float, _dt: float) -> void: shift += Vector3(0, 0.20, -0.14) * q; tilt.x += 0.15 * q; for j in 2: feel_[j].x -= 0.16 * q; stalk[j].x += 0.12 * q
## Down, small and still: stalks folded, claws before the face, tail under
func _do_cower(q: float, s: float, _dt: float) -> void:
	var peek := smoothstep(1.3, 2.0, s) * smoothstep(-0.1, 0.5, sin((s - 1.3) * 2.6)); q *= 1.0 - 0.45 * peek; for j in 2: feel_[j].y += (0.35 if j == 0 else -0.35) * peek * sin(s * 5.0) * 0.5      # (it peeks, and goes down again)
	shift.y -= float(body.get("low", 0.22)) * q; tilt.x -= 0.10 * q; fold = maxf(fold, q); curl += float(body.get("tuck", 0.9)) * q; fan -= 0.12 * q; var shiver := 0.010 * sin(t * 61.0) * exp(-s * 1.5)
	shift.x += shiver * q
	for j in 2: var m := 1.0 - 2.0 * j; feel_[j].x += 0.55 * q; var h: Array = body.get("hide", [0.22, 0.10, 0.10]); _arm(j, Vector3(m * float(h[0]), float(h[1]), float(h[2])) * q)
## Tall and wide: whoever you are, not here
func _do_defy(q: float, _s: float, _dt: float) -> void:
	shift.y += float(body.get("rise", 0.24)) * q; tilt.x += 0.26 * q; fan += 0.25 * q; var g: Array = body.get("defy", [0.30, 0.35, -0.10]); var tremble := 0.018 * sin(t * 34.0) * smoothstep(0.2, 0.7, drift(31, 0.3))
	lash = maxf(lash, 0.4 * q); var sw := sin(t * TAU * float(body.get("defy_hz", 0.38))); shift.x += 0.10 * sw * q; tilt.z += 0.10 * sw * q; tilt.y += 0.10 * cos(t * TAU * float(body.get("defy_hz", 0.38))) * q
	for j in 2: var m := 1.0 - 2.0 * j; feel_[j].y += 0.10 * m * q; _arm(j, Vector3(0, float(body.get("swing", 0.42)) * float(g[1]) * m * sw, 0) * q); _arm(j, Vector3(-m * float(g[0]), float(g[1]) + tremble, float(g[2])) * q); pinch[j] = maxf(pinch.get(j, 0.0), 0.9 * q)
func _arm(j: int, d: Vector3) -> void: var L = limb.get("arm" + ["_l", "_r"][j]); if L != null: L.by(d * u)

# ---------------------------------------------------------------- signals
## The cleaner's call: it sways from side to side over feet that stand, and every now and then its white forelegs shake fast
func _do_rock(q: float, _s: float, _dt: float) -> void:
	var g: Dictionary = body.get("rock", {}); var hz: float = g.get("hz", 0.5); var w := t * TAU * hz; var a: float = g.get("side", 0.13); shift += Vector3(a * sin(w), -0.12 * a * (1.0 - cos(2.0 * w)), 0) * q; tilt += Vector3(0, 0.25 * a * sin(w - 0.6), float(g.get("roll", 0.5)) * a * sin(w)) * q; lash = maxf(lash, 0.35 * q)
	var up: float = g.get("arms", 0.0) * q; for j in 2: var m := 1.0 - 2.0 * j; var b_ := 0.5 + 0.5 * sin(2.0 * w + PI * j); _arm(j, Vector3(-m * 0.30, 0.45 + 0.75 * b_, -0.10 - 0.25 * b_) * up); if has("hand"): limb["hand" + ["_l", "_r"][j]].by(Vector3(-m * 0.20, 0.30 + 0.50 * (1.0 - b_), -0.15) * u * up)      # (the white forelegs held out to you, one up, one down)
	var white: float = g.get("jaws", 0.0) * q; if white > 0.0 and has("jaw"): for j in 2: var b_ := 0.5 + 0.5 * sin(2.0 * w + PI * j); limb["jaw" + ["_l", "_r"][j]].by(Vector3(-(1.0 - 2.0 * j) * (0.25 + 0.20 * b_), 0.25 + 0.95 * b_, -0.10 * b_) * u * white)      # (where the long mouth limbs are the white ones, they are the sign one sees from afar: held out by turns)
	var burst := smoothstep(0.05, 0.35, drift(33, 0.21)) * q * float(g.get("shake", 0.0)); if burst <= 0.0: return
	for j in 2: for role in (["jaw", "hand", "arm"] if white > 0.0 else ["hand", "arm"]): if has(role): limb[role + ["_l", "_r"][j]].by(Vector3(0.05, 0.05, -0.16) * u * burst * sin(t * TAU * float(g.get("shake_hz", 3.2)) + PI * j + 0.6 * role.length()))
func _do_lash(q: float, _s: float, _dt: float) -> void: lash = maxf(lash, q)
## Great arms or claws lifted by turns, held a moment at the top, let down: two shields on parade
func _do_paddle(q: float, _s: float, _dt: float) -> void:
	var g: Dictionary = body.get("paddle", {}); var a: float = g.get("up", 0.25)
	for j in 2: var m := 1.0 - 2.0 * j; var f := fposmod(t * float(g.get("hz", 0.32)) + 0.5 * j, 1.0); var h := smoothstep(0.0, 0.28, f) * (1.0 - smoothstep(0.45, 0.80, f)); _arm(j, Vector3(-m * float(g.get("out", 0.45)) * a * h, a * h, -0.35 * a * h) * q); tilt.z += -m * 0.14 * h * q; shift.x += m * 0.10 * a * h * q
## A boxer's slow wave: wide, level, one side and then the other (Lybia: "slow movement of either the left, right, or both chelae in a relatively wide angle in the horizontal axis")
func _do_wave(q: float, _s: float, _dt: float) -> void:
	for j in 2: var m := 1.0 - 2.0 * j; var f := sin(t * TAU * 0.42 + (0.9 if j == 1 else 0.0) + 0.5 * drift(40, 0.1)); _arm(j, Vector3(-m * (0.34 + 0.36 * f), 0.34 + 0.24 * sin(t * TAU * 0.84 + 2.0 * j), 0.18 * f) * q)
	tilt.y += 0.16 * sin(t * TAU * 0.42 + 0.45) * q; tilt.z += 0.12 * sin(t * TAU * 0.42) * q; shift.x += 0.10 * sin(t * TAU * 0.42) * q
## ... and its twitches: short jerks sideways, about four in a row, 0.6 a second, now and then the whole body with them (measured: SHELL_WAYS.md)
func _do_twitch(q: float, _s: float, dt: float) -> void:
	_tw.at -= dt
	if _tw.at <= 0.0: _tw.n = int(_tw.n) - 1; _tw.at = _rng.randf_range(1.2, 2.1); _tw.side = _rng.randi() % 3
	var f: float = clampf(1.0 - float(_tw.at) / 0.30, 0.0, 1.0); var h := sin(PI * f) * exp(-1.2 * f) * 1.6
	for j in 2: if _tw.side != 1 - j: var m := 1.0 - 2.0 * j; _arm(j, Vector3(-m * 0.34, 0.14, -0.05) * h * q)
	if _tw.side == 2: shift.x += 0.05 * h * q
## Straight out at you, one after the other: out in a tenth of a second, back in half a one
func _do_punch(q: float, _s: float, _dt: float) -> void:
	var way := (to_body(look_at) - at("clawa_l")).normalized() if look_at != Vector3.INF else Vector3(0, 0.1, -1); way = Vector3(clampf(way.x, -0.6, 0.6), clampf(way.y, -0.2, 0.7), -1.0).normalized()
	for j in 2: var f := fposmod(t / 1.1 + 0.18 * sin(t * 0.9) + (0.5 + 0.17 * sin(t * 0.61)) * j, 1.0); var h := (0.75 + 0.25 * drift(41 + j, 0.5)) * smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.26, 0.60, f)); var L = limb.get("arm" + ["_l", "_r"][j]); L.by((way * 0.75 + Vector3(0, 0.34 * h - 0.22 * (1.0 - h), 0)) * u * q * maxf(h, 0.25)); shift += way * 0.16 * h * q; tilt.z += (-0.12 if j == 0 else 0.12) * h * q; tilt.y += (-0.20 if j == 0 else 0.20) * h * q
## Flat against its host, it lets its claws gape and close, slowly
func _do_gape(q: float, _s: float, _dt: float) -> void: for j in 2: pinch[j] = maxf(pinch.get(j, 0.0), 0.7 * smoothstep(-0.1, 0.6, drift(50 + 3 * j, 0.15)) * q)
## A smelling flick of its feelers' flaps, at its own odd times
func _do_flick(q: float, _s: float, dt: float) -> void:
	for j in 2:
		_flick_at[j] -= dt; if _flick_at[j] <= 0.0: _flick_at[j] = _rng.randf_range(0.18, 0.7) if _rng.randf() < 0.7 else _rng.randf_range(0.9, 2.2); _flick[j] = 1.0
		_flick[j] = maxf(_flick[j] - dt / 0.16, 0.0); var h := sin(PI * _flick[j]) * q; if b.id.has("flap_l"): b.turn("flap" + ["_l", "_r"][j], Vector3(-0.55 * h + 0.08 * drift(52 + j, 0.35), 0.2 * h * (1 - 2 * j), 0))
		else: feel_[j].x -= 0.20 * h

# ---------------------------------------------------------------- it cleans itself
func L_leg(role: String) -> bool: return limb[role + "_l"].leg != null
func _hands_for(first: String) -> String: return first if has(first) else ("hand" if has("hand") else "arm")
func _lend(role: String, q: float) -> void:      # a walking leg used as a hand: the foot is lifted off, and stands again when the hand is done
	for s in ["_l", "_r"]:
		var L: ShellLimb = limb[role + s]; if L.leg == null or L.leg.get("lent", false) == (q > 0.02): continue
		L.leg["lent"] = q > 0.02; L.leg["soft"] = 0.40; L.x = b.skel.get_bone_global_pose(b.id.thorax).affine_inverse() * (b.skel.get_bone_global_pose(L.ids[-1]) * (L.tip - L.p[-2])); L.v = Vector3.ZERO      # (from where it is, and softly)
## Combing a feeler: it bows, the mouth limbs clamp it at its root and it is drawn out through their brushes in under a second, three times at most; then the brushes are rubbed together (Bauer 1977)
func _do_comb(q: float, s: float, _dt: float) -> void:
	var role := _hands_for("jaw"); _lend(role, q); var side := int(s / 3.4) % 2; var f := fposmod(s, 3.4); var n := int(f / 0.78); var c := fposmod(f, 0.78) / 0.78; var combing := n < 3; var bow := (1.0 - smoothstep(2.2, 2.6, f)) * smoothstep(0.0, 0.3, f)
	feel_[side].x += -float(roles.get("bow", 0.85)) * bow * q; tilt.y += (0.08 if side == 0 else -0.08) * bow * q; stalk[side] += Vector3(0.15, 0.9 if side == 0 else -0.9, 0) * bow * q      # (and the eye makes room)
	_aside[side] = 3.5 * bow * q
	if role == "hand": for j in 2: _arm(j, Vector3(-0.45 * (1.0 - 2.0 * j), -0.15, -0.12) * q)      # (the great claws are held out of the way)
	var s_: String = ["_l", "_r"][side]; var root: Vector3 = at("feeler" + s_); var out: Vector3 = _bone("feelerc" + s_) - root; var way := out.normalized(); var slide := lerpf(0.52, 1.6, smoothstep(0.30, 0.95, c)) * out.length() + 0.08 * u; var arm: ShellLimb = limb[role + s_]; var place := root + way * slide
	for i in 12: if place.distance_to(arm.p[0]) > 0.90 * arm.long: slide *= 0.88; place = root + way * slide      # (no further than the hand can go)
	for j in 2:
		var m := 1.0 - 2.0 * j; var L: ShellLimb = limb[role + ["_l", "_r"][j]]
		if combing and role == "hand" and j != side: continue      # (small hands work alone: the other would have to cross its face)
		if combing: L.to(place+ Vector3(-m * 0.04 * u * (1.0 + 2.5 * (1.0 - smoothstep(0.0, 0.25, c))), 0, 0), q, c > 0.45 and c < 0.8 and q > 0.99)
		else: L.to(mouth(m) + Vector3(-m * 0.03, 0.05 * sin(s * 17.0 + PI * j) - 0.16, -0.10) * u, q)
	churn = maxf(churn, 0.5 * q)
## Wiping an eye: the stalk bends down to the hand, which strokes it from root to end; then the other
func _do_wipe(q: float, s: float, _dt: float) -> void:
	var role := _hands_for("jaw"); _lend(role, q); var side := int(s / 2.4) % 2; var f := fposmod(s, 2.4); var down := smoothstep(0.0, 0.35, f) * (1.0 - smoothstep(1.95, 2.35, f)); var s_: String = ["_l", "_r"][side]; var m := 1.0 - 2.0 * side; if L_leg(role): _arm(side, Vector3(-m * 0.10, -0.45, -0.10) * q)      # (a front leg comes up between: the claw makes room)
	stalk[side] += Vector3(-0.75, 0.35 * -m, 0.15 * m) * down * q; tilt.z += 0.05 * m * down * q
	var L: ShellLimb = limb[role + s_]; var ball := _bone("eye" + s_) + (_eye_way(side) * 0.13 * u); var c := fposmod(maxf(f - 0.35, 0.0), 0.8) / 0.8; L.to(ball + Vector3(0, lerpf(0.05, -0.13, c), lerpf(-0.03, -0.10, c)) * u, down * q, down * q > 0.98 and c > 0.3 and c < 0.7)
## Brushing its belly: tail curled under, hands scrub along it, long and thoroughly
func _do_brush(q: float, s: float, _dt: float) -> void:
	var role := _hands_for("hand"); _lend(role, q); curl += 1.05 * q; shift.y += 0.06 * q; tilt.x += 0.10 * q
	for j in 2: var m := 1.0 - 2.0 * j; var c := 0.5 - 0.5 * cos(s * TAU * 0.9 + PI * j); var L: ShellLimb = limb[role + ["_l", "_r"][j]]; var a := _bone("leg3a_l") if not b.id.has("a3") else Vector3(0, _bone("a2").y, _bone("a2").z).lerp(_bone("a4"), c); a.x = -m * 0.10 * u; L.to(a + Vector3(-m * 0.08 * u, -0.46 * u, 0), q, false)
## A crab's tiny last legs are its washcloth (Bauer 1981): they brush the back of the shell, then the tail, let down for it, then go in under the shell's side to the gills
func _do_groom(q: float, s: float, _dt: float) -> void:
	if not has("rear"): return
	var f := fposmod(s, 5.4); var on_back := smoothstep(0.0, 0.3, f) * (1.0 - smoothstep(1.7, 2.0, f)); var on_tail := smoothstep(1.7, 2.1, f) * (1.0 - smoothstep(3.6, 3.9, f)); var on_gill := smoothstep(3.6, 3.9, f) * (1.0 - smoothstep(5.1, 5.4, f))
	flap = maxf(flap, 0.85 * on_tail * q); shift.y += (0.05 + 0.20 * smoothstep(1.4, 1.8, f) * (1.0 - smoothstep(3.9, 4.3, f))) * q; tilt.x += (0.05 * on_back - 0.22 * smoothstep(1.4, 1.8, f) * (1.0 - smoothstep(3.9, 4.3, f))) * q; tilt.z += 0.07 * sin(s * TAU * 0.55) * on_gill * q
	for j in 2:
		var m := 1.0 - 2.0 * j; var c := 0.5 - 0.5 * cos(s * TAU * 1.6 + PI * j); var L: ShellLimb = limb["rear" + ["_l", "_r"][j]]
		var back := _shell(Vector3(-m * 0.15, 0, lerpf(0.42, 0.22, c))) + Vector3(0, 0.03, 0) * u; var tail_ := _bone("flapb").lerp(_bone("flapc"), c) + Vector3(-m * (0.10 + 0.06 * c), 0.07, 0.02) * u if b.id.has("flapb") else back; var gill := L.p[0] + Vector3(-m * (0.12 + 0.05 * c), -0.05, -0.12 - 0.10 * c) * u
		_arm(j, Vector3(m * 0.06, 0.08, -0.10) * q)      # (the claws make room for the legs as it leans)
		L.to(back * on_back + tail_ * on_tail + gill * on_gill + L.tip * maxf(1.0 - on_back - on_tail - on_gill, 0.0), q, false)
var _tops := {}
## the top of its shell over a place (units, seen from above)
func _shell(q: Vector3) -> Vector3:
	var key := Vector2i(roundi(q.x * 40.0), roundi(q.z * 40.0))
	if not _tops.has(key):
		var top := -9.0; for p: Vector3 in _pts.get("thorax", PackedVector3Array()): if Vector2(p.x / u - q.x, p.z / u - q.z).length() < 0.07: top = maxf(top, p.y)
		_tops[key] = top if top > -9.0 else 0.0
	return Vector3(q.x * u, _tops[key], q.z * u)
func _bone(n: String) -> Vector3: return b.skel.get_bone_global_pose(b.id.thorax).affine_inverse() * b.skel.get_bone_global_pose(b.id[n]).origin      # (as it stood a tick ago)
func _eye_way(j: int) -> Vector3: var n: String = ["eye_l", "eye_r"][j]; return (b.skel.get_bone_global_pose(b.id.thorax).basis.inverse() * b.skel.get_bone_global_pose(b.id[n]).basis * Vector3(roles.get("eye_up", [0, 0.8, -0.6])[0] * (1 - 2 * j), roles.get("eye_up", [0, 0.8, -0.6])[1], roles.get("eye_up", [0, 0.8, -0.6])[2])).normalized()

# ---------------------------------------------------------------- it feeds
## The ground under w, or, where that is further than the hand goes (skin that falls away, a ledge's end), the nearest to it that it can touch
func _near(w: Vector3, L: ShellLimb) -> Vector3:
	var n := b.global_basis.y.normalized(); var root := _here() * L.p[0]; var at_ := b._floor(w, n); var under := b._floor(root, n)
	for i in 6: if to_body(at_).distance_to(L.p[0]) > 0.88 * L.long + 0.15 * room * u: at_ = b._floor(at_.lerp(under, 0.35), n)
	return at_
## One hand's bite: over to a grain, hold it, take it to the mouth. Returns [where the hand should be, whether it should be there by now]
func _bite(id_: String, j: int, dt: float, s_all: float, ahead: Vector3) -> Array:
	var key := "%s%d" % [id_, j]; if not _pick.has(key): _pick[key] = {"t": -0.5 * s_all * j, "at": Vector3.INF, "s": s_all, "wait": 0.0, "n": 0}
	var p: Dictionary = _pick[key]; p.t += dt
	if p.t >= p.s: p.t = 0.0; p.at = Vector3.INF; p.n += 1; p.s = s_all * _rng.randf_range(0.82, 1.25)
	if p.at == Vector3.INF:
		var m := 1.0 - 2.0 * j
		if food_at.is_valid(): p.at = food_at.call(j, p.n)
		else: var w := _here() * (Vector3(-m * ahead.x * _rng.randf_range(0.4, 1.5), 0, -ahead.z * _rng.randf_range(0.85, 1.12)) * u + Vector3(0, mouth().y, mouth().z)); p.at = _near(w, limb[_hands_for(body.get(id_, {}).get("with", "hand")) + ["_l", "_r"][j]])
	var f: float = maxf(p.t, 0.0) / p.s; var from := mouth(1.0 - 2.0 * j) + Vector3(0, -0.05, -0.04) * u; var to := to_body(p.at); var go := smoothstep(0.0, 0.30, f) * (1.0 - smoothstep(0.50, 0.78, f)); pinch[j] = maxf(pinch.get(j, 0.0), 0.8 * smoothstep(0.08, 0.25, f) * (1.0 - smoothstep(0.36, 0.42, f)))
	if f > 0.40 and f < 0.50 and not p.get("told", false) and p.wait < 0.4:      # (the claw closes when it has arrived, not by the clock)
		var L: ShellLimb = limb[_hands_for(body.get(id_, {}).get("with", "hand")) + ["_l", "_r"][j]]
		if L.end.distance_to(to) > 0.04 * u: p.t -= dt; p.wait += dt; return [to, f > 0.38]
	if f > 0.42 and not p.get("told", false): p.told = true; bit.emit(p.at)
	if f < 0.1: p.told = false; p.wait = 0.0
	return [from.lerp(to, go) + Vector3(0, 0.0, -0.10 * u) * sin(PI * go), f > 0.38 and f < 0.50]
## Grain by grain off the ground, hand after hand, quick as knitting
func _do_pick(q: float, _s: float, dt: float) -> void:
	var g: Dictionary = body.get("pick", {}); var role := _hands_for(g.get("with", "hand")); _lend(role, q); tilt.x -= float(g.get("bow", 0.12)) * q; shift.y -= 0.05 * q; churn = maxf(churn, q)
	for j in 2: var r := _bite("pick", j, dt, float(g.get("s", 0.8)), Vector3(float(g.get("wide", 0.22)), 0, float(g.get("ahead", 0.35)))); limb[role + ["_l", "_r"][j]].to(r[0], q, r[1] and q > 0.97)
	if g.has("arms") and role != "arm": for j in 2: _arm(j, Vector3(-(1.0 - 2.0 * j) * float(g.arms[0]), float(g.arms[1]), float(g.arms[2])) * q)      # (great arms are held up and away while the small ones work under them)
	# it kneels as far as its hands need it: a high shrimp on a round cheek goes lower than on flat sand
	var over := 0.0; for j in 2: var p: Dictionary = _pick["pick%d" % j]; var L: ShellLimb = limb[role + ["_l", "_r"][j]]; if p.at != Vector3.INF: over = maxf(over, (to_body(p.at).distance_to(L.p[0]) - 0.90 * L.long) / u)
	_kneel = lerpf(_kneel, clampf(_kneel + over if over > 0.0 else _kneel - 0.03, 0.0, 0.75 * room), 1.0 - exp(-dt * 14.0)); shift.y -= _kneel * q; tilt.x -= 0.10 * _kneel * q
## One long claw goes out slowly, feels, taps twice and is pulled back fast, while the other waits
func _do_probe(q: float, _s: float, dt: float) -> void:
	churn = maxf(churn, 0.6 * q); var g: Dictionary = body.get("probe", {}); var j := int(floorf(t / float(g.get("s", 2.4)))) % 2; var f := fposmod(t, float(g.get("s", 2.4))) / float(g.get("s", 2.4)); var key := "probe"
	if not _pick.has(key) or _pick[key].j != j: var m := 1.0 - 2.0 * j; _pick[key] = {"j": j, "at": food_at.call(j, 0) if food_at.is_valid() else b._floor(_here() * (Vector3(-m * _rng.randf_range(0.1, 0.6), 0, -float(g.get("ahead", 1.1)) * _rng.randf_range(0.85, 1.1)) * u + Vector3(0, mouth().y, mouth().z)), b.global_basis.y.normalized())}
	var L: ShellLimb = limb["arm" + ["_l", "_r"][j]]; var to := to_body(_pick[key].at); var go := smoothstep(0.02, 0.42, f) * (1.0 - smoothstep(0.72, 0.80, f)); var tap := maxf(sin(clampf((f - 0.44) / 0.24, 0.0, 1.0) * TAU * 2.0), 0.0); L.to(L.tip.lerp(to, go) + Vector3(0, 0.12, 0.03) * u * tap, q * smoothstep(0.0, 0.05, f) * (1.0 - smoothstep(0.9, 1.0, f)), go > 0.99 and q > 0.97); pinch[j] = maxf(pinch.get(j, 0.0), go * q * 0.6); tilt.y += (0.07 if j == 0 else -0.07) * go * q; shift.z -= 0.05 * go * q
	limb["arm" + ["_r", "_l"][j]].by(Vector3(0, 0.05, 0.08) * u * q)
## The boxer mops the ground with an anemone and brings it to its mouth, which picks it over
func _do_mop(q: float, s: float, _dt: float) -> void:
	var j := int(s / 2.8) % 2; var m := 1.0 - 2.0 * j; var f := fposmod(s, 2.8) / 2.8; var L: ShellLimb = limb["arm" + ["_l", "_r"][j]]; var r: float = 0.13 * u
	var g := to_body(b._floor(_here() * (at("palp1_l") + Vector3(-m * 0.45 * u, 0, -0.45 * u)), b.global_basis.y.normalized())) + Vector3(-m * 0.12 * u * sin(f * TAU * 4.0), r, 0); var to_m := mouth(m) + Vector3(-m * 0.05 * u, -0.02 * u, -r - 0.03 * u)
	var place := g.lerp(to_m, smoothstep(0.40, 0.55, f)); L.to(place, q * smoothstep(0.0, 0.14, f) * (1.0 - smoothstep(0.88, 1.0, f)), false); churn = maxf(churn, q * smoothstep(0.5, 0.6, f)); tilt.x -= 0.10 * q * (1.0 - smoothstep(0.35, 0.5, f)); shift.y -= 0.05 * q * (1.0 - smoothstep(0.35, 0.5, f))
## Both hands in, a slow pull with the whole body behind it, a jerk when it gives; then the bite goes to the mouth
func _do_tug(q: float, s: float, _dt: float) -> void:
	var f := fposmod(s, 2.6) / 2.6; var pull := smoothstep(0.22, 0.55, f) * (1.0 - smoothstep(0.60, 0.66, f)); var eat := smoothstep(0.62, 0.74, f) * (1.0 - smoothstep(0.92, 1.0, f)); shift += Vector3(0.02 * sin(s * 3.0), 0.05, 0.16) * pull * q; tilt.x += (-0.14 + 0.16 * pull) * q; churn = maxf(churn, q * (0.3 + eat))
	var w := works_on if works_on != Vector3.INF else b._floor(_here() * (Vector3(0, 0, -0.55 * u) + mouth()), b.global_basis.y.normalized()); var to := to_body(w)
	for j in 2: var m := 1.0 - 2.0 * j; limb["hand" + ["_l", "_r"][j]].to((to + Vector3(-m * 0.05 * u, 0.04 * u * sin(s * 5.0 + PI * j), 0)).lerp(mouth(m) + Vector3(0, -0.04, -0.05) * u, eat), q, f > 0.15 and f < 0.24); _arm(j, Vector3(-m * 0.50, -0.18, -0.10) * q); pinch[j] = maxf(pinch.get(j, 0.0), (1.0 - smoothstep(0.1, 0.2, f)) * q)
## Two fans of hair sweep the water: open, a scoop, and shut to the mouth, about one a second in still water
func _do_fan(q: float, _s: float, dt: float) -> void:
	net_on = maxf(net_on, q); tilt.y += 0.09 * sin(TAU * net_beat) * q; tilt.z += 0.05 * sin(TAU * net_beat) * q; shift.y += 0.02 * cos(TAU * 2.0 * net_beat) * q; net_beat += dt * float(body.get("fan_hz", 1.0)) * (1.0 + 0.15 * drift(60, 0.1)); churn = maxf(churn, 0.7 * q)
	if b.id.has("net1_l") or not has("jaw"): return      # (a body without nets sweeps with its mouth limbs)
	for j in 2: var f := TAU * (net_beat + 0.5 * j); limb["jaw" + ["_l", "_r"][j]].by(Vector3(-(1.0 - 2.0 * j) * 0.40 * (1.0 + sin(f)), 0.45 * sin(f), 0.20 * cos(f)) * u * q)

# ---------------------------------------------------------------- water under it
## Its swimming limbs beat in a wave from back to front; legs and hands trail (the mind lifts it, ShellAnimal hangs the feet)
func _do_swim(q: float, _s: float, _dt: float) -> void:
	row = maxf(row, q); var g: Dictionary = body.get("swim", {}); curl += float(g.get("curl", -0.10)) * q; fan += 0.15 * q; var w := _row_ph * TAU; shift.y += 0.012 * sin(w) * q
	for j in 2: var m := 1.0 - 2.0 * j; for role in ["hand", "jaw"]: if limb.has(role + "_l") and limb[role + "_l"].leg == null: limb[role + ["_l", "_r"][j]].by(Vector3(m * 0.05, 0.12, 0.14) * u * q)
	for j in 2: _arm(j, Vector3((1.0 - 2.0 * j) * 0.10, 0.05, 0.22) * q); feel_[j].x += 0.18 * q
## The anemone shrimp's sign: the tail, held straight up, is swung over to one side, kept there a moment, and swung to the other, root first and tip last; its hips go the other way. More than 1 = faster (she is near)
func _do_tailwave(q: float, _s: float, dt: float) -> void:
	_wag_rate = float(body.get("tailwave", {}).get("hz", 0.9)) * (0.7 + 0.3 * q + 0.12 * drift(61, 0.12)); _wag_ph = fposmod(_wag_ph + maxf(dt - _wag_done, 0.0) * _wag_rate, 1.0); _wag_done = 0.0
	wag = maxf(wag, minf(q, 1.15)); _wag_q = q * (1.0 - 0.85 * k("pick")); var h := _hips(); _hips_at = h; shift += h[0]; tilt += h[1]      # (while its hands work the tail waves alone)
func _hips() -> Array: var v := _swing(0.0); var g: Dictionary = body.get("tailwave", {}); var hi := float(g.get("hips", 0.06)); var le := float(g.get("lean", 0.10)) * minf(_wag_q, 1.15); return [Vector3(-hi * v, 0.5 * hi * (v * v - 0.5), 0) * _wag_q, Vector3(-0.02 * v * v * minf(_wag_q, 1.15), 0.5 * le * v, -le * v)]
var _hips_at: Array = [Vector3.ZERO, Vector3.ZERO]; var _wag_rate := 0.9; var _wag_done := 0.0; var _wag_q := 0.0; var _rings := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
## Where several live close together they take turns with the whole of it (ShellAnimal.pose `light`); in the ticks between only what goes fast moves on: the tail's swing and the hips under it. All else drifts less than a dot in that time
func can_wait() -> bool: return curl_now <= 0.0 and flap_now <= 0.0
func between(dt: float) -> void:
	for w in _was_busy: if float(_was_busy[w]) > 0.5 and limb[w].leg == null: limb[w].on(dt)
	var waves := _wag >= 0.01 and _wag_q > 0.0; shift += _go * dt; tilt += _lean * dt      # (whatever else sways it goes on as it went)
	if absf(_curls) > 0.05 and not waves and b.id.has("a1"): _ahead += dt; for i in range(1, 7): b.turn(RINGS[i], _rings[i] + Vector3(_curls * _ahead * (0.06 if i == 1 else 0.155), 0, 0))
	if not waves: _sit(); return
	var was := _hips_at; _wag_ph = fposmod(_wag_ph + dt * _wag_rate, 1.0); _wag_done += dt; var h := _hips(); _hips_at = h; shift += h[0] - was[0]; tilt += h[1] - was[1]
	_sit(); _wag_rings()
## where its front part is now, onto the bones
func _sit() -> void: b.turn("thorax", tilt); _thorax = Basis(b.skel.get_bone_pose_rotation(b.id.thorax)); b.skel.set_bone_pose_position(b.id.thorax, b.rest.thorax - b.rest.root + shift * u); _stood = shift
var _go := Vector3.ZERO; var _lean := Vector3.ZERO; var _curls := 0.0; var _ahead := 0.0; var _at0 := [Vector3.ZERO, Vector3.ZERO]      # how fast it sways, leans and curls, from one full turn to the next, its tail's wave aside
func _rates(dt: float) -> void:
	var h: Array = _hips_at if wag > 0.0 else [Vector3.ZERO, Vector3.ZERO]; var s0: Vector3 = shift - h[0]; var t0: Vector3 = tilt - h[1]
	_go = (s0 - (_at0[0] as Vector3)) / maxf(dt, 1e-3); _lean = (t0 - (_at0[1] as Vector3)) / maxf(dt, 1e-3); _at0 = [s0, t0]
func _wag_rings() -> void:
	var wg: float = float(body.get("tailwave", {}).get("bend", 0.13)) * _wag
	for i in range(1, 7): b.turn(RINGS[i], _rings[i] + _wag_way(i) * wg * (0.7 + 0.1 * i) * _swing(0.035 * i))
const RINGS := ["", "a1", "a2", "a3", "a4", "a5", "a6"]
var wag := 0.0; var _wag := 0.0; var _wag_ph := 0.0; var _wag_axis := {}
func _swing(late: float) -> float: var x := sin((_wag_ph - late) * TAU); return x * (1.5 - 0.5 * x * x)
## The axis a tail ring turns about to go sideways: across the way the tail runs there, so it is right for a tail held up and for one held out behind
func _wag_way(i: int) -> Vector3:
	if not _wag_axis.has(i):
		var to := "a%d" % (i + 1) if i < 6 else "tail"; var d: Vector3 = (b.rest[to] - b.rest["a%d" % i]) if i < 7 else (b.rest["tail"] - b.rest["a6"]); d.x = 0; _wag_axis[i] = d.normalized().cross(Vector3.RIGHT)
	return _wag_axis[i]
## A mother airs her eggs: her swimming legs beat in slow deep waves from back to front and the eggs sway with them; her tail is carried higher, and every few beats she lifts it all and lets it down again, which changes the water under it at one go
func _do_brood(q: float, _s: float, _dt: float) -> void:
	brood = maxf(brood, q); var g: Dictionary = body.get("brood", {}); var w := _row_ph * TAU; var f := fposmod(_row_n / float(g.get("every", 5.0)) + 0.3, 1.0); var heave := smoothstep(0.0, 0.10, f) * (1.0 - smoothstep(0.16, 0.34, f))
	curl -= (float(g.get("lift", 0.3)) + float(g.get("heave", 0.6)) * heave) * q; fan += (0.10 + 0.25 * heave) * q; tilt.x -= (0.05 + 0.07 * heave) * q; shift.y += (0.04 + 0.10 * heave + 0.018 * sin(w)) * q; shift.z += 0.03 * sin(w - 0.6) * q
## ... and looks after them: one slim second claw after the other goes back under her, feels along them, picks, and comes out to the mouth (Lysmata boggessi: most likely the second pair)
func _do_tend(q: float, s: float, _dt: float) -> void:
	if _eggs.is_empty(): return
	var g: Dictionary = body.get("tend", {}); var each := float(g.get("s", 2.6)); tilt.x -= 0.03 * q; tilt.z += 0.05 * q * sin(s * TAU / (2.0 * each)); shift.y += 0.10 * q; churn = maxf(churn, q)
	for j in 2:
		var m := 1.0 - 2.0 * j; var f := fposmod(s / (2.0 * each) + 0.5 * j, 1.0) * 2.0; var L: ShellLimb = limb["arm" + ["_l", "_r"][j]]; if f > 1.0: continue
		var in_ := smoothstep(0.0, 0.22, f) * (1.0 - smoothstep(0.66, 0.80, f)); var home := smoothstep(0.66, 0.82, f) * (1.0 - smoothstep(0.90, 1.0, f)); var along := clampf((f - 0.2) / 0.46, 0.0, 1.0); var tap := 0.5 - 0.5 * cos(along * TAU * 4.0)
		L.to(_belly_at(lerpf(float(g.get("from", 0.0)), float(g.get("to", 0.45)), along), m) + Vector3(0, -(0.03 + 0.07 * tap) * u, 0), q * in_, in_ > 0.99); L.to(mouth(m) + Vector3(-m * 0.05, -0.10, -0.05) * u, q * home, false)
		pinch[j] = maxf(pinch.get(j, 0.0), 0.8 * tap * in_ * q)
## The underside of her eggs, `z` units behind the root of the tail, a little to the side `m`: as they are drawn now, seen from the front part
var _eggs: Array = []; var _under := {}; var brood := 0.0; var _brood := 0.0; var _row_n := 0.0
func _belly_at(z: float, m: float) -> Vector3:
	var back := b.skel.get_bone_global_pose(b.id.thorax).affine_inverse(); var best := Vector3.ZERO; var near := INF
	for e: String in _eggs:
		if not _under.has(e):
			_under[e] = []
			for side in [1.0, -1.0]:      # (the lowest of its skin near a line a little off the middle)
				var low := Vector3(0, INF, 0)
				for q: Vector3 in _pts.get(e, PackedVector3Array()): if absf(q.x + side * 0.12 * u) < 0.07 * u and q.y < low.y: low = q
				_under[e].append(low)
		var p: Vector3 = _under[e][0 if m > 0.0 else 1]; if p.y == INF: continue
		var at_: Vector3 = back * b.skel.get_bone_global_pose(b.id[e]) * p; var d := absf(b.rest[e].z + p.z - o.z - (b.rest.a1.z - o.z) - z * u)
		var w := 1.0 / (d * d + 1e-7); best += at_ * w; near = w if near == INF else near + w
	return best / near
## The dance of the clear shrimp in open water: side to side, nose held to its guest, all of it
func _do_sway(q: float, _s: float, _dt: float) -> void:
	var g: Dictionary = body.get("sway", {}); var w := t * TAU * float(g.get("hz", 0.9)); tilt += Vector3(0.05 * sin(2.0 * w), 0.10 * cos(w), float(g.get("roll", 0.30)) * sin(w)) * q; curl += 0.12 * sin(w - 0.8) * q; for j in 2: feel_[j].y += 0.10 * sin(w - 0.7) * q
	# (its long arms call with it: raised in turn, a little behind the body, the one on the side it leans to is up)
	if g.has("arms"): var a: Array = g.arms; for j in 2: var m := 1.0 - 2.0 * j; var c := 0.5 + 0.5 * sin(w - 0.9) * m; _arm(j, Vector3(-m * float(a[0]), float(a[1]) * c, float(a[2]) * c) * minf(q * 1.6, 1.0))

# ---------------------------------------------------------------- all of it onto the bones
func _put(dt: float) -> void:
	if curl_now > 0.0: var fl: Array = body.get("clap", [-0.45, 0.15, -0.10, -0.25]); tilt.x += float(fl[0]) * curl_now; for j in 2: feel_[j].x -= 0.4 * curl_now; _arm(j, Vector3((1.0 - 2.0 * j) * float(fl[1]), float(fl[2]), float(fl[3])) * curl_now)      # (in a tail flip everything is swept forward)
	if flap_now > 0.0: shift.y += 0.30 * flap_now; tilt.x -= 0.22 * flap_now      # (its hind end comes up on its legs, so that the tail can swing down)
	if b.turns > 1: _rates(dt)
	_thorax = Basis.from_euler(tilt); b.turn("thorax", tilt); _thorax = Basis(b.skel.get_bone_pose_rotation(b.id.thorax)); b.skel.set_bone_pose_position(b.id.thorax, b.rest.thorax - b.rest.root + shift * u); _stood = shift
	if keep_apart: for w in _push: _was_busy[w] = limb[w].busy(); limb[w].by(_push[w] * (1.0 - smoothstep(0.0, 0.15, float(_was_busy[w]))))
	var near := b.seen_from < 1.2 or curl_now > 0.0
	for w: String in limb:
		var L: ShellLimb = limb[w]; if L.leg != null and not L.leg.get("lent", false): continue
		L.rough = not near
		if near and b.turns > 1 and not w.begins_with("arm") and L.busy() <= 0.0:      # (two or more close to her: small limbs that only hang take turns, left and right)
			if (_beat % 2 == 1) == w.ends_with("_l"): L.solve(2.0 * dt)
			else: L.forget()
		elif near or not w.begins_with("jaw"): L.solve(dt)
		elif _beat % 2 == 1: L.solve(2.0 * dt)      # (the small limbs under its mouth: every other time from farther off)
		else: L.forget()
	for role in ["hand", "jaw"]:
		if has(role) and limb[role + "_l"].leg != null and not ["comb", "wipe", "brush", "pick"].any(func(w): return k_of.has(w)): _lend(role, 0.0)
	_owe_tail += dt; _owe_eyes += dt
	if near or _beat % 2 == 0: _eyes(_owe_eyes); _owe_eyes = 0.0
	var turns := 2 if b.seen_from < 2.5 else 4
	if near or _beat % turns == 1: _feelers(dt); _mouth()      # (from farther off threads and mouth take turns with the tail)
	if near or _beat % turns == 0: _tail(_owe_tail); _owe_tail = 0.0
	for j in 2:
		var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j
		for e: Array in roles.get("pinch", []): if b.id.has(e[0] + s): var a: float = pinch.get(j, 0.0); b.turn(e[0] + s, Vector3(float(e[1]), m * float(e[2]), m * float(e[3])) * a)
		if b.id.has("polyp_l"): _anemone(j, dt)

# ---------------------------------------------------------------- its parts keep out of each other
## Gary, 28 Dec: "Careful of clipping of body parts especially harlequin." Three rules, by what gives way: a hind leg's knee swings out from the belly that sways over it (the foot stays); a claw goes ahead of the legs beside it and stays on its own side; a small hand goes over the claw that is lifted under it.
## Each part's own skin says how thick it is, so a new body needs nothing. Looked at as it was last drawn, one side a tick.
var _belly := []                      # [bone id, half width, half height, middle y, z from, z to] of the abdomen's rings
var _feel := {}                       # limb -> [[bone id, point, how thick], ...]
var _owe := 0.0; var _sway := {}; var _owe_tail := 0.0; var _owe_eyes := 0.0; var _beat := 0; var _part := {}; var _ride := 0.0; var _lift := 0.0; var _rear := []; var _aside := [0.0, 0.0]; var _was_busy := {}; var _push := {}; var _apart_ready := false; var _turn_of := 0
const FORE := 0.07                    # units kept free
func _sizes() -> void:
	_apart_ready = true
	for n in ["a1", "a2", "a3", "a4"]:
		if not _pts.has(n): continue
		var q := AABB(_pts[n][0], Vector3.ZERO)
		for p: Vector3 in _pts[n]: q = q.expand(p)
		_belly.append([b.id[n], q.size.x * 0.5, q.size.y * 0.5, q.get_center().y, q.position.z, q.end.z, q.get_center().length() + q.size.length() * 0.5 + 0.13 * u])
	for n in ["tail", "faninner_l", "faninner_r", "fanouter_l", "fanouter_r"]:
		if not _pts.has(n): continue
		var far: Vector3 = _pts[n][0]; for p: Vector3 in _pts[n]: if p.length_squared() > far.length_squared(): far = p
		_rear.append([b.id[n], far])
	for key: String in limb:
		var L: ShellLimb = limb[key]; var o_ := []; _push[key] = Vector3.ZERO
		for i in L.ids.size():
			var n: String = b.skel.get_bone_name(L.ids[i]); var way := L.p[i + 1] - L.p[i]; var own: PackedVector3Array = _pts.get(n, PackedVector3Array()); if own.is_empty(): continue
			var off := 0.0
			for p in own: off = maxf(off, (p - way * clampf(p.dot(way) / way.length_squared(), 0.0, 1.0)).length())
			if off < 0.22 * u: for f in [0.35, 0.95]: o_.append([L.ids[i], way * f, off * 0.7])      # a rod
			else:      # a plate or a swollen claw: a few of its own points, far from each other
				var got := PackedVector3Array([own[0]])
				while got.size() < 11:
					var best := own[0]; var far := 0.0
					for p in own:
						var near := INF
						for g in got: near = minf(near, p.distance_squared_to(g))
						if near > far: far = near; best = p
					got.append(best)
				var gap := 0.0      # how far apart they lie: a hand must not slip through between them
				for g in got:
					var near := INF
					for q in got: if q != g: near = minf(near, g.distance_to(q))
					gap = maxf(gap, near)
				for g in got: o_.append([L.ids[i], g, 0.05 * u, 0.5 * gap])
		_feel[key] = o_; _part[key] = []      # (piece by piece: [bone, first, past the last, middle, how far it reaches])
		for i in o_.size():
			if i == 0 or o_[i][0] != o_[i - 1][0]: _part[key].append([o_[i][0], i, i, Vector3.ZERO, 0.0])
			_part[key][-1][2] = i + 1; _part[key][-1][3] += o_[i][1]
		for q: Array in _part[key]:
			q[3] /= float(q[2] - q[1])
			for i in range(q[1], q[2]): q[4] = maxf(q[4], (o_[i][1] as Vector3).distance_to(q[3]) + maxf(o_[i][2], o_[i][-1]))

func _apart(dt: float) -> void:
	if not _apart_ready: _sizes()
	_turn_of = 1 - _turn_of; var s: String = ["_l", "_r"][_turn_of]; var m := 1.0 - 2.0 * _turn_of; var back := b.skel.get_bone_global_pose(b.id.thorax).affine_inverse(); var dt2 := 2.0 * dt
	# 1 hind legs and belly
	if not _belly.is_empty():
		for l in b.legs:
			if l.left != (_turn_of == 0): continue
			if l.n < 3:
				var next := 0.0      # (it leans half as far as the leg behind it, so that the two do not cross)
				for l2 in b.legs: if l2.left == l.left and l2.n == l.n + 1: next = 0.55 * float(l2.get("splay", 0.0))
				l["splay"] = lerpf(float(l.get("splay", 0.0)), next, 1.0 - exp(-dt2 * 5.0)); continue
			var A := b.skel.get_bone_global_pose(b.id[l.bones[0]]).origin; var B := b.skel.get_bone_global_pose(b.id[l.bones[1]]).origin; var C := b.skel.get_bone_global_pose(b.id[l.bones[2]]).origin; var deep := 0.0
			for r: Array in _belly:
				var ring := b.skel.get_bone_global_pose(r[0]); if ring.origin.distance_to(B) > A.distance_to(B) * 0.5 + B.distance_to(C) * 0.5 + r[6]: continue
				var inv := ring.affine_inverse()
				for p: Vector3 in [A.lerp(B, 0.55), B, B.lerp(C, 0.5)]:
					var q := inv * p; if q.z < r[4] - 0.05 * u or q.z > r[5] + 0.05 * u: continue
					deep = maxf(deep, 1.0 - Vector2(q.x / (r[1] + 0.13 * u), (q.y - r[3]) / (r[2] + 0.13 * u)).length())
			l["splay"] = clampf(float(l.get("splay", 0.0)) * exp(-dt2 * 1.5) + minf(minf(150.0 * deep, 7.0) * dt2, 1.5 * deep if dt2 > 0.05 else INF), 0.0, 1.6); if curl_now > 0.0: l["splay"] = maxf(l.splay, minf(float(l.splay) + 40.0 * dt2, 1.3 * curl_now))      # (a tail flip comes too fast to feel: the knees open with it)
	# where the points of its claws and hands are now, limb by limb, with a ball round them: most pairs are far apart and are done with at once
	var at_ := {}; var ball := {}
	for role in ["arm", "hand", "jaw"]:
		var w: String = role + s; if not limb.has(w) or limb[w].leg != null: continue
		var P := PackedVector3Array(); var mids := PackedVector3Array(); var F: Array = _feel[w]
		for q: Array in _part[w]:
			var X := back * b.skel.get_bone_global_pose(q[0]); mids.append(X * (q[3] as Vector3))
			for i in range(q[1], q[2]): P.append(X * (F[i][1] as Vector3))
		if not P.is_empty(): at_[w] = P; ball[w] = mids
	# 2 claws, legs and the middle
	var key := "arm" + s
	if at_.has(key):
		var to := Vector3.ZERO; var P: PackedVector3Array = at_[key]; var F: Array = _feel[key]; var B: PackedVector3Array = ball[key]; var gives := float(_was_busy.get(key, 0.0)) > 0.5 or k("mop") > 0.0
		for i in P.size(): to.x = maxf(to.x, float(F[i][2]) + FORE * u - P[i].x * -m)
		for l in b.legs:
			if l.left != (_turn_of == 0) or l.n > 3 or l.get("lent", false): continue
			var from := Vector3.INF
			for n in l.bones.slice(0, 4):
				var J := back * b.skel.get_bone_global_pose(b.id[n]).origin; var J0 := from; from = J
				if J0 == Vector3.INF: continue
				for h in B.size():
					var q: Array = _part[key][h]; if B[h].distance_to(Geometry3D.get_closest_point_to_segment(B[h], J0, J)) > float(q[4]) + (FORE + 0.06) * u: continue
					for i in range(q[1], q[2]):
						var gap: float = float(F[i][2]) + (FORE + 0.06) * u - P[i].distance_to(Geometry3D.get_closest_point_to_segment(P[i], J0, J)); if gap <= 0.0: continue
						to.z = maxf(to.z, gap)
						if gives: l["splay"] = clampf(float(l.get("splay", 0.0)) + 4.0 * dt2, 0.0, 1.2)      # (a claw at work goes where it must: the leg makes room)
		_shove(key, Vector3(-m * to.x, 0, -to.z), dt2)
	# 3 small hands over claws
	var hand := "hand" + s
	if at_.has(hand) and has("arm"):
		var deep := 0.0; var P: PackedVector3Array = at_[hand]; var F: Array = _feel[hand]
		if float(_was_busy.get(hand, 0.0)) < 0.3:
			for p in P: if p.x * -m < 0.11 * u: _shove(hand, Vector3(-m, 0, 0) * (0.11 * u - p.x * -m), 0.0, dt2)      # (each on its own side)
		if at_.has(key):
			var A: PackedVector3Array = at_[key]; var FA: Array = _feel[key]; var B: PackedVector3Array = ball[key]
			for i in P.size():
				for g in B.size():
					var q: Array = _part[key][g]; if P[i].distance_to(B[g]) > float(q[4]) + float(F[i][2]) + FORE * u: continue
					for h in range(q[1], q[2]): deep = maxf(deep, float(F[i][2]) + float(FA[h][-1]) + FORE * u - P[i].distance_to(A[h]))
		_shove(hand, Vector3(0, 1.6, 0) * deep, dt2); _shove(key, Vector3(-m * 3.0, -0.6, 0) * deep, 0.0, dt2)
	_ground(back, at_, dt, dt2)
## 4 The ground under it, as a plane through its standing feet: claws and hands that hang are held off it, and a tail that would dip into it curls less
func _ground(back: Transform3D, at_: Dictionary, dt: float, dt2: float) -> void:
	_ride = maxf(_ride - dt, 0.0); var P := Vector3.ZERO; var n := 0
	for l in b.legs: if not l.get("lent", false): P += l.at; n += 1
	if b.afloat or _ride > 0.0 or n == 0: _lift *= exp(-dt * 2.0); return
	var up := (_here().basis.inverse() * b.global_basis.y).normalized(); P = to_body(P / n) + up * 0.03 * u; var deep := 0.0
	for f: Array in _rear: deep = maxf(deep, (P - back * (b.skel.get_bone_global_pose(f[0]) * (f[1] as Vector3))).dot(up) / u)
	_lift = clampf(_lift * exp(-dt * 0.8) + minf(40.0 * deep, 8.0) * dt, 0.0, 3.0) * (1.0 if curl_now < 0.05 else exp(-dt * 4.0))
	for key: String in at_:
		deep = 0.0; var F: Array = _feel[key]; var h := P.dot(up); var i := 0
		for p: Vector3 in at_[key]: deep = maxf(deep, h - p.dot(up) + (0.0 if F[i].size() > 3 else float(F[i][2]))); i += 1
		if deep > 0.0: _shove(key, up * (deep + 0.02 * u) * 2.5, 0.0, dt2)
func _shove(key: String, d: Vector3, fade: float, dt := -1.0) -> void: _push[key] = (_push[key] as Vector3 * exp(-fade * float(body.get("linger", 1.5))) + d * 30.0 * (dt if dt >= 0.0 else fade)).limit_length(0.9 * u)

## Eyes on stalks. The view is held still while the body moves under it and jumps on when it has drifted too far; what it looks at draws it; each stalk has a little will of its own
func _eyes(dt: float) -> void:
	_next_look -= dt; var here := b.global_basis.orthonormalized() * _thorax; var want := _wander
	if look_at != Vector3.INF: want = (look_at - _here() * at("eye_l")).normalized()
	elif _next_look <= 0.0: _next_look = _rng.randf_range(0.7, 3.2); _wander = (b.global_basis.orthonormalized() * Vector3(_rng.randf_range(-0.9, 0.9), _rng.randf_range(-0.1, 0.35), -1)).normalized(); want = _wander
	if gaze.angle_to(want) > 0.14 or gaze.angle_to(-here.z) > 1.2: _hold[0] = 0.09
	if _hold[0] > 0.0: _hold[0] -= dt; gaze = gaze.slerp(want, 1.0 - exp(-dt * 38.0)).normalized() if gaze.dot(want) > -0.98 else want
	var g := here.inverse() * gaze; var yaw := clampf(atan2(-g.x, -g.z), -0.9, 0.9); var pit := clampf(asin(clampf(g.y, -1, 1)), -0.6, 0.7); var level := here.inverse() * b.global_basis.y.normalized(); var gain: float = body.get("eyes", 0.5)
	for j in 2:
		var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j; if _rng.randf() < dt * 0.5: _own[j] = Vector2(_rng.randf_range(-0.12, 0.12), _rng.randf_range(-0.10, 0.10))
		_hold[1] = 0.0; var lv := Vector3(-level.z, 0, level.x) * -0.6; var f := fold * float(body.get("folds", roles.get("folds", 1.0))); var r: Vector3 = Vector3(gain * pit + _own[j].y, gain * yaw + _own[j].x, 0) * (1.0 - fold) + lv * (1.0 - fold) + stalk[j] + Vector3(float(body.get("stalks", 0.0)), 0, 0) * (1.0 - fold) + Vector3(-0.35, 0, 1.05 * m) * f
		var q := b.skel.get_bone_pose_rotation(b.id["eye" + s]); var a := r.length(); var to := Quaternion(r / a, a) if a > 1e-5 else Quaternion.IDENTITY; b.skel.set_bone_pose_rotation(b.id["eye" + s], q.slerp(to, 1.0 - exp(-dt * 30.0)))
		if b.id.has("eyeb" + s): b.turn("eyeb" + s, Vector3(-0.3, 0, 0.7 * m) * f)

var _whips := {}                      # each feeler's pieces by number
func _feelers(_dt: float) -> void:
	var g: Dictionary = body.get("whips", {}); var amp: float = g.get("amp", 0.08); var hz: float = g.get("hz", 0.2); var lift: float = g.get("lift", 0.0); var wide: float = g.get("wide", 0.0); var fr := k("cower"); var calm := 1.0 - 0.5 * fr; var skel_ := b.skel
	for j in 2:
		var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j; var ph := 3.1 * j + 1.7
		b.turn("feeler" + s, feel_[j] + Vector3(0.09 * drift(ph + 6, 0.21) + lift, 0.03 * drift(ph + 8, 0.13), 0.06 * m * drift(ph + 7, 0.17)) * calm)
		for q: Array in [["whipa", 1.0, 1.0], ["whipb", 0.85, 0.5], ["whipd", 1.05, 1.0], ["whipc", 1.2, 0.5]]:
			var chain: Array = _w[q[0]]; var n := chain.size(); if n == 0: continue
			var f: float = hz * float(q[1]); var a: float = amp * 6.0 / n
			var each: float = g.get("lag", 0.10); var away := m * float(q[2]) * (wide / n * (1.0 - fr) + 0.14 * fr); var up := lift * 0.10; var c := a * calm; var q9: float = q[1] * 9.0; var q5: float = q[1] * 5.0; var q4: float = ph + q[1] * 4.0
			var ids: PackedInt32Array = _whips.get(q[0] + s, PackedInt32Array())
			if ids.is_empty(): for bone in chain: ids.append(b.id[bone + s]); _whips[q[0] + s] = ids
			var w := TAU * f * t + ph + q9; var d1 := t * f * 1.7 * TAU + q4 * 12.9; var d2 := t * f * 2.941 * TAU + q4 * 78.2; var back := 2.0 * TAU * f * each; var half := 0.5 * c
			for h in n:      # (up to fifty pieces, the dearest thing an animal does: written out, and as small turns, half angles, no more)
				var x := half * (sin(w) + 0.24 * sin(d1) + 0.16 * sin(d2)) + 0.5 * up; var y := 0.9 * half * sin(w * 0.77 + 1.3) + 0.5 * away
				if lash > 0.01: var lw := TAU * 1.7 * (t - h * 0.035) + ph + q5; var k_ := lash * (h + 1.0) / n; x += 0.075 * k_ * sin(lw); y += 0.065 * k_ * cos(lw * 0.9)
				skel_.set_bone_pose_rotation(ids[h], Quaternion(x, y, 0.0, 1.0 - 0.5 * (x * x + y * y)).normalized()); w -= back; d1 -= each * 12.9; d2 -= each * 78.2
		if b.id.has("horn_l"): b.turn("horn" + s, Vector3(0.05 * drift(ph + 18, 0.13), 0.08 * m * drift(ph + 19, 0.11), 0))
		if b.id.has("scale_l"): b.turn("scale" + s, Vector3(0.05 * drift(ph + 10, 0.13), 0, 0.04 * m * drift(ph + 11, 0.1) + 0.45 * m * float(_aside[j]))); _aside[j] = 0.0

const FLAP := [-1.3, -0.9, -0.6]        # radians each joint of a crab's tail opens
var _curl := 0.0
func _tail(dt: float) -> void:
	var was_ := _curl; _curl = lerpf(_curl, curl, 1.0 - exp(-dt * 7.0)); _curls = (_curl - was_) / maxf(dt, 1e-3); _ahead = 0.0; var c := _curl - _lift + curl_now * 3.2; var g: Dictionary = body.get("swim", {}); _brood = lerpf(_brood, brood, 1.0 - exp(-dt * 4.0)); var br: Dictionary = body.get("brood", {}); var hz := lerpf(lerpf(float(body.get("idle_hz", 0.8)), float(br.get("hz", 1.0)), minf(_brood, 1.0)), float(g.get("hz", 4.5)), row); _row_ph = fposmod(_row_ph + hz * dt, 1.0); _row_n += hz * dt
	if b.id.has("a1"):
		_wag = lerpf(_wag, wag, 1.0 - exp(-dt * 8.0))
		for i in range(1, 7):
			_rings[i] = Vector3((_curl - _lift) * (0.06 if i == 1 else 0.155) + 3.2 * curl_now * ([0.03, 0.06][i - 1] if i < 3 else 0.185) + 0.010 * drift(70 - 0.4 * i, 0.3), 0.016 * drift(72 - 0.3 * i, 0.12) - 0.10 * tilt.y, 0)
			if _wag <= 0.01: b.turn(RINGS[i], _rings[i])
		if _wag > 0.01: _wag_rings()
		b.turn("tail", Vector3(c * 0.17 + 0.05 * drift(76, 0.2), 0, 0))
		for j in 2: var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j; var f := fan - 0.10 * absf(_curl) + 0.30 * curl_now + 0.05 * drift(77 + j, 0.12); b.turn("faninner" + s, Vector3(0, m * 0.5 * f, 0)); b.turn("fanouter" + s, Vector3(0, m * f, 0))
	if b.id.has("flapa"):      # (its plates open one after another from the root and shut together; it breathes a little under the belly all the time)
		_flap = lerpf(_flap, flap, 1.0 - exp(-dt * 6.0)); var out := maxf(_flap, flap_now) + 0.02 + 0.02 * drift(78, 0.25)
		for i in 3: b.turn(["flapa", "flapb", "flapc"][i], Vector3(FLAP[i] * smoothstep(0.0, 1.0 - 0.15 * (2 - i), out) if out > 0.05 else FLAP[i] * 0.3 * out, 0.02 * drift(79 - 0.4 * i, 0.15), 0))
	var n: int = _w.swim.size(); var amp := lerpf(lerpf(float(body.get("idle_amp", 0.10)), float(br.get("amp", 0.4)), minf(_brood, 1.0)), 0.57, row)      # (65 degrees from end to end, measured)
	for h in n: for j in 2: var ph := TAU * (_row_ph + LAG * h) + 0.12 * j; b.turn(_w.swim[h] + ["_l", "_r"][j], Vector3(amp * (sin(ph) + 0.25 * sin(2.0 * ph + 0.9)) - 0.25 * row, 0, 0))
	for i in _eggs.size(): var ph := TAU * (_row_ph + LAG * (i - 0.9)); b.turn(_eggs[i], Vector3(sin(ph), 0.0, 0.5 * sin(ph * 1.0 + 1.2 + 0.4 * sin(t * 0.7))) * (0.015 + float(br.get("sway", 0.07)) * _brood * minf(0.35 + 0.35 * i, 1.0)))      # (the eggs hang on those legs: each part goes with the pair before it, a little late)

var _shut := 0.0                     # its fans are folded away: at once as it claps off, open again when it has sat a while
func _mouth() -> void:
	_shut = maxf(lerpf(_shut, 1.0, 0.45) if maxf(curl_now, flap_now) > 0.2 else 0.0, _shut * 0.985); net_on *= 1.0 - _shut
	for j in 2:
		var s: String = ["_l", "_r"][j]; var m := 1.0 - 2.0 * j; var w := t * TAU * 2.1 + PI * j
		for i in [1, 2, 4]: if b.id.has("palp%d_l" % i): b.turn("palp%d%s" % [i, s], Vector3(0.10 * churn * sin(w + i), m * 0.10 * churn * (0.5 + 0.5 * sin(w * 0.9 + i)), 0.05 * m * churn * sin(w + 1.3 * i)))
		if not b.id.has("net1_l"): continue
		# (the sweep, angles as the body's own maker found them: open = flung out into the water, fold = brought to the mouth)
		var f := fposmod(net_beat + (0.5 if body.get("fan_turns", true) else 0.04) * j, 1.0); var fo := (smoothstep(0.52, 0.68, f) * (1.0 - smoothstep(0.84, 1.0, f))) * net_on + lerpf(0.8, 1.6, _shut) * (1.0 - net_on); var op := smoothstep(0.0, 0.30, f) * (1.0 - smoothstep(0.50, 0.66, f)) * net_on; var late := smoothstep(0.06, 0.36, f) * (1.0 - smoothstep(0.56, 0.72, f)) * net_on
		b.turn("net1" + s, Vector3(-0.22 * fo, m * (0.34 * op - 0.02 * fo), 0)); b.turn("net2" + s, Vector3(-0.40 * fo + 0.05 * op, m * (0.56 * op + 0.05 * fo), m * (0.60 * op + 0.12 * fo))); b.turn("net3" + s, Vector3(0.45 * (1.0 - late), -0.15 * m * fo, 0.14 * m * late)); b.turn("net4" + s, Vector3(0.70 * (1.0 - late), -0.10 * m * fo, 0)); b.turn("net5" + s, Vector3(0.70 * (1.0 - late), 0, 0))

## An anemone has no will: it trails behind the claw that swings it, and settles late
func _anemone(j: int, dt: float) -> void:
	var s: String = ["_l", "_r"][j]; var L: ShellLimb = limb["arm" + s]; var pull := (-L.v / (u * 9.0)).limit_length(0.8); _polyp[j] = (_polyp[j] as Vector3).lerp(pull, 1.0 - exp(-dt * 7.0)); var d: Vector3 = _polyp[j]; b.turn("polyp" + s, Vector3(d.y - 0.5 * d.z, -d.x, 0.3 * d.x) * 0.5 + 0.05 * Vector3(drift(80 + j, 0.2), drift(82 + j, 0.16), 0))
	for i in range(1, 7): b.turn("polyp%d%s" % [i, s], Vector3(d.y - 0.5 * d.z, -d.x, 0.3 * d.x) * 0.9 + 0.10 * Vector3(drift(84 + i * 2.3 + j, 0.23), drift(85 + i * 3.1 + j, 0.19), drift(86 + i + j, 0.27)))
