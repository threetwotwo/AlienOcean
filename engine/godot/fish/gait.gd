## Gait 0.1.0 (fish movement thread, 28 Dec 2026; Gary: "Fish should be able to be identified by its movement alone, each should carry its own motion fingerprint"): which fins carry a fish, and how
## it holds itself while they do. Until now one law drew them all: the tail beat, the side fins rowed when slow. A species' record (core/m31_school/gaits.json `body`) says what really drives it:
##   the tail      share: of the push the fish needs, from slow to fast (`at`, body lengths a second); hz, amp: against its own export's beat; rest, rest_hz: what it does when nothing is asked of it; burst: from how hard a push on it is the tail that
##                 gives it, however slowly it still goes (a cowfish's kick; 1 = the push of a cruise)
##   the side fins way: "row" (out and back, together or in turn), "flap" (up and down like wings), "held"; hz: [standing, more per BL/s, most]; deg: the whole stroke; rest: how far they stand off;
##                 pause: the share of each stroke's time both lie still before the next, once it swims (a surfperch's: a quick pull, then a wait); apart: how far one may run behind the other. Who rows, rows
##                 itself round a turn too: the outer fin pulls harder (every rower since 2 Jan 2027; the boxfish since 28 Dec)
##   the rays      of the soft back fin and the belly's: a wave that runs back along both (a triggerfish), forward when it backs up; back: [from, whole] BL/s: slower than this the belly fin works alone (a boxfish), and never less than the third number of its whole stroke
##   the box       a body in a hard shell (boxfish, cowfish): ends = the station where the shell ends and the tail's stalk begins; flick = half the angle its tail beats through (deg); rudder = [deg for each
##                 deg/s it turns, most]: it steers with its tail as with a rudder; recoil = how far a whole beat of the tail swings the shell the other way (deg); turns = [how much of a turn comes in
##                 surges, one a stroke, how long its nose runs on (s)]. Nothing before the stalk bends (creature_school.gdshader box_at)
##   drift         [deg, body lengths, hz]: what the water does to a fish that hangs, and it never quite undoes: its nose wanders, it leans, it rises and sinks. Gone at speed. Every fish that hangs has it;
##                 hz about 0.95 / the root of its length in cm, as the boxfish's and the cowfish's: a big fish wanders slowly
## Nothing here beats by the clock alone: need = the push the water and the gain of speed ask for, shared out between the fins, so a fish works when it speeds up and lies still in a glide.
## school_node.gd asks once a frame (move), on any core: it only touches fish i's own places. head_motion.gd asks for the fins of the fish that are drawn near.
extends RefCounted

const DRAG := 0.45            # as head_motion.gd DRAG (1 / BL)
const EASY := 0.65            # as tools/fish_course.gd: the thrust (BL/s2) of a tail that swings its measured swing at the record's cruise of about 1.2 lengths a second
const FOLDED := 5.0           # DEFAULT (deg): a side fin at rest on the body
const APART := 0.04           # DEFAULT, ESTIMATE (strokes): no living fish's two side fins mirror each other exactly; one runs a little before the other, now this one, now that one
const WHIM := 0.22            # DEFAULT, ESTIMATE: how much its strokes come and go of themselves, quicker and smaller, slower and wider
const BELLY := Vector3(7.0, 5.0, 16.0)      # DEFAULT, ESTIMATE (deg): a fish's two belly fins trail after it: they sway as it hangs, give with every stroke of its side fins, and open when it brakes (until 2 Jan 2027 they stood like a blade)
const DROOP := 0.22           # DEFAULT (rad): a wing beats about a line this much below level: it reaches less far up over the back than down
const TIPPED := 0.8          # ESTIMATE: how much harder the tail sculls when the fish stands on its nose or its tail
const TIP_LAG := 0.8          # DEFAULT: how far a soft fin's tip hangs behind its root at full stroke (creature_school.gdshader fan_pose)

# the spring of the drawn body (school_node.gd _look): how quickly it turns its nose (1/s), its sharpest turn (rad/s), how quickly the drawn speed follows (1/s), bank (rad per rad/s, most), how much a turn bends
# the body (1 = all along it, 0 = a stiff board that swings round), how much of the slow idle sway is left
var head := 5.2; var turn_max := 2.15; var speed := 3.0; var bank := 0.22; var bank_cap := 0.40; var bend := 1.0; var sway := 1.0
var front := 0.6          # DEFAULT: how much of a turn's bend the front of the body takes; the rest goes to the part behind the ribs, where a fish has nothing stiff inside
var bend_most := 1.5      # DEFAULT (rad a body length): the most a turn bends it. The old cap of 2.5 drew nose and tail at right angles, and a deep body folded behind its gills
var stiff := 1.0          # how much of the swim wave reaches the front half (a trevally's hardly moves)
var wing := false; var both := 1.0; var waves := 0.0; var fold := {}
var _share := Vector2.ONE; var _at := Vector2(0, 1); var _hz := 1.0; var _amp := 1.0; var _most := 1.6; var _rest := 0.05; var _rest_hz := 0.5; var _with := false; var _burst := Vector2(9.0, 10.0)
var _s_hz := Vector3.ZERO; var _s_deg := 0.0; var _s_rest := 0.0; var _s_until := Vector2(1e3, 2e3); var _down := 0.5; var _steer := 0.0; var _brake := 0.0; var _sails := false; var _held := false; var _p_lo := 0.45; var _p_hi := 1.15
var _r_hz := Vector3.ZERO; var _r_deg := 0.0; var _r_until := Vector2(1e3, 2e3)
var box := 0.0; var flick := 0.0; var _rud := Vector2.ZERO; var _rudder := PackedFloat64Array(); var _spin := PackedFloat64Array(); var _back := Vector3(-2.0, -1.0, 0.0); var _laid := PackedFloat64Array()
const TRIM := 0.4              # DEFAULT, ESTIMATE: how much of its rudder a fish in a shell moves to and fro as it hangs
const JOINT := 2.0 / 15.0      # the joint behind a shell is two steps of the wave's table long (creature_school_mesh.gd wave_points)
var drift := Vector3.ZERO; var _recoil := 0.0; var _turns := Vector2.ZERO; var _apart := 0.0; var _pause := 0.0; var _round := Vector2(0.5, 1.8); var _soft := 1.0; var _furls := false; var _yawed := PackedFloat64Array(); var _stroke := PackedFloat64Array()
var _whim := WHIM; var _heave := 0.0; var _nod := 0.0; var _waddle := 0.0; var _wobble := 0.0; var _rock := Vector2.ZERO; var _peck := Vector2.ZERO
var sways := false; var plain := true      # do its strokes move the body; does it carry its other fins as any fish would
var _k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0])      # this frame's easing: 1 - exp(-dt x EASE)
const EASE := [14.0, 9.0, 12.0, 7.0, 6.0, 18.0, 3.5]
var _lift_deg := 10.0; var _belly_deg := 0.0; var _f_rec := 2.0; var _c := 1.0; var _u_rec := 1.2; var _u_min := 1.45
var up := PackedFloat64Array()      # 0 .. 1: its back fin stands up; `raise` = it is to (school_node.gd, from its journey)
var raise := PackedByteArray()
var show := PackedFloat64Array()    # 0 .. 1: how much of its fins' own strokes is drawn (school_node.gd: the fish nearest the eye; the others keep the tail, the turn and the way they go)
var _need := PackedFloat64Array(); var _tail := PackedFloat64Array(); var _power := PackedFloat64Array(); var _oar := PackedFloat64Array(); var _on := PackedFloat64Array(); var _stop := PackedFloat64Array()
var _v := PackedFloat64Array(); var _ray := PackedFloat64Array(); var _ray_p := PackedFloat64Array(); var _own := PackedFloat64Array(); var _nose := PackedFloat64Array(); var _t := PackedFloat64Array()

func _init(b: Dictionary, swim: Dictionary, n: int, seed_ := 1) -> void:
	head = b.head; turn_max = b.turn_max; speed = b.speed; bank = b.bank; bank_cap = b.bank_cap; bend = b.bend; sway = b.sway; fold = b.get("fold", {})
	var t: Dictionary = b.tail; _share = Vector2(t.share[0], t.share[1]); _at = Vector2(t.at[0], t.at[1]); _hz = t.hz; _amp = t.amp; _rest = t.rest; _most = float(t.get("most", 1.6)); _rest_hz = float(t.get("rest_hz", 0.5)); _with = t.has("with_side"); if t.has("burst"): _burst = Vector2(t.burst[0], t.burst[1])
	var s: Dictionary = b.side; wing = s.way == "flap"; _held = s.way == "held"; _s_hz = Vector3(s.hz[0], s.hz[1], s.hz[2]); _s_deg = s.deg; _s_rest = s.rest; both = float(s.get("both", 1)); _down = float(s.get("down", 0.5)); _steer = s.steer; _brake = s.brake; _sails = s.has("sails")
	var u: Array = s.get("until", t.at if float(t.share[0]) < 0.9 else [1e3, 2e3]); _s_until = Vector2(u[0], u[1])
	if b.has("rays"): var r: Dictionary = b.rays; _r_hz = Vector3(r.hz[0], r.hz[1], r.hz[2]); _r_deg = r.deg; waves = r.waves; var ru: Array = r.get("until", [1e3, 2e3]); _r_until = Vector2(ru[0], ru[1]); var rb: Array = r.get("back", [-2.0, -1.0]); _back = Vector3(rb[0], rb[1], rb[2] if rb.size() > 2 else 0.0)
	if b.has("box"): var x: Dictionary = b.box; box = roundf(float(x.ends) * 15.0) / 15.0; flick = deg_to_rad(float(x.flick)); _rud = Vector2(float(x.rudder[0]), deg_to_rad(float(x.rudder[1]))); _recoil = deg_to_rad(float(x.get("recoil", 0.0))); var xt: Array = x.get("turns", [0.0, 0.0]); _turns = Vector2(xt[0], xt[1])
	if b.has("drift"): drift = Vector3(deg_to_rad(b.drift[0]), b.drift[1], b.drift[2])
	_apart = TAU * float(s.get("apart", APART if both > 0.5 else 2.0 * APART)); _pause = float(s.get("pause", 0.0)); if box <= 0.0: _round = Vector2(minf(0.5, 0.2 * turn_max), minf(1.8, 0.6 * turn_max))      # (rad/s: from where on, and where wholly, it rows itself round)
	_soft = float(s.get("soft", 1.0))
	_whim = float(b.get("whim", WHIM)); _heave = float(b.get("heave", 0.0)); _nod = deg_to_rad(float(b.get("nod", 0.0))); _waddle = deg_to_rad(float(b.get("waddle", 0.0))); _wobble = deg_to_rad(float(b.get("wobble", 0.0)))
	bend_most = float(b.get("bend_most", bend_most)); front = float(b.get("front", 0.6)); stiff = float(b.get("stiff", 1.0)); var pw: Array = s.get("power", [0.45, 1.15]); _p_lo = pw[0]; _p_hi = pw[1]
	if b.has("rock"): _rock = Vector2(deg_to_rad(b.rock[0]), b.rock[1])
	if b.has("peck"): _peck = Vector2(deg_to_rad(b.peck[0]), b.peck[1])
	plain = fold.is_empty(); _furls = fold.has("fast") or fold.has("open"); sways = _waddle != 0.0 or _wobble != 0.0 or _nod != 0.0 or _heave != 0.0 or _rock.x > 0.0 or _peck.x > 0.0 or box > 0.0 or drift.z > 0.0
	var st = swim.get("head_motion", {}).get("fan_strokes", swim.get("fan_strokes", {})); if st is Dictionary: _lift_deg = maxf(float(st.get("pectoral", {}).get("lift_deg", 10.0)), 1.0); _belly_deg = float(st.get("pelvic", {}).get("lift_deg", 0.0))
	var law: Dictionary = swim.get("beat_law", {}); _f_rec = float(law.get("f_rec_Hz", 2.0)); _c = float(law.get("c_BLps", 1.0)); _u_rec = float(law.get("U_rec_BLps", 1.2)); _u_min = float(swim.get("steady", {}).get("U_min_BLps", 1.0))
	for a in [_need, _tail, _power, _oar, _on, _stop, _ray, _ray_p, _own, _nose, _t, up, show, _rudder, _spin, _laid, _v, _yawed, _stroke]: a.resize(n)
	raise.resize(n)
	for i in n: _oar[i] = fposmod(i * 0.618034 + seed_ * 0.37, 1.0); _ray[i] = TAU * fposmod(i * 0.382 + 0.1, 1.0); _own[i] = TAU * fposmod(i * 0.754877, 1.0); _t[i] = fposmod(i * 0.569, 1.0) * 10.0

## Once a frame, before move().
func tick(dt: float) -> void:
	for j in 7: _k[j] = 1.0 - exp(-dt * EASE[j])

## Fish i for dt seconds: v = its speed, gain = how fast that grows (BL/s2), rate = its own pace (about 1), st = how frightened, nose = how far its journey has it tipped (rad).
## Returns how far its tail's beat goes on (rad), the speed its wave is drawn for, how wide it swings (x the export's own).
func move(i: int, dt: float, v: float, gain: float, rate: float, st: float, nose: float) -> Vector3:
	var push := gain + DRAG * v * absf(v); if v < 0.0: push = -push
	var want := minf(sqrt(maxf(push, 0.0) / EASY), 2.2); _need[i] += (want - _need[i]) * _k[0]; var need := _need[i]; _t[i] += dt; var whim := _whim * (0.65 * sin(1.9 * _t[i] + _own[i]) + 0.35 * sin(4.7 * _t[i] + 2.3 * _own[i])); rate *= 1.0 + whim      # (no two strokes are alike)
	var tipped := smoothstep(0.35, 0.7, absf(nose))      # (to hang nose down or nose up it works against its own swim bladder: a fish at a rock is never still)
	_nose[i] = nose; _v[i] = v; up[i] += (raise[i] - up[i]) * _k[1]
	var u := absf(v); var q := smoothstep(_at.x, _at.y, maxf(v, 0.0)); if _burst.x < 9.0: q = maxf(q, smoothstep(_burst.x, _burst.y, need))
	var share := lerpf(lerpf(_share.x, _share.y, q), 1.0, clampf(2.0 * st, 0.0, 1.0)); if v < -0.05: share = 0.0
	var a := clampf(need * share * _amp * (1.0 + 0.5 * st) * (1.0 - whim), _rest * (1.0 + TIPPED * tipped), _most); _tail[i] += (a - _tail[i]) * _k[2]
	var burst := smoothstep(_burst.x, _burst.y, need) if _burst.x < 9.0 else 0.0; var on := (1.0 - smoothstep(_s_until.x, _s_until.y, v)) * (0.0 if _held else 1.0) * (1.0 - burst); _on[i] += (on - _on[i]) * _k[3]
	var power := smoothstep(0.35, 0.75, need) if _sails else clampf(_p_lo + 0.55 * maxf(need, 0.5 * tipped), _p_lo, _p_hi); _power[i] += (power * (1.0 - whim) - _power[i]) * _k[4]
	var s_hz := minf(_s_hz.x + _s_hz.y * maxf(u, 0.6 * need), _s_hz.z) * rate; _stroke[i] = s_hz; var stroke := s_hz * dt * (_power[i] if _sails else 1.0); _oar[i] = fposmod(_oar[i] + stroke, 1.0)
	_stop[i] += (clampf(-gain / 8.0, 0.0, 1.0) * smoothstep(0.1, 0.5, u + 0.3) - _stop[i]) * _k[5 if -gain > 1.0 else 6]
	if waves > 0.0:
		var ron := (1.0 - smoothstep(_r_until.x, _r_until.y, v)) * (1.0 - burst); _laid[i] += (1.0 - ron - _laid[i]) * _k[4]; _ray_p[i] += (ron * clampf(0.6 + 0.4 * need, 0.6, 1.1) - _ray_p[i]) * _k[4]
		if box > 0.0: var w := _whim * sin(1.3 * _t[i] + 2.7 * _own[i]); rate *= (1.0 + w) / (1.0 + whim); _ray_p[i] *= 1.0 - 0.8 * w * _k[4]      # (its fins are not geared together: each pair comes and goes by itself)
		var way := clampf((v + 0.12) / 0.08, -1.0, 1.0); _ray[i] = fposmod(_ray[i] + TAU * minf(_r_hz.x + _r_hz.y * u, _r_hz.z) * rate * way * dt, TAU)      # (it backs up on a wave that runs forward)
	var U := clampf(maxf(v, need * _u_rec), _u_min, 6.0); var f := _f_rec * (_c + U) / (_c + _u_rec) * _hz * clampf(0.35 + 0.65 * need, 0.35, 1.15)
	if _with and share < 0.95: f = s_hz * lerpf(1.0, f / maxf(s_hz, 0.1), q)      # (a clownfish's tail wags with its rowing)
	else: f = lerpf(_rest_hz, f, smoothstep(_rest, _rest + 0.25, _tail[i]))
	return Vector3(TAU * f * rate * dt, U, _tail[i])

## The same for a fish too far off for its side fins and rays to be seen: its tail alone, for about half the work. What it leaves alone stands still until the fish is near again.
func far(i: int, dt: float, v: float, gain: float, rate: float, st: float) -> Vector3:
	var push := gain + DRAG * v * absf(v); if v < 0.0: push = -push
	var want := minf(sqrt(maxf(push, 0.0) / EASY), 2.2); _need[i] += (want - _need[i]) * _k[0]; var need := _need[i]
	var q := smoothstep(_at.x, _at.y, v); var share := lerpf(lerpf(_share.x, _share.y, q), 1.0, minf(2.0 * st, 1.0)) if v > -0.05 else 0.0
	_tail[i] += (clampf(need * share * _amp * (1.0 + 0.5 * st), _rest, _most) - _tail[i]) * _k[2]; var t := _tail[i]
	var U := clampf(maxf(v, need * _u_rec), _u_min, 6.0); var f := _f_rec * (_c + U) / (_c + _u_rec) * _hz * clampf(0.35 + 0.65 * need, 0.35, 1.15)
	return Vector3(TAU * lerpf(_rest_hz, f, smoothstep(_rest, _rest + 0.25, t)) * rate * dt, U, t)

## A fish in a shell steers with its tail: it lies over to the inner side of the turn, behind the turning body, up to a right angle (Walker 2000; Boute 2020), and beats straight when it drives. How sharply the
## joint behind the shell is bent (1 / body length, as a turn's bend); yaw = how fast it turns (rad/s).
func rudder(i: int, yaw: float) -> float:
	_spin[i] += (absf(yaw) - _spin[i]) * _k[4]; _yawed[i] += (yaw - _yawed[i]) * _k[3]; var to := clampf(-yaw * _rud.x, -_rud.y, _rud.y) * (1.0 - minf(_tail[i], 1.0))
	if drift.z > 0.0: var a := TAU * drift.z * _t[i]; to = clampf(to + TRIM * _rud.y * (0.6 * sin(1.3 * a + 2.0 * _own[i]) + 0.4 * sin(3.1 * a)) * (1.0 - minf(_tail[i], 1.0)) * (1.0 - smoothstep(0.6, 2.0, absf(_v[i]))), -_rud.y, _rud.y)      # (one that hangs trims with it all the time)
	_rudder[i] += (to - _rudder[i]) * _k[3]; return _rudder[i] / JOINT

## What the strokes do to the whole fish: they swing its nose to its side and up and roll it (rad), and lift it (body lengths). `sways` = this species' do any of it. beat = where its tail's beat stands (rad).
func thrown(i: int, beat := 0.0) -> Vector4:
	var w: Vector4; var on := _on[i] * show[i]; var p := _power[i]; var a := TAU * _oar[i]; var least := on * minf(p, 1.0); var up_ := 0.0; var rise := 0.0
	if _nod != 0.0 or _heave != 0.0: var b := _turned(_oar[i]); up_ = _nod * on * cos(b); rise = -_heave * p * on * sin(b)
	if _rock.x > 0.0: up_ += _rock.x * sin(TAU * _rock.y * _t[i] + _own[i])
	if _peck.x > 0.0 and _nose[i] < -0.4: var b := maxf(sin(TAU * _peck.y * _t[i] + _own[i]), 0.0); up_ -= _peck.x * b * b * smoothstep(-0.4, -0.8, _nose[i])
	if box > 0.0:      # (a boxfish's back and belly fins beat to one side together, behind its middle: each beat shoves its rear over and its nose the other way, by 1 to 4 % of its length: Hove 2001)
		var shove := _waddle * minf(_ray_p[i], 1.0) * show[i] * sin(_ray[i] + 0.6)
		var turn := _yawed[i] * (_turns.y - _turns.x * on * cos(a) / (TAU * maxf(_stroke[i], 1.0)))      # (its side fins row it round: each stroke a surge, and its nose runs on past where it means to stop and comes back)
		w = Vector4(shove + turn - _recoil * minf(_tail[i], 1.3) * sin(beat), up_, 0.0, rise)      # (the tail swings one way, the box the other)
	else: w = Vector4(_waddle * least * sin(a), up_, _wobble * least * sin(a + 0.8), rise)      # (the roll: it goes over to the side whose fin pushes)
	if drift.z <= 0.0: return w
	var q := TAU * drift.z * _t[i] + _own[i]; var d := show[i] * (1.0 - 0.7 * smoothstep(0.6, 2.0, absf(_v[i]))); var g := drift.x * d
	return w + Vector4(g * (0.6 * sin(0.83 * q + 1.0) + 0.4 * sin(1.91 * q)), g * (0.6 * sin(q) + 0.4 * sin(2.3 * q + 2.0)), 0.7 * g * sin(1.37 * q + 4.0), drift.y * d * (0.65 * sin(1.17 * q + _own[i]) + 0.35 * sin(2.07 * q)))

## A stroke's clock (0 .. 1) as an angle, the downstroke taking `_down` of it: 0 = up, PI = down.
func _turned(o: float) -> float: return PI * o / _down if o < _down else PI + PI * (o - _down) / (1.0 - _down)

## How far each side fin stands off the body (+z one, the other), in strokes of the maker's clip, and how far their tips hang behind; `b` = how the body is bent.
func side(i: int, b: float) -> Vector4:
	var sa := 0.0; var sb := 0.0; var l := _s_rest * (lerpf(0.5, 1.0, smoothstep(0.0, 0.5, _power[i])) if _sails else 1.0); var r := l; var on := _on[i] * show[i]      # (one that sails lays them back between two strokes)
	if not wing and not _held:
		var w := 0.5 * _s_deg * _power[i]; var still := _pause * smoothstep(0.15, 0.5, absf(_v[i])); var y := _yawed[i]; var t := smoothstep(_round.x, _round.y, absf(y)); var e := _apart * sin(0.7 * _t[i] + _own[i])
		# it rows itself round: the outer fin pulls harder; the inner one backs water where both work together, and hardly works where they work in turn
		var back := PI * t if both > 0.5 else 0.0; var ease := 0.35 if both > 0.5 else 0.6
		var pl := _pulled(_oar[i], still) + (back if y < 0.0 else 0.0); var pr := _pulled(fposmod(_oar[i] + e / TAU + (0.0 if both > 0.5 else 0.5), 1.0), still) + (back if y > 0.0 else 0.0)
		var wl := w * (1.0 + t * (0.15 if y > 0.0 else -ease)); var wr := w * (1.0 + t * (0.15 if y < 0.0 else -ease)); var cl := 1.0 - cos(pl); var cr := 1.0 - cos(pr)
		l += wl * cl; r += wr * cr; sa = sin(pl) * lerpf(1.0, minf(cl, 1.0), minf(4.0 * still, 1.0)); sb = sin(pr) * lerpf(1.0, minf(cr, 1.0), minf(4.0 * still, 1.0))      # (before a pause the tips settle, they do not stop dead)
	if not _held: l = lerpf(FOLDED, l, on); r = lerpf(FOLDED, r, on)
	var t := clampf(b, -1.0, 1.0); l += _steer * maxf(t, 0.0) + _brake * _stop[i]; r += _steer * maxf(-t, 0.0) + _brake * _stop[i]
	if _held: return Vector4(l * show[i] / _lift_deg, r * show[i] / _lift_deg, 0.0, 0.0)
	var lag := TIP_LAG * on * _power[i]
	if wing: lag *= sin(_turned(_oar[i])); return Vector4(l / _lift_deg, r / _lift_deg, lag, lag)
	lag *= -0.5 * minf(_s_deg / 60.0, 1.0) * _soft; return Vector4(l / _lift_deg, r / _lift_deg, lag * sa, lag * sb)
## A rowing stroke's clock (0 .. 1) as an angle: out and back in the first 1 - still of it, then both fins wait.
func _pulled(o: float, still: float) -> float: return TAU * minf(o / (1.0 - still), 1.0)
## How fast it turns (rad/s), eased: for its strokes (a fish in a shell tells rudder() instead).
func turns(i: int, yaw: float) -> void: _yawed[i] += (yaw - _yawed[i]) * _k[3]
## How high a wing stands (rad, + = up).
func wings(i: int) -> float: return _on[i] * show[i] * (deg_to_rad(0.5 * _s_deg) * _power[i] * cos(_turned(_oar[i])) - DROOP) if wing else 0.0
## How much farther than they hang its two belly fins stand off now (strokes of the maker's clip).
func belly(i: int) -> float:
	if _belly_deg < 1.0 or show[i] <= 0.0: return 0.0
	var calm := 1.0 - 0.7 * smoothstep(0.6, 2.0, absf(_v[i])); var a := TAU * 2.0 * drift.z * _t[i] + 1.7 * _own[i]
	return show[i] * (BELLY.x * calm * (0.6 * sin(a) + 0.4 * sin(2.3 * a + 1.0)) + BELLY.y * _on[i] * _power[i] * sin(TAU * _oar[i] - 1.2) + BELLY.z * _stop[i]) / _belly_deg
## How far it stands on its side fins when it sits (strokes of the maker's clip).
func props() -> float: return _prop / _lift_deg
var _prop := 42.0         # ESTIMATE (deg)
## The wave on the soft back fin and the belly's: how far a ray leans (rad), where the wave stands (rad; and over its whole turns, times 8, the belly fin's own lean in thousandths of a rad, where the two differ).
func rays(i: int) -> Vector2:
	if waves <= 0.0: return Vector2.ZERO
	var far_ := deg_to_rad(_r_deg) * _ray_p[i] * show[i]; return Vector2(far_, _ray[i]) if _back.x < -1.0 else Vector2(far_ * maxf(maxf(smoothstep(_back.x, _back.y, absf(_v[i])), _back.z), smoothstep(0.6, 1.6, _spin[i])), _ray[i] + 8.0 * floorf(1000.0 * far_))      # (it turns on the spot with both)
## How far the busier of the two leans (rad).
func rays_far(i: int) -> float: return deg_to_rad(_r_deg) * _ray_p[i] * show[i] if waves > 0.0 else 0.0
## The back (spiny, soft), belly and tail fins as this species carries them; w = as any fish would; sit = how far it is seated: the belly fin lies down under it.
## `fast` in its record = how far they lie down (soft, belly) when the tail alone drives it, `open` = how the tail stands when it beats (a boxfish keeps it furled until then).
func carried(w: Color, sit := 0.0, raised := 0.0, i := -1) -> Color:
	if raised > 0.01: w.r = lerpf(w.r, -0.5, raised); w.g = lerpf(w.g, -0.15, raised); w.b = lerpf(w.b, -0.1, raised)
	if sit > 0.0: w.b = lerpf(w.b, 0.95, sit); w.a = lerpf(w.a, 0.45, sit)
	if fold.is_empty(): return w
	var c := Color(w.r, fold.get("soft", w.g), fold.get("belly", w.b), fold.get("tail", w.a))
	if i < 0 or not _furls: return c
	if fold.has("fast"): c.g = lerpf(c.g, fold.fast[0], _laid[i]); c.b = lerpf(c.b, fold.fast[1], _laid[i])
	if fold.has("open"): c.a = lerpf(c.a, fold.open, smoothstep(0.05, 0.45, _tail[i]))
	return c
