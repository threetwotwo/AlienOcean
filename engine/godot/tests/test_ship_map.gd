## The ship's map on the left display (thread "Design and build the ships", 29 Dec 2026): do the signs stand where things are, does what is far wait at the rim, and does Atlas's picture take the map's place only for what is important. No picture is drawn here.
## Run: godot --headless --path . --script res://tests/test_ship_map.gd [-- --fault north|clump|always|kept]     exit 0 = all pass
##   north: the map does not turn with the ship; clump: two signs at the rim may stand on each other; always: Atlas's picture comes up for every look of his; kept: the picture's memory is never wiped
extends SceneTree
var fails := 0; var fault := ""
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); if not b: fails += 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--fault"): fault = a[a.find("--fault") + 1]
	var m := ShipMap.new(); m.across = 57.0; var k := m.scale_()
	# M1: ahead is up, right is right, whatever way she looks
	var worst := 0.0
	for i in 12:
		var yaw := TAU * i / 12.0; var b := Basis(Vector3.UP, yaw); var at := Vector2(31.0, -12.0); var used := 0.0 if fault == "north" else yaw
		for q in [[Vector3(0, 0, -20), Vector2(0, 20)], [Vector3(15, 0, 0), Vector2(15, 0)], [Vector3(-8, 0, 6), Vector2(-8, -6)]]:
			var w: Vector3 = b * q[0]; worst = maxf(worst, (m.on_glass(at + Vector2(w.x, w.z), at, used) - ShipMap.HERE - q[1] / k).length())
	ok(worst < 1e-4, "M1 what lies ahead stands above her on the map, what lies right stands right, for 12 headings (%.1f mm off at most)" % (worst * 1000.0))
	# M2: what is off the map waits at the rim, in its direction, whole on the glass; what is on it stands at its place
	var out_ := 0.0; var bend := 0.0; var room := m.half - Vector2.ONE * ShipMap.RIM
	for i in 48:
		m.signs.clear(); var d := Vector3(sin(TAU * i / 48.0), 0, cos(TAU * i / 48.0)) * 160.0; m._sign(ShipMap.DOOR, d, 0.0, Vector2.ZERO, 0.7); var q: Dictionary = m.signs[0]
		out_ = maxf(out_, maxf(absf(q.at.x) - room.x, absf(q.at.y) - room.y)); bend = maxf(bend, absf((q.at - ShipMap.HERE).angle_to(m.on_glass(Vector2(d.x, d.z), Vector2.ZERO, 0.7) - ShipMap.HERE))); if not q.out or absf(q.far - 160.0) > 0.1: out_ = 9.0
	ok(out_ < 1e-5 and bend < 1e-3, "M2 a way out 160 m off waits at the rim in its own direction, whole on the glass (%.1f mm over, %.2f degrees off)" % [out_ * 1000.0, rad_to_deg(bend)])
	m.signs.clear(); m._sign(ShipMap.SHIP, Vector3(12, 0, -14), 0.0, Vector2.ZERO, 0.0); ok(not m.signs[0].out and m.signs[0].at.distance_to(ShipMap.HERE + Vector2(12, 14) / k) < 1e-5, "M2 a ship 18 m off stands at its place")
	m.signs.clear(); m._sign(ShipMap.ATLAS, Vector3(0.6, 0, -1.0), 0.0, Vector2.ZERO, 0.0); ok(m.signs[0].at.distance_to(ShipMap.HERE) > 0.029, "M2 Atlas right beside her stands beside her sign, not on it (%.0f mm)" % (m.signs[0].at.distance_to(ShipMap.HERE) * 1000.0))
	# M3: two that wait in the same direction do not cover each other, nor their distances
	var least := INF
	for i in 24:
		m.signs.clear(); for j in 3: var g := TAU * i / 24.0 + 0.05 * j; m._sign(ShipMap.DOOR if j == 0 else ShipMap.SHIP, Vector3(sin(g), 0, cos(g)) * (120.0 + 30.0 * j), 0.0, Vector2.ZERO, 0.0)
		if fault != "clump": m._part()
		for j in 3: for n in j: var e: Vector2 = (m.signs[j].at - m.signs[n].at).abs(); least = minf(least, maxf(e.y / 0.0205, e.x / 0.092))
	ok(least >= 1.0, "M3 three signs in one direction never cover each other's figures (%.2f of what they need)" % least)
	# M4: what he shows takes the map's place only when it is important, and then long enough to look at
	var c := SubCockpit.new(); c.feed = {"big": 0.0}; var on := 0
	for i in 600: c._big = c.stays(1.0 / 60.0, true if fault == "always" else c.feed.big > 0.5); if c._big > 0.0: on += 1
	ok(on == 0, "M4 ten seconds of small looks: the map stays (%d steps of his picture)" % on); on = 0
	for i in 600: c._big = c.stays(1.0 / 60.0, i < 6); if c._big > 0.0: on += 1
	ok(on / 60.0 > SubCockpit.HOLDS - 0.1 and on / 60.0 < SubCockpit.HOLDS + 0.3, "M4 one important look of a tenth of a second: his picture for %.1f s, then the map again" % (on / 60.0))
	# M5: looks are laid over each other, so the picture's memory must be wiped before the first one and after a jump, or what a fresh start leaves in it (not a number) stays and the map is dark for ever (2 Jan 2027); and it must not be wiped on her way
	m._vp = SubViewport.new(); m._vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER; m._pen = ShaderMaterial.new(); var wiped: Array[bool] = []
	for p in [Vector2(104, 104), Vector2(112, 112), Vector2(112, 124), Vector2(-60, 20), Vector2(-60, 32)]:
		m._take(null, p, 96.0); wiped.append(m._vp.render_target_clear_mode == SubViewport.CLEAR_MODE_ONCE and fault != "kept")
	ok(wiped == ([true, false, false, true, false] as Array[bool]), "M5 the map's memory is wiped before the first look and after a jump, and never on her way %s" % [wiped]); m._vp.free()
	m.free(); c.free(); print("SHIP MAP: %d fail" % fails); quit(fails)
