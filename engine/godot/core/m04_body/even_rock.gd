## M04 rough rock as a hand feels it 0.1.0 (1 Jan 2027, Gary: "Now wall surfaces and cave openings ceilings").
## ROOT: the nearest point of a rock and the way out of it jump from knob to knob. Her arm and her fingers were laid on that point anew in every step, so beside a smooth wall her hand was calm and beside real rock it shook:
## a finger turned at 5800 degrees a second. A hand drawn over rock bridges it: it rides on the knobs and passes over the hollows, and its palm keeps to the lie of the rock as a whole.
## So it keeps a face of its own: that leans after the rock over about a hand's length, goes out with a knob at once, and comes back in slowly after it. Portable core (no nodes, no rendering).
extends RefCounted
const OVER := 0.22                       # m of way: over so much it takes on how the rock lies
const LATER := 0.30                      # s: ... or in so long, hanging still beside it
const OUT := 0.035                       # s: out with a knob
const IN := 0.10                         # m/s: back in after it
const WHOLE := 0.25                      # m: further off than this it is another rock
var p := Vector3.INF; var n := Vector3.ZERO
func clear() -> void: p = Vector3.INF
## at: her shoulder or her hand; point, out: the rock nearest to it; went: m she has gone since; and_: another point of it, or INF; in_: m/s back in -> [the point of its face beside her, the way out of it]
func step(at: Vector3, point: Vector3, out: Vector3, went: float, dt: float, and_ := Vector3.INF, in_ := IN) -> Array:
	if not p.is_finite() or absf((point - p).dot(n)) > WHOLE or n.dot(out) < -0.5: p = point; n = out
	else:
		p = at - n * (at - p).dot(n); n = n.slerp(out, 1.0 - exp(-maxf(went / OVER, dt / LATER))).normalized() if n.dot(out) < 0.99999 else out
		var up := (point - p).dot(n); if and_.is_finite() and absf((and_ - p).dot(n)) < WHOLE: up = maxf(up, (and_ - p).dot(n))
		p += n * (up * (1.0 - exp(-dt / OUT)) if up > 0.0 else maxf(up, -in_ * dt))
	return [at - n * (at - p).dot(n), n]
