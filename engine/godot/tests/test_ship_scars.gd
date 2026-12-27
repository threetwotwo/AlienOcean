## The ship keeps its scars (thread "Design and build the ships", 27 Dec 2026; core/m09_vessel/ship_scars.gd): real knocks against a real wall, through the ship's own drive.
## S1 a knock leaves its mark where the hull met the wall   S2 dragging leaves scratches that run the way it went   S3 a gentle touch leaves none   S4 the glass stays clear, she must see   S5 however it is driven, it stays a ship: few places, little of the coat
## S6 the next place knows the same scars   S7 the reef's lime is off again after some minutes, the scars are not   S8 it costs next to nothing
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_ship_scars.gd [-- --fault beside|forgets]      beside: the marks sit half a metre off; forgets: the next place starts with a new ship. Both must fail.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd"); const Scars = preload("res://core/m09_vessel/ship_scars.gd")
const WALL := 40.0      # x of the wall's face
var g: GameRoot; var v: VesselRig; var fails := 0; var fault := ""; var n := 0; var part := -1; var us := []
## name, m between hull and wall, turned by (degrees), m/s: towards the wall, along it, up
var parts := [["soft", 0.10, 0.0, 0.35, 0.0, 40], ["knock", 0.30, 0.0, 3.0, 0.0, 60], ["drag", 0.06, 0.0, 0.9, -4.5, 90], ["glass", 0.30, 90.0, 3.2, 0.0, 60]]
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func _inp(_t: float): return Packet.new()
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--fault"): fault = a[a.find("--fault") + 1]
	g = GameRoot.new(); g.use_sea = false; g.bubbles_on = false; g.tide_on = false; g.input_source = _inp; g.spawn_feet = Vector3(0, -12, 60); g.spawn_swim = true; g.start_hour = 11.0; root.add_child(g)

func _rig() -> VesselRig: var r := VesselRig.new(); r.game = g; r.thrift = false; r.start = Transform3D(Basis(), Vector3(0, -8, 0)); g.add_child(r); g.register_plug(r); return r
func _physics_process(_dt: float) -> bool:
	if not g.ready_done: return false
	if v == null:
		var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(4, 40, 200); c.shape = s; b.add_child(c); g.add_child(b); b.global_position = Vector3(WALL + 2.0, -8, 0)
		VesselRig._lived.clear(); v = _rig(); if fault == "beside": v.fault_scar = Vector3(0, 0.3, 0.4)
		return false
	if part < 0 or n >= parts[part][5]:
		if part >= 0: _judge(parts[part])
		part += 1; n = 0; _hard = 0.0
		if part >= parts.size(): _rest(); print("SHIP SCARS %d failed" % fails); quit(1 if fails > 0 else 0); return true
		var p: Array = parts[part]; v.scars.marks.clear(); v.scars.sheets.clear(); v.scars.fresh.clear()
		var wide := 2.18 if p[2] == 0.0 else 1.23; v.sub.set_pose(Vector3(WALL - wide - p[1], -8, 0), -deg_to_rad(p[2])); v._last = v.sub.pos; v.cradle.settle(v.frame().basis, v.sub.yaw); v.sub.vel = Vector3(p[3], 0, p[4])
	n += 1
	if v.sub.touch.has("point") and v.sub.touch.impact > _hard: _hard = v.sub.touch.impact; _hit = v.frame().affine_inverse() * (v.sub.touch.point as Vector3)
	if parts[part][0] == "drag" and n < 70: v.sub.vel.x = maxf(v.sub.vel.x, 0.25); v.sub.vel.z = -4.5      # someone steers it along the wall
	return false

var _hard := 0.0; var _hit := Vector3.ZERO      # the hardest contact as the world told it, in the hull's own axes
func _as_it_hangs(at: Vector3) -> Vector3: var hub := Vector3(signf(at.x) * 1.8, -0.3, 0.0); return hub + Basis(Vector3.RIGHT, v.moves.engine[0 if at.x < 0.0 else 1]) * (at - hub) if absf(at.x) > 1.38 else at      # an engine hangs tipped up; its marks are kept as at rest
func _judge(p: Array) -> void:
	var m: Array = v.scars.marks; var most := 0.0; var off := 0.0; var askew := 0.0
	for q in m: most = maxf(most, q.a); var at: Vector3 = v.frame() * (q.at as Vector3); off = maxf(off, _as_it_hangs(q.at).distance_to(_hit)); askew = maxf(askew, rad_to_deg(acos(clampf(absf((q.along as Vector3).z), 0.0, 1.0))) if q.along != Vector3.ZERO else 90.0)
	print("-- %s: %d places, at most %.2f of the paint, up to %.0f mm from where it met the rock, %s" % [p[0], m.size(), most, off * 1000.0, str(m.map(func(q): return (q.at as Vector3).snapped(Vector3.ONE * 0.01)))])
	match p[0]:
		"soft": ok(m.is_empty(), "S3 a gentle touch leaves nothing")
		"knock": ok(m.size() in [1, 2, 3] and most > 0.4, "S1 a knock at 3 m/s leaves a clear mark, %d places" % m.size()); ok(off < 0.22 and not m.is_empty(), "S1 it sits where the hull met the wall, within %.0f mm" % (off * 1000.0))
		"drag": ok(not m.is_empty() and most > 0.15 and most <= 0.67, "S2 dragging takes off some paint, %.2f" % most); ok(not m.is_empty() and askew < 12.0, "S2 the scratches run the way it went, within %.0f degrees" % askew); _kept = v.scars.told()
		"glass": ok(m.all(func(q): return (q.at as Vector3).z > -0.75), "S4 straight at the wall with the ball: the glass stays clear, %d places beside it" % m.size())
var _kept := []

func _rest() -> void:
	var s = Scars.new(); seed(5); var t0 := Time.get_ticks_usec(); var took := []
	var skin := []; for c in v._skin_at.values(): skin.append_array(c)
	for i in 600: s._wait = 0.0; s._calm = 0.0; var q: Array = skin[randi() % skin.size()]; var w := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0; t0 = Time.get_ticks_usec(); s.touch(q[0], randf() * 4.0, w); took.append(Time.get_ticks_usec() - t0)
	var bare := 0.0; for q in skin: var c := Vector3i(((q[0] - Scars.LO) / Scars.CELL).round()); var im: Image = s.sheets[clampi(c.z, 0, Scars.N.z - 1)]; bare += float(im.get_pixel(clampi(c.x, 0, 63), clampi(c.y, 0, 43)).a > 0.45)
	ok(s.marks.size() <= Scars.MOST and bare / skin.size() < 0.12, "S5 after 600 knocks: %d places, %.0f %% of the coat has lost much" % [s.marks.size(), 100.0 * bare / skin.size()])
	var again = Scars.new(); again.retold(s.told()); var same := 0; for z in s.sheets.size(): same += int(s.sheets[z].get_data() == again.sheets[z].get_data())
	print("-- told again: %d of %d sheets the same" % [same, s.sheets.size()])
	VesselRig._lived = {} if fault == "forgets" else {v.rec.id: _kept}; var next := _rig(); ok(next.scars.told() == _kept and next.scars.marks.size() > 0 and next._box != null, "S6 the ship in the next place has the same %d scars" % next.scars.marks.size())
	for i in 60 * 60 * 6: v.scars.step(1.0 / 60.0)
	ok(v.scars.fresh.is_empty(), "S7 the lime is washed off after six minutes")
	v.scars.marks.clear(); v.scars.touch(Vector3(1.8, -0.3, 0.9), 3.0, Vector3.ZERO); t0 = Time.get_ticks_usec(); for i in 20: v.scars.changed = true; v._show_scars()
	var show := (Time.get_ticks_usec() - t0) / 20.0; t0 = Time.get_ticks_usec(); v.sub.touch = {}; for i in 2000: v._scar(1.0 / 60.0)
	took.sort(); var most: float = took[570]
	var idle := (Time.get_ticks_usec() - t0) / 2000.0; ok(most < 1500.0 and show < 1500.0 and idle < 4.0, "S8 a knock takes %.0f us (19 of 20 are quicker), handing it to the picture %.0f, a tick without one %.1f" % [most, show, idle])
