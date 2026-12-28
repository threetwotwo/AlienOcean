## M09 What the driver's hands work: lever, stick and lamp switch as things with weight 0.1.0 (thread "Design and build the ships", 28 Dec 2026). Engine-free.
## Gary: "real life handles/sticks that carry weight and are responsive"; "Lever and stick". The ship answers in the same tick as ever; this is what the hand and the eye feel of it: each thing has a mass on a spring, so it starts at
## once, runs a little past where it is sent and settles; the lever sits in a notch when nothing is asked, has a gate before full power, and trembles with the push; the switch goes over its middle by itself and hits its stop.
## Prior work: Apollo's two hand controllers (left hand moves the craft, right hand turns it; about 10 degrees each way); Thalassa v20.19 core/ik-rig.js (its handles followed the keys without weight).
##   h.step(dt, {push: Vector3 right, up, ahead -1..1, boost, turn: Vector2 left, up -1..1, lamps: bool, finger: bool, knock: Vector3})
##   h.lever: Vector3 (rad ahead, rad to the right, m up)   h.stick: Vector2 (rad ahead, rad to the left)   h.lamp: -1..1   h.felt: [[name, strength]], what the pad lets her fingers feel; the caller empties it
extends RefCounted
const AHEAD := 0.23; const GATE := 0.275; const FULL := 0.32; const SIDE := 0.14; const LIFT := 0.012      # rad the lever goes ahead and back, where the gate stands, full power behind it; rad aside; m up and down
const STICK := 0.185      # rad: 10.6 degrees to its soft stop
const NOTCH := 0.022      # rad: so wide is the notch in the middle
const LEVER := [17.0, 0.62]; const HAND := [23.0, 0.66]; const SWITCH := 42.0      # how quick (rad/s) and how damped each is; the switch
var lever := Vector3.ZERO; var stick := Vector2.ZERO; var lamp := 1.0; var felt := []
var _lv := Vector3.ZERO; var _sv := Vector2.ZERO; var _pv := 0.0; var _was := 0; var _past := false; var _t := 0.0

func step(dt: float, q: Dictionary) -> void:
	if dt <= 0.0: return
	var push: Vector3 = q.get("push", Vector3.ZERO); var turn: Vector2 = (q.get("turn", Vector2.ZERO) as Vector2).limit_length(1.0); var boost: bool = q.get("boost", false) and push.length() > 0.1; var knock: Vector3 = q.get("knock", Vector3.ZERO)
	var to := Vector3(push.z * (FULL if boost else AHEAD), push.x * SIDE, push.y * LIFT)
	_lv += Vector3(-knock.z, knock.x, 0) * 9.0; _sv += Vector2(knock.z, -knock.x) * 7.0      # a knock runs through them into her hands
	var n := maxi(1, ceili(dt / 0.006)); var h := dt / n; var wants: float = 1.0 if q.get("lamps", true) else -1.0
	for i in n:
		_t += h
		var w: float = LEVER[0]; var a := (to - lever) * w * w - _lv * 2.0 * LEVER[1] * w
		if absf(to.x) < 0.01 or absf(lever.x) < NOTCH: a.x -= sin(clampf(lever.x / NOTCH, -1.0, 1.0) * PI) * 9.0      # the notch holds it for a moment, then lets go; coming back it draws it in
		if absf(lever.x) > GATE - 0.03 and absf(lever.x) < GATE + 0.03: a.x -= sin((absf(lever.x) - GATE) / 0.03 * PI) * 9.0 * signf(lever.x)      # the gate: over it with a push
		_lv += a * h; lever += _lv * h
		var s: float = HAND[0]; var rest := Vector2(-turn.y, turn.x) * STICK; _sv += ((rest - stick) * s * s - _sv * 2.0 * HAND[1] * s) * h; stick += _sv * h
		var over := stick.length() - STICK * 1.12
		if over > 0.0: stick -= stick.normalized() * over; _sv *= 0.5      # its rubber stop
		# the switch: two places it likes to be in; her finger takes it over the middle, then it goes by itself and bounces off its stop
		var f := (lamp - lamp * lamp * lamp) * SWITCH * SWITCH - _pv * 0.55 * SWITCH
		if lamp * wants < 0.05: f += wants * SWITCH * SWITCH * 0.75
		_pv += f * h; lamp += _pv * h
		if absf(lamp) > 1.0 and lamp * _pv > 0.0:
			if absf(_pv) > 6.0: felt.append(["interact", clampf(absf(_pv) / 30.0, 0.3, 1.0)])
			lamp = signf(lamp); _pv *= -0.28
	var side := 0 if absf(lever.x) < NOTCH else int(signf(lever.x))
	if side != _was: felt.append(["hold_tick", 0.7 if side == 0 else 0.45]); _was = side
	var past := absf(lever.x) > GATE
	if past != _past: felt.append(["hold_tick", 1.0]); _past = past
## what the push itself does to the lever: a fine tremble, stronger past the gate
func shiver(hard: float) -> float: return sin(_t * 71.0) * 0.0014 * hard + sin(_t * 113.0) * 0.0008 * hard
func rests() -> void: lever = Vector3.ZERO; stick = Vector2.ZERO; _lv = Vector3.ZERO; _sv = Vector2.ZERO; _was = 0; _past = false
