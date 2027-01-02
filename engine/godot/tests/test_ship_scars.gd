## The ship keeps its scars (thread "Design and build the ships", 27 Dec 2026; core/m09_vessel/ship_scars.gd): real knocks against a real wall, through the ship's own drive.
## S1 a knock leaves its mark where the hull met the wall   S2 dragging leaves scratches that run the way it went   S3 a gentle touch leaves none   S4 the glass takes only faint lines, never torn paint, and they are kept apart from the hull's   S5 however it is driven, it stays a ship: few places, little of the coat
## S6 the next place knows the same scars   S7 the reef's lime is off again after some minutes, the scars are not   S8 it costs next to nothing
## S9 the harder the blow and the faster the scrape, the worse the mark, and blows at one place add up   S10 every part outside can be marked: tail first into the wall, up into a roof, and each part touched from outside keeps its mark on itself
## S11 the metal gives way only under a hard blow: the harder the deeper (2 to 7 cm at the worst), at most eight dents, each inside its own torn paint, and a scratch knows which way the hull looks there (fault soft_metal: a light touch dents it)   S12 the painted 03 counts as paint, so it chips with the coat (fault rubber: as it was until 29 Dec 2026)   S13 wherever the worst blow falls, the hollow stops before the wall behind it and before the next ring of rubber (fault thin_air: as if nothing stood behind the skin)
## S14 an engine knocked at its front or back, as the world tells it while the engine hangs tipped: the lip is bent, 3 to 4.5 cm at the worst, and neither the screw's circle nor the lens is reached (fault deep_lip: as if the ring round the lens and the duct gave way like the rest)
## S15 the glass keeps at most eight places, never deeper than soft acrylic goes, none of them pushes a mark off the hull, and the next place knows them (fault glass_greedy: they count as the hull's)
## S16 one long scrape is a few gouges from end to end, not a new set at every place: it stays where it first caught while it grows, to and fro is the same one, one across it is another, at most eight (fault tangle: every place turns a little, as if each had its own way)
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_ship_scars.gd [-- --fault beside|forgets|soft_metal|rubber|thin_air|deep_lip|glass_greedy|tangle]      beside: the marks sit half a metre off; forgets: the next place starts with a new ship. All must fail.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd"); const Scars = preload("res://core/m09_vessel/ship_scars.gd")
const WALL := 40.0      # x of the wall's face
const ROOF := -4.0      # y of the underside of a roof over x = 0
var g: GameRoot; var v: VesselRig; var fails := 0; var fault := ""; var n := 0; var part := -1; var us := []
## name, m between hull and wall, turned by (degrees), m/s: towards the wall, along it, up
var parts := [["soft", 0.10, 0.0, 0.35, 0.0, 40], ["knock", 0.30, 0.0, 3.0, 0.0, 60], ["drag", 0.06, 0.0, 0.9, -4.5, 90], ["glass", 0.30, 90.0, 3.2, 0.0, 60], ["light", 0.05, 0.0, 1.0, 0.0, 40], ["crash", 0.10, 0.0, 5.5, 0.0, 40], ["tail", 0.30, -90.0, 3.0, 0.0, 60], ["roof", 0.30, 0.0, 0.0, 0.0, 60]]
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
		var roof := StaticBody3D.new(); var rc := CollisionShape3D.new(); var rs := BoxShape3D.new(); rs.size = Vector3(20, 4, 20); rc.shape = rs; roof.add_child(rc); g.add_child(roof); roof.global_position = Vector3(0, ROOF + 2.0, 0)
		VesselRig._lived.clear(); v = _rig(); if fault == "beside": v.fault_scar = Vector3(0, 0.3, 0.4)
		return false
	if part < 0 or n >= parts[part][5]:
		if part >= 0: _judge(parts[part])
		part += 1; n = 0; _hard = 0.0
		if part >= parts.size(): _rest(); print("SHIP SCARS %d failed" % fails); quit(1 if fails > 0 else 0); return true
		var p: Array = parts[part]; v.scars.marks.clear(); v.scars.sheets.clear(); v.scars.fresh.clear()
		var wide := 2.18 if p[2] == 0.0 else 1.23 if p[2] > 0.0 else 2.5; v.sub.set_pose(Vector3(WALL - wide - p[1], -8, 0) if p[0] != "roof" else Vector3(0, ROOF - 1.75, 0), -deg_to_rad(p[2])); v._last = v.sub.pos; v.cradle.settle(v.frame().basis, v.sub.yaw); v.sub.vel = Vector3(p[3], 0, p[4]) if p[0] != "roof" else Vector3(0, 3.0, 0)
	n += 1
	if v.sub.touch.has("point") and v.sub.touch.impact > _hard: _hard = v.sub.touch.impact; _hit = v.frame().affine_inverse() * (v.sub.touch.point as Vector3)
	if parts[part][0] in ["tail", "roof"] and v.scars.marks.is_empty(): v.sub.vel = Vector3(2.6, 0, 0) if parts[part][0] == "tail" else Vector3(0, 2.6, 0)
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
		"light": _light = most; ok(most > 0.15 and most < 0.42, "S9 a light touch only scuffs, %.2f" % most)
		"crash": ok(most > _light + 0.35, "S9 a crash tears it open, %.2f against %.2f" % [most, _light])
		"tail": ok(not m.is_empty() and m.all(func(q): return (q.at as Vector3).z > 1.2), "S10 tail first into the wall: the mark is at the stern")
		"roof": ok(not m.is_empty() and m.all(func(q): return (q.at as Vector3).y > 0.9), "S10 up into a roof: the mark is on top of the arch")
		"glass": ok(m.size() > 0 and m.all(func(q): return q.glass and q.a <= Scars.PANE_MOST and absf((q.at as Vector3).length() - VesselRig.WINDOW) < 0.01 or not q.glass and q.at.z > -0.75) and v.scars.sheets.is_empty(), "S4 straight at the wall with the ball: %d faint places on the glass, no paint torn" % m.size())
var _kept := []; var _light := 0.0
const OUTSIDE := {"arch": [[0.75, 1.15, 0.5], [0.55, 0.8, 0.0]], "tail fin": [[0.10, 0.05, 2.5], [1, 0, 0]], "tail's root": [[0.4, -0.5, 2.05], [1, 0, 0]], "engine's end": [[1.8, 0.2, 0.95], [0, 1, 0]], "lamp": [[2.2, -0.3, -0.2], [1, 0, 0]], "tank": [[0.85, -1.6, 0.9], [0, -1, 0]], "belly": [[0.0, -1.20, 1.35], [0, -1, 0]], "back": [[0.45, -0.05, 1.25], [0, 1, 0]]}      # beside each part, and the way out from it

func _rest() -> void:
	var s = Scars.new(); seed(5); var t0 := Time.get_ticks_usec(); var took := []
	var skin := []; for c in v._skin_at.values(): skin.append_array(c)
	for i in 600: s._wait = 0.0; s._calm = 0.0; var q: Array = skin[randi() % skin.size()]; var w := Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0; t0 = Time.get_ticks_usec(); s.touch(q[0], randf() * 4.0, w); took.append(Time.get_ticks_usec() - t0)
	var bare := 0.0; for q in skin: var c := Vector3i(((q[0] - Scars.LO) / Scars.CELL).round()); var im: Image = s.sheets[clampi(c.z, 0, Scars.N.z - 1)]; bare += float(im.get_pixel(clampi(c.x, 0, 63), clampi(c.y, 0, 43)).a > 0.45)
	ok(s.marks.size() <= Scars.MOST and bare / skin.size() < 0.12, "S5 after 600 knocks: %d places, %.0f %% of the coat has lost much" % [s.marks.size(), 100.0 * bare / skin.size()])
	s = Scars.new(); var first := Vector3.ZERO; var still := true
	for i in 14:
		for o in 3: s._wait = 0.0; s.touch(Vector3(2.05, -0.1, -0.3 + 0.09 * i), 0.0, Vector3(0, 0, 3.2 if i % 2 == 0 else -3.2).rotated(Vector3.RIGHT, 0.9 * i if fault == "tangle" else 0.0), Vector3.RIGHT)
		var p_: Vector4 = s.gouges()[0][0]; if i == 0: first = Vector3(p_.x, p_.y, p_.z)
		still = still and Vector3(p_.x, p_.y, p_.z) == first
	var one: Array = s.gouges(); var long_: float = one[3][0].y - one[3][0].x; for o in 3: s._wait = 0.0; s.touch(Vector3(2.05, -0.1, 0.3), 0.0, Vector3(0, 3.2, 0), Vector3.RIGHT)
	var two: int = s.gouges()[0].size()
	for i in 90: s._wait = 0.0; s.touch(Vector3(1.9, 0.3 * (i % 6) - 1.0, 0.5 * (i / 6 % 5) - 0.5), 0.0, Vector3(0, 0, 3.2), Vector3.RIGHT)
	ok(one[0].size() == 1 and still and long_ > 1.5 and two == 2 and s.gouges()[0].size() <= Scars.GOUGES, "S16 a scrape of 1.2 m along an engine is %d scrape of %.1f m and never jumped (%s); one across it makes %d; after thirty more places %d are drawn" % [one[0].size(), long_, still, two, s.gouges()[0].size()])
	s = Scars.new(); var at := Vector3(1.9, -0.3, -0.3); var rung := []; for w in [0.6, 1.2, 2.0, 3.0, 4.0]: s.marks.clear(); s._calm = 0.0; s.touch(at, w, Vector3.ZERO); rung.append(s.marks[0].a * s.marks[0].r)
	var fast := []; for w in [0.8, 2.0, 3.5, 5.0]:
		s.marks.clear(); for i in 20: s._wait = 0.0; s.touch(at, 0.0, Vector3(0, 0, -w))
		fast.append(s.marks[0].a * s.marks[0].r)
	s.marks.clear(); for i in 3: s._calm = 0.0; s.touch(at, 1.2, Vector3.ZERO)
	var up := true; for i in rung.size() - 1: up = up and rung[i + 1] > rung[i] * 1.1
	for i in fast.size() - 1: up = up and fast[i + 1] > fast[i] * 1.1
	ok(up and s.marks[0].a > 0.6 and s.marks.size() == 1, "S9 every step harder or faster leaves a worse mark, and three light blows at one place add up to %.2f" % s.marks[0].a)
	var missed := []; for k in OUTSIDE: var o := Vector3(OUTSIDE[k][0][0], OUTSIDE[k][0][1], OUTSIDE[k][0][2]); var w: Vector3 = v.on_skin(o, -Vector3(OUTSIDE[k][1][0], OUTSIDE[k][1][1], OUTSIDE[k][1][2]).normalized()); if w == Vector3.INF or w.distance_to(o) > 0.32: missed.append([k, w])
	ok(missed.is_empty(), "S10 each of %d parts outside keeps its own mark %s" % [OUTSIDE.size(), str(missed)])
	s = Scars.new(); seed(5); for i in 600: s._wait = 0.0; s._calm = 0.0; var q: Array = skin[randi() % skin.size()]; s.touch(q[0], randf() * 4.0, Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * 8.0)

	s.marks.clear(); s.clean(); for i in 60: s._wait = 0.0; var q: Array = skin[(i * 97) % skin.size()]; s.touch(q[0], 0.0, Vector3(0, 0, -0.8))
	var full: int = s.marks.size(); s._calm = 0.0; s.touch(Vector3(0.1, 1.3, 0.5), 4.0, Vector3.ZERO); var top: Array = s.marks.filter(func(m): return m.a > 0.8)
	ok(full == Scars.MOST and s.marks.size() == Scars.MOST and top.size() == 1 and top[0].at.y > 1.2, "S5 with all %d places taken by scuffs a crash still leaves its mark where it was" % full)
	var again = Scars.new(); again.retold(s.told()); var same := 0; for z in s.sheets.size(): same += int(s.sheets[z].get_data() == again.sheets[z].get_data())
	print("-- told again: %d of %d sheets the same" % [same, s.sheets.size()])
	s = Scars.new(); var deep := []; for w in [1.0, 2.6, 3.4, 4.0]: s.marks.clear(); s._calm = 0.0; s.touch(at, w + (2.0 if fault == "soft_metal" and w == 1.0 else 0.0), Vector3.ZERO, Vector3.RIGHT); var d: Array = s.dents(); deep.append(float(d[1][0].w) if not d[0].is_empty() else 0.0)
	var within: bool = s.dents()[0][0].w < s.marks[0].r; s = Scars.new(); for i in 12: s._calm = 0.0; s.touch(skin[(i * 211) % skin.size()][0], 4.0, Vector3.ZERO, skin[(i * 211) % skin.size()][1])
	var many: Array = s.dents()[0]; var out: Color = s.sides[clampi(roundi((s.marks[0].at.z - Scars.LO.z) / Scars.CELL), 0, Scars.N.z - 1)].get_pixel(clampi(roundi((s.marks[0].at.x - Scars.LO.x) / Scars.CELL), 0, 63), clampi(roundi((s.marks[0].at.y - Scars.LO.y) / Scars.CELL), 0, 43)); var looks := Vector3(out.r, out.g, out.b) * 2.0 - Vector3.ONE
	ok(deep[0] == 0.0 and deep[1] > 0.004 and deep[2] > deep[1] and deep[3] > deep[2] and deep[3] > 0.02 and deep[3] < 0.07 and within and many.size() == Scars.DENTS and many[5].w > 0.0 and looks.dot(skin[0][1]) > 0.7, "S11 dents by the blow: %s; %d of them at most; the hull looks out where it was knocked (%.2f)" % [str(deep.map(func(q): return snappedf(q, 0.001))), many.size(), looks.dot(skin[0][1])])
	var bad := 0; var tight := 0; var tried := 0
	for i in 300:
		var q: Array = skin[(i * 173) % skin.size()]; if q[2]: continue
		var room: Vector3 = v.room_at(q[0], q[1]); s = Scars.new(); s.touch(q[0], 4.0, Vector3.ZERO, q[1], Vector3(0.1, 1.0, 0.0) if fault == "thin_air" else room); var d: Array = s.dents(); tried += 1; tight += int(room.x < 0.05 or room.y < 0.12); bad += int(d[1][0].w > 0.61 * room.x or d[0][0].w > maxf(0.86 * room.y, 0.051))
	ok(tried > 200 and tight > 20 and bad == 0, "S13 the worst blow at %d places, %d of them with a wall or a ring close by: %d dents go too far" % [tried, tight, bad])
	_lips(); _pane(skin)
	var ink := 0; var paint := 0
	for q: Array in _number(): ink += 1; paint += int((0.65 if fault == "rubber" else q[1]) < 0.43)
	ok(ink > 50 and paint == ink, "S12 %d of the number's %d points are paint" % [paint, ink])
	VesselRig._lived = {} if fault == "forgets" else {v.rec.id: _kept}; var next := _rig(); ok(next.scars.told() == _kept and next.scars.marks.size() > 0 and next._box != null, "S6 the ship in the next place has the same %d scars" % next.scars.marks.size())
	for i in 60 * 60 * 6: v.scars.step(1.0 / 60.0)
	ok(v.scars.fresh.is_empty(), "S7 the lime is washed off after six minutes")
	v.scars.marks.clear(); v.scars.touch(Vector3(1.8, -0.3, 0.9), 3.0, Vector3.ZERO); t0 = Time.get_ticks_usec(); for i in 20: v.scars.changed = true; v._show_scars()
	var show := (Time.get_ticks_usec() - t0) / 20.0; t0 = Time.get_ticks_usec(); v.sub.touch = {}; for i in 2000: v._scar(1.0 / 60.0)
	took.sort(); var most: float = took[570]
	var seek := []; for i in 200: var q: Array = skin[(i * 173) % skin.size()]; t0 = Time.get_ticks_usec(); v.on_skin(q[0], q[1]); var t1 := Time.get_ticks_usec(); v.room_at(q[0], q[1]); seek.append(Vector2(t1 - t0, Time.get_ticks_usec() - t1))
	var far_ := Vector2.ZERO; for q in seek: far_ += q / seek.size()
	print("-- finding the place on the skin takes %.0f us, the room behind it %.0f" % [far_.x, far_.y])
	var idle := (Time.get_ticks_usec() - t0) / 2000.0; ok(most < 1500.0 and show < 1500.0 and idle < 4.0, "S8 a knock takes %.0f us (19 of 20 are quicker), handing it to the picture %.0f, a tick without one %.1f" % [most, show, idle])

## look/ship_scars.gdshaderinc scar_dent for a straight blow at a lip, worked out here: how far a point of the skin goes
const FOLD := [Vector2(1.00, 0.00), Vector2(0.32, 0.80), Vector2(-0.91, 0.55), Vector2(-0.75, -0.50), Vector2(0.35, -0.91)]
func _push(p: Vector3, at: Vector4, way: Vector4, out: Vector4) -> Vector3:
	var s := Vector3(out.x, out.y, out.z); var d := p - Vector3(at.x, at.y, at.z); var e := Vector3.UP if absf(s.y) < 0.9 else Vector3.RIGHT; e = (e - s * e.dot(s)).normalized(); var f := s.cross(e); var q := Vector2(d.dot(e), d.dot(f)) / at.w; var sunk := d.dot(s)
	var on := 1.0 - smoothstep(0.6, 1.2, absf(sunk) / at.w); var r := Vector2(absf(p.x) - Scars.AXLE.x, p.y - Scars.AXLE.y).length()
	if fault != "deep_lip": on *= smoothstep(0.165, 0.225, r) if p.z < 0.0 else lerpf(minf(1.0, 0.020 / (way.w * Vector2(s.x, s.y).length() + 1e-4)), 1.0, smoothstep(0.262, 0.300, r))
	var k := q.rotated(out.w - 10.0); var s8 := 1e-9; for j: Vector2 in FOLD: s8 += pow(maxf(k.dot(j), 0.0), 8.0)
	var rho := pow(s8, 0.125); return s * way.w * on * lerpf(1.12 * rho * rho - 1.0, 0.12 * pow(1.0 - clampf((rho - 1.0) / 0.45, 0.0, 1.0), 2.0), smoothstep(0.75, 1.25, rho))

func _lips() -> void:
	var pod := []; var lamp := []; var screw := 0.0
	for part_: String in ["pod_r", "lamp_r", "prop_r"]:
		for k in (v._parts[part_][0] as MeshInstance3D).mesh.get_surface_count():
			var mi: MeshInstance3D = v._parts[part_][0]; for p: Vector3 in mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
				var q := p + mi.position; var r := Vector2(q.x - Scars.AXLE.x, q.y - Scars.AXLE.y).length()
				if part_ == "prop_r": screw = maxf(screw, Vector2(p.x, p.y).length())      # (round its own axle: it hangs tipped with the engine)
				elif part_ == "lamp_r" and q.z < -0.32 and r < 0.17: lamp.append(q)
				elif part_ == "pod_r" and q.z > 1.14 and r < 0.262 and r > 0.235: pod.append(q)
	var tip: Basis = Basis(Vector3.RIGHT, v.moves.engine[1]); var hub := Vector3(1.8, -0.3, 0.0); var bent := []; var gap := INF; var lens := 0.0; var wrong := 0
	for i in 48:      # round both ends, from outside and from straight ahead or behind
		var w := TAU * i / 24.0; var back := i < 24; var out := Vector3(cos(w), sin(w), (0.9 if i % 2 == 0 else 0.1) * (1.0 if back else -1.0)).normalized(); var p := Vector3(1.8, -0.3, 1.02 if back else -0.14) + Vector3(cos(w) * 0.12, sin(w) * 0.12, 0.0) + out * 0.25; p = hub + tip * (p - hub); var n := tip * -out      # (the world tells which way the rock looks)
		v.scars.clean(); v.scars._calm = 0.0; v.scars._wait = 0.0; v.sub.touch = {"point": v.frame() * p, "normal": v.frame().basis * n, "impact": 4.2, "vel": Vector3.ZERO}; v._scar(1.0 / 60.0); var d: Array = v.scars.dents()
		if d[0].is_empty() or d[2][0].w < 9.0 or (d[0][0].z > 0.9) != back or d[0][0].z > -0.16 and d[0][0].z < 0.95: wrong += int(back or i % 2 == 0 or d[0].is_empty() or d[0][0].w > d[0][0].z - Scars.AXLE.z); continue      # (one from the side may meet the lamp's flank: then it ends before the lip)
		bent.append(d[1][0].w)
		if back:      # the duct's wall is one straight piece from its rim (z 1.15) to its foot (0.34): beside the blades (1.00 and less) it goes in by 0.82 of that
			for q: Vector3 in pod: var m := Vector3(1.8, -0.3, q.z) + Vector3(q.x - 1.8, q.y + 0.3, 0.0).normalized() * 0.243 + _push(q, d[0][0], d[1][0], d[2][0]) * 0.82; gap = minf(gap, Vector2(m.x - 1.8, m.y + 0.3).length() - screw)
		else: for q: Vector3 in lamp: lens = maxf(lens, _push(q, d[0][0], d[1][0], d[2][0]).length())
	bent.sort(); ok(wrong == 0 and bent[0] > 0.03 and bent[-1] < 0.045 and gap > 0.001 and lens < 0.006 and lamp.size() > 20 and pod.size() > 20, "S14 48 blows at the front and back of a tipped engine: %d went elsewhere, lips bent %.0f to %.0f mm, %.0f mm left before the screw, the lens's ring moves %.1f mm" % [wrong, bent[0] * 1000.0 if bent.size() else 0.0, bent[-1] * 1000.0 if bent.size() else 0.0, gap * 1000.0, lens * 1000.0])

func _pane(skin: Array) -> void:
	var s = Scars.new()
	for i in 200: s._wait = 0.0; s._calm = 0.0; s.touch(skin[(i * 97) % skin.size()][0], 1.0, Vector3.ZERO)
	var hull := func() -> int: return s.marks.filter(func(q): return not q.glass).size()
	var before: int = hull.call(); seed(3)
	for i in 300: s._wait = 0.0; s._calm = 0.0; var n := Vector3(randf() - 0.5, randf() - 0.5, -randf()).normalized(); s.touch(n * 1.26 if fault == "glass_greedy" else Vector3.INF, 3.0 * randf(), Vector3.ZERO, Vector3.ZERO, Vector3(0.1, 1.0, 0.0), n * 1.26, Vector3(randf() - 0.5, randf() - 0.5, 0.3) * 6.0)
	var p: Array = s.pane(); var again = Scars.new(); again.retold(s.told()); var worst := 0.0; for w: Vector4 in p[1]: worst = maxf(worst, w.w)
	var same: bool = s.marks.filter(func(q): return not q.glass).all(func(q): return (q.at as Vector3).length() > 1.27 or absf(q.a - Scars.LIGHT) < 0.3 and (q.at as Vector3).z > -0.75)
	ok(hull.call() == before and same and p[0].size() == Scars.PANE and worst <= Scars.PANE_MOST and again.pane() == p, "S15 after 300 slides over the glass: %d places on it, at most %.2f deep, the hull keeps its %d of %d" % [p[0].size(), worst, hull.call(), before])

## the points of the painted number on the right engine: where, how rough
func _number() -> Array:
	var o := []
	for mi: MeshInstance3D in v.body.find_children("pod_r*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(k); var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var c = a[Mesh.ARRAY_COLOR]; var u = a[Mesh.ARRAY_TEX_UV]
			if c == null or u == null: continue
			for i in p.size(): if p[i].x > 0.34 and absf(p[i].z - 0.62) < 0.10 and p[i].y > -0.05 and p[i].y < 0.11 and c[i].r < 0.3: o.append([p[i], u[i].x])
	return o
