## A child, a small sub and the game's own input (thread "Design and build the ships", 25 Dec 2026): V1 to V3 of plans/gameplay_v2/STRESS_MATRIX.md for the small sub.
## A flat deep place with rock to hit. What is measured every step: how far her eye jumps, how far the camera jumps, whether the hull stands in rock.
##   slides: near the water's top it comes sideways all the same and gets in under her, and its hull is sea floor to her: too long, and round it twice.
##   above: the lens stays over the stern while she climbs in, and she is out of the picture below it.
##   waits: the ship does not come to meet her when she wants to get in, so it takes too long.
##   close: her own place for the lens still counts while the view is lent to the ship (needs AO_GIRL_BODY=girl): the lens dives at the glass as she climbs in.
##   early: her head goes as soon as the change to her eyes begins, seen from behind.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_sub_play.gd [-- --only name] [--fault jump|ghost|blind|stiff|deaf|astray|roof|borrowed|twosuns|stuck|early|waits|close|edgeways|slides|above|himself|burns|blunt|known|asleep]     exit 0 = all pass
##   jump: she is put into the seat in one step; ghost: the hull does not feel rock. blind: the screens feel nothing; stiff: what hangs loose in the cabin is nailed down; deaf: Atlas is not called; astray: her screen shows the ship's nose instead of what he looks at. asleep: the ship does not wake when she sits down; burns: the lamps stay lit in the quiet watch; known: he knows every fish there, so the map stays (what he looks at never comes up); blunt: she is still a diver to the fish in it. All must fail.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var v: VesselRig; var t := 0.0; var fails := 0; var only := ""; var fault := ""; var case_i := -1; var cases: Array = []; var c := {}; var st := {}

func _parts(st: Dictionary) -> void:      # what turns the ball, as it is drawn
	if not v._turns.has("wheel_l"): return
	if fault == "loose": v._turns.wheel_l[0].basis = Basis()
	st.rolled = maxf(st.get("rolled", 0.0), minf(_turn(v._turns.wheel_l[0].basis), _turn(v._turns.wheel_r[0].basis)))
func _turn(b: Basis) -> float: return b.get_rotation_quaternion().get_angle()

func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); if not b: fails += 1
func sw(): return g.girl.body.motor.swimmer
func act(): return g.girl.body.motor.act

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); if a.has("--only"): only = a[a.find("--only") + 1]
	if a.has("--fault"): fault = a[a.find("--fault") + 1]
	for from in [["below", Vector3(0.4, -2.6, 2.4)], ["front", Vector3(0.3, 0.2, -3.4)], ["left", Vector3(-3.2, 0.4, 0.2)], ["behind and above", Vector3(1.0, 1.6, 4.0)]]:
		for dr in [0.0, 0.5]: cases.append({"name": "board from %s, drifting %.1f m/s" % [from[0], dr], "kind": "board", "from": from[1], "drift": Vector3(dr, 0, 0)})
	cases.append({"name": "drive all ways", "kind": "drive"})
	for sp in [5.0, 9.0, 25.0]: cases.append({"name": "straight at the wall at %d m/s" % sp, "kind": "wall", "speed": sp})
	cases.append({"name": "scrape along the wall", "kind": "scrape"}); cases.append({"name": "come up to the surface at full speed", "kind": "surface"}); cases.append({"name": "run up a beach", "kind": "beach"})
	cases.append({"name": "leave her on the sand: the sub makes room first", "kind": "low"})
	cases.append({"name": "board from the edge of its reach, behind it: it turns to her while she comes", "kind": "board", "from": Vector3(-0.6, -0.2, 4.7)})
	for from in [["behind", Vector3(1.4, -0.4, 4.0)], ["front", Vector3(0.5, 0.0, -3.4)], ["its left side", Vector3(-2.8, 0.4, 0.3)], ["before and above", Vector3(-1.6, 0.8, -2.6)]]: cases.append({"name": "board in 5 m of water from " + from[0], "kind": "board", "from": from[1], "shallow": true})
	for q in 4: cases.append({"name": "board in 5 m of water in a heavy swell, %d" % q, "kind": "board", "from": Vector3(1.4, 0.9, 3.4), "shallow": true, "swell": 1.6, "seed": q})      # the water shoves her about on her way to the door
	cases.append({"name": "hands: she works the console", "kind": "hands"})
	cases.append({"name": "the screens tell the truth", "kind": "dials"})
	cases.append({"name": "the quiet watch: lamps and screens out, until she speeds up", "kind": "watch"})
	cases.append({"name": "Atlas on the lid: called, he comes down and rides along", "kind": "lid"}); cases.append({"name": "Atlas on the lid: she climbs out, he goes up again", "kind": "lid", "leaves": true})
	if only != "": cases = cases.filter(func(q): return only in q.name)

func _next() -> void:
	if g != null: g.queue_free(); g = null
	case_i += 1; t = 0.0
	if case_i >= cases.size(): print("SUB PLAY %d cases, %d failed checks" % [cases.size(), fails]); quit(1 if fails > 0 else 0); return
	c = cases[case_i]; st = {"eye": 0.0, "cam": 0.0, "deep": 0.0, "sat": -1.0, "out": -1.0, "top": 0.0, "went": {}, "flip": 0}
	g = GameRoot.new(); g.use_sea = false; g.bubbles_on = false; g.tide_on = false; g.input_source = _inp; g.spawn_feet = Vector3(0, -12, 0); g.spawn_swim = true; g.start_hour = 11.0
	root.add_child(g)
	if not g.ready_done: await g.ready
	var fl := g.lagoon.find_child("StandInFloor", true, false); if fl != null: fl.free()      # the shallow lagoon's floor would be a lid over this deep place
	_rock(Vector3(0, -21, 0), Vector3(400, 2, 400)); _rock(Vector3(0, -10, -41), Vector3(120, 30, 2))
	if c.has("shallow"): _rock(Vector3(0, g.world_root.water.water_y(0, 0, 0) - 5.0, 0), Vector3(400, 2, 400))
	if c.kind == "dials": _rock(Vector3(0, -8.5, -1.95 - 5.0 - 1.0), Vector3(6, 3, 2)); _rock(Vector3(-15, -15, -10), Vector3(8, 10, 8)); _rock(Vector3(0, -10, 15), Vector3(6, 20, 6))      # a wall 5 m before the nose; a block ahead to the left, its top at -10; a pillar behind, higher than the hull
	if c.kind == "beach": _rock(Vector3(0, -7.5, -32), Vector3(40, 2, 60), deg_to_rad(18.0))
	v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), Vector3(0, -8, 0))
	if c.kind == "low": v.start.origin.y = -18.6
	if c.has("shallow"): v.start.origin.y = g.world_root.water.water_y(0, 0, 0) - 1.5
	if c.kind == "beach": v.start.origin = Vector3(0, -2.5, 5)
	g.add_child(v); g.register_plug(v); v.drift = c.get("drift", Vector3.ZERO)
	if fault == "ghost": v._env = {}
	var b = sw(); var at: Vector3 = v.frame() * (c.get("from", Vector3(0.3, -2.4, 1.6)) as Vector3)
	if c.kind == "low": at = v.frame() * Vector3(0.36, 0.3, 0)
	b.set_pose(at, 0.0, 0.0); g.girl.body.global_position = at - Vector3(0, 0.42, 0); g.girl.body.started = true; g.girl.body.swimming_shape = true; g.girl.body.col.shape = g.girl.body.swim_shape; g.girl.body.col.position = Vector3(0, 0.42, 0)
	if c.kind not in ["board"]: _seat_now()
	if c.kind == "lid":
		for q in [Vector3(-6, -9, -5), Vector3(0.6, -10.4, -2.6)]: var fish := Sight.new(); fish.at = q; fish.kind = "" if fault == "known" else "fish %d" % roundi(q.y); g.add_child(fish)
		if fault == "roof": v.rec.erase("dish_free")
	if fault == "edgeways": for w in v.rec.controls: v.rec.controls[w].grip.merge({"axis": [0, 1, 0], "palm": [0, -0.57, -0.82]}, true)
	if c.kind == "lid": plug = preload("res://adapters/godot/atlas_plug.gd").new(); g.add_child(plug); g.register_plug(plug); var late := Late.new(); late.look = _hubs; g.add_child(late)
	g.ticked.connect(_after); st.prev_eye = null

## while her finger is on a control: how far her hand is bent against her arm, and how deep the fingertip is in a button's flat face (27 Dec 2026: 9 mm, and her wrist bent by 75 degrees, from grips written the wrong way round; fault "edgeways")
func _touch() -> void:
	var her = v._her(); if her == null: return
	for k in v._busy:
		if v._busy[k].done < 0.0: continue
		var what: String = v._busy[k].what; var on: Node3D = v._part.get(v.rec.controls[what].get("hold", v.rec.controls[what].node)); var sk: Skeleton3D = her.skel; var sd: String = "_" + k.to_lower(); if on == null: continue
		var at := func(b: String) -> Transform3D: return on.global_transform.affine_inverse() * sk.global_transform * sk.get_bone_global_pose(sk.find_bone(b + sd))
		var arm: Vector3 = (at.call("hand").origin - at.call("lowerarm").origin).normalized(); var bend: Dictionary = st.get_or_add("her_wrist", {}); bend[what] = maxf(bend.get(what, 0.0), rad_to_deg(arm.angle_to(at.call("hand").basis.y)))
		var tip: Transform3D = at.call("index_03"); var J: Dictionary = her.hands.grip.J.index; var y := tip.basis.y.normalized(); var long: float = her.hands.grip.lens("index")[2]; var face := -1.0; var low := 1.0
		var w_: Array = v.rec.controls[what].way; var out := Vector3(w_[0], w_[1], w_[2]).normalized()      # out of the key's face
		for mi: MeshInstance3D in ([on] if on is MeshInstance3D else []) + on.find_children("*", "MeshInstance3D", true, false):
			for p: Vector3 in mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: face = maxf(face, (on.global_transform.affine_inverse() * mi.global_transform * p).dot(out))
		if v.rec.controls[what].has("hold"): face = v.rec.controls[what].end      # the ball at a lever's end
		for i in 5: var th: float = lerpf(J.palm[2], J.palm[3], i / 4.0); var q: Vector3 = tip.origin + y * ((long - J.palm[3]) * i / 4.0); if (q - out * q.dot(out)).length() < 0.02: low = minf(low, q.dot(out) - th * (1.0 if i == 4 else sqrt(1.0 - y.dot(out) * y.dot(out))))
		var deep_: Dictionary = st.get_or_add("her_tip", {}); deep_[what] = maxf(deep_.get(what, -1.0), face - low); st.get_or_add("aim", {})[what] = [at.call("hand").basis.y, tip.origin + y * long, arm]
func _touched(n: String) -> void:
	for w in st.get("her_wrist", {}): ok(st.her_wrist[w] < 35.0, n + ": her wrist is easy on the %s, bent by %.0f degrees" % [w, st.her_wrist[w]])
	for w in st.get("her_tip", {}): ok(absf(st.her_tip[w]) < 0.004, n + ": her fingertip lies on the %s button, %.1f mm into it" % [w, st.her_tip[w] * 1000.0])

## he, on the lid: called at 1 s (his key; fault "deaf": nobody hears it), she drives a bend from 18 s, with the boost from 20 to 22 s, and sends him up at 24 s, or climbs out then
var plug = null
class Sight extends Node:      # something worth looking at: one 8 m off to her left, one close below the nose, which the ship's own roof hides from him (fault "roof": he does not know that)
	var at := Vector3.ZERO
	func _init() -> void: add_to_group("observe_subjects")
	var kind := ""      # a species he does not know yet: only such a one brings his picture up in place of the map (Gary, 29 Dec 2026: "Switch to atlas feed only when something important catches her eye")
	func observe_subject(_eye: Vector3, _f: Vector3) -> Dictionary: return {"pos": at, "label": "a fish", "species": kind}
class Late extends Node:      # looks once everything of this frame stands where it is drawn
	var look: Callable
	func _init() -> void: process_priority = 100
	func _process(_dt: float) -> void: look.call()
## the hubs of the dock and his flanks, both as they are drawn
func _hubs() -> void:
	var a = plug.atlas if is_instance_valid(plug) else null; var rig = v.body.find_child("AtlasDock", true, false) if is_instance_valid(v) else null
	if a == null or rig == null or a.perch != "sits" or not a.seat_.dock.held: return
	for h in 2: st.hub = maxf(st.get("hub", 0.0), (rig.lods[rig.on][1]["dock_hub" + ["_l", "_r"][h]][0] as Node3D).global_position.distance_to(a.global_transform * Vector3([-0.229, 0.229][h], -0.055, 0.010)))
func _lid(dt: float) -> void:
	var a = plug.atlas if is_instance_valid(plug) else null
	if a == null: return
	for q in [1.0, 24.0]: if absf(t - q) < 0.5 * dt and not (c.has("leaves") and q > 2.0): v.reach("call")
	if fault == "deaf": v.calls = false
	var p: Dictionary = v.pad(); var rel: Vector3 = (p.at as Transform3D).affine_inverse() * a.flight.pos; var way: Array = st.get_or_add("way", [])
	if way.is_empty() or way[-1][1] != a.perch: way.append([t, a.perch])
	if a.perch != "away" and st.has("rel") and st.rel_p != "away": st.hop = maxf(st.get("hop", 0.0), rel.distance_to(st.rel))
	st.rel = rel; st.rel_p = a.perch; st.near = minf(st.get("near", INF), rel.length())
	if a.seat_.dock.clear and a.seat_.dock.lift.x > 0.09 and not st.has("lifted"): st.lifted = t
	if a.perch == "sits": st.fast = maxf(st.get("fast", 0.0), v.velocity.length()); st.bent = maxf(st.get("bent", 0.0), absf(v.sub.yaw_rate))
	var l = v.cockpit.lens
	if l != null:      # what comes up on her left screen while he sits (fault "astray": the picture is taken from the ship's nose)
		var fd: Dictionary = v.cockpit.feed
		if fault == "astray": fd.eye = v.frame()
		if fault == "borrowed" and l.k > 0.0: l._cam.attributes = g.world_root.cam_attr      # (her camera's exposure brings her wide angle and her near end with it)
		if fault == "twosuns": l._sun.layers = 1 << (SeaFloorMap.MOVER_LAYER - 1)      # (as it was once: moved there with all that moves)
		if fault == "himself": for q: MeshInstance3D in a.lods[a.on][0].find_children("*", "MeshInstance3D", true, false): q.layers = SeaFloorMap.EYE_ONLY      # (as it was: at few pictures a second he had flown on before his picture was drawn, and it showed him from within)
		if l.drawn > 0: for b_ in a.lods.map(func(e): return e[0]) + ([a.lugs] if a.lugs != null else []): for q: MeshInstance3D in b_.find_children("*", "MeshInstance3D", true, false): if q.layers & l._cam.cull_mask: st.himself = String(q.name)      # (the body that only the maps see is not here)
		if l._sun.visible: for q: Camera3D in root.find_children("*", "Camera3D", true, false): if q != l._cam and q.cull_mask & l._sun.layers: st.lit = String(q.name)
		if fd.live and l.drawn > 0: var own_: float = rad_to_deg(2.0 * atan(12.0 / l._own.frustum_focal_length)) if l._cam.attributes == l._own else l._cam.fov; st.wide = maxf(st.get("wide", 0.0), own_); st.nigh = minf(st.get("nigh", 9.0), l._own.frustum_near if l._cam.attributes == l._own else 0.02); st.long = minf(st.get("long", 99.0), fd.wide)
		if a.perch == "sits" and a.mind.sees != null and a.mind.gaze == "find":
			var d: Vector3 = (p.at as Transform3D).basis.inverse() * (a.mind.sees - a.flight.pos); var fr: Array = v.rec.dish_free; var w := fposmod(atan2(-d.x, -d.z), TAU) / TAU * fr.size(); st.steep = maxf(st.get("steep", -90.0), rad_to_deg(atan2(-d.y, Vector2(d.x, d.z).length())) - lerpf(fr[int(w) % fr.size()], fr[(int(w) + 1) % fr.size()], w - int(w)))
		if l.k > 0.9 and fd.looks == "find": st.seen = st.get("seen", 0.0) + dt; st.good = st.get("good", 0.0) + dt * float((-fd.eye.basis.z).angle_to(fd.at - fd.eye.origin) < 0.21)
		if v.cockpit.shine > 0.5: st.sat = st.get("sat", 0.0) + dt; st.maps = st.get("maps", 0.0) + dt * float(l.k < 0.05)
		if v.cockpit.feed.get("live", false): st.on = st.get("on", 0.0) + dt
		elif l._since > 0.2 and l._sun.visible: st.idle = st.get("idle", 0) + 1
	if a.perch == "down": st.blink = maxf(st.get("blink", 0.0), v.mind.ask); st.dark = minf(st.get("dark", 1.0), v.mind.ask)

## the ship wakes as she sits down, not before, and goes to sleep as she leaves (core/m09_vessel/ship_start.gd; its times: tests/test_ship_start.gd)
func _woke(n: String) -> void:
	var w: Array = st.get("woke", []); var names := w.map(func(q) -> String: return q[1]); var i := names.find("relay"); var off := names.find("off")
	ok(i >= 0 and absf(w[i][0] - st.sat) < 0.05 and st.get("lit_early", 1.0) == 0.0, n + ": the ship wakes as she sits down, its screens dark until then")
	ok(off > i and names.count("engine_l") >= 1 and names.count("screen_r") == 1 and names[-1] == "engines_off" and st.get("lit_after", 1.0) == 0.0 and st.get("turns", 1.0) < 0.12, n + ": and goes dark as she leaves, its screws at %.2f: %s" % [st.get("turns", 1.0), ", ".join(names)])

func _seat_now() -> void:
	var a = act(); var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = 0; ab._go("seated"); a.aboard = ab; a.kind = "aboard"; a._go("seated")

func _rock(at: Vector3, size: Vector3, tilt := 0.0) -> void:
	var b := StaticBody3D.new(); var s := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = size; s.shape = x; b.add_child(s); b.position = at; b.rotation.x = tilt; g.add_child(b)

func _inp(_t: float):
	var k = Packet.new(); var s := t
	match c.kind:
		"board":
			k.board_pressed = absf(s - 0.5) < 0.005 or (st.sat >= 0.0 and absf(s - st.sat - 2.0) < 0.0084)
		"drive":
			var w := int(s / 3.0); var moves := [Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0)]
			if w < 6: k.move = Vector2(moves[w].x, moves[w].z); k.ascend = moves[w].y > 0; k.descend = moves[w].y < 0; k.descend_amount = 1.0 if k.descend else 0.0
			else: k.move = Vector2(0, 1); k.look = Vector2(0.7, 0.15 * sin(s))
		"lid":
			if s > 18.0 and s < 23.0: k.move = Vector2(0, 1); k.look = Vector2(0.5, 0.0); k.thrust = 1.0 if s > 20.0 and s < 22.0 else 0.0
			k.board_pressed = c.has("leaves") and absf(s - 24.0) < 0.005
		"watch": k.move = Vector2(0, 1); k.thrust = 1.0 if s > 9.0 and s < 9.3 else 0.0
		"hands": k.move = Vector2(0, 0.5); k.look = Vector2(0.3 * sin(s), 0)
		"wall": k.move = Vector2(0, 1); k.thrust = 1.0
		"scrape": k.move = Vector2(0, 1); k.look = Vector2(0.55, 0) if s < 1.4 else Vector2.ZERO
		"surface": k.move = Vector2(0, 1); k.thrust = 1.0; k.look = Vector2(0, 0.6) if s < 2.0 else Vector2.ZERO
		"beach": k.move = Vector2(0, 1)
		"low": k.board_pressed = absf(s - 0.5) < 0.005
	return k

func _after(_n: int) -> void:
	var dt := 1.0 / 60.0; t += dt; var s = sw(); var a = act()
	if c.kind == "wall" and t < 1.0 and v.sub.pos.z > -12.0: v.sub.vel = Vector3(0, 0, -c.speed)
	if fault == "waits" and a.kind == "aboard": a.aboard.meets = false
	for q in v.wake_did: (st.get_or_add("woke", []) as Array).append([t, q])      # the ship's clock, as the sound hears it
	if fault == "asleep": v.waking.t = -1.0
	if c.kind == "board" and st.sat < 0.0: st.lit_early = maxf(st.get("lit_early", 0.0), maxf(v.cockpit.tube.x, v.cockpit.tube.y))
	if c.kind == "board" and st.out > 0.0: st.lit_after = maxf(v.cockpit.tube.x, v.cockpit.tube.y); st.turns = maxf(absf(v.moves.spin.x), absf(v.moves.spin.y))
	if fault == "above": v.low_lens = false
	if fault == "slides":
		v.hull_no_floor = false
		if a.kind == "aboard": a.aboard.follows = false
	if fault == "jump" and a.kind == "aboard" and a.aboard.phase == "enter": a.aboard.phase_t = 99.0
	if fault == "close" and not st.has("lent"): st.lent = g.cam.frame_filter; g.cam.frame_filter = func(f: Dictionary, q: float) -> Dictionary: var o: Dictionary = st.lent.call(f, q); o.erase("hers"); return o
	if c.kind == "board" and v._cam_w >= 1.0 and g.cam.shot != "first_person": st.lens = minf(st.get("lens", 99.0), g.cam.global_position.distance_to(v.sub.pos))      # (the view is the ship's now)
	if c.kind == "board" and a.kind == "aboard" and a.phase in ["to_door", "enter"]:      # is she in the picture (16:9)?
		var q: Vector3 = g.cam.global_transform.affine_inverse() * s.pos; var up_: float = tan(deg_to_rad(g.cam.fov) * 0.5) * -q.z
		if q.z > -0.1 or absf(q.y) > up_ or absf(q.x) > up_ * 16.0 / 9.0: st.unseen = st.get("unseen", 0.0) + dt
	if c.has("swell") and a.kind == "aboard" and a.aboard.phase == "to_door": s.vel += Vector3(sin(t * 2.1 + c.seed * 1.7), 0.7 * sin(t * 1.7 + c.seed * 2.3), cos(t * 1.9 + c.seed)) * c.swell * dt
	var eye: Vector3 = s.pos; var frame: Transform3D = v.cabin()      # (the ball she sits in: it stays level while the hull dives and leans round it)
	v.fault_dial = fault == "dials"
	if fault == "stuck": for r in v._rooms: r.basis = Basis()
	if fault == "rigid": v.cradle.fault = "stiff"
	if a.kind == "aboard" and a.phase == "seated" and not v._rooms.is_empty(): st.tip = maxf(st.get("tip", 0.0), v.body.global_basis.y.angle_to(Vector3.UP)); st.room = maxf(st.get("room", 0.0), v._rooms[0].global_basis.y.angle_to(Vector3.UP)); st.dial = maxf(st.get("dial", 0.0), v.cockpit.global_basis.y.angle_to(v._rooms[0].global_basis.y)); st.dry = minf(st.get("dry", 1.0), v.air_at(sw().pos)); _parts(st)
	if st.prev_eye != null:
		var own: float = maxf(v.velocity.length(), st.get("prev_v", 0.0)) * dt if a.kind == "aboard" else 0.0      # the step in which it hits a wall is still made at the old speed
		st.eye = maxf(st.eye, eye.distance_to(st.prev_eye) - own); 
		var go: float = g.cam.global_position.distance_to(st.prev_cam) - own
		if c.kind == "hands" and t > 5.99: st.dash = maxf(st.get("dash", 0.0), go)      # (on its way into her eyes and out: quick, and still no cut)
		elif t > 0.4: st.cam = maxf(st.cam, go)
		if a.kind == "aboard" and a.phase == "seated": st.off = maxf(st.get("off", 0.0), eye.distance_to(frame * a.aboard.eye_local())); st.hand = maxf(st.get("hand", 0.0), _hands_off(a.aboard))
	if fault == "blind": v.cockpit.glow = -1.0
	if c.kind == "dials" and absf(t - 0.4) < 0.5 * dt:
		g.cam.shot = "first_person"
		for q in [["near one", Vector3(10, -10, -5)], ["far one", Vector3(150, -10, 0)]]: g.actors.add(q[0], "creature", 0.4, {}).moving = false; g.actors.open = true; g.actors.move(q[0], q[1], Vector3.ZERO)
	if c.kind == "dials" and absf(t - 0.4) < 0.5 * dt: st.asked = v.reach("sonar")
	if c.kind == "hands":      # at 6 s the lens goes from behind her into her head, a second later out again: her head is there until the lens is at it
		if absf(t - 6.0) < 0.5 * dt: g.cam.shot = "first_person"
		if fault == "early": g.girl.head_visible = g.cam.shot != "first_person"
		if absf(t - 7.0) < 0.5 * dt: g.cam.shot = "swim"
		var way: float = g.cam.global_position.distance_to(g.cam.last_frame.head_pos)
		if g.girl.head_visible: st.there = minf(st.get("there", 9.0), way)
		else: st.gone = maxf(st.get("gone", 0.0), way)
	if not v._charm.is_empty():      # what hangs loose: how far the shell swings, how far a knock moves the cabin
		if fault == "stiff": v._charm[0].basis = Basis(); v._jolt = Vector3.ZERO
		if t > 0.5: st.swing = maxf(st.get("swing", 0.0), (v._charm[0].basis.y).angle_to(Vector3.UP)); st.jolt = maxf(st.get("jolt", 0.0), v._jolt.length())
	if c.kind == "hands":      # she presses the sonar while she steers, turns the lamps off and on, and asks for the sonar again too early
		for q in [[1.5, "sonar"], [2.6, "sonar"], [3.2, "lamps"], [5.2, "lamps"]]:
			if absf(t - q[0]) < 0.5 * dt: (st.get_or_add("said", []) as Array).append([q[0], q[1], v.reach(q[1])])
		var log_: Array = st.get_or_add("log", []); var now_ := [v.cockpit.sonar >= 0.0, v.lamps_on]
		if log_.is_empty() or log_[-1][1] != now_: log_.append([t, now_])
		var her = v._her()
		if her != null:
			if t < 1.45: st.closed = her.hands.holds("L") and her.hands.holds("R")
			for k in v._busy: if v._busy[k].done >= 0.0: st.miss = maxf(st.get("miss", 0.0), her.hands.miss[k]); st.touch = maxf(st.get("touch", 0.0), v._busy[k].done)
	if c.kind in ["hands", "lid", "watch"]: _touch()
	if c.kind == "watch":
		if absf(t - 0.4) < 0.5 * dt: g.cam.shot = "first_person"
		if absf(t - 3.0) < 0.5 * dt: st.before = v.velocity.length(); st.lit_eye = g.world_root.dark_eye; st.hit = v.reach("watch")
		if fault == "burns": v._switch = 1.0
		if fault == "blunt": g.actors.get_actor("girl").guise = ""
		if absf(t - 8.5) < 0.5 * dt:
			var her_ = g.actors.perceived(sw().pos, 20.0); st.calm = {"speed": v.velocity.length(), "lamps": v._switch, "wants": v.lamps_on, "shine": v.cockpit.shine, "sea": v.cockpit.sea.visible, "lens": v.cockpit.lens._since if v.cockpit.lens != null else 9.0, "kinds": her_.map(func(q) -> String: return q.kind), "sonar": v.reach("sonar"), "ember": v._dash.visible if v._dash != null else false, "eye": g.world_root.dark_eye}
		if absf(t - 11.5) < 0.5 * dt: var her_ = g.actors.perceived(sw().pos, 20.0); st.after = {"lamps": v._switch, "shine": v.cockpit.shine, "kinds": her_.map(func(q) -> String: return q.kind), "silent": v.sub.silent, "eye": g.world_root.dark_eye}
	if c.kind == "hands": st.push = maxf(st.get("push", 0.0), v._down.get("sonar", 0.0)); st.tip = maxf(st.get("tip", 0.0), minf(absf(v.handles.lever.x), v.handles.stick.length()))
	if v.cockpit._near.size() > 0: st.line = maxf(st.get("line", 0.0), v.cockpit._near[0])
	st.prev_v = v.velocity.length(); st.prev_eye = eye; st.prev_cam = g.cam.global_position
	for q in v.rec.hull_balls:
		var h: Dictionary = v._wq.nearest_surface(frame * Vector3(q[0], q[1], q[2]), q[3]); if not h.is_empty(): st.deep = maxf(st.deep, float(q[3]) - (frame * Vector3(q[0], q[1], q[2]) - h.point).dot(h.normal))
	if c.kind == "lid": _lid(dt)
	if a.kind == "aboard" and a.phase == "seated" and st.sat < 0.0: st.sat = t
	if a.kind == "aboard" and a.phase == "enter" and not st.has("door"): st.door = t
	if st.sat >= 0.0 and a.kind == "" and st.out < 0.0: st.out = t
	st.top = maxf(st.top, v.velocity.length()); st.high = maxf(st.get("high", -INF), v.sub.pos.y)
	if c.kind == "drive" and fmod(t, 3.0) < dt * 1.01: st.went[int(t / 3.0)] = v.sub.pos
	if t >= {"board": 22.0, "drive": 24.0, "wall": 10.0, "scrape": 11.0, "surface": 7.0, "beach": 12.0, "low": 14.0, "dials": 3.4, "watch": 12.0, "hands": 8.0, "lid": 33.0}[c.kind] or (c.kind in ["board", "low"] and st.out > 0.0 and t > st.out + 1.0): _judge()

func _hands_off(ab) -> float:
	var h: Array = ab.hands(); var p: Dictionary = g.girl.pose
	return maxf((p.armL.eff as Vector3).distance_to(h[0]), (p.armR.eff as Vector3).distance_to(h[1])) if p.has("armL") else 0.0

func _judge() -> void:
	g.ticked.disconnect(_after); var n: String = c.name
	print("-- %s: eye step %.0f mm, camera step %.0f mm, in rock %.0f mm, top %.1f m/s, at the door at %.1f s, seated at %.1f s, out at %.1f s, hands off %.0f mm%s" % [n, st.eye * 1e3, st.cam * 1e3, st.deep * 1e3, st.top, st.get("door", -1.0), st.sat, st.out, st.get("hand", 0.0) * 1e3, " (" + act().refused + ")" if act().refused != "" else ""])
	ok(st.eye < 0.12, n + ": her eye never jumps (under 120 mm a step more than the sub)"); ok(st.cam < 0.25, n + ": the camera never cuts (under 250 mm a step more than the sub)"); ok(st.deep < 0.10, n + ": the hull stays out of rock (under 100 mm)")
	if c.kind == "drive" and st.has("tip"): ok(st.tip > 0.2 and st.room < 0.115 and st.room > 0.02, n + ": the hull tips %.0f degrees; the ball in its collar comes after it, at most %.1f off level (1.1 to 6.6)" % [rad_to_deg(st.tip), rad_to_deg(st.room)])
	if c.kind == "drive" and st.has("rolled"): ok(st.rolled > 1.0, n + ": the two wheels turn the ball (%.0f degrees of their own)" % rad_to_deg(st.rolled)); ok(st.dial < 0.01 and st.dry > 0.99, n + ": her dials ride in the ball too, %.1f degrees off, and her head is in its air" % rad_to_deg(st.dial))
	if st.has("off"): ok(st.off < 0.02, n + ": she sits still in her seat (under 20 mm)"); ok(st.hand < 0.05, n + ": hands on the sticks (under 50 mm)")
	match c.kind:
		"board": ok(st.get("lens", 9.0) > (3.0 if c.has("shallow") else 3.5), n + ": once the view is the ship's, the lens stays behind it (%.1f m, at least %.1f)" % [st.get("lens", 9.0), 3.0 if c.has("shallow") else 3.5]); var most := 8.0 if c.has("swell") else 7.0 if c.has("shallow") else 6.0; ok(st.sat > 0.0 and st.sat < most, n + ": seated within %.0f s (she asks at 0.5 s; it took up to 10 while the ship only waited)" % most); ok(st.out > 0.0, n + ": and out again"); _woke(n); ok(st.get("unseen", 0.0) < 0.3, n + ": she stays in the picture on her way in (out of it for %.1f s)" % st.get("unseen", 0.0)); if st.sat < 0.0: print("   sub ", v.sub.pos, " room ", v.room_below(), " water ", v.sub.config.surface_y, " eye ", sw().pos, " kind ", act().kind)
		"low": ok(st.out > 0.0, n + ": she is out"); ok(v.room_below() > 1.3, n + ": room under the door")
		"drive":
			var p: Dictionary = st.went; var d := func(i: int) -> Vector3: return (p[i + 1] as Vector3) - (p.get(i, Vector3(0, -8, 0)) as Vector3)
			ok(d.call(0).z < -6.0, "drive: forward"); ok(d.call(2).x > 2.0, "drive: right"); ok(d.call(4).y > 2.0, "drive: up"); ok(d.call(5).y < -1.0, "drive: down")
			var w_: Array = st.get("woke", []); ok(w_.size() > 2 and w_[1][1] == "engine_l" and w_[2][1] == "engine_r" and w_[2][0] < 0.25, "drive: the lever is forward as she sits down, and both engines run after %.2f s" % (w_[2][0] if w_.size() > 2 else 99.0))
			ok(st.top > 4.5 and st.top < 6.0, "drive: cruise is quicker than she swims, and calm (4.5 to 6 m/s)")
			if st.has("swing"): ok(st.swing > 0.12 and st.swing < 0.9, "drive: the shell on its thread swings with the sub (%.0f degrees)" % rad_to_deg(st.swing)); ok(st.jolt < 0.001, "drive: nothing jolts without a knock")
		"hands":
			var said: Array = st.get("said", []); var log2: Array = st.log; var when := func(i: int, to: bool, from: float) -> float:
				for q in log2: if q[0] > from and q[1][i] == to: return q[0] - from
				return 9.0
			ok(said.size() == 4 and said[0][2] and not said[1][2] and said[2][2] and said[3][2], n + ": she reaches when asked, not while the sonar's key is still coming up")
			ok(st.get("gone", 0.0) > 0.0 and st.get("gone", 9.0) < 0.6 and st.get("there", 0.0) > 0.2 and st.dash < 0.6, n + ": into her eyes and out again: her head is gone only while the lens is within %.2f m of it, and there down to %.2f m; the lens goes at most %.2f m a step" % [st.get("gone", 0.0), st.get("there", 9.0), st.dash])
			var own: bool = v._her() != null; if not own: print("SKIP her drawn body is not here: nobody's hand has a way to go, so it happens at the key")      # (the plain stand-in has no hands)
			if OS.get_environment("AO_GIRL_BODY") == "girl": ok(own, n + ": her own body came when it was asked for (else: python3 tools/fetch_assets.py, then godot --import)")
			ok((when.call(0, true, 1.5) > 0.15 or not own) and when.call(0, true, 1.5) < 0.9, n + ": the sonar goes out at the touch, %.2f s after the key" % when.call(0, true, 1.5)); ok(when.call(1, false, 3.2) < 0.9 and when.call(1, true, 5.2) < 0.9, n + ": the lamps go off and on, %.2f and %.2f s after" % [when.call(1, false, 3.2), when.call(1, true, 5.2)])
			ok(st.push > 0.95 and st.tip > 0.03, n + ": the key goes down, the sticks lean (%.0f degrees)" % rad_to_deg(st.tip)); ok(v._busy.is_empty() and (v._her() == null or st.get("closed", false)), n + ": her hands had closed round both sticks before she was asked for anything, and both hands are back on the sticks")
			if st.has("miss"): ok(st.miss < 0.012, n + ": her hand is really on it (%.0f mm short)" % (st.miss * 1000.0))
			_touched(n)
		"lid":
			_touched(n)
			var at := func(s: String, from: float) -> float:
				for q in st.get("way", []): if q[0] > from and q[1] == s: return q[0] - from
				return 99.0
			ok((st.get("way", []) as Array).size() > 0 and st.way[0][1] == "away" and at.call("down", 0.0) > 1.0 and at.call("down", 0.0) < 2.0, n + ": he comes when she calls, not before (%s)" % str(st.get("way", []).map(func(q): return "%.1f %s" % [q[0], q[1]])))
			ok(at.call("sits", 1.0) < 9.0, n + ": he sits %.1f s after the call" % at.call("sits", 1.0)); ok(st.get("hub", 9.0) < 0.003, n + ": the dock holds him by the flanks, %.1f mm apart at most as drawn (she drove %.1f m/s, turned %.1f rad/s)" % [st.get("hub", 9.0) * 1e3, st.get("fast", 0.0), st.get("bent", 0.0)])
			ok(st.get("hop", 9.0) < 0.17, n + ": no leap on the way, %.0f mm in one step at most" % (st.get("hop", 9.0) * 1e3)); ok(st.get("blink", 0.0) > 0.9 and st.get("dark", 1.0) < 0.05, n + ": the light on the lid beats while he is on his way")
			ok(at.call("up", 24.0) < 2.5 and at.call("away", 24.0) < 7.5 and not v.calls, n + ": sent up, or left alone, he goes: up after %.1f s, away after %.1f s" % [at.call("up", 24.0), at.call("away", 24.0)])
			ok(st.get("lifted", 99.0) - at.call("sits", 1.0) - 1.0 < 5.0, n + ": lifted free %.1f s after he touched down" % (st.get("lifted", 99.0) - at.call("sits", 1.0) - 1.0))
			ok(st.get("seen", 0.0) > 1.0 and st.get("good", 0.0) > 0.8 * st.get("seen", 0.0), n + ": what he looks at is on her left screen for %.1f s, within 12 degrees of its middle for %.1f s of them" % [st.get("seen", 0.0), st.get("good", 0.0)])
			var l = v.cockpit.lens; ok(l != null and l.drawn > 0 and l.drawn <= st.get("on", 0.0) * 8.0 + 2 and st.get("idle", 0) == 0, n + ": it is drawn %d times in %.1f s, 8 a second at most, and never while it rests" % [l.drawn if l != null else -1, st.get("on", 0.0)])
			ok(st.get("maps", 0.0) > 0.5 * st.get("sat", 99.0), n + ": the map is what the left screen shows, for %.0f of %.0f s" % [st.get("maps", 0.0), st.get("sat", 0.0)])
			ok(not st.has("himself"), n + ": nothing of himself stands in his own picture%s" % ("" if not st.has("himself") else ": " + st.himself))
			ok(not st.has("lit") and l._cam.cull_mask & l._sun.layers != 0, n + ": his lens has a sun of its own that no other camera sees%s" % ("" if not st.has("lit") else ", but %s does" % st.lit))
			ok(st.get("wide", 99.0) < 38.0 and st.get("long", 99.0) < 34.0 and st.get("nigh", 0.0) > 0.25 and v.cockpit.lens._vp.msaa_3d == Viewport.MSAA_DISABLED, n + ": his lens is his own: %.0f degrees high, %.0f across as he looks closer, from %.2f m on" % [st.get("wide", 99.0), st.get("long", 99.0), st.get("nigh", 0.0)])
			ok(st.get("steep", 99.0) < 0.0, n + ": he looks only at what the roof does not hide, %.0f degrees over its edge at the least" % -st.get("steep", -99.0))
			if not c.has("leaves"): ok(st.fast > 6.5 and st.bent > 0.4, n + ": it was a real drive")
		"dials":
			var k = v.cockpit; var cell: float = k.SPAN / k.CELLS; var at := func(x: float, z: float) -> float: return k._h[posmod(floori(z / cell), k.CELLS) * k.CELLS + posmod(floori(x / cell), k.CELLS)]
			ok(k.sea._deep.text == "%d m" % roundi(k.depth), n + ": the right display says %s" % k.sea._deep.text); var off_ := 0.0; for d_ in k.DIRS: off_ = maxf(off_, absf(k.sea.gap[d_] - k.ring[d_]))
			ok(off_ < 0.1 and absf(k.sea.roof - k.over) < 0.1, n + ": its bands stand where rock was felt, all round and overhead (%.2f m off at most)" % off_)
			var words := []; for l_: Label3D in k.sea.find_children("*", "Label3D", true, false): words.append(l_.text)
			ok(words.filter(func(w_): return w_.is_valid_float()).is_empty(), n + ": and no number says how near it is, %s" % [words])
			ok(absf(at.call(-15.0, -10.0) + 10.0) < 0.05 and absf(at.call(15.0, -10.0) + 20.0) < 0.05, n + ": the block is on the map at her left, not at her right (%.1f, %.1f)" % [at.call(-15.0, -10.0), at.call(15.0, -10.0)])
			ok(absf(at.call(0.0, 15.0)) < 0.05, n + ": a pillar higher than the hull is no hole in the map (%.1f)" % at.call(0.0, 15.0))
			ok(absf(k.depth - (v.sub.config.surface_y - v.sub.pos.y)) < 0.01, n + ": depth %.1f m" % k.depth)
			ok(absf(k.ring[0] - 5.0 - v.sub.pos.z) < 0.4 and k.ring[6] > 7.9 and k.ring[18] > 7.9, n + ": the ring closes in ahead (%.2f m) and is wide at both sides (%.1f, %.1f)" % [k.ring[0], k.ring[6], k.ring[18]])
			var ids: Array = k.found.map(func(q): return q.id); ok("near one" in ids and not "far one" in ids, n + ": the sonar finds what lives near, not what is out of its reach")
			var shell := BoxMesh.new(); shell.size = Vector3(0.060, 0.065, 0.030); var big := BoxMesh.new(); big.size = Vector3(0.11, 0.065, 0.03); var hole := Vector3(0, 0.0325, 0)      # what she found hangs where today's shell hung, by its hole; what is too large is refused
			var no: bool = v.hang(big); var yes: bool = v.hang(shell, null, hole, 60.0); var old: bool = v._keep[0].visible; var o_: MeshInstance3D = v._found.get_child(0) if v._found != null else null; var there: Vector3 = v._found.transform * (o_.position + hole) if o_ != null else Vector3.ZERO; var bead: Vector3 = v._keep[0].transform * (Vector3.DOWN * v.BEAD)
			ok(yes and not no and not old and there.distance_to(bead) < 0.02, n + ": another shell hangs on the thread by its hole (%.0f mm off), one that is too large is refused" % (there.distance_to(bead) * 1000.0)); v.hang(null); ok(v._keep[0].visible and v._found == null, n + ": and the first one can come back")
			var x: Transform3D = g.cam.global_transform.affine_inverse() * v.cabin(); print("   view %.3f dive %.3f over %.2f, ball %s" % [v._view.y, v.sub.pitch, v.over(), v.cradle.tip]); var tan_ := tan(deg_to_rad(g.cam.fov) * 0.5); var out_ := 0.0      # from her eyes, on a 16:9 picture: every corner of both screens, and both hands
			for i in 2:
				for c4 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]: var p4: Vector3 = x * (SubCockpit.lies(v.rec.screens, i) * Vector3(c4.x * v.rec.screens.size[0] * 0.5, c4.y * v.rec.screens.size[1] * 0.5, 0)); out_ = maxf(out_, maxf(absf(p4.x / -p4.z) / tan_ / 1.7778, absf(p4.y / -p4.z) / tan_)); st.high_ = maxf(st.get("high_", -9.0), p4.y / -p4.z / tan_); st.mid = minf(st.get("mid", 9.0), absf(p4.x / -p4.z) / tan_ / 1.7778)
			ok(st.mid > 0.22 and st.high_ < 0.06, n + ": the middle of her view is the sea's: no display within %.0f %% of the picture's half from its middle, none over the horizon (highest %.0f %%)" % [st.mid * 100.0, st.high_ * 100.0])
			ok(out_ < 0.95, n + ": all her displays are whole in the picture (corners at %.0f %% of its half)" % (out_ * 100.0)); out_ = 0.0
			for h in v.rec.seats[0].hands: var p4: Vector3 = x * Vector3(h[0], h[1], h[2]); out_ = maxf(out_, maxf(absf(p4.x / -p4.z) / tan_ / 1.7778, absf(p4.y / -p4.z) / tan_))
			ok(out_ < 0.98, n + ": both hands are in the picture (%.0f %%)" % (out_ * 100.0))
			var t0 := Time.get_ticks_usec(); for q in 200: k._feel_floor(v.sub.pos); k._feel_ring(v.frame())
			print("   the screens feel the sea in %.3f ms a tick" % ((Time.get_ticks_usec() - t0) / 200.0 / 1000.0))
		"watch":
			var q: Dictionary = st.get("calm", {}); var af: Dictionary = st.get("after", {}); _touched(n)
			ok(st.get("hit", false) and q.lamps < 0.01 and q.wants and q.shine <= 0.0 and not q.sea and q.lens > 0.5 and q.ember, n + ": lamps %.2f, displays %.2f, Atlas's lens rests for %.1f s, the low warm light is on" % [q.lamps, q.shine, q.lens])
			ok(q.speed < 0.6 * st.before and q.speed > 0.3 * st.before, n + ": it glides at %.1f m/s, was %.1f" % [q.speed, st.before]); ok("observer" in q.kinds and not "player" in q.kinds and not q.sonar, n + ": the fish see somebody who only watches (%s), and no sonar goes out" % str(q.kinds))
			ok(st.lit_eye > 0.4 and q.eye > 0.8 and q.eye >= st.lit_eye and af.eye >= q.eye - 0.01, n + ": her eye is used to the dark while she sits there and does not close when the lamps go out or come back (%.2f of the way at 3 s, %.2f in the watch, %.2f after it)" % [st.lit_eye, q.eye, af.eye])
			ok(not af.silent and af.lamps > 0.99 and af.shine > 0.0 and "player" in af.kinds, n + ": a boost ends it: lamps %.2f and displays %.2f are back, she is a diver again" % [af.lamps, af.shine])
		"wall": ok(v.sub.pos.z > -40.0, n + ": it did not go through"); ok(st.get("line", 0.0) > 0.6, n + ": the line of light glows ahead of her (%.1f)" % st.get("line", 0.0)); if st.has("jolt"): ok(st.jolt > 0.002 and st.jolt < 0.017, n + ": the knock goes through the cabin (%.0f mm), not through her eyes" % (st.jolt * 1000.0))
		"surface": ok(st.high < v.sub.config.surface_y - 0.9, n + ": it stays in the water (middle at least 0.9 m under)")
	_next()

func _process(_d: float) -> bool:
	if case_i < 0: _next()
	return false
