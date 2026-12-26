## A sub that moves all six ways at once, over the top too: far more than the game lets it (43 degrees of dive, 26 of lean). For testing and filming the clear ball only (Gary, 27 Dec 2026: "Stress test the glass dome with 6dof footage").
## It drives itself: whatever the sticks say, it follows the plan from second 0 of its own clock on (t < 0: it still drives like the real one). tools/ship_look.gd with STRESS=1 puts it in place of the ship's own driving; tests/test_cradle.gd L8 has the same moves without a ship.
extends "res://core/m09_vessel/submersible.gd"
## [until s, forward, right, up (m/s), dive, lean, turn (degrees a second)]
var plan := [
	[4.0, 1.4, 0.0, 0.0, 0.0, 0.0, 0.0], [6.0, -1.4, 0.0, 0.0, 0.0, 0.0, 0.0],      # to and fro
	[8.0, 0.0, 1.2, 0.0, 0.0, 0.0, 0.0], [10.0, 0.0, -1.2, 0.0, 0.0, 0.0, 0.0],      # sideways
	[11.5, 0.0, 0.0, 0.8, 0.0, 0.0, 0.0], [13.0, 0.0, 0.0, -0.8, 0.0, 0.0, 0.0],      # up and down
	[17.5, 0.0, 0.0, 0.0, -80.0, 0.0, 0.0],      # nose over, right round
	[22.0, 0.0, 0.0, 0.0, 0.0, 80.0, 0.0],      # over sideways, right round
	[25.0, 0.0, 0.0, 0.0, 0.0, 0.0, 90.0],
	[34.0, 0.6, 0.0, 0.0, 70.0, 55.0, 35.0]]      # all at once
var t := 0.0; var way := Vector3.ZERO; var turns := Vector3.ZERO

func update(dt: float, input: Dictionary, env := {}) -> void:
	t += dt
	if t < 0.0: super.update(dt, input, env); way = Basis(Vector3.UP, -yaw) * vel * Vector3(1, 1, -1); return
	var leg: Array = plan[-1]
	for q in plan: if t < float(q[0]): leg = q; break
	if t >= float(plan[-1][0]): leg = [0.0, 0.0, 0.0, 0.0] + [pitch, roll, 0.0].map(func(a): return clampf(rad_to_deg(roundf(a / TAU) * TAU - a) * 2.0, -70.0, 70.0))      # and comes to rest the right way up
	way += (Vector3(leg[2], leg[3], leg[1]) - way) * _k(3.0, dt); turns += (Vector3(leg[4], leg[6], leg[5]) * (PI / 180.0) - turns) * _k(4.0, dt)
	pitch += turns.x * dt; yaw += turns.y * dt; roll += turns.z * dt; aim_yaw = yaw; aim_pitch = 0.0
	vel = Basis(Vector3.UP, yaw) * Vector3(way.x, way.y, -way.z); pos += vel * dt; prop_angle += dt * (4.0 + turns.length() * 12.0 + way.length() * 6.0); rotor_rpm = 0.3
