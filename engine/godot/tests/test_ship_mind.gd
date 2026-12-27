## The ship's character, measured without the engine's world (thread "Design and build the ships", 26 Dec 2026): a swimmer comes, stays, leaves, comes back, climbs in, is knocked about; Atlas looks at things for it. The ship has no eye.
## C1 asleep: light low and slow, rings down   C2 it hears her: the rings go up first, then the lamps, then the body moves   C3 the heavy body comes round slowly until its nose points at her, and leans up or down to her   C4 it bows once for each meeting, not again soon after
## C5 nearer than HOLD and while she boards the body never turns   C6 it goes on facing her while she swims round it   C7 it attends to what Atlas looks at, a moment after him and not for long   C8 as she leaves the lamps dip once and the rings sink, then it sleeps
## C9 aboard: it attends to the way she aims; to rock that is near; a knock: the light falters, the rings lie back, and all is over within 3 s   C10 a sprint makes its heart quick   C11 nothing jumps
## Run: godot --headless --path . --script res://tests/test_ship_mind.gd [-- --fault deaf|stiff|restless|numb]
extends SceneTree
const Mind := preload("res://core/m09_vessel/ship_mind.gd")
const DT := 1.0 / 60.0
var m = Mind.new(); var fails := 0; var yaw := 0.0; var her := Vector3(0, -1, 60); var v := Vector3.ZERO; var fault := ""; var jump := 0.0; var was := {}; var w := {}; var clock := 0.0; var worst := ""
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func tick(more := {}) -> void:
	clock += DT; her += v * DT; var f := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	w = {"frame": f, "her": her, "her_vel": v, "aboard": false, "boarding": false, "aim": Vector2.ZERO, "run": 0.0, "close": Vector2.ZERO, "hurt": 0.0, "balk": false, "atlas": null}
	w.merge(more, true)
	if fault == "deaf": w.her = Vector3(0, 0, -200) if m.state != Mind.ASLEEP else her
	if fault == "numb": w.hurt = 0.0
	m.step(DT, w)
	if fault == "restless": m.turn = 0.3
	if fault != "stiff": yaw = wrapf(yaw + m.turn * DT, -PI, PI)
	var now := {"ring l": m.ears.x, "ring r": m.ears.y, "pitch": m.pose.x, "roll": m.pose.z, "heave": m.heave, "beat": m.beat, "beam": m.beam.x}; var most := {"ring l": 7.0, "ring r": 7.0, "pitch": 1.8, "roll": 0.6, "heave": 1.6, "beat": 6.0, "beam": 6.0}
	for k in was:
		var j: float = absf(wrapf(now[k] - was[k], -PI, PI)) / DT / most[k]; if j > jump: jump = j; worst = "%s at %.1f s" % [k, clock]
	was = now
func side() -> float: return Mind.way(Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO), her).x
func run(s: float, more := {}) -> void: for i in roundi(s / DT): tick(more)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 1: fault = a[1]
	var lo := 9.0; var hi := 0.0; var beats := 0; var up := false
	for i in 1800:
		tick(); lo = minf(lo, m.beat); hi = maxf(hi, m.beat)
		if (m.beat > 0.22) != up: up = not up; beats += int(up)
	ok(m.state == Mind.ASLEEP and m.ears.x < -0.3 and m.lamps < 0.1 and hi < 0.4 and beats in [4, 5, 6], "C1 asleep: rings down, its light %.2f to %.2f, %d beats in 30 s" % [lo, hi, beats])
	# she comes from behind, straight to it, as fast as she swims
	her = Vector3(1.5, -1, 28); v = Vector3(0, 0, -3.0); var t0 := -1.0; var ear := -1.0; var ears := -1.0; var lamp := -1.0; var body := -1.0; var bow := -1.0; var round_ := -1.0; var fast := 0.0
	for i in 1200:
		tick(); if t0 < 0.0 and m.state != Mind.ASLEEP: t0 = clock
		if t0 < 0.0: continue
		if ear < 0.0 and maxf(m.ears.x, m.ears.y) > 0.2: ear = clock - t0
		if ears < 0.0 and minf(m.ears.x, m.ears.y) > 0.2: ears = clock - t0
		if lamp < 0.0 and m.lamps > 0.3: lamp = clock - t0
		if body < 0.0 and absf(m.turn) > 0.05: body = clock - t0
		if bow < 0.0 and m.nods > 0: bow = her.length()
		fast = maxf(fast, absf(m.turn)); if her.length() < 5.0: v = Vector3.ZERO
		if round_ < 0.0 and absf(side()) < 0.25: round_ = clock - t0
	ok(ear > 0.0 and ear < 0.5 and ears > ear + 0.2 and lamp > ear and body > lamp and body < 2.5, "C2 the ring on her side is up after %.2f s, both after %.2f s, lamps after %.2f s, body after %.2f s" % [ear, ears, lamp, body])
	ok(round_ > 3.0 and round_ < 9.5 and fast < 0.7, "C3 its nose points at her after %.1f s, never faster than %.2f rad/s" % [round_, fast]); ok(m.nods == 1 and bow < 10.0, "C4 it bowed %d time, when she was %.1f m away" % [m.nods, bow])
	v = Vector3.ZERO; run(4.0); her = Vector3(her.x, 2.6, her.z); run(5.0); var high: float = m.pose.x; her = Vector3(her.x, -3.0, her.z); run(5.0); ok(high > 0.07 and m.pose.x < -0.09, "C3 it lifts its nose %.1f degrees to her over it, and lowers it %.1f to her under it" % [rad_to_deg(high), -rad_to_deg(m.pose.x)])
	# round it at 5 m, slowly
	var far := 0.0; var ang := atan2(her.x, her.z)
	for i in 1500: ang += 0.2 * DT; var p := Vector3(sin(ang) * 5.0, -1, cos(ang) * 5.0); v = (p - her) / DT if i > 0 else Vector3.ZERO; tick(); her = p; far = maxf(far, absf(side())) if i > 180 else far
	ok(far < 0.75, "C6 she swims round it: its nose is at most %.0f degrees behind her" % rad_to_deg(far))
	# she rests there and Atlas looks at a fish
	v = Vector3.ZERO; run(5.0); var fish := {"atlas": Vector3(6, 0, -3)}; var after := -1.0; var long := 0.0; ok(m.what == "her", "C7 without him it attends to her")
	for i in 720: tick(fish); after = i * DT if after < 0.0 and m.what == "atlas" else after; long += DT * float(m.what == "atlas")
	ok(after > 0.3 and after < 1.0 and long > 2.0 and long < 5.0, "C7 it attends to what Atlas looks at after %.1f s, for %.1f s" % [after, long])
	# near: nothing turns
	her = Vector3(1.0, -1.6, 2.0); run(3.0); var y0 := yaw; run(4.0); ok(absf(wrapf(yaw - y0, -PI, PI)) < 0.01, "C5 with her at the door it turned %.1f degrees in 4 s" % rad_to_deg(absf(wrapf(yaw - y0, -PI, PI))))
	# she goes, turns back soon, goes for good
	her = Vector3(0, -1, 4); run(1.0); v = Vector3(0, 0, 1.3); var b0: int = m.byes; var dim := 1.0; var sunk := 1.0
	for i in 1900: tick(); if m.byes > b0 and m.state == Mind.WAITS: dim = minf(dim, m.lamps); sunk = minf(sunk, m.ears.x)
	ok(m.byes == b0 + 1 and dim < 0.1 and sunk < -0.15, "C8 one goodbye: lamps down to %.2f, rings to %.2f" % [dim, sunk]); ok(m.state == Mind.ASLEEP, "C8 it sleeps again when she is %.0f m away" % her.length())
	run(6.0); her = Vector3(0, -1, 24); v = Vector3(0, 0, -1.2); var k0: int = m.nods; run(10.0); ok(m.nods == k0 and m.state != Mind.ASLEEP, "C4 back after a short while: it wakes, no second bow")
	# aboard
	v = Vector3.ZERO; y0 = yaw; run(4.0, {"boarding": true}); ok(absf(wrapf(yaw - y0, -PI, PI)) < 0.12, "C5 while she boards it turned %.1f degrees" % rad_to_deg(absf(wrapf(yaw - y0, -PI, PI))))
	run(3.0, {"aboard": true, "aim": Vector2(0.4, 0.0)}); ok(m.what == "ahead" and absf(m.beam.x - 0.48) < 0.05 and m.lamps > 0.95, "C9 its lamps go the way she aims (%.2f rad)" % m.beam.x)
	run(1.5, {"aboard": true, "close": Vector2(0.8, -1.2)}); ok(m.what == "rock" and m.beam.x < -0.55 and m.ears.x < -0.15, "C9 rock near on the right: lamps there, rings back")
	var calm := {"aboard": true}; run(3.0, calm); tick({"aboard": true, "hurt": 3.0}); var dark := 1.0; var back := 1.0
	for i in 60: tick(calm); dark = minf(dark, m.lamps); back = minf(back, m.ears.x)
	run(2.0, calm); ok(dark < 0.4 and back < -0.2 and m.what == "ahead" and m.lamps > 0.95 and absf(m.ears.x) < 0.05, "C9 a knock: lamps falter to %.2f, rings back %.2f, and it is itself again" % [dark, back])
	run(5.0, calm); var quick := 0; up = false
	for i in 900: tick({"aboard": true, "run": 1.0}); if (m.breath > 0.0) != up: up = not up; quick += int(up)
	ok(quick >= 11 and quick <= 16, "C10 after a sprint %d beats in 15 s" % quick); ok(jump < 1.0, "C11 nothing moves faster than it may: %.2f of the limit (%s)" % [jump, worst])
	# she calls it from outside (core/m09_vessel/ship_comes.gd says when)
	her = Vector3(0, -1, 50); run(60.0); var slept: bool = m.state == Mind.ASLEEP; m.answers(); var flash := 0; var bright := false
	for i in 150: tick({"called": 1} if fault != "unheard" else {}); if (m.lamps > 0.6) != bright: bright = not bright; flash += int(bright)
	ok(slept and flash >= 2 and m.state != Mind.ASLEEP, "C12 called in its sleep it wakes and flashes %d times" % flash)
	run(4.0, {"called": 2} if fault != "unheard" else {}); ok(m.ears.x > 0.1 and m.ears.y > 0.1 and m.lamps > 0.9 and absf(m.turn) < 0.01, "C12 on its way it is all ears (%.2f), lamps on, and leaves the turning to its way" % m.ears.x)
	var n0: int = m.nods; var low := 0.0; m.arrives()
	for i in 120: tick(); low = minf(low, m.pose.x)
	ok(m.nods == n0 + 1 and low < -0.03, "C12 there it bows once, %.1f degrees" % rad_to_deg(-low)); run(3.0); var sway := 0.0; m.refuses()
	for i in 120: var y1 := yaw; tick(); sway = maxf(sway, absf(m.pose.y)); y1 = 0.0
	ok(sway > 0.01, "C12 where it can't go it shakes its head, %.1f degrees" % rad_to_deg(sway))
	print("SHIP MIND ", fails, " failed"); quit(1 if fails else 0)
