## M38 one driven axis with weight 0.1.0 (companions thread, 27 Dec 2026; Gary: "add some lag/imperfections so it feels more grounded:diegetic"). Engine-free.
## A motor and the load it moves, joined by teeth with a little play and a shaft that gives. The motor sticks until it is asked for enough, starts late, cannot start or stop at once; the load comes after it, runs past and settles.
## Any unit: radians, metres. Use: var d := Drive.new({speed, accel, ...}, at); d.step(dt, to); d.x = where the load is, d.m = where the motor is (its wheel turns with that), d.v, d.mv = their speeds.
extends RefCounted
var speed := 1.0; var accel := 2.0      # the motor's most
var stick := 0.0                # so far off it must be before the motor stirs
var full := 12.0                # so many times 'stick' off, and the motor gives all it has; nearer it is gentle
var late := 0.0                 # s from being asked to its first move
var stays := 0.5                # s it runs on, once there, before it sticks again: what swims slowly past is followed without a stutter
var play := 0.0                 # free way between the teeth, whole
var give := 14.0; var damp := 0.35      # the shaft: rad/s of its own swing, and how fast that dies (1 = no swing)
var lo := -INF; var hi := INF; var bounce := 0.25      # hard stops of the load, and what is left of its speed after them
var x := 0.0; var v := 0.0; var m := 0.0; var mv := 0.0; var awake := 0.0; var asked := 0.0; var zeal := 1.0; var goal := NAN; var goal_v := 0.0; var knock := 0.0      # knock: speed of the last blow on a stop in this step, 0 = none

func _init(with := {}, at := 0.0) -> void:
	for k: String in with: set(k, with[k])
	x = at; m = at

func step(dt: float, to: float) -> float:
	var n := maxi(1, ceili(dt * 240.0 - 1e-6)); var h := dt / n; knock = 0.0; to = clampf(to, lo, hi)
	var gv := 0.0 if is_nan(goal) or absf(to - goal) > speed * dt else (to - goal) / dt; goal = to; goal_v = lerpf(goal_v, gv, 1.0 - exp(-8.0 * dt))      # a goal that moves on steadily is kept up with, not trailed
	for i in n:
		var err := to - m
		if absf(err) > stick or absf(mv) > 0.0:
			asked += h
			if awake <= 0.0: zeal = 0.0      # a small correction is made gently, a long way with all it has
			zeal = maxf(zeal, clampf(absf(err) / (full * stick), 0.15, 1.0)) if stick > 0.0 else 1.0
			if asked >= late: awake = stays
		else: asked = 0.0; awake -= h
		var a := accel * zeal; var want := 0.0 if awake <= 0.0 else clampf(goal_v + signf(err) * sqrt(2.0 * a * 0.8 * absf(err)), -speed, speed)
		mv = move_toward(mv, want, a * h)
		if absf(err) <= absf(mv) * h + accel * h * h and absf(mv - goal_v) <= accel * h * 6.0: m = to; mv = goal_v if absf(goal_v) > 0.02 * speed else 0.0
		else: m += mv * h
		var d := m - x; var pull := signf(d) * maxf(absf(d) - play * 0.5, 0.0)
		v += (give * give * pull - 2.0 * damp * give * (v - mv) * (1.0 if pull != 0.0 else 0.25)) * h; x += v * h
		if x < lo or x > hi: x = clampf(x, lo, hi); knock = maxf(knock, absf(v)); v *= -bounce
	return x

## a blow on the load, in units a second
func push(by: float) -> void: v += by
func still(near: float) -> bool: return absf(x - m) < near + play * 0.5 and absf(v) < near * 8.0 and absf(mv) < near * 8.0
