## The parked ship works out only what someone could see (thread "Design and build the ships", 27 Dec 2026; the calm garden's time check: it took as long as Atlas while she just swam past). She swims by it twice on the same way, once with
## everything worked out every tick (AO_SHIP_THRIFT=0) and once as in the game, and both must look the same.
## T1 it wakes, bows, turns to her and says goodbye at the same moments   T2 it is drawn the same: heading, nose, height, lamps, tail   T3 the hull she can bump into is where it is drawn   T4 it takes less than a quarter of the time while she is far, half while she is near
## T5 from 11 m on it is drawn in few pieces, and every small part is still where it was (vessel_rig.gd _join; fault apart: a part joined 5 cm beside its place)
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_ship_thrift.gd [-- --fault deaf|apart]      deaf: it never gets its turn to listen; must fail
extends SceneTree
const LATE := 13      # ticks
const Packet := preload("res://core/m01_input/input_packet.gd")
const WAY := [[0.0, Vector3(-46, -9, 14)], [14.0, Vector3(-12, -9, 9)], [19.0, Vector3(-2, -8.5, 7.5)], [27.0, Vector3(2, -8, 6.5)], [33.0, Vector3(14, -9, 2)], [48.0, Vector3(52, -10, -16)], [56.0, Vector3(54, -10, -17)]]      # s, where she is
var g: GameRoot; var v: VesselRig; var fails := 0; var runs := []; var t := 0.0; var fault := ""; var clock: Clock

class Clock extends RefCounted:
	var v; var near := Vector2.ZERO; var far := Vector2.ZERO      # us, ticks
	func plug_tick(dt: float, s) -> void:
		var t0 := Time.get_ticks_usec(); v.plug_tick(dt, s); var u := Vector2(Time.get_ticks_usec() - t0, 1)
		if v._girl.body.motor.swimmer.pos.distance_to(v.sub.pos) < 24.0: near += u
		else: far += u
	func plug_write_actors(s) -> void: v.plug_write_actors(s)

func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); fails += int(not b)
func _inp(_t: float): return Packet.new()
func _rock(at: Vector3, size: Vector3) -> void: var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = size; c.shape = s; b.add_child(c); g.add_child(b); b.global_position = at
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--fault"): fault = a[a.find("--fault") + 1]
	_next()

## in real time the two swims get different steps, and T2 then fails though nothing is wrong (2 Jan 2027, seen twice): say so at once
func _process(dt: float) -> bool:
	if absf(dt - 1.0 / 60.0) < 1e-5: return false
	print("FAIL run it with --fixed-fps 60 (this step took %.4f s)" % dt); quit(2); return true

func _next() -> void:
	if g != null: g.queue_free(); g = null
	if runs.size() == 2: _judge(); return
	runs.append([]); t = 0.0
	g = GameRoot.new(); g.use_sea = false; g.bubbles_on = false; g.tide_on = false; g.input_source = _inp; g.spawn_feet = Vector3(0, -12, 0); g.spawn_swim = true; g.start_hour = 11.0; root.add_child(g)
	if not g.ready_done: await g.ready
	var fl := g.lagoon.find_child("StandInFloor", true, false); if fl != null: fl.free()
	_rock(Vector3(0, -11.75, 0), Vector3(400, 2, 400))      # the ground 2.75 m under its middle, as in the garden
	v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), Vector3(0, -8, 0)); v.thrift = runs.size() == 2; g.add_child(v); g.register_plug(v); clock = Clock.new(); clock.v = v
	for pm in g._plugs: if pm[0] == v: pm[0] = clock
	if runs.size() == 1: _pieces()
	_carry(); g.ticked.connect(_after)

func _pieces() -> void:
	for lod in [1, 2]:
		var drawn := 0; var was := 0; var lost := 0; var seen := 0; var there := {}; var hidden := []
		for m: MeshInstance3D in v.body.find_children("*", "MeshInstance3D", true, false):
			if absf(m.visibility_range_begin - VesselRig.FAR[lod - 1]) > 0.01 or m.mesh == null: continue
			var n := m.mesh.get_surface_count(); if m.visible: drawn += n
			if m in v._whole:
				for k in n: for p: Vector3 in m.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]: there[Vector3i((v.body.global_transform.affine_inverse() * m.global_transform * p * 250.0).round())] = true
			else: was += n
			if m.has_meta("joined"): hidden.append(m)
		for m: MeshInstance3D in hidden:
			var ps: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, ps.size(), maxi(ps.size() / 40, 1)):
				var at: Vector3 = (v.body.global_transform.affine_inverse() * m.global_transform * ps[i] + Vector3.UP * (0.05 if fault == "apart" else 0.0)) * 250.0; var hit := false; seen += 1
				for x in [-1, 0, 1]: for y in [-1, 0, 1]: for z in [-1, 0, 1]: hit = hit or there.has(Vector3i(at.round()) + Vector3i(x, y, z))
				lost += int(not hit)
		ok(drawn <= [20, 16][lod - 1] and lost * 50 < seen and seen > 300, "T5 from %.0f m on it is drawn in %d pieces, not in %d, and %d of %d points of its small parts are where they were" % [VesselRig.FAR[lod - 1], drawn, was, seen - lost, seen])

func _carry() -> void:
	var i := 0; while i < WAY.size() - 2 and t > WAY[i + 1][0]: i += 1
	var at: Vector3 = (WAY[i][1] as Vector3).lerp(WAY[i + 1][1], clampf((t - WAY[i][0]) / (WAY[i + 1][0] - WAY[i][0]), 0.0, 1.0)); var b = g.girl.body.motor.swimmer; var was: Vector3 = b.pos
	b.set_pose(at, 0.0, 0.0); b.vel = (at - was) * 60.0 if t > 0.0 else Vector3.ZERO; g.girl.body.global_position = at - Vector3(0, 0.42, 0)

func _after(_n: int) -> void:
	t += 1.0 / 60.0; _carry()
	if fault == "deaf" and v.thrift: v._wait = -9
	var x := v.body.global_transform; var e := x.basis.get_euler(); var h := v.hull.global_transform; var tail := Vector3(0, 0, 2.7)
	runs[-1].append([e.y, e.x, x.origin.y, v.mind.lamps, v.moves.tail, v.mind.state, v.mind.nods, v.mind.byes, (h * tail).distance_to(v._x1 * tail), v._girl.body.motor.swimmer.pos.distance_to(v.sub.pos)])
	if t > WAY[-1][0]: g.ticked.disconnect(_after); runs[-1] = {"rows": runs[-1], "near": clock.near.x / clock.near.y, "far": clock.far.x / clock.far.y}; _next.call_deferred()

func _judge() -> void:
	var a: Array = runs[0].rows; var b: Array = runs[1].rows; var most := [0.0, 0.0, 0.0, 0.0, 0.0]; var lag := 0.0; var late := 0; var worst := [0, 0, 0, 0, 0]; var turned := 0.0; var states := {}
	for i in a.size():
		for k in 4:      # it may do it a few ticks later, a gliding picture is always one step behind
			var least := INF; for j in range(maxi(i - 2, 0), mini(i + LATE + 1, b.size())): least = minf(least, absf(wrapf(a[i][k] - b[j][k], -PI, PI)))
			if least > most[k]: most[k] = least; worst[k] = [i / 60.0, a[i][9]]
		if i % 60 == 0 and i > 60 and i < a.size() - 90:      # the tail is never still: how far it swings counts, not at which moment
			var wide := Vector2.ZERO; for j in range(i - 60, i + 90): wide = Vector2(maxf(wide.x, absf(a[j][4])), maxf(wide.y, absf(b[j][4])))
			if absf(wide.x - wide.y) > most[4]: most[4] = absf(wide.x - wide.y); worst[4] = [i / 60.0, a[i][9]]
		if b[i][9] < 7.5: lag = maxf(lag, b[i][8])
		turned = maxf(turned, absf(a[i][0])); states[a[i][5]] = true
	for k in [5, 6, 7]:
		for i in range(1, a.size()):
			if a[i][k] != a[i - 1][k]:
				var j := i; while j < b.size() - 1 and b[j][k] != a[i][k]: j += 1
				var l := i; while l > 0 and b[l - 1][k] == a[i][k]: l -= 1
				late = maxi(late, mini(j - i, 999) if j > i else i - l if b[i][k] == a[i][k] else 999)
	ok(states.size() >= 4 and a[-1][6] > 0 and a[-1][7] > 0 and turned > 1.0, "T1 a real visit: it slept, woke, bowed (%d), dipped its lamps (%d) and turned %.0f degrees" % [a[-1][6], a[-1][7], rad_to_deg(turned)])
	ok(late <= LATE and a[-1][6] == b[-1][6] and a[-1][7] == b[-1][7], "T1 the same moments, at most %d ticks apart" % late)
	ok(most[0] < 0.035 and most[1] < 0.012 and most[2] < 0.012, "T2 drawn the same: heading within %.1f degrees, nose %.2f degrees, height %.0f mm" % [rad_to_deg(most[0]), rad_to_deg(most[1]), most[2] * 1e3]); ok(most[3] < 0.15 and most[4] < 0.08, "T2 lamps within %.2f, the tail's swing within %.1f degrees (after %.1f s, she is %.0f m away)" % ([most[3], rad_to_deg(most[4])] + worst[4]))
	ok(lag < 0.001, "T3 near her the hull stands where it is drawn, within %.1f mm at its tail" % (lag * 1e3))
	ok(runs[1].far < runs[0].far * 0.25 and runs[1].near < runs[0].near * 0.5, "T4 a tick takes %.0f us while she is far (all of it: %.0f), %.0f while she is near (%.0f)" % [runs[1].far, runs[0].far, runs[1].near, runs[0].near])
	print("SHIP THRIFT %d failed" % fails); quit(1 if fails > 0 else 0)
