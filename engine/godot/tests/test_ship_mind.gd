## The ship's character, measured without the engine's world (thread "Design and build the ships", 26 Dec 2026): a swimmer comes, stays, looks at a fish, leaves, comes back, climbs in, is knocked about.
## C1 asleep: eye down, light low and slow   C2 it notices her: the eye is on her first, then the rings, then the body   C3 the heavy body comes round slowly and lets the eye do the rest   C4 it bows once for each meeting, not again soon after
## C5 nearer than HOLD and while she boards the body never turns   C6 its eye stays with her while she swims round it, it looks elsewhere only for short   C7 it looks at what she looks at   C8 it looks after her, one slow blink, then sleeps
## C9 aboard: it looks in at her, then ahead; toward rock that is near; a knock: the iris shuts, the light stutters, it looks in, and all is over within 3 s   C10 a sprint makes its heart quick   C11 nothing jumps
## Run: godot --headless --path . --script res://tests/test_ship_mind.gd [-- --fault blind|stiff|restless|numb]
extends SceneTree
const Mind := preload("res://core/m09_vessel/ship_mind.gd")
const DT := 1.0 / 60.0; const EYE := Vector3(0, 1.4, -0.56)
var m = Mind.new(); var fails := 0; var yaw := 0.0; var her := Vector3(0, -1, 60); var v := Vector3.ZERO; var face := Vector3.FORWARD; var fault := ""; var jump := 0.0; var was := {}; var fish := []; var w := {}; var clock := 0.0; var worst := ""
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func tick(more := {}) -> void:
	clock += DT; her += v * DT; var f := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	w = {"frame": f, "eye": EYE, "her": her, "her_vel": v, "her_face": face, "aboard": false, "boarding": false, "inside": Vector3(0, 0.31, -0.2), "aim": Vector2.ZERO, "run": 0.0, "close": Vector2.ZERO, "hurt": 0.0, "balk": false, "seen": true, "others": fish}
	w.merge(more, true)
	if fault == "blind": w.her = Vector3(0, 0, -200) if m.state != Mind.ASLEEP else her
	if fault == "numb": w.hurt = 0.0
	m.step(DT, w)
	if fault == "restless": m.turn = 0.3
	if fault != "stiff": yaw = wrapf(yaw + m.turn * DT, -PI, PI)
	var now := {"eye yaw": m.look.x, "eye pitch": m.look.y, "ring l": m.ears.x, "ring r": m.ears.y, "pitch": m.pose.x, "roll": m.pose.z, "heave": m.heave, "beat": m.beat, "beam": m.beam.x}; var most := {"eye yaw": 7.2, "eye pitch": 7.2, "ring l": 7.0, "ring r": 7.0, "pitch": 1.6, "roll": 0.6, "heave": 1.6, "beat": 6.0, "beam": 6.0}
	for k in was:
		var j: float = absf(wrapf(now[k] - was[k], -PI, PI)) / DT / most[k]; if j > jump: jump = j; worst = "%s at %.1f s" % [k, clock]
	was = now
func off() -> float: var q: Vector2 = Mind.way(Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO), EYE, her); return Vector2(wrapf(q.x - m.look.x, -PI, PI), clampf(q.y, Mind.LOOK_DOWN, Mind.LOOK_UP) - m.look.y).length()
func run(s: float, more := {}) -> void: for i in roundi(s / DT): tick(more)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.size() > 1: fault = a[1]
	var lo := 9.0; var hi := 0.0; var beats := 0; var up := false
	for i in 1800:
		tick(); lo = minf(lo, m.beat); hi = maxf(hi, m.beat)
		if (m.beat > 0.22) != up: up = not up; beats += int(up)
	ok(m.state == Mind.ASLEEP and m.look.y < -0.4 and hi < 0.4 and beats in [4, 5, 6], "C1 asleep: its eye is %.0f degrees down, its light %.2f to %.2f, %d beats in 30 s" % [-rad_to_deg(m.look.y), lo, hi, beats])
	# she comes from behind, straight to it, as fast as she swims
	her = Vector3(1.5, -1, 28); v = Vector3(0, 0, -3.0); var t0 := -1.0; var eye := -1.0; var ears := -1.0; var body := -1.0; var bow := -1.0; var round_ := -1.0; var fast := 0.0
	for i in 1200:
		tick(); if t0 < 0.0 and m.state != Mind.ASLEEP: t0 = clock
		if t0 < 0.0: continue
		if eye < 0.0 and off() < 0.1: eye = clock - t0
		if ears < 0.0 and minf(m.ears.x, m.ears.y) > 0.2: ears = clock - t0
		if body < 0.0 and absf(m.turn) > 0.05: body = clock - t0
		if bow < 0.0 and m.nods > 0: bow = (her).length()
		fast = maxf(fast, absf(m.turn)); if her.length() < 5.0: v = Vector3.ZERO
		if round_ < 0.0 and absf(wrapf(Mind.way(w.frame, EYE, her).x, -PI, PI)) < Mind.FACE + 0.2: round_ = clock - t0
	ok(eye > 0.0 and eye < 1.3 and ears > eye * 0.6 and body > ears, "C2 eye on her after %.2f s, rings up after %.2f s, body after %.2f s" % [eye, ears, body]); ok(round_ > 3.0 and round_ < 7.5 and fast < 0.7, "C3 it faces her after %.1f s, never faster than %.2f rad/s" % [round_, fast]); ok(m.nods == 1 and bow < 10.0, "C4 it bowed once, she was %.1f m away" % bow)
	# round it at 5 m, slowly
	var bad := 0; var n := 0; var r0 := her; var ang := atan2(r0.x, r0.z)
	for i in 1500: ang += 0.2 * DT; var p := Vector3(sin(ang) * 5.0, -1, cos(ang) * 5.0); v = (p - her) / DT; tick(); her = p; n += 1; bad += int(off() > 0.16)
	ok(float(bad) / n < 0.05, "C6 she swims round it: its eye is off her %.0f %% of the time" % (100.0 * bad / n))
	# she rests there and a fish passes; then she looks at another one
	v = Vector3.ZERO; fish = [{"id": "a", "pos": Vector3(6, 0, -3)}, {"id": "b", "pos": her + Vector3(-5, 1, -4)}]; face = (her - Vector3.ZERO).normalized(); var spell := 0.0; var most := 0.0; var glances := 0
	for i in 2400:
		tick(); var away: bool = not m.what in ["her"]; if away and spell == 0.0: glances += 1
		spell = spell + DT if away else 0.0; most = maxf(most, spell)
	ok(glances >= 1 and most < 3.6, "C6 while she rests it looks elsewhere %d times in 40 s, %.1f s at most" % [glances, most])
	m._seen.clear(); m._glance_at = null; m._glance = 8.0; run(0.5); face = (fish[1].pos - her).normalized(); var shared := -1.0
	for i in 720: tick(); if shared < 0.0 and m.what == "b": shared = i * DT
	ok(shared >= 0.0 and shared < 1.5 and shared > 0.3, "C7 it looks at her fish after %.1f s" % shared)
	# near: nothing turns
	her = Vector3(1.0, -1.6, 2.0); fish = []; run(3.0); var y0 := yaw; run(4.0); ok(absf(wrapf(yaw - y0, -PI, PI)) < 0.01, "C5 with her at the door it turned %.1f degrees in 4 s" % rad_to_deg(absf(wrapf(yaw - y0, -PI, PI))))
	# she goes, turns back soon, goes for good
	her = Vector3(0, -1, 4); run(1.0); v = Vector3(0, 0, 1.3); var b0: int = m.byes; var shut := 1.0; var late := 0.0
	for i in 1900: tick(); if m.byes > b0: shut = minf(shut, m.open)
	ok(m.byes == b0 + 1 and shut < 0.2, "C8 one slow blink as she leaves, iris down to %.2f" % shut); ok(m.state == Mind.ASLEEP, "C8 it sleeps again when she is %.0f m away" % her.length())
	run(6.0); her = Vector3(0, -1, 24); v = Vector3(0, 0, -1.2); var k0: int = m.nods; run(10.0); ok(m.nods == k0 and m.state != Mind.ASLEEP, "C4 back after a short while: it wakes, no second bow")
	# aboard
	v = Vector3.ZERO; y0 = yaw; run(4.0, {"boarding": true}); ok(absf(wrapf(yaw - y0, -PI, PI)) < 0.12, "C5 while she boards it turned %.1f degrees" % rad_to_deg(absf(wrapf(yaw - y0, -PI, PI))))
	run(0.8, {"aboard": true}); var saw: String = m.what; run(3.0, {"aboard": true, "aim": Vector2(0.4, 0.0)}); ok(saw == "within" and m.what == "ahead" and absf(m.look.x - 0.48) < 0.05, "C9 it looks in at her, then the way she aims (%s, %s)" % [saw, m.what])
	run(1.0, {"aboard": true, "close": Vector2(0.8, -1.2)}); ok(m.what == "rock" and absf(m.look.x + 1.2) < 0.2 and m.open < 0.45 and m.ears.x < -0.15, "C9 rock near on the right: it looks there, iris %.2f, rings back" % m.open)
	var calm := {"aboard": true}; run(3.0, calm); tick({"aboard": true, "hurt": 3.0}); var least := 1.0; var dark := 1.0; var looked := false
	for i in 60: tick(calm); least = minf(least, m.open); dark = minf(dark, m.ring); looked = looked or m.what == "within"
	run(2.0, calm); ok(least < 0.35 and dark < 0.65 and looked and m.what == "ahead" and m.open > 0.5, "C9 a knock: iris to %.2f, light to %.2f, it looks in at her (%s), and is itself again" % [least, dark, looked])
	run(5.0, calm); var quick := 0; up = false
	for i in 900: tick({"aboard": true, "run": 1.0}); if (m.breath > 0.0) != up: up = not up; quick += int(up)
	ok(quick >= 11 and quick <= 16, "C10 after a sprint %d beats in 15 s" % quick); ok(jump < 1.0, "C11 nothing moves faster than it may: %.2f of the limit (%s)" % [jump, worst])
	print("SHIP MIND ", fails, " failed"); quit(1 if fails else 0)
