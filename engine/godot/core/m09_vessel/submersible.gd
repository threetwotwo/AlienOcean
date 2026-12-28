## M09 Vehicles: how a small sub drives, core 0.1.0 (thread "Design and build the ships", 25 Dec 2026). GDScript port of Gary's Thalassa v20.19
## core/submersible-physics.js SubmersibleLocomotion.updatePiloted (hands on the sticks): the nose chases the aim, the engine takes about 0.3 s to wake,
## the keel turns a sideways slip into going forward, she banks into a turn, and a boost that runs dry. tests/test_golden_sub.gd holds it to the JS's own trace.
## Engine-free. Metres, seconds, radians; yaw 0 looks along -z, positive yaw turns left, as in Thalassa and in M02.
## env (all optional): resolve_collisions(pos, vel, radius) -> {pos, vel, impact, contact, slide_speed, material}   the hull slides along what it meets
##   Three balls are asked for: the middle, the window in front and the stern.
## Not ported yet, said here so that nobody looks for them: survey autopilot, cruise hold, coming when called (updateParked), cockpit camera.
## Left out on purpose: random chances for scrape dust and wake bubbles (they are the drawing side's; the core stays the same every run).
extends RefCounted

## every number is Thalassa's; a vessel's record overrides what differs (assets of that vessel: vessels/<id>.json "drive")
var config := {
	"radius": 2.25, "aim_yaw_max": 0.78, "pitch_limit": 1.15,
	"low_speed_yaw_rate": 1.30, "high_speed_yaw_rate": 0.88, "low_speed_pitch_rate": 1.05, "high_speed_pitch_rate": 0.74,
	"turn_gain": 2.8, "angular_damping": 5.8, "spool_rate": 3.2, "cruise_thrust": 22.0, "boost_thrust": 38.0,
	"cruise_max_speed": 11.8, "boost_max_speed": 19.0, "forward_drag": 2.0, "brake_drag": 3.4, "lateral_drag": 4.0, "vertical_drag": 3.6,
	"keel_redirect": 0.55, "bank_scale": 1.25, "surface_y": 0.0, "surface_draft": 0.85,
	"probes": [[1.35, -0.08, 1.55], [-1.45, 0.0, 1.40]],      # [m forward of the middle, m up, radius, m to the right (ours, for hulls with side ducts and skids; none = 0)]
}
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var yaw := 0.0
var pitch := 0.0
var roll := 0.0
var aim_yaw := 0.0
var aim_pitch := 0.0
var yaw_rate := 0.0
var pitch_rate := 0.0
var throttle := Vector3.ZERO     # x right, y up, z FORWARD (-1..1): what the engine gives now
var boost := 100.0
var is_boosting := false
var is_braking := false
var silent := false
var silent_blend := 0.0
var prop_angle := 0.0
var rotor_rpm := 0.14
var scrape := 0.0                # 0..1: how hard the hull is dragging along something
var scrape_material := "rock"
var last_impact := 0.0
var shake := 0.0
var _bump_wait := 0.0
var bumped := false              # this tick: a knock worth a sound
var touch := {}                  # this tick: the hardest contact as the world told it (point, normal, impact, vel), empty = none

static func forward_of(y: float, p: float) -> Vector3: return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))
static func right_of(y: float) -> Vector3: return Vector3(cos(y), 0.0, -sin(y))
static func wrap_pi(a: float) -> float: return wrapf(a, -PI, PI)
static func _k(rate: float, dt: float) -> float: return 1.0 - exp(-rate * dt)

func set_pose(p: Vector3, y: float, pt := 0.0) -> void:
	pos = p; yaw = y; pitch = pt; aim_yaw = y; aim_pitch = pt; yaw_rate = 0.0; pitch_rate = 0.0; vel = Vector3.ZERO; throttle = Vector3.ZERO; roll = 0.0

## where the hull stands: its -z looks forward (Thalassa getVesselBasis)
func frame() -> Transform3D:
	var f := forward_of(yaw, pitch); var r0 := right_of(yaw); var u0 := r0.cross(f).normalized()
	var r := (r0 * cos(roll) - u0 * sin(roll)).normalized()
	return Transform3D(Basis(r, r.cross(f).normalized(), -f), pos)

func speed() -> float: return vel.length()

## input: forward, right, up (-1..1), boost, yaw_delta, pitch_delta (rad this tick)
func update(dt: float, input: Dictionary, env := {}) -> void:
	var c := config
	var cmd := Vector3(input.get("right", 0.0), input.get("up", 0.0), input.get("forward", 0.0)); var want_boost: bool = input.get("boost", false)
	aim_yaw = yaw + clampf(wrap_pi(aim_yaw - yaw + float(input.get("yaw_delta", 0.0))), -c.aim_yaw_max, c.aim_yaw_max)
	aim_pitch = clampf(aim_pitch + float(input.get("pitch_delta", 0.0)), -c.pitch_limit, c.pitch_limit)
	# 1. the nose chases the aim, slower the faster she goes
	var spd0 := speed(); var fast := clampf(spd0 / 24.0, 0.0, 1.0)
	var max_y: float = lerpf(c.low_speed_yaw_rate, c.high_speed_yaw_rate, fast); var max_p: float = lerpf(c.low_speed_pitch_rate, c.high_speed_pitch_rate, fast)
	var ak := _k(c.angular_damping * lerpf(1.0, 1.24, 1.0 - clampf(spd0 / 2.6, 0.0, 1.0)), dt)
	yaw_rate += (clampf(wrap_pi(aim_yaw - yaw) * c.turn_gain, -max_y, max_y) - yaw_rate) * ak
	pitch_rate += (clampf((aim_pitch - pitch) * c.turn_gain, -max_p, max_p) - pitch_rate) * ak
	yaw += yaw_rate * dt
	pitch = clampf(pitch + pitch_rate * dt, -c.pitch_limit, c.pitch_limit)
	aim_yaw = yaw + clampf(wrap_pi(aim_yaw - yaw), -c.aim_yaw_max, c.aim_yaw_max)
	var f := forward_of(yaw, pitch); var r := right_of(yaw); var u := r.cross(f).normalized()
	# 2. the engine wakes
	var sk := _k(c.spool_rate, dt)
	throttle.z += (cmd.z - throttle.z) * sk; throttle.x += (cmd.x - throttle.x) * sk; throttle.y += (cmd.y - throttle.y) * _k(9.0, dt)
	var any := cmd != Vector3.ZERO
	if want_boost and any: silent = false
	silent_blend = lerpf(silent_blend, 1.0 if silent else 0.0, _k(3.0, dt))
	is_boosting = want_boost and not silent and boost > 2.0 and any
	boost = maxf(0.0, boost - dt * 26.0) if is_boosting else minf(100.0, boost + dt * 18.0)
	var thrust: float = (c.boost_thrust if is_boosting else c.cruise_thrust) * lerpf(1.0, 0.56, silent_blend)
	var max_v: float = (c.boost_max_speed if is_boosting else c.cruise_max_speed) * lerpf(1.0, 0.45, silent_blend)
	var t := Vector3(throttle.x * 0.72, throttle.y * 0.85, throttle.z)
	if t.length() > 1.0: t = t.normalized()
	vel += (f * t.z + r * t.x + Vector3.UP * t.y) * thrust * dt
	# 3. the water: slippery forward, stiff sideways, and the keel turns a slip into way ahead
	var vf := vel.dot(f); var vr := vel.dot(r); var vu := vel.dot(u); var prev_f := _prev_f
	is_braking = cmd.z < 0.0 and vf > 1.0
	var vr1 := vr * exp(-lerpf(c.lateral_drag, 2.2, absf(throttle.x)) * dt); var vu1 := vu * exp(-lerpf(c.vertical_drag, 2.2, absf(throttle.y)) * dt)
	if absf(vf) > 0.5 and not is_braking:
		vf += signf(vf) * (absf(vr - vr1) * (1.0 - absf(throttle.x)) + absf(vu - vu1) * 0.5 * (1.0 - absf(throttle.y))) * c.keel_redirect
	vf *= exp(-(c.brake_drag if is_braking else c.forward_drag) * dt)
	vel = f * vf + r * vr1 + u * vu1
	var spd := speed()
	if spd > max_v: vel *= lerpf(spd, max_v, clampf(dt * 6.0, 0.0, 1.0)) / spd
	pos += vel * dt
	var top: float = c.surface_y - c.surface_draft
	if pos.y > top:
		pos.y = lerpf(pos.y, top, clampf(dt * 8.0, 0.0, 1.0))
		if vel.y > 0.0: vel.y *= 0.6
	_collide(dt, f, env)
	# 4. she leans into a turn
	var bank := clampf(spd / 15.0, 0.0, 1.0)
	roll = lerpf(roll, clampf((-yaw_rate * lerpf(0.08, 0.21, bank) + throttle.x * 0.14) * c.bank_scale, -0.45, 0.45), _k(4.5, dt))
	# 5. the propellers
	_prev_f = vf
	var ask := clampf(Vector3(throttle.z, throttle.x * 0.65, throttle.y * 0.65).length() + (0.35 if is_boosting else 0.0), 0.0, 1.3)
	var raw := clampf(0.14 + maxf(ask * 0.88, spd / 21.0), 0.14, 1.30); var goal := lerpf(raw, minf(0.16, raw * 0.34), silent_blend)
	rotor_rpm = lerpf(rotor_rpm, goal, _k(2.8 if goal > rotor_rpm else 1.5, dt))
	prop_angle += dt * (4.0 + rotor_rpm * 22.0 + (14.0 if is_boosting else 0.0)) * lerpf(1.0, 0.34, silent_blend)
var _prev_f := 0.0

func _collide(dt: float, f: Vector3, env: Dictionary) -> void:
	bumped = false; _bump_wait = maxf(0.0, _bump_wait - dt)
	var hit := {"impact": 0.0, "contact": false, "slide_speed": 0.0, "material": "rock"}
	if env.has("resolve_collisions"):
		var m: Dictionary = env.resolve_collisions.call(pos, vel, config.radius)
		pos = m.pos; vel = m.vel; if m.get("contact", false): hit = m
		var tilt := frame().basis
		for p in config.probes:
			# a hull with its own feelers carries them as it is tilted: held upright, a foot 1.2 m under the middle was felt 25 cm away from where it was in a climb (Thalassa's two, on its axis, stay as they were)
			var at: Vector3 = pos + (tilt * Vector3(float(p[3]), float(p[1]), -float(p[0])) if p.size() > 3 else f * float(p[0]) + Vector3.UP * float(p[1]))
			var q: Dictionary = env.resolve_collisions.call(at, vel, float(p[2]))
			if q.get("contact", false):
				pos += ((q.pos as Vector3) - at) * 0.90; vel = q.vel
				if not hit.contact or float(q.impact) > float(hit.impact): hit = q
	var slide: float = hit.get("slide_speed", 0.0); var goal := clampf(slide / 8.5, 0.18, 1.0) if hit.contact and slide > 0.18 else 0.0
	scrape = lerpf(scrape, goal, _k(18.0 if goal > scrape else 9.0, dt))
	touch = hit if hit.contact else {}
	if hit.contact: scrape_material = hit.get("material", "rock")
	var impact: float = hit.impact
	if impact > 0.45:
		last_impact = impact
		if not (impact < 1.35 and slide > impact * 1.4): shake = maxf(shake, clampf((impact - 0.35) / 7.5, 0.18, 1.0) * 0.65)
		if _bump_wait <= 0.0: _bump_wait = 0.35; bumped = true
	shake *= exp(-7.2 * dt)
