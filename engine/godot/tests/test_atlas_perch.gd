## Atlas on a ship's lid (core/m39_companion/atlas_perch.gd): called and sent away again on a standing ship, one at full speed in a bend, one that dives; and with no water over it. No engine world.
## The dock (core/m39_companion/atlas_dock.gd, L13 to L17): its hubs stay in his flanks as both are drawn, each step waits for the one before, he aims at what he looks at while the ship rocks.
## Run: godot --headless --path . --script res://tests/test_atlas_perch.gd [-- --fault drops|hangs|blind|stiff|loose|hasty|slack|deaf|slow]     exit 0 = pass
##   drops: he falls the last half metre; hangs: his wings stay down; blind: the ship's motion is not told; stiff: he sits as the flight has him, not as the ship is drawn
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
const Perch := preload("res://core/m39_companion/atlas_perch.gd")
const Rig := preload("res://adapters/godot/atlas_rig.gd")
const DockRig := preload("res://adapters/godot/atlas_dock_rig.gd")
var rig: Node3D
const R := 2.45; const LID := Vector3(0, 1.38, 0.1)
var bad := 0
var far := Vector3.INF         # from where the ship is, he is put there just before the call
var aim := NAN                # rad from his heading as he touches: there is what he must look at once he is down
var tumble := 0.0              # rad/s the hull rolls and dives over from second 15 on
var rock := 0.052             # how far the ship as drawn leans to each side (rad)
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

class Roof:
	extends RefCounted
	var y := INF
	func nearest_surface(p: Vector3, r: float, _f = null) -> Dictionary: return {"dist": y - p.y, "normal": Vector3.DOWN, "point": Vector3(p.x, y, p.z)} if y - p.y < r else {}
	func ray(_a: Vector3, _b: Vector3) -> Dictionary: return {}

##   hasty: his wings fold while he is still coming down; slow: the arms crawl; slack: the arms stay short as he is lifted; deaf: the ship's leaning is not told
## speed m/s, bend rad/s, dive m/s: from 3 s on; called at 6 s, sent away at 44 s, 54 s in all
func run(hz: int, speed: float, bend: float, dive: float, fault: String, roof_at := INF) -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var p = Perch.new(); var dt := 1.0 / hz; var c := Vector3(0, -8, 0); var y := 0.0; var world := Roof.new()
	var o := {"states": ["away"], "sink": 0.0, "acc": 0.0, "low": INF, "off": 0.0, "wings": INF, "ball": INF, "spin": 0.0, "turned": 0.0, "touch": 0.0, "path": [], "sat": 0.0, "jump": 0.0, "level": 1.0, "look": 0.0, "looks": [], "laid_t": 0.0, "early": 0.0, "wings_at": [], "far": 0.0, "up_at": 0.0}
	f.place(f.seat({"pos": c, "yaw": 0.0, "hull": R}, 1.0)); var v0 := Vector3.ZERO; var d0 := Transform3D.IDENTITY; var d_was := Transform3D.IDENTITY; o.merge({"landed": 0.0, "ready_at": 0.0, "spin_ring": 0.0, "ring0": 0.0, "wound": 0.0, "fast_down": 0.0, "held_at": 0.0, "free_at": 0.0, "gone_at": 0.0, "hub": 0.0, "order": [], "aim": 0.0, "aimed": 0.0, "aims": 0.0, "tilt": [0.0, 0.0], "bad": [], "run": 0.0, "give": 0.0, "squeeze": 0.0}); var t_sat := 0.0
	for i in int(54.0 * hz):
		var t := i * dt; var k := smoothstep(3.0, 5.5, t); y += bend * k * dt; var v := Vector3(-sin(y), 0, -cos(y)) * speed * k + Vector3.UP * dive * k; c += v * dt
		var at := Transform3D(Basis(Vector3.UP, y), c) * Transform3D(Basis(), LID); world.y = at.origin.y + 0.8 if t > roof_at else INF
		var her := {"pos": c, "vel": v, "yaw": y, "look": Vector3(-sin(y), 0, -cos(y)), "busy": true, "hull": R}
		var finds := [{"id": "fish", "pos": c + Vector3(sin(t * 0.9), 0.35, cos(t * 0.9)) * 4.0, "study": false}, {"id": "astern", "pos": c - Vector3(-sin(y), -0.1, -cos(y)) * 4.5, "study": false}, {"id": "far", "pos": c + Vector3(6.0, 1.0, -10.0), "study": false}]
		if far.is_finite() and absf(t - 6.0) < 0.6 * dt: f.place(c + far)
		m.step(dt, f, her, finds, world)
		if is_finite(aim) and p.docked: f.look_at = f.pos + Basis(Vector3.UP, y + o.landed + aim) * Vector3(0, -0.3, -4.0)
		if fault == "hangs": for q in 2: m.blade[q].x = minf(m.blade[q].x, 20.0)
		if fault == "hangs" and p.state == "down" and p.held: m.blade[0].x = 90.0; m.blade[1].x = 90.0
		var pad := {"at": at, "vel": Vector3.ZERO if fault == "blind" else v, "turn": 0.0 if fault == "blind" else bend * k, "wants": t > 6.0 and t < 44.0, "lean": d_was.basis if fault != "deaf" else at.basis}
		if fault == "drops" and p.held and p.state == "down" and p.height < 0.5: p.rel_v.y = -1.2
		var mine: bool = p.step(dt, f, m, pad, world)
		if mine and not p.own: f.face(dt, her, v, p.share())
		elif not mine: f.step(dt, her, world)
		if fault == "hangs": for q in 2: m.blade[q].x = 10.0
		if o.states[-1] != p.state: o.states.append(p.state)
		if not p.docked: o.landed = p.turn
		if p.docked and is_finite(aim) and o.ready_at == 0.0 and p.dock.held and p.dock.lift.x > 0.09 and m.laid >= 1.0 and absf(wrapf(p.turn - o.landed - aim, -PI, PI)) < 0.12: o.ready_at = t
		var over: float = (at.affine_inverse() * f.pos).y - Perch.FOOT - Perch.REST; var side := Vector2((at.affine_inverse() * f.pos).x, (at.affine_inverse() * f.pos).z).length()
		# as the ship is drawn: it rocks by 3 degrees and 4 cm, which its own numbers do not know
		var dish := at * Transform3D(Basis(Vector3.BACK if rock < 0.1 else Vector3.RIGHT, rock * sin(t * 1.3)) * Basis(Vector3(1.0, 0.0, 0.6).normalized(), tumble * clampf(t - 15.0, 0.0, 20.0)), Vector3(0, 0.04 * sin(t * 1.7), 0)); var free := Transform3D(f.basis(), f.pos); var drawn: Transform3D = free if fault == "stiff" or not p.held else p.drawn(free, dish, 1.0)
		d_was = dish
		var dk = p.dock
		if fault == "hasty" and p.held and p.state != "away": m.laid = 1.0; m.tuck = minf(m.tuck + dt, 1.0)
		if p.state != "away":
			var had: Array = o.order; for q in [["open", dk.ready()], ["rails", p.state == "sits"], ["shut", p.state == "sits" and absf(dk.arms[0].x) + absf(dk.arms[1].x) < 0.05], ["pin", dk.pin.x > 0.97], ["wings", p.state == "sits" and m.laid >= 1.0], ["lifted", dk.lift.x > 0.09], ["down", p.state == "up" and dk.lift.x < 0.002], ["wings up", p.state == "up" and m.laid <= 0.0], ["let go", p.state == "up" and dk.may_rise()]]:
				if q[1] and not had.has(q[0]): had.append(q[0])
			if m.laid > 0.02 and p.state == "down": o.bad.append("wings fold before he is down")
			if absf(dk.tilt.x) > 0.06 and dk.lift.x < 0.02 and p.docked: o.bad.append("tilts before he is lifted")
			if p.state == "sits": o.give = maxf(o.give, dk.sink); o.tilt = [minf(o.tilt[0], dk.tilt.x), maxf(o.tilt[1], dk.tilt.x)]; o.run = maxf(o.run, absf(dk.ring.x - dk.ring.m))
			if tumble != 0.0 and t > 15.0: o.spin_ring = maxf(o.spin_ring, absf(dk.ring.v)); o.wound += absf(dk.ring.v) * dt
			if dk.held:      # the hubs of the drawn dock and his own flanks as drawn
				rig.global_transform = dish; var ps: Array = dk.pose(); ps[5] = 0.0 if fault == "slack" else ps[5]; rig.show_pose(ps)
				for h in 2: var q: Vector3 = (rig.lods[0][1]["dock_hub" + ("_l" if h == 0 else "_r")][0] as Node3D).global_position; var mine_ := drawn * Vector3((-1.0 if h == 0 else 1.0) * 0.229, -0.055, 0.010); o.hub = maxf(o.hub, q.distance_to(mine_))
				if dk.clear and t_sat > 6.0 and m.sees != null and m.gaze == "find" and o.looks.size() > 1 and o.looks[-1][1] > 2.4:
					o.aims += dt; var to: Vector3 = drawn.basis.inverse() * ((m.sees as Vector3) - f.pos); var e := (Basis(Vector3.UP, m.eye.x) * Basis(Vector3.RIGHT, m.eye.y) * Vector3.FORWARD).angle_to(to); if e < 0.12: o.aimed += dt
		if p.held:
			o.fast_down = maxf(o.fast_down, -p.rel_v.y); if over < 0.005 and not p.docked or p.dock.knocks.has("rail"): o.sink = maxf(o.sink, absf(p.dock.sink_v))
			o.low = minf(o.low, over)
			if over < 0.29: o.wings = minf(o.wings, minf(m.blade[0].x, m.blade[1].x))
		if p.held and i % maxi(1, hz / 30) == 0: o.wings_at.append([p.state, m.blade[0].x, m.blade[0].y, m.bend[0], m.blade[1].x, m.blade[1].y, m.bend[1], m.laid])
		if p.state == "up" and over > 0.68: o.early = maxf(o.early, m.laid)
		if fault == "slow": for q in dk.arms: q.speed = 0.5
		if dk.held and o.held_at == 0.0: o.held_at = t
		if dk.held and dk.lift.x > 0.09 and m.laid >= 1.0 and o.free_at == 0.0: o.free_at = t
		if o.states.size() > 4 and o.gone_at == 0.0: o.gone_at = t
		if p.state == "sits":
			if fault == "loose": m.tuck = 0.0
			if m.laid < 1.0 and t_sat > 3.2: o.laid_t += dt
			if m.sees != null and m.gaze == "find": o.look += dt; o.far = maxf(o.far, f.pos.distance_to(m.sees))
			if m.gaze == "find" and (o.looks.is_empty() or o.looks[-1][0] != m.turns): o.looks.append([m.turns, 0.0])
			if m.gaze == "find": o.looks[-1][1] += dt
			t_sat += dt; o.turned = maxf(o.turned, absf(wrapf(f.yaw - y, -PI, PI)))
			if t_sat > 3.0: o.spin = maxf(o.spin, m.spin)
		elif not p.held and f.pos.distance_to(c) < R and not (side < 0.9 and over > 0.4): o.ball = minf(o.ball, f.pos.distance_to(c))
		if i > hz: o.acc = maxf(o.acc, (f.vel - v0).length() / dt); o.jump = maxf(o.jump, (drawn.origin - d0.origin - f.vel * dt).length() / dt)
		v0 = f.vel; d0 = drawn; o.sat = t_sat
		if p.state == "sits" and o.touch == 0.0: o.touch = t
		if o.states.size() > 3 and o.up_at == 0.0: o.up_at = t
		if i % (hz / 10) == 0: o.path.append((at.affine_inverse() * f.pos))
	return o

func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	rig = DockRig.new(); root.add_child(rig)
	for q in [["standing", 0.0, 0.0, 0.0], ["cruising in a bend", 5.6, 0.35, 0.0], ["diving in a bend", 3.0, -0.5, -1.0]]:
		var o := run(60, q[1], q[2], q[3], fault); var n: String = q[0]
		ok("L1 comes, sits, goes: " + n, o.states == ["away", "down", "sits", "up", "away"] and o.touch < 14.0 and o.sat > 8.0, "%s, sits %.1f s after the call" % [o.states, o.touch - 6.0])
		ok("L2 brakes late and sets down with weight, not with a crash: " + n, o.sink > 0.15 and o.sink < 0.55 and o.fast_down < 4.5 and o.low > -0.020, "%.1f m/s on the way down, %.2f m/s as he touches, the rails go down %.0f mm" % [o.fast_down, o.sink, -minf(o.low, 0.0) * 1000])
		ok("L19 answers at once, and can be followed by eye: " + n, o.touch - 6.0 < 2.5 and o.held_at - o.touch > 0.3 and o.held_at - o.touch < 0.6 and o.free_at - o.touch > 1.6 and o.free_at - o.touch < 2.2 and o.gone_at - 44.0 < 1.0, "down %.2f s after the call, held %.2f s later, ready to look round %.2f s after he touched; gone %.2f s after he is sent" % [o.touch - 6.0, o.held_at - o.touch, o.free_at - o.touch, o.gone_at - 44.0])
		ok("L3 wings up before he is low: " + n, o.wings >= 40.0, "%.0f degrees" % o.wings)
		ok("L4 the dock's hubs stay in his flanks, both as drawn: " + n, o.hub < 0.0025, "%.1f mm apart at most" % (o.hub * 1000))
		ok("L13 one after the other: " + n, o.order.slice(0, 4) == ["open", "rails", "shut", "pin"] and o.order.has("wings") and o.order.has("lifted") and o.order.has("let go") and o.bad.is_empty(), "%s %s" % [o.order, o.bad.slice(0, 2)])
		ok("L14 the rails give under him: " + n, o.give > 0.005 and o.give < 0.016, "%.1f mm" % (o.give * 1000))
		ok("L15 he looks at what he sees while the ship rocks: " + n, o.aims > 3.0 and o.aimed > 0.75 * o.aims, "within 7 degrees for %.0f %% of %.0f s" % [100.0 * o.aimed / maxf(o.aims, 0.01), o.aims])
		ok("L16 tilts within his range: " + n, o.tilt[0] > -1.06 and o.tilt[1] < 0.55 and o.tilt[1] - o.tilt[0] > 0.08, "%.0f to %.0f degrees" % [rad_to_deg(o.tilt[0]), rad_to_deg(o.tilt[1])])
		ok("L17 the ring runs past and settles: " + n, o.run > 0.02 and o.run < 0.25, "%.1f degrees off its motor at most" % rad_to_deg(o.run))
		ok("L5 jets off, turns to what lies astern: " + n, o.spin < 0.3 and o.turned > 2.6, "%.1f rad/s, up to %.0f degrees off the nose" % [o.spin, rad_to_deg(o.turned)])
		ok("L6 no jump: " + n, o.acc < Flight.CALL_THRUST * 1.3 and o.jump < 0.6, "%.1f m/s2, drawn at most %.2f m/s beside his own pace" % [o.acc, o.jump])
		ok("L7 only over the lid does he enter the ship's ball: " + n, o.ball == INF, "%.2f m" % o.ball)
		ok("L12 wings tucked in while he sits, free again before he leaves the ship: " + n, o.laid_t == 0.0 and o.early == 0.0, "%.1f s out of place after the first 3.2 s, %.0f %% tucked at most in the water" % [o.laid_t, o.early * 100.0])
		if fault == "": FileAccess.open("user://perch_wings_%s.json" % n.get_slice(" ", 0), FileAccess.WRITE).store_string(JSON.stringify(o.wings_at))      # for tools/atlas/lop_tuck.py: does anything touch on the way
		var held: Array = o.looks.slice(1, -1).map(func(q): return q[1]); ok("L11 the ship's eyes: " + n, o.look > 0.5 * o.sat and o.far > 8.0 and not held.is_empty() and held.min() > 3.0, "on finds %.0f %% of the time, up to %.0f m away, %.1f s each at least" % [100.0 * o.look / o.sat, o.far, held.min() if not held.is_empty() else 0.0])
		for hz in [30, 120]: var r := run(hz, q[1], q[2], q[3], fault); ok("L8 the same at %d a second: %s" % [hz, n], r.states == o.states and absf(r.touch - o.touch) < 0.5, "touches %.2f s and %.2f s" % [r.touch - 6.0, o.touch - 6.0])
	far = Vector3(-8.0, 2.0, 7.0); var fr := run(60, 0.0, 0.0, 0.0, fault); far = Vector3.INF
	ok("L20 called from 10 m away he is down in 3 s", fr.states.slice(0, 3) == ["away", "down", "sits"] and fr.touch - 6.0 < 3.0, "%.2f s" % (fr.touch - 6.0))
	for q in [["at rest", 0.0], ["at 9 m/s in a bend", 9.0]]:
		var most := 0.0; var all := []
		for e in 8: aim = e * PI / 4.0; var z := run(60, q[1], 0.35 if q[1] > 0.0 else 0.0, 0.0, fault); all.append(snappedf(z.ready_at - z.touch, 0.01)); most = maxf(most, z.ready_at - z.touch if z.ready_at > 0.0 else 99.0)
		aim = NAN; ok("L21 from his first touch until he is held, lifted, wings in and looks where he should, worst of eight headings, %s: most 2.4 s" % q[0], most < 2.4, "%.2f s, all %s" % [most, all])
	tumble = 0.7; var tu := run(60, 0.0, 0.0, 0.0, fault); tumble = 0.0
	ok("L22 the hull rolls and dives right over, twice: he stays in his hubs, the ring neither whips nor winds up", tu.hub < 0.0025 and tu.spin_ring < 5.0 and tu.wound < TAU * 8.0, "%.1f mm apart, ring at most %.1f rad/s, %.1f turns in all" % [tu.hub * 1000, tu.spin_ring, tu.wound / TAU])
	rock = 0.21; var sw := run(60, 0.0, 0.0, 0.0, fault); rock = 0.052
	ok("L18 its nose dips and rises by 12 degrees, he keeps his eye on it", sw.aims > 3.0 and sw.aimed > 0.9 * sw.aims and sw.hub < 0.0025, "within 7 degrees for %.0f %% of %.0f s" % [100.0 * sw.aimed / maxf(sw.aims, 0.01), sw.aims])
	var w := run(60, 0.0, 0.0, 0.0, fault, 18.0); ok("L9 he leaves by himself when the roof comes down to 0.8 m", w.states.slice(0, 4) == ["away", "down", "sits", "up"] and absf(w.up_at - 18.0) < 0.1, "at %.1f s" % w.up_at)
	var u := run(60, 0.0, 0.0, 0.0, fault, 1.0); ok("L9 under such a roof he does not come", u.states == ["away"], str(u.states))
	for lod in 3:
		var b: Node3D = (load("res://assets/atlas/atlas_%d.glb" % lod) as PackedScene).instantiate(); root.add_child(b); var r = Rig.new(b); var y := INF
		for s in ["l", "r"]: r.blade(s, Perch.RAISED, -8, 6)
		r.arms(0.0, Rig.READY, Rig.READY)
		for mi: MeshInstance3D in b.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count(): for v: Vector3 in mi.mesh.surface_get_arrays(s)[0]: y = minf(y, (mi.global_transform * v).y)
		ok("L10 FOOT is the body's own, weight %d" % lod, absf(y + Perch.FOOT) < 0.002, "%.1f mm" % ((y + Perch.FOOT) * 1000)); b.free()
	print("ATLAS PERCH ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
