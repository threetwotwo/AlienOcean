## Eats 0.1.0 (feeding thread, 28 Dec 2026; Gary: "how about mouth work. Feeding/emoting etc", "Fish also suck in water to feed"): how each species takes its food. Until now twelve species shared one
## bite, scaled. A species' record (core/m31_school/gaits.json `eats`) says what a bite of its kind is; the journey (its acts with `nip`) says when it eats and brings it there; this file does the rest:
##   bite    the mouth's own tracks, as maker head_clip.py CLIPS: jaw, skull, throat, cover [start, whole from, whole to, back at rest, share of the reach], in units of `tempo` (s, 1 = the mouth widest)
##   body    what the whole fish does in it: ahead (share of the way to the food), nose (deg, + up), yaw (deg, to the side it shakes first), roll (deg): [[seconds from the mouth's first stir, how much] ...]
##   from    "sand", "rock": it bites only where its mouth meets something solid within `reach` (BL): the lunge ends exactly there. "water": a speck drifts `reach` ahead of it
##   again   s between two bites of a bout; sees: s it looks at its food before it takes it; draws: how much water a bite takes (1 = its whole gape round the mouth); suck, spit: when it goes in and out (tempo)
##   blows   it takes nothing off the ground, it blows it away (a cowfish): so many times the dust of a bite goes up where its jet strikes
##   chew    [every s, times, jaw, throat, cover]; idle: 1 = it also snaps at specks of its own accord
## AO_EATS=0: every species bites as to 28 Dec. Sources: fish/EATS.md.
extends RefCounted

const Acting := preload("res://fish/acting.gd")
const RETRY := 0.12        # DEFAULT (s): a mouth that reaches nothing looks again after this long
const FAR := 1.4            # DEFAULT (BL): food further before the mouth than this is not worth going on for
const SHY := 0.15          # above this startle nobody eats
static var on := OS.get_environment("AO_EATS") != "0"

var rec := {}
var solid := true; var reach := 0.2; var again := Vector2(0.4, 0.8); var sees := 0.3; var draws := 1.0; var takes := ""
var bites := 0; var missed := 0        # how many were taken, how many times a mouth found nothing to bite (tests)
var _ahead: Array; var _nose: Array; var _yaw: Array; var _roll: Array; var _long := 0.0; var _met := 0.0; var _lips := Vector3(0.5, 0.0, 0.0)      # when the mouth is at its food (to the last whole `ahead`), where it is when it opens, in the fish's own frame
var _lip := PackedVector3Array(); var _k := PackedFloat64Array()      # ... and where each fish's is now; how much of the bite its body still does (a fish that swims off lets go)
var _t := PackedFloat64Array()         # seconds from the mouth's first stir; INF = it is not biting
var _gap := PackedVector3Array()       # from its mouth to its food, in its own frame (BL)
var _side := PackedFloat64Array(); var _left := PackedInt32Array(); var _wait := PackedFloat64Array(); var _was := PackedFloat64Array(); var _act := PackedInt32Array()
var _o := PackedVector3Array(); var _v := PackedVector3Array()      # where each was, how fast it goes (m/s): a speck lies where it will be when its mouth is open
var deeper := PackedFloat64Array()     # how much further it must go before its food is in reach (BL; INF = there is none): the journey takes it on (on a slope the ground lies lower before the mouth than under the belly)
var at := {}                           # fish -> {"p": where its food is, "n": which way the ground faces there, "solid"}
var _rng := RandomNumberGenerator.new()

func _init(r: Dictionary, n: int, seed_ := 1) -> void:
	rec = r; _rng.seed = seed_ * 6151 + 29; takes = r.from; solid = takes != "water"; reach = float(r.reach); again = Vector2(r.again[0], r.again[1]); sees = float(r.sees); draws = float(r.draws)
	var b: Dictionary = r.body; _ahead = b.ahead; _nose = b.get("nose", []); _yaw = b.get("yaw", []); _roll = b.get("roll", [])
	for k in [_ahead, _nose, _yaw, _roll]: if not k.is_empty(): _long = maxf(_long, float(k[-1][0]))
	for q in _ahead: if float(q[1]) >= 0.9: _met = float(q[0])
	for a in [_t, _side, _wait, _was, _k, deeper]: a.resize(n)
	_lip.resize(n); _lip.fill(_lips); _gap.resize(n); _o.resize(n); _o.fill(Vector3.INF); _v.resize(n)
	_left.resize(n); _act.resize(n); _act.fill(-1); _t.fill(INF); _side.fill(1.0)

func busy(i: int) -> bool: return _t[i] < INF

## Once a frame on the main thread. meal: journey.gd meal(); fear: how startled each is; seen: 2 = its face can be seen; xf: how each stands, without its bite; ray(from, to) -> {point, normal} or {}.
func step(head, meal: Array, dt: float, fear: PackedFloat64Array, seen: PackedByteArray, xf: Array[Transform3D], ray: Callable) -> void:
	var nip: PackedInt32Array = meal[0]; var act: PackedInt32Array = meal[1]; var since: PackedFloat64Array = meal[2]; var way: PackedFloat64Array = meal[3]; var long: PackedFloat64Array = meal[4]
	for i in _t.size():
		_v[i] = (xf[i].origin - _o[i]) / dt if _o[i].is_finite() and dt > 0.0 else Vector3.ZERO; _o[i] = xf[i].origin
		if _t[i] < INF:
			_t[i] += dt
			if _t[i] < 0.3 * _long and at.has(i): var to: Vector3 = xf[i].affine_inverse() * (at[i].p as Vector3); head.look(i, to - Vector3(0.35, 0.05, 0.0))      # (from the eye)
			if nip[i] == 0 and solid: _k[i] *= exp(-9.0 * dt)
			if head.has_water(): var m: Vector3 = head.mouth(head.now(i)); _lip[i] = Vector3(m.x, m.y, 0.0)
			if _t[i] < _met and (nip[i] > 0 or not solid) and at.has(i): _gap[i] = (xf[i].affine_inverse() * (at[i].p as Vector3) - _lip[i]).limit_length((1.5 if solid else 2.0) * reach)      # (it drifts a little while it aims: the mouth still comes down just there)
			if _t[i] >= _long: _t[i] = INF; at.erase(i)
		if nip[i] == 0: _left[i] = 0; _act[i] = -1; continue
		if _act[i] != act[i] or since[i] < _was[i]: _act[i] = act[i]; _left[i] = nip[i]; deeper[i] = 0.0; _wait[i] = _rng.randf() * 0.15
		_was[i] = since[i]
		if _left[i] <= 0 or way[i] >= 0.0 or seen[i] < 2 or fear[i] > SHY or solid and since[i] + sees + _met + 0.1 > long[i]: continue      # (no time left for another)
		_wait[i] -= dt
		if _wait[i] > 0.0 or busy(i) or head.doing(i) != "": continue
		if take(head, i, xf[i], ray): _left[i] -= 1; _wait[i] = _rng.randf_range(again.x, again.y) + sees
		else: _wait[i] = RETRY; missed += 1

## Fish i, drawn at x, takes what lies before its mouth. false = there is nothing in reach.
func take(head, i: int, x: Transform3D, ray: Callable) -> bool:
	var r := x.basis.x.length(); var fwd := x.basis.x / r; var lips := x * _lips; var p := lips + fwd * reach * r; var n := -fwd; var hit := {}
	if solid:
		hit = ray.call(lips - fwd * 0.45 * r, lips + fwd * reach * r)
		if hit.is_empty():
			hit = ray.call(lips, lips + fwd * FAR * r); deeper[i] = INF if hit.is_empty() else lips.distance_to(hit.point) / r - 0.5 * reach; return false
		p = hit.point; n = hit.normal      # (it may lie behind the lips: it stands too near and backs off as it bites)
	if not head.bite(i, _rng.randf_range(0.88, 1.0), sees): return false
	if not solid: p += _v[i] * (sees + _met)
	_t[i] = -sees; _k[i] = 1.0; _gap[i] = x.affine_inverse() * p - _lips; _side[i] = 1.0 if _rng.randf() < 0.5 else -1.0; at[i] = {"p": p, "n": n, "solid": solid, "takes": "sand" if sandy(hit) else takes, "much": float(rec.get("blows", 1.0))}; bites += 1; return true

## Is it sand that it bites? (What wears the ground's own look and lies flat enough for sand to stay on it: a boxfish pecks at rock and at sand, and over sand it stirred up dark bits of turf.)
static var _sands := {}
static func sandy(hit: Dictionary) -> bool:
	var c = hit.get("on"); if c == null or hit.normal.y < 0.8: return false
	if not _sands.has(c.get_instance_id()):
		var m = c.get_parent(); var w = null if not m is MeshInstance3D or m.mesh == null else m.material_override if m.material_override != null else m.get_active_material(0)
		_sands[c.get_instance_id()] = w is ShaderMaterial and w.shader != null and (w.shader.resource_path.ends_with("/ground_surface.gdshader") or w.shader.code.contains("WS_SAND_ONLY"))
	return _sands[c.get_instance_id()]

## Where this export's mouth is when it stands open for a bite.
func knows(head) -> void: if head.has_water(): var m: Vector3 = head.mouth(open()); _lips = Vector3(m.x, m.y, 0.0)
## The jaws as they stand when the mouth is widest.
func open() -> Color: var b: Dictionary = rec.bite; return Color(b.jaw[0][4], 0.0, 0.0, b.skull[0][4] if b.has("skull") else 0.0)

## How its body gives when it tugs (1 / body length): it shakes its head, and its rear follows late (until 2 Jan 2027 the whole fish swung like a plate nailed to the rock).
const GIVES := 1.3      # DEFAULT, ESTIMATE
func tug(i: int) -> float: return 0.0 if _yaw.is_empty() or _t[i] == INF else GIVES * deg_to_rad(Acting.at_(_yaw, _t[i])) * _side[i] * _k[i]
## What the bite does to the drawn fish.
func pose(i: int, x: Transform3D) -> Transform3D:
	var t := _t[i]
	if t == INF: return x
	var r := x.basis.x.length(); var k := _k[i]; var a := x * (_lip[i] + _gap[i] * (Acting.at_(_ahead, t) * k)); var b := x.basis      # (it turns about its mouth: what holds on stays put and the body works behind it)
	if not _yaw.is_empty(): b = b * Basis(Vector3.UP, deg_to_rad(Acting.at_(_yaw, t)) * _side[i] * k)
	if not _nose.is_empty(): b = b * Basis(Vector3.BACK, deg_to_rad(Acting.at_(_nose, t)) * k)
	if not _roll.is_empty(): b = b * Basis(Vector3.RIGHT, deg_to_rad(Acting.at_(_roll, t)) * _side[i] * k)
	if solid and at.has(i): a += at[i].n * maxf((at[i].p - a).dot(at[i].n), 0.0)      # (the ground stops the mouth, however the fish drifts)
	b = b.orthonormalized().scaled(Vector3.ONE * r); return Transform3D(b, a - b * _lip[i])
