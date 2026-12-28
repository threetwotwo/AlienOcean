## The ship's two lamps behave as lamps do (core/m09_vessel/ship_lamps.gd; thread "Design and build the ships", 28 Dec 2026). Gary: "Can the flashlight be better? Maybe slightly warmer? Any more ideas? Optics stuff".
## Run: godot --headless --path . --script res://tests/test_ship_lamps.gd [-- --fault switch|cold|"stuck lens"|"wall eyed"|cut|floodlight|"one strength"|"slow hand"]     exit 0 = all pass
##   switch: on and off at once, as a white LED; cold: the light keeps one colour while it comes and goes; stuck lens: near or far, always the same disc; wall eyed: the two beams never meet; cut: the light ends at a slope, as a plain cone of light does (it drew two discs with hard edges on the sand); floodlight: it lights the far as the near, or more (Gary: "too bright, too artificial. flashlights need a job"); one strength: in a cave they shine as in the open sea, and a wall 14 m off stays black (as on 28 Dec); slow hand: turned up for far things, they flash when one comes near.
extends SceneTree
const Lamps := preload("res://core/m09_vessel/ship_lamps.gd")
var fails := 0; const DT := 1.0 / 60.0
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); if not b: fails += 1
func _red(c: Color) -> float: var l := c.srgb_to_linear(); return l.r / maxf(l.b, 1e-4)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault: String = a[a.find("--fault") + 1] if a.has("--fault") else ""; var l = Lamps.new(); l.fault = fault
	var colour := func() -> Color: return l.core_colour() if fault != "cold" else Color(1.0, 0.95, 0.90)
	var disc := func(r: float) -> Vector3: return Lamps.disc(r) if fault != "cut" else Vector3.ONE * maxf(1.0 - pow(r / 0.5, 0.84), 0.0)
	# it comes up
	var half := INF; var full := INF; var first := Color.WHITE; var was := 0.0; var jump := 0.0
	for i in 60:
		l.step(DT, 1.0, 12.0); var y: float = l.light(); jump = maxf(jump, y - was); was = y
		if i == 14: first = colour.call()
		if y >= 0.5 and half == INF: half = (i + 1) * DT
		if y >= 0.98 and full == INF: full = (i + 1) * DT
	var at_full: Color = colour.call()
	ok(half > 0.25 and full < 0.65, "it comes up as a wire does: half its light after %.2f s, all of it after %.2f s (over 0.25, under 0.65)" % [half, full]); ok(jump < 0.12, "no picture brings more than %.0f %% of it at once (under 12)" % (jump * 100.0))
	ok(_red(first) > 2.0 * _red(at_full), "it glows orange first: %.1f times as much red against blue as at full, after %.2f s (over 2)" % [_red(first) / _red(at_full), 15 * DT])
	ok(at_full.b < 0.72 and at_full.b > 0.50 and at_full.g > 0.72, "at full it is a little warm, not white and not orange (%.2f %.2f %.2f)" % [at_full.r, at_full.g, at_full.b])
	# the picture it throws
	var mid: Vector3 = disc.call(0.0); var round_: Vector3 = disc.call(0.72); var rb: float = (round_.x / maxf(round_.z, 1e-6)) / (mid.x / mid.z); ok(rb > 1.2, "what falls round the core is warmer than the core (%.1f times)" % rb)
	var was_ := sqrt(mid.y); var bend := 0.0; var step_ := 0.0
	for i in range(1, 101): var y: float = sqrt((disc.call(i / 100.0) as Vector3).y); var now := y - was_; bend = maxf(bend, absf(now - step_)); step_ = now; was_ = y
	ok(bend < 0.02, "its edge is soft: from one hundredth of the picture to the next the fall of the light changes by %.3f at most (to the eye, under 0.02)" % bend); ok((disc.call(1.0) as Vector3).length() < 1e-4, "and it comes to nothing where it ends")
	# the lens
	var seen := {}
	for d: float in [2.0, 8.0, 30.0]:
		for i in 180: l.step(DT, 1.0, d)
		seen[d] = [l.core_deg(), l.core_k(), l.toe]
	ok(seen[2.0][0] > 25.0 and seen[30.0][0] < 21.0 and seen[30.0][0] > 18.0 and seen[8.0][0] < seen[2.0][0] and seen[8.0][0] > seen[30.0][0], "near it is wide, far a little narrower, but never so narrow that her own ship hides it: %.0f, %.0f, %.0f degrees at 2, 8, 30 m" % [seen[2.0][0], seen[8.0][0], seen[30.0][0]]); ok(seen[30.0][1] > 1.5 * seen[2.0][1], "and what it throws far is brighter in its middle (%.1f times)" % (seen[30.0][1] / seen[2.0][1]))
	# their job: what is close gets its colours back; and they find the way only where the sea shows none
	for i in 180: l.step(DT, 1.0, 30.0, 0.0)
	var f := [l.fall(2.0), l.fall(8.0), l.fall(15.0), l.fall(20.0)]
	ok(l.core_deg() > 25.0 and l.core_k() < 1.05, "where the sea shows the way they stay wide and soft, however far it is to the next rock (%.0f degrees)" % l.core_deg())
	ok(f[0] >= f[1] and f[1] >= f[2] and f[2] >= f[3], "no light grows with the distance (%.2f, %.2f, %.2f, %.2f of it at 2, 8, 15, 20 m)" % f); ok(f[1] > 0.9 and f[2] < 0.6 and f[3] < 0.01, "whole at 8 m, half gone at 15 m, nothing at 20 m: beyond it the sea's own blue")
	for i in 180: l.step(DT, 1.0, 30.0, 1.0)
	ok(l.fall(30.0) > 0.5 and l.core_deg() < 21.0, "under rock and in the deep they reach on: %.2f of it at 30 m, %.0f degrees" % [l.fall(30.0), l.core_deg()])
	# how bright what they shine at looks, against a thing 3 m off in the open sea: the core, what the way takes of it, and what the water takes
	var seen_ := func(d: float) -> float: return l.core_k() * l.fall(d) * exp(-0.13 * (d - 3.0))
	var by := []; for d: float in [4.0, 8.0, 12.0, 18.0, 24.0]:
		for i in 240: l.step(DT, 1.0, d, 1.0)
		by.append(seen_.call(d))
	ok(by.min() > 0.45 and by.max() < 1.35, "under rock a wall is lit alike near and far: %.2f %.2f %.2f %.2f %.2f of the open sea's near light, at 4, 8, 12, 18, 24 m (0.45 to 1.35)" % by)
	for i in 240: l.step(DT, 1.0, 24.0, 1.0)
	for i in 240: l.step(DT, 1.0, 18.0, 1.0)
	var side := (Lamps.disc(tan(deg_to_rad(27.0)) / tan(deg_to_rad(l.all_deg()))) as Vector3).y / (Lamps.disc(0.0) as Vector3).y * l.core_k() * exp(-0.13 * 5.0)
	ok(side > 0.35 and side < 1.3, "and a sea fan 8 m off at the side of the way, 27 degrees from the axis, gets %.2f of it while they shine at a wall 18 m ahead (0.35 to 1.3)" % side)
	for i in 240: l.step(DT, 1.0, 24.0, 1.0)
	var flash := 0.0; for i in 60: flash += maxf(l.core_k() * l.fall(4.0) * exp(-0.13) - 1.6, 0.0) * DT; l.step(DT, 1.0, 4.0, 1.0)
	ok(flash < 0.9, "a rock that comes near all at once does not flash white: %.2f (over what burns, times s, under 0.9)" % flash)
	for i in 240: l.step(DT, 1.0, 24.0, 0.0)
	ok(absf(l.core_k() - 1.0) < 0.02 and l.reach() < 20.1, "where the sea shows the way nothing of this is left: %.2f, %.0f m" % [l.core_k(), l.reach()])
	# where the two beams' middles lie at the distance of what they fall on
	var apart := absf(Lamps.APART - 12.0 * tan(0.0)); for i in 180: l.step(DT, 1.0, 12.0)
	apart = 2.0 * absf(Lamps.APART - 12.0 * tan(l.toe)); ok(apart < 0.4, "12 m ahead the two beams lie on one another (%.2f m apart, under 0.4)" % apart); ok(l.toe <= Lamps.TOE + 1e-4, "no lamp turns in further than its housing lets it (%.2f rad)" % l.toe)
	# a sudden near rock: the lens slides, it does not jump
	var before: float = l.core_deg(); l.step(DT, 1.0, 2.0); ok(absf(l.core_deg() - before) < 1.0, "a rock that comes near all at once moves the lens %.2f degrees in one picture (under 1)" % absf(l.core_deg() - before))
	# it goes out
	var dark := INF; var last := Color.WHITE
	for i in 90:
		l.step(DT, 0.0, 12.0); if l.light() > 0.05: last = colour.call()
		if l.light() < 0.02 and dark == INF: dark = (i + 1) * DT
	ok(dark > 0.25 and dark < 0.9 and _red(last) > 1.7 * _red(at_full), "it goes out through orange in %.2f s" % dark)
	print("SHIP_LAMPS %s" % ("all pass" if fails == 0 else "%d FAIL" % fails)); quit(mini(fails, 1))
