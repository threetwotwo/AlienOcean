## M04 a limb has weight 0.1.0 (2 Jan 2027; Gary: "no jitter in any motion", "one coherent motion from top to toe").
## ROOT: her stroke, her walk, a reflex, a touch, a grip and the stops of her joints each set a hand or a foot, and each may change its mind from one step to the next (another foothold, another stop of the forearm, another
## owner of the hand). Nothing after them gave the limb its weight, so the change was drawn in a single step: a foot 12 cm further on, a hand turned over (776 such moments in the 123 body cases, 2 Jan).
## Here, last of all, a hand or a foot goes with what it is asked as long as an arm or a leg can do that. What is asked beyond that it gives after: it keeps the way it had, and the rest of the way is made up softly.
## So a motion that is whole comes out exactly as it went in, with no lag, and a jump from any source, known or not, becomes a movement. A foot that walks is the walk's own: a boot a few cm behind hangs over the edge of a stair, so there every step counts as asked.
## A limb end is at rest against the world (a planted foot, a hand on a rail) or against her body (a hand on her belt): what is smooth against either of the two is left alone. Portable core (no nodes, no rendering).
extends RefCounted
const ACC := 60.0            # m/s2: a hand's or a foot's quickest change of speed
const TURN := 480.0          # rad/s2: ... and of its turn
const BACK := 45.0           # m/s2: what is left is made up no harder than this
const BACK_TURN := 420.0     # rad/s2
const SOON := 26.0           # 1/s: ... and a small rest in no less than about a tenth of a second
const TICK := 1.0 / 60.0     # s: the game's step
const PLACE := 0.5           # m: her body further off than this in a step: she was put somewhere else
var p := Vector3.INF; var b := Basis.IDENTITY; var bb := Basis.IDENTITY
var v := Vector3.ZERO; var vr := Vector3.ZERO; var w := Vector3.ZERO; var wr := Vector3.ZERO
var e := Vector3.ZERO; var ev := Vector3.ZERO; var q := Quaternion.IDENTITY; var qv := Vector3.ZERO
func clear() -> void: p = Vector3.INF; e = Vector3.ZERO; ev = Vector3.ZERO; q = Quaternion.IDENTITY; qv = Vector3.ZERO; v = Vector3.ZERO; vr = Vector3.ZERO; w = Vector3.ZERO; wr = Vector3.ZERO
func rest() -> void: e = Vector3.ZERO; ev = Vector3.ZERO; q = Quaternion.IDENTITY; qv = Vector3.ZERO     # it is where it is asked, now
func busy() -> bool: return e != Vector3.ZERO or q != Quaternion.IDENTITY
static func _rv(x: Quaternion) -> Vector3:
	var s := Vector3(x.x, x.y, x.z); var l := s.length()
	if l < 1e-7: return Vector3.ZERO
	var a := 2.0 * atan2(l, x.w); if a > PI: a -= TAU
	return s * (a / l)
static func _qv(r: Vector3) -> Quaternion:
	var l := r.length(); return Quaternion(r / l, l) if l > 1e-7 else Quaternion.IDENTITY
## what of a step s can not be: was = the way it would have gone on, most = the change a step allows
static func _more(s: Vector3, was: Vector3, most: float) -> Vector3:
	var d := s - was; var l := d.length()
	return d * (1.0 - most / l) if l > most else Vector3.ZERO
static func _home(x: Vector3, xv: Vector3, back: float, dt: float) -> Array:
	var l := x.length(); if l < 1e-5 and xv.length() < 1e-3: return [Vector3.ZERO, Vector3.ZERO]
	var y := minf(SOON, sqrt(back / maxf(l, 1e-5))); var j := xv + x * y; var k := exp(-y * dt)
	return [(x + j * dt) * k, (xv - j * (y * dt)) * k]
## at: where it is asked to be and how it lies; body: her trunk; went: her trunk's step; free: false = it goes as it is asked, only a rest from before is still made up -> where it is
func step(at: Transform3D, body: Basis, went: Vector3, dt: float, free := true) -> Transform3D:
	if dt <= 0.0: return Transform3D(Basis(q) * at.basis, at.origin + e)
	if not p.is_finite() or went.length() > PLACE: clear(); p = at.origin; b = at.basis; bb = body; return at
	var few := maxf(dt, TICK); few *= few * few / dt     # (a finer step than the game's own, 1/120 s in tests: as much as goes through in the game's in two of them, or a hand that turns a little over and back between two game steps is eased too)
	var s := at.origin - p; var x := _more(s, v * dt, ACC * few) if free else Vector3.ZERO
	if x != Vector3.ZERO:
		var x2 := _more(s - went, vr * dt, ACC * few); if x2.length_squared() < x.length_squared(): x = x2
	e -= x; v = (s - x) / dt; vr = (s - x - went) / dt
	var sq := Quaternion((at.basis * b.transposed()).orthonormalized()); var r := _rv(sq); var xr := _more(r, w * dt, TURN * few) if free else Vector3.ZERO
	var t := body.transposed(); var rr := _rv(Quaternion((t * at.basis * b.transposed() * bb).orthonormalized()))     # (the same step as her trunk sees it)
	if xr != Vector3.ZERO and _more(rr, wr * dt, TURN * few) == Vector3.ZERO: xr = Vector3.ZERO
	if xr != Vector3.ZERO: q = (q * _qv(r - xr) * sq.inverse()).normalized(); wr = t * (r - xr) / dt
	else: wr = rr / dt
	w = (r - xr) / dt
	p = at.origin; b = at.basis; bb = body
	var h := _home(e, ev, BACK, dt); e = h[0]; ev = h[1]
	if q != Quaternion.IDENTITY:
		var g := _home(_rv(q), qv, BACK_TURN, dt); q = _qv(g[0]); qv = g[1]
	return Transform3D(Basis(q) * at.basis, at.origin + e)
## a knee or an elbow between root and end: kept in its plane as far as it was given one; m: where it would be
static func joint(root: Vector3, end: Vector3, m: Vector3, l1: float, l2: float, was: Vector3) -> Array:
	var d := end - root; var l := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 1e-5); var y := d.normalized(); var z := (m - root) - y * (m - root).dot(y)
	if z.length() < 1e-4: z = was - y * was.dot(y)
	z = z.normalized(); var c := (l1 * l1 + l * l - l2 * l2) / (2.0 * l1 * l)
	return [root + y * (l1 * c) + z * (l1 * sqrt(maxf(0.0, 1.0 - c * c))), root + y * l, z]
