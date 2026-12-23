## M35 Lives, the sleeper 0.1.0 (23 Dec 2026): a large animal that breathes air, asleep on the ground. It has one want, and it grows while it sleeps:
## air. When the breath runs low it lifts its head, looks round for a few seconds, goes up to breathe and comes back to its bed.
## The way it goes and how near she may come are core/m08_wary/visitor.gd's; asleep it notices her much later than awake.
## In front of her (seen: the caller says that there is light on it) the want grows up to `sooner` times as fast: the stage manager's rule (stage.gd). It
## never wakes for her sake, and with nobody there it does the same, only later.
extends "res://core/m08_wary/visitor.gd"

const SLEEPER := {"breath_s": 900.0, "start_air": [0.10, 0.22], "sooner": 3.0, "wake_s": 5.0, "asleep_k": 0.55, "stay_s": 1e9, "away_s": 40.0, "fid_m": 2.6, "hold_trust": 0.45, "cruise": 0.8, "slow": 0.5, "hurry": 1.2, "linger_m": 9.0, "linger_s": 200.0}
var air := 1.0                         # 1 = just breathed, 0 = it must go
var waking := 0.0                      # s since it lifted its head; 0 = asleep
var seen := false
var _fid := 0.0

func lie(route: PackedVector3Array, station_i: int, params: Dictionary, seed_: int) -> void:
	var q := SLEEPER.duplicate(true); q.merge(params, true); setup(route, station_i, q, 1e9)
	var r := RandomNumberGenerator.new(); r.seed = seed_; air = r.randf_range(q.start_air[0], q.start_air[1]); _fid = p.fid_m
	s = station; v = 0.0; state = STAY; state_t = 0.0; _place(0.0)

func asleep() -> bool: return state == STAY and waking <= 0.0
func holdable() -> bool: return state == LEAVE and super.holdable()      # nobody rides a sleeper

func step(dt: float, her: Vector3, her_v: float) -> void:
	p.fid_m = _fid * (float(p.asleep_k) if asleep() else 1.0)
	var was := state
	super.step(dt, her, her_v)
	if state == STAY:
		if was != STAY: waking = 0.0
		air = maxf(0.0, air - dt / float(p.breath_s) * (float(p.sooner) if seen and pos.distance_to(her) < 16.0 else 1.0))
		if air <= 0.0: waking += dt
		if waking >= float(p.wake_s): _go(LEAVE)
	elif state == AWAY: air = 1.0; waking = 0.0
