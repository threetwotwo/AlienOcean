## Gait 0.1.0 (fish movement thread, 28 Dec 2026; Gary: "Fish should be able to be identified by its movement alone, each should carry its own motion fingerprint"): which fins carry a fish, and how
## it holds itself while they do. Until now one law drew them all: the tail beat, the side fins rowed when slow. A species' record (core/m31_school/gaits.json `body`) says what really drives it:
##   the tail      share: of the push the fish needs, from slow to fast (`at`, body lengths a second); hz, amp: against its own export's beat; rest, rest_hz: what it does when nothing is asked of it
##   the side fins way: "row" (out and back, together or in turn), "flap" (up and down like wings), "held"; hz: [standing, more per BL/s, most]; deg: the whole stroke; rest: how far they stand off
##   the rays      of the soft back fin and the belly's: a wave that runs back along both (a triggerfish), forward when it backs up
## Nothing here beats by the clock alone: need = the push the water and the gain of speed ask for, shared out between the fins, so a fish works when it speeds up and lies still in a glide.
## school_node.gd asks once a frame (move), on any core: it only touches fish i's own places. head_motion.gd asks for the fins of the fish that are drawn near.
extends RefCounted

const DRAG := 0.45            # as head_motion.gd DRAG (1 / BL)
const EASY := 0.65            # as tools/fish_course.gd: the thrust (BL/s2) of a tail that swings its measured swing at the record's cruise of about 1.2 lengths a second
const FOLDED := 5.0           # DEFAULT (deg): a side fin at rest on the body
const WHIM := 0.16            # DEFAULT, ESTIMATE: how much its strokes come and go of themselves, quicker and smaller, slower and wider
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
var _share := Vector2.ONE; var _at := Vector2(0, 1); var _hz := 1.0; var _amp := 1.0; var _most := 1.6; var _rest := 0.05; var _rest_hz := 0.5; var _with := false
var _s_hz := Vector3.ZERO; var _s_deg := 0.0; var _s_rest := 0.0; var _s_until := Vector2(1e3, 2e3); var _down := 0.5; var _steer := 0.0; var _brake := 0.0; var _sails := false; var _held := false; var _p_lo := 0.45; var _p_hi := 1.15
var _r_hz := Vector3.ZERO; var _r_deg := 0.0; var _r_until := Vector2(1e3, 2e3)
var _whim := WHIM; var _heave := 0.0; var _nod := 0.0; var _waddle := 0.0; var _wobble := 0.0; var _rock := Vector2.ZERO; var _peck := Vector2.ZERO
var sways := false; var plain := true      # do its strokes move the body; does it carry its other fins as any fish would
var _k := PackedFloat64Array([0, 0, 0, 0, 0, 0, 0])      # this frame's easing: 1 - exp(-dt x EASE)
const EASE := [14.0, 9.0, 12.0, 7.0, 6.0, 18.0, 3.5]
var _lift_deg := 10.0; var _f_rec := 2.0; var _c := 1.0; var _u_rec := 1.2; var _u_min := 1.45
var up := PackedFloat64Array()      # 0 .. 1: its back fin stands up; `raise` = it is to (school_node.gd, from its journey)
var raise := PackedByteArray()
var show := PackedFloat64Array()    # 0 .. 1: how much of its fins' own strokes is drawn (school_node.gd: the fish nearest the eye; the others keep the tail, the turn and the way they go)
var _need := PackedFloat64Array(); var _tail := PackedFloat64Array(); var _power := PackedFloat64Array(); var _oar := PackedFloat64Array(); var _on := PackedFloat64Array(); var _stop := PackedFloat64Array()
var _ray := PackedFloat64Array(); var _ray_p := PackedFloat64Array(); var _own := PackedFloat64Array(); var _nose := PackedFloat64Array(); var _t := PackedFloat64Array()

func _init(b: Dictionary, swim: Dictionary, n: int, seed_ := 1) -> void:
	head = b.head; turn_max = b.turn_max; speed = b.speed; bank = b.bank; bank_cap = b.bank_cap; bend = b.bend; sway = b.sway; fold = b.get("fold", {})
	var t: Dictionary = b.tail; _share = Vector2(t.share[0], t.share[1]); _at = Vector2(t.at[0], t.at[1]); _hz = t.hz; _amp = t.amp; _rest = t.rest; _most = float(t.get("most", 1.6)); _rest_hz = float(t.get("rest_hz", 0.5)); _with = t.has("with_side")
	var s: Dictionary = b.side; wing = s.way == "flap"; _held = s.way == "held"; _s_hz = Vector3(s.hz[0], s.hz[1], s.hz[2]); _s_deg = s.deg; _s_rest = s.rest; both = float(s.get("both", 1)); _down = float(s.get("down", 0.5)); _steer = s.steer; _brake = s.brake; _sails = s.has("sails")
	var u: Array = s.get("until", t.at if float(t.share[0]) < 0.9 else [1e3, 2e3]); _s_until = Vector2(u[0], u[1])
	if b.has("rays"): var r: Dictionary = b.rays; _r_hz = Vector3(r.hz[0], r.hz[1], r.hz[2]); _r_deg = r.deg; waves = r.waves; var ru: Array = r.get("until", [1e3, 2e3]); _r_until = Vector2(ru[0], ru[1])
	_whim = float(b.get("whim", WHIM)); _heave = float(b.get("heave", 0.0)); _nod = deg_to_rad(float(b.get("nod", 0.0))); _waddle = deg_to_rad(float(b.get("waddle", 0.0))); _wobble = deg_to_rad(float(b.get("wobble", 0.0)))
	bend_most = float(b.get("bend_most", bend_most)); front = float(b.get("front", 0.6)); stiff = float(b.get("stiff", 1.0)); var pw: Array = s.get("power", [0.45, 1.15]); _p_lo = pw[0]; _p_hi = pw[1]
	if b.has("rock"): _rock = Vector2(deg_to_rad(b.rock[0]), b.rock[1])
	if b.has("peck"): _peck = Vector2(deg_to_rad(b.peck[0]), b.peck[1])
	plain = fold.is_empty(); sways = _waddle != 0.0 or _wobble != 0.0 or _nod != 0.0 or _heave != 0.0 or _rock.x > 0.0 or _peck.x > 0.0
	var st = swim.get("head_motion", {}).get("fan_strokes", swim.get("fan_strokes", {})); if st is Dictionary: _lift_deg = maxf(float(st.get("pectoral", {}).get("lift_deg", 10.0)), 1.0)
	var law: Dictionary = swim.get("beat_law", {}); _f_rec = float(law.get("f_rec_Hz", 2.0)); _c = float(law.get("c_BLps", 1.0)); _u_rec = float(law.get("U_rec_BLps", 1.2)); _u_min = float(swim.get("steady", {}).get("U_min_BLps", 1.0))
	for a in [_need, _tail, _power, _oar, _on, _stop, _ray, _ray_p, _own, _nose, _t, up, show]: a.resize(n)
	raise.resize(n)
	for i in n: _oar[i] = fposmod(i * 0.618034 + seed_ * 0.37, 1.0); _ray[i] = TAU * fposmod(i * 0.382 + 0.1, 1.0); _own[i] = TAU * fposmod(i * 0.754877, 1.0); _t[i] = fposmod(i * 0.569, 1.0) * 10.0

## Once a frame, before move().
func tick(dt: float) -> void:
	for j in 7: _k[j] = 1.0 - exp(-dt * EASE[j])

## Fish i for dt seconds: v = its speed, gain = how fast that grows (BL/s2), rate = its own pace (about 1), st = how frightened, nose = how far its journey has it tipped (rad).
## Returns how far its tail's beat goes on (rad), the speed its wave is drawn for, how wide it swings (x the export's own).
func move(i: int, dt: float, v: float, gain: float, rate: float, st: float, nose: float) -> Vector3:
	var push := gain + DRAG * v * absf(v); if v < 0.0: push = -push
	var want := minf(sqrt(maxf(push, 0.0) / EASY), 2.2); _need[i] += (want - _need[i]) * _k[0]; var need := _need[i]; _t[i] += dt; var whim := _whim * sin(1.9 * _t[i] + _own[i]); rate *= 1.0 + whim      # (no two strokes are alike)
	var tipped := smoothstep(0.35, 0.7, absf(nose))      # (to hang nose down or nose up it works against its own swim bladder: a fish at a rock is never still)
	_nose[i] = nose; up[i] += (raise[i] - up[i]) * _k[1]
	var u := absf(v); var q := smoothstep(_at.x, _at.y, maxf(v, 0.0)); var share := lerpf(lerpf(_share.x, _share.y, q), 1.0, clampf(2.0 * st, 0.0, 1.0)); if v < -0.05: share = 0.0
	var a := clampf(need * share * _amp * (1.0 + 0.5 * st) * (1.0 - whim), _rest * (1.0 + TIPPED * tipped), _most); _tail[i] += (a - _tail[i]) * _k[2]
	var on := (1.0 - smoothstep(_s_until.x, _s_until.y, v)) * (0.0 if _held else 1.0); _on[i] += (on - _on[i]) * _k[3]
	var power := smoothstep(0.35, 0.75, need) if _sails else clampf(_p_lo + 0.55 * maxf(need, 0.5 * tipped), _p_lo, _p_hi); _power[i] += (power * (1.0 - whim) - _power[i]) * _k[4]
	var s_hz := minf(_s_hz.x + _s_hz.y * maxf(u, 0.6 * need), _s_hz.z) * rate; var stroke := s_hz * dt * (_power[i] if _sails else 1.0); _oar[i] = fposmod(_oar[i] + stroke, 1.0)
	_stop[i] += (clampf(-gain / 8.0, 0.0, 1.0) * smoothstep(0.1, 0.5, u + 0.3) - _stop[i]) * _k[5 if -gain > 1.0 else 6]
	if waves > 0.0:
		var ron := 1.0 - smoothstep(_r_until.x, _r_until.y, v); _ray_p[i] += (ron * clampf(0.6 + 0.4 * need, 0.6, 1.1) - _ray_p[i]) * _k[4]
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

## What the strokes do to the whole fish: they swing its nose to its side and up and roll it (rad), and lift it (body lengths). `sways` = this species' do any of it.
func thrown(i: int) -> Vector4:
	var on := _on[i] * show[i]; var p := _power[i]; var a := TAU * _oar[i]; var least := on * minf(p, 1.0); var up_ := 0.0; var rise := 0.0
	if _nod != 0.0 or _heave != 0.0: var b := _turned(_oar[i]); up_ = _nod * on * cos(b); rise = -_heave * p * on * sin(b)
	if _rock.x > 0.0: up_ += _rock.x * sin(TAU * _rock.y * _t[i] + _own[i])
	if _peck.x > 0.0 and _nose[i] < -0.4: var b := maxf(sin(TAU * _peck.y * _t[i] + _own[i]), 0.0); up_ -= _peck.x * b * b * smoothstep(-0.4, -0.8, _nose[i])
	return Vector4(_waddle * least * sin(a), up_, _wobble * least * sin(a + 0.8), rise)      # (the roll: it goes over to the side whose fin pushes)

## A stroke's clock (0 .. 1) as an angle, the downstroke taking `_down` of it: 0 = up, PI = down.
func _turned(o: float) -> float: return PI * o / _down if o < _down else PI + PI * (o - _down) / (1.0 - _down)

## How far each side fin stands off the body (+z one, the other), in strokes of the maker's clip, and how far their tips hang behind; `b` = how the body is bent.
func side(i: int, b: float) -> Vector4:
	var sa := 0.0; var sb := 0.0; var l := _s_rest * (lerpf(0.5, 1.0, smoothstep(0.0, 0.5, _power[i])) if _sails else 1.0); var r := l; var on := _on[i] * show[i]      # (one that sails lays them back between two strokes)
	if not wing and not _held:
		var a := TAU * _oar[i]; var w := 0.5 * _s_deg * _power[i]; var c := w * cos(a); sa = sin(a); l += w - c
		if both > 0.5: r += w - c; sb = sa
		else: r += w + c; sb = -sa
	if not _held: l = lerpf(FOLDED, l, on); r = lerpf(FOLDED, r, on)
	var t := clampf(b, -1.0, 1.0); l += _steer * maxf(t, 0.0) + _brake * _stop[i]; r += _steer * maxf(-t, 0.0) + _brake * _stop[i]
	if _held: return Vector4(l * show[i] / _lift_deg, r * show[i] / _lift_deg, 0.0, 0.0)
	var lag := TIP_LAG * on * _power[i]
	if wing: lag *= sin(_turned(_oar[i])); return Vector4(l / _lift_deg, r / _lift_deg, lag, lag)
	lag *= -0.5 * minf(_s_deg / 60.0, 1.0); return Vector4(l / _lift_deg, r / _lift_deg, lag * sa, lag * sb)
## How high a wing stands (rad, + = up).
func wings(i: int) -> float: return _on[i] * show[i] * (deg_to_rad(0.5 * _s_deg) * _power[i] * cos(_turned(_oar[i])) - DROOP) if wing else 0.0
## How far it stands on its side fins when it sits (strokes of the maker's clip).
func props() -> float: return _prop / _lift_deg
var _prop := 42.0         # ESTIMATE (deg)
## The wave on the soft back fin and the belly's: how far a ray leans (rad), where the wave stands (rad).
func rays(i: int) -> Vector2: return Vector2(deg_to_rad(_r_deg) * _ray_p[i] * show[i], _ray[i]) if waves > 0.0 else Vector2.ZERO
## The back (spiny, soft), belly and tail fins as this species carries them; w = as any fish would; sit = how far it is seated: the belly fin lies down under it.
func carried(w: Color, sit := 0.0, raised := 0.0) -> Color:
	if raised > 0.01: w.r = lerpf(w.r, -0.5, raised); w.g = lerpf(w.g, -0.15, raised); w.b = lerpf(w.b, -0.1, raised)
	if sit > 0.0: w.b = lerpf(w.b, 0.95, sit); w.a = lerpf(w.a, 0.45, sit)
	if fold.is_empty(): return w
	return Color(w.r, fold.get("soft", w.g), fold.get("belly", w.b), fold.get("tail", w.a))
