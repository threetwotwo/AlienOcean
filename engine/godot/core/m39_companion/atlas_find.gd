## M39 Atlas finds a new species 0.2.0 (companions thread, 28 Dec 2026): what his whole body does from the first glance until he shows her. Engine-free. When and where in play: atlas_meets.gd.
## Gary, 28 Dec 13:37Z: "It should feel like an exciting thing when atlas gets to scan a new species"; 14:37Z, on the first film: "Exciting but still composed. Need to get a good scan. Holographic fish should be formed by rays coming out atlas."
## So since 0.2.0 one feels it in ears and eye, while the body stays in hand: no whole roll, half the speed on the way, and quite steady while the light runs. The rays come out of his eye, the one lens he has.
## Prior work: atlas_mind.gd GO, OPEN, WORK, SHOW (calm study of a coral, kept for what he knows already); atlas_ears.gd (his ears in the water when he hovers). Beats agreed with the garden thread (Cm44), whose light it is.
## Near a shy fish he is careful; what joy he shows comes after, away from it.
##   NOTICE  all stops, ears shoot up one after the other, eye wide, a small start back      TELL  round to her, ears beating, a hop, back to the fish
##   DART    gathers, ears laid back, a smooth bow to the place, brakes with ears spread      HOLD  settles, lids narrow, ears lean to it
##   SCAN    his nose follows the line from its nose to its tail, ears rise with it, nothing shakes      JOY  backs off and rises, ears open wide, head a little to one side      SHOW  hands out, looks at the place between them while his eye's rays form the fish there (cast 0 .. 1), then up to her, happy, ears bouncing twice
## start(from, face, fish, her, place, show, ears): from = where he is, face = the way he looks; fish = {pos, head (unit), long (m)}; her = her eyes; place = where he scans from (clear water, atlas_mind.gd _place finds one); show = where he shows it to her
## step(dt, fish, her): both may move on   -> xform, blade[i] (up, back, degrees), bend[i], lids, eye (yaw, pitch, rad), arms, show_, scan (0 .. 1 along the fish, -1 = no light), cast (0 .. 1 how much of the fish of light his rays have formed, -1 = none yet), cast_at (where, world), beat and t (s in it)
extends RefCounted
const Ears := preload("res://core/m39_companion/atlas_ears.gd")
enum {NOTICE, TELL, DART, HOLD, SCAN, JOY, SHOW}
const LASTS := [0.60, 0.95, 1.55, 0.70, 4.00, 1.30, INF]      # s; for SCAN scan_s counts
const H := 1.0 / 120.0

var cast := -1.0; var cast_at := Vector3.ZERO; const CAST_FROM := 0.95; const CAST_S := 2.5      # s after SHOW begins until his rays start; s they take
var scan_s := 4.0
var show_look := Vector3.INF      # a point his eye keeps to while he shows, instead of cast_at (the light's own file may move the fish); INF = none
var joy_at := Vector3.INF; var bow := Vector3.INF      # set them before start() where rock is near: the place he rolls at (else 0.3 m farther from the fish and 0.3 m up), and how far his swift way swings out from the straight one (m; else to the side and up)
var carry := Vector3.ZERO; var carry_to := Vector3.ZERO      # how far the animal has drifted on since the start: he goes along, softly (atlas_meets.gd says how far)
var push := Vector3.ZERO          # m/s2, what his props do
var xform := Transform3D.IDENTITY; var pos := Vector3.ZERO; var vel := Vector3.ZERO
var blade := [Vector2.ZERO, Vector2.ZERO]; var bend := [0.0, 0.0]; var lids := Vector2(8, 4); var eye := Vector2.ZERO; var arms := 0.0; var show_ := 0.0; var spin := 5.0
var scan := -1.0; var beat := NOTICE; var t := 0.0; var all := 0.0      # s in this beat, s in all
var _from := Vector3.ZERO; var _place := Vector3.ZERO; var _show := Vector3.ZERO; var _off := Vector3.UP; var _left := 0.0
var _yaw := 0.0; var _yv := 0.0; var _pitch := 0.0; var _pv := 0.0; var _roll := 0.0; var _rv := 0.0; var _b := [Vector2.ZERO, Vector2.ZERO]; var _bv := [Vector2.ZERO, Vector2.ZERO]; var _tip := [0.0, 0.0]; var _lid := Vector2(8, 4)

func start(from: Vector3, face: Vector3, fish: Dictionary, her: Vector3, place: Vector3, show: Vector3, ears := []) -> void:
	_from = from; pos = from; vel = Vector3.ZERO; _place = place; _show = show; beat = NOTICE; t = 0.0; all = 0.0; _left = 0.0; carry = Vector3.ZERO; carry_to = Vector3.ZERO; scan = -1.0; cast = -1.0; arms = 0.0; show_ = 0.0
	_yaw = atan2(-face.x, -face.z); _pitch = asin(clampf(face.normalized().y, -1.0, 1.0)); _yv = 0.0; _pv = 0.0; _roll = 0.0; _rv = 0.0
	for i in 2: _b[i] = ears[i] if ears.size() == 2 else Vector2(3, 0); _bv[i] = Vector2.ZERO
	var away: Vector3 = place - fish.pos; away.y = 0.0; _off = away.normalized() * 0.30 + Vector3.UP * 0.32      # the joy's place, away from the fish and up
	if joy_at.is_finite(): _off = joy_at - place
	_turned(Vector3(0, 0, -1)); _out()

func step(dt: float, fish: Dictionary, her: Vector3) -> void:
	_left += dt
	while _left >= H - 1e-7: _left -= H; _tick(fish, her)
	_out()

func place() -> Vector3: return _place + carry
func joy() -> Vector3: return _place + carry + _off
## where he shows it: may be set as late as his joy, for by then she may stand elsewhere
func show_at(p: Vector3) -> void: _show = p
func yaw() -> float: return _yaw
func yaw_v() -> float: return _yv
func pitch() -> float: return _pitch
func roll() -> float: return _roll
func lasts(b: int) -> float: return scan_s if b == SCAN else LASTS[b]
static func _bow(u: float) -> float: return u * u * u * (u * (u * 6.0 - 15.0) + 10.0)
static func _pull(x: float, v: float, goal: float, w: float, damp: float) -> float: return (goal - x) * w * w - v * 2.0 * damp * w

func _tick(fish: Dictionary, her: Vector3) -> void:
	t += H; all += H; carry += (carry_to - carry) * (1.0 - exp(-H / 0.5))
	if t >= lasts(beat): t -= lasts(beat); beat += 1
	var u := clampf(t / lasts(beat), 0.0, 1.0) if beat != SHOW else 0.0; var f: Vector3 = fish.pos; var on: Vector3 = f; var goal := _from; var w := 13.0; var damp := 0.9
	var to_f := (f - _from).normalized(); var e := [Vector2(3, 0), Vector2(3, 0)]; var ew := 11.0; var ed := 0.62; var tip := 0.0; var lid := Vector2(8, 4); var lean := 0.0; var turn := 10.0
	match beat:
		NOTICE:      # the start back is over in a fifth of a second, then nothing moves
			goal = _from - to_f * 0.075 + Vector3.UP * 0.025; w = 17.0; e = [Vector2(70, -10), Vector2(62, -10) if t > 0.11 else _b[1]]; ew = 24.0; ed = 0.55; lid = Vector2(0, 0); turn = 13.0
		TELL:
			var hop := sin(PI * clampf((t - 0.16) / 0.40, 0.0, 1.0)); goal = _from + Vector3.UP * 0.055 * hop; w = 14.0; damp = 0.9; turn = 10.5
			on = her if t < 0.56 else f; e = [Vector2(56, 0), Vector2(56, 0)]; ew = 20.0; lid = Vector2(1, 3)
		DART:
			var back := 0.05 * sin(PI * clampf(t / 0.30, 0.0, 1.0)); var k := _bow(clampf((t - 0.12) / 1.28, 0.0, 1.0)); var side := to_f.cross(Vector3.UP).normalized(); var mid := (_from + _place) * 0.5 + (bow if bow.is_finite() else side * 0.22 + Vector3.UP * 0.20)
			goal = _from.lerp(mid, k).lerp(mid.lerp(place(), k), k) - to_f * back; w = 20.0; damp = 0.95; var brake := smoothstep(0.80, 1.08, t); ew = 15.0; ed = 0.75
			for i in 2: e[i] = Vector2(26, 64).lerp(Vector2(71, -12), brake)
			tip = 12.0 * brake; lid = Vector2(8, 5)
		HOLD: goal = place(); w = 12.0; e = [Vector2(38, -11), Vector2(52, -11)]; ew = 10.0; ed = 0.8; lid = Vector2(27, 17); on = f + (fish.head as Vector3) * fish.long * 0.5 * u
		SCAN:
			scan = u; on = f + (fish.head as Vector3) * fish.long * (0.5 - u); goal = place() + (fish.head as Vector3) * fish.long * (0.5 - u) * 0.25; w = 8.0; damp = 1.0; ew = 9.0; ed = 0.9
			e = [Vector2(lerpf(38, 66, u), -10), Vector2(lerpf(52, 69, u), -10)]; lid = Vector2(27, 17).lerp(Vector2(2, 3), smoothstep(0.35, 1.0, u))
		JOY:
			scan = -1.0; goal = place() + _off * _bow(clampf(t / 1.05, 0.0, 1.0)); w = 13.0; on = f if t < 0.34 else her; turn = 7.0; var glad := smoothstep(0.30, 0.62, t)
			lean = 0.26 * sin(PI * clampf((t - 0.40) / 0.85, 0.0, 1.0)); for i in 2: e[i] = Vector2(66, -10).lerp(Vector2(71, 2), glad)
			ew = 14.0; ed = 0.6; tip = 20.0 * glad; lid = Vector2(3, 6).lerp(Vector2(20, 22), glad)
		SHOW:
			var calm := smoothstep(0.6, 2.2, t); goal = joy().lerp(_show, _bow(clampf(t / 1.1, 0.0, 1.0))) + Vector3(0.008 * Ears.wander(t * 1.1, 51.0), 0.014 * Ears.wander(t * 1.6, 52.0), 0.008 * Ears.wander(t * 1.0, 53.0)) * calm; w = 13.0; damp = 1.0; turn = 9.0
			var out := her - _show; out.y = 0.0; cast_at = _show + out.normalized() * 0.46 + Vector3.DOWN * 0.13; cast = clampf((t - CAST_FROM) / CAST_S, 0.0, 1.0) if t >= CAST_FROM else -1.0
			var done := t - CAST_FROM - CAST_S; on = (show_look if show_look.is_finite() else cast_at) if t > 0.55 and done < 0.15 else her; var proud := smoothstep(0.1, 0.4, done)      # eye on his work, then up to her: do you see it?
			for i in 2:
				var life := (4.0 * Ears.wander(t * 2.0, 54.0 + 3.0 * i) + 6.0 * pow(maxf(0.0, sin(t * 1.45 + 0.9 * i)), 8.0)) * calm; var twice := absf(sin(PI * 1.8 * done - 0.3 * i)) * smoothstep(0.05, 0.2, done) * smoothstep(1.3, 1.0, done)
				e[i] = Vector2(lerpf(40, 50, proud) + 16.0 * twice + life, 2 + 3.0 * Ears.wander(t * 1.7, 61.0 + i) * calm)
			ew = 15.0; ed = 0.65; tip = -26.0 * proud; lid = Vector2(5, 5).lerp(Vector2(22, 26), proud)
	arms = clampf(arms + (H / 1.2 if beat == SHOW or beat == JOY and t > 0.7 else -H / 0.8), 0.0, 1.0); show_ += ((1.0 if beat == SHOW else 0.0) - show_) * (1.0 - exp(-H / 0.25))
	# where he is
	var a := (goal - pos) * w * w - vel * 2.0 * damp * w; vel += a * H; pos += vel * H; push = a; spin += (5.0 + minf(5.5 * a.length(), 40.0) - spin) * (1.0 - exp(-H / 0.12))
	# where he looks: the eye first, the body after it; he leans into what he does
	var l := on - pos; var yt := atan2(-l.x, -l.z); var pt := clampf(atan2(l.y, Vector2(l.x, l.z).length()), -1.15, 0.75); var fwd := Vector3(-sin(_yaw), 0, -cos(_yaw)); var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	_yv += _pull(0.0, _yv, wrapf(yt - _yaw, -PI, PI), turn, 0.78) * H; _yaw += _yv * H
	_pv += _pull(_pitch, _pv, pt - clampf(a.dot(fwd) * 0.010, -0.30, 0.30), turn, 0.75) * H; _pitch += _pv * H
	_rv += _pull(_roll, _rv, clampf(_yv * 0.04 - a.dot(right) * 0.010, -0.30, 0.30) + lean, 9.0, 0.85) * H; _roll += _rv * H
	_turned(l)
	_lid += (lid - _lid) * (1.0 - exp(-H / 0.055))
	for i in 2:
		_bv[i] += ((e[i] - _b[i]) * ew * ew - _bv[i] * 2.0 * ed * ew) * H; _b[i] += _bv[i] * H
		_tip[i] += (tip - clampf(_bv[i].x * 0.05, -22.0, 22.0) - _tip[i]) * (1.0 - exp(-H / 0.06))

func _turned(l: Vector3) -> void:
	xform = Transform3D(Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, _pitch) * Basis(Vector3.BACK, _roll), pos)
	var q := xform.basis.inverse() * l
	eye += (Vector2(clampf(atan2(-q.x, -q.z), -0.20, 0.20), clampf(asin(clampf(q.normalized().y, -1.0, 1.0)), -0.16, 0.16)) - eye) * (1.0 - exp(-H / 0.05))

## what lies over the springs: his call to look (ears beating), the tremble while he holds back, a wink of the eyelids
func _out() -> void:
	var beats := smoothstep(0.02, 0.12, t) * smoothstep(0.66, 0.50, t) if beat == TELL else 0.0; var held := 0.35 * smoothstep(0.3, 0.0, t) if beat == SCAN else 0.35 if beat == HOLD else 0.0
	for i in 2:
		var b := 9.0 * beats * sin(TAU * 4.6 * t + 0.5 * i); var s := held * Ears.wander(all * 38.0, 41.0 + 6.0 * i)
		blade[i] = Vector2(clampf(_b[i].x + b + 0.7 * s, -1.5, 76.0), clampf(_b[i].y + 0.4 * s, -14.0, 70.0)); bend[i] = clampf(_tip[i] + 7.0 * beats * sin(TAU * 4.6 * t + 0.5 * i - 1.2) + 2.6 * s, -34.0 if blade[i].x > 14.0 else -2.0, 30.0)
	var shut := maxf(sin(PI * clampf((t - 0.30) / 0.15, 0.0, 1.0)) if beat == TELL else 0.0, sin(PI * clampf((t - CAST_FROM - CAST_S - 0.12) / 0.17, 0.0, 1.0)) if beat == SHOW else 0.0); lids = _lid.lerp(Vector2(74, 22), shut)
