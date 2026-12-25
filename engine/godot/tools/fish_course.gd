## A set course for one fish in the picture tools (fish_swim.gd, fish_bite.gd; close fish thread, 25 Dec 2026): where it is, how it turns and what its tail has to do for it. The tail is not
## asked for by hand: it beats as hard as the course needs, thrust = what the water takes at this speed + what the fish gains, so it drives when it starts, holds still in a glide.
extends RefCounted

const HeadMotion := preload("res://fish/head_motion.gd")
const LONG := {"cruise": 2.0, "turn": 3.0, "dart": 1.8, "hang": 3.0, "life": 9.0}
const DRAG := 0.45      # DEFAULT, ESTIMATE (1 / body length): a gliding fish loses this share of its speed each length it goes (it is down to half after a length and a half)
const EASY := 0.65      # DEFAULT (body lengths / s2): the thrust of a tail that swings its measured swing at the record's cruise of about 1.2 lengths a second

var course := "cruise"; var swim := {}; var t := 0.0; var v := 0.0; var yaw := 0.0; var turn := 0.0; var bank := 0.0; var pos := Vector2.ZERO; var ph := 0.0; var drive := 1.5; var amp := 0.0; var bend := 0.0; var rear := 0.0

func _init(c: String, s: Dictionary) -> void: course = c; swim = s; v = ask(0.0).x; drive = maxf(v, float(s.steady.U_min_BLps))

static func up(a: float, b: float, x: float) -> float: return smoothstep(a, b, x)

## At time x: speed (body lengths a second), turning (rad a second, + = to its left)
func ask(x: float) -> Vector2:
	match course:
		"turn": return Vector2(1.2 - 0.45 * (up(0.3, 0.7, x) - up(1.5, 2.2, x)), 2.3 * (up(0.35, 0.75, x) - up(1.05, 1.45, x)) - 1.2 * (up(1.7, 2.0, x) - up(2.2, 2.5, x)))
		"dart": return Vector2(lerpf(0.4, 5.5, up(0.42, 0.55, x)) * exp(-1.4 * maxf(x - 0.55, 0.0)), 7.5 * (up(0.30, 0.36, x) - up(0.42, 0.50, x)) - 3.0 * (up(0.48, 0.54, x) - up(0.58, 0.68, x)))
		"hang": return Vector2(0.12, 0.25 * sin(1.4 * x))
		"life":      # it comes in, glides, looks to one side, hangs a moment, turns back and is off
			var s := 1.3 * exp(-0.75 * maxf(x - 1.2, 0.0)) * (1.0 - up(3.0, 4.0, x)) + 0.12 + 1.5 * (up(5.3, 6.0, x) - 0.55 * up(6.6, 8.2, x))
			return Vector2(s, 0.9 * (up(1.7, 2.1, x) - up(2.5, 3.0, x)) + 0.18 * sin(1.7 * x) * (up(3.2, 3.8, x) - up(4.8, 5.2, x)) - 3.0 * (up(4.9, 5.3, x) - up(5.7, 6.2, x)) + 0.8 * (up(6.6, 7.0, x) - up(7.4, 8.0, x)))
	return Vector2(1.2, 0.0)

func step(dt: float) -> void:
	if dt <= 0.0: return
	t += dt; var q := ask(t); var push := (q.x - v) / dt + DRAG * q.x * q.x; v = q.x; turn = q.y; yaw += turn * dt; pos += Vector2(cos(yaw), -sin(yaw)) * v * dt
	var law: Dictionary = swim.beat_law; var need := sqrt(maxf(push, 0.0) / EASY); var soft := 1.0 - exp(-dt * 9.0)
	drive += (clampf(maxf(v, need * float(law.U_rec_BLps)), float(swim.steady.U_min_BLps), 6.0) - drive) * soft
	amp += (clampf(need, 0.10 if v > 0.3 else 0.05, 1.5) - amp) * soft      # (never quite still: the tail trails)
	ph += TAU * float(law.f_rec_Hz) * (float(law.c_BLps) + drive) / (float(law.c_BLps) + float(law.U_rec_BLps)) * clampf(0.35 + 0.65 * need, 0.35, 1.0) * dt
	bend += (clampf(-turn / maxf(v, 0.5), -2.5, 2.5) - bend) * (1.0 - exp(-dt * 14.0)); rear = HeadMotion.trail(rear, bend, v, dt)
	bank += (clampf(0.22 * turn, -0.40, 0.40) - bank) * (1.0 - exp(-dt * 5.5))
func basis() -> Basis: return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -bank)
func custom() -> Color: return Color(ph, drive, bend, amp)
func over() -> bool: return t > float(LONG[course])
