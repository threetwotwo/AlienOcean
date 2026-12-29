## M09 how the small ship moves its parts 0.1.0 (thread "Design and build the ships", 27 Dec 2026; Gary: "figure out how the engines should work/steer and how the flashlight would work too with the ball. one unified system working seamlessly with
## one another", then "Refine the tail"). Engine-free; adapters/godot/vessel_rig.gd turns the drawn parts by what stands here.
## One order in every move: the LAMPS go where she looks, the ENGINES where she pushes, the heavy hull comes after, the TAIL shows it.
##   Lamps and engines sit on one axle across the ship at her lap, each with its own drive. An engine tips up and down as far as TIP; the push of the two sides differs in a turn, and on the spot one of them runs backwards.
##   The tail is a soft fan on a hinge between two rams: it lies into a turn like a rudder, and it is never quite still, as a fish's is not. It wags when the ship greets her.
## step(dt, w): w = {throttle: Vector3 (x right, y up, z ahead, -1..1), yaw_rate, gap: Vector2 (how far the aim lies from the nose: yaw, pitch), pitch, pitch_rate, look: Vector2 (where the lamps should point, from the nose), ears: Vector2 (what its mood
## adds to the engines, left and right), idle: Vector2 (how fast each screw turns with nothing asked of it: ship_start.gd), awake: 0..1, wag: true in the tick it greets}
extends RefCounted
const TIP := 1.75      # rad an engine tips up or down at most: a little over straight up
const TIPS := 3.0; const EASE := 7.0      # rad/s at most; how quickly it closes in
const LAMP_REST := -0.03; const LAMP_UP := 0.70; const LAMP_DOWN := -1.30; const PAN := 0.62      # rad: a little down at rest, so that the light lies on the ground ahead
const LAY := 0.55; const TAIL_MOST := 0.62      # s: rad of tail for each rad/s of turn; rad: then the rams are at their end
const STIFF := 70.0; const DAMP := 11.0      # the soft joint
var lamp := LAMP_REST; var pan := 0.0      # rad: up +, left +
var engine := Vector2.ZERO; var spin := Vector2.ZERO      # left, right: rad up from straight ahead; share of full turns, below 0 = backwards
var tail := 0.0; var _v := 0.0; var _wave := 0.0; var _wag := 0.0      # rad, its tip to the left +
var fault := ""

func step(dt: float, w: Dictionary) -> void:
	if dt > 0.05:      # its soft joints would swing up in longer steps
		var n := ceili(dt / 0.05); for i in n: step(dt / n, w if i == 0 else w.merged({"wag": false}, true))
		return
	var t: Vector3 = w.throttle; var gap: Vector2 = w.gap; var ears: Vector2 = w.ears; var look: Vector2 = w.look; var idle: Vector2 = w.get("idle", Vector2.ZERO); var k := 1.0 - exp(-14.0 * dt)
	if fault == "late lamps": k = 1.0 - exp(-1.2 * dt)
	lamp += (clampf(look.y + LAMP_REST, LAMP_DOWN, LAMP_UP) - lamp) * k; pan += (clampf(look.x, -PAN, PAN) - pan) * k
	# the push she asks for, in the hull's own directions: she goes up in the world, however the nose stands
	var turn := clampf(float(w.yaw_rate) * 0.45 + gap.x * 0.45, -0.7, 0.7); var up := t.y * cos(float(w.pitch)); var on := t.z + t.y * sin(float(w.pitch))
	for i in 2:
		var side := 1.0 if i == 1 else -1.0; var p := Vector2(on + turn * side, up); var back := p.x < 0.0 and -p.x > absf(p.y); var much := minf(p.length(), 1.0)
		var goal := 0.0
		if much > 0.03: goal = atan2(-p.y, -p.x) if back else atan2(p.y, maxf(p.x, 0.0))
		goal = clampf(goal * smoothstep(0.03, 0.18, much) + float(w.pitch_rate) * 0.5 * (1.0 - absf(p.y)) + ears[i] * (1.0 - smoothstep(0.1, 0.4, much)), -TIP, TIP)
		if fault == "stiff engines": goal = clampf(goal, -0.42, 0.42)
		engine[i] += clampf((goal - engine[i]) * (1.0 - exp(-EASE * dt)), -TIPS * dt, TIPS * dt)
		spin[i] += ((-much if back else much) + idle[i] * (1.0 - much) - spin[i]) * (1.0 - exp(-3.0 * dt))
	# the tail: a rudder, a push to the side, and a slow wave that grows as the ship goes
	if w.get("wag", false): _wag = 1.0
	_wag = maxf(0.0, _wag - dt / 1.6); _wave = wrapf(_wave + dt * TAU * (0.28 + 0.5 * clampf(absf(t.z), 0.0, 1.0) + 1.5 * _wag), -PI, PI)
	var want := clampf(float(w.yaw_rate) * LAY + gap.x * 0.20 - t.x * 0.30, -0.5, 0.5) + sin(_wave) * (0.045 * float(w.awake) + 0.05 * absf(t.z) + 0.34 * _wag)
	if fault == "wrong rudder": want = -want
	_v += ((want - tail) * STIFF - _v * DAMP) * dt; tail += _v * dt
	if absf(tail) > TAIL_MOST: tail = clampf(tail, -TAIL_MOST, TAIL_MOST); _v = 0.0
