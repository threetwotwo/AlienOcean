## A small sub in the world, Godot adapter 0.1.0 (thread "Design and build the ships", 25 Dec 2026): one plug of GameRoot that owns the sub's drive
## (core/m09_vessel/submersible.gd), its solid hull, its drawing and the eased way of the camera from her to the sub and back.
##   var v := VesselRig.new(); v.game = game; v.start = Transform3D(...); game.register_plug(v)
## Who moves it: while she sits in the driver's seat her own motor does (aboard.gd calls drive), so seat and girl are of the same step; else plug_tick.
## With nobody at the sticks it stands still in the water and lifts itself until a child can swim in under the door.
class_name VesselRig
extends Node3D

const Aboard := preload("res://core/m09_vessel/aboard.gd")
const Sub := preload("res://core/m09_vessel/submersible.gd")
const Mind := preload("res://core/m09_vessel/ship_mind.gd")
const Comes := preload("res://core/m09_vessel/ship_comes.gd")
const Moves := preload("res://core/m09_vessel/ship_body.gd"); const Lamps := preload("res://core/m09_vessel/ship_lamps.gd")
const Dock := preload("res://adapters/godot/atlas_dock_rig.gd")      # what holds Atlas on the lid: a turning ring, two rails, two arms (companions thread)
const WorldQuery := preload("res://adapters/godot/world_query.gd")
const RECORD := "res://core/m09_vessel/small_sub.json"
const DIR := "res://assets/vessel/small_sub_%d.glb"      # built by tools/small_sub/build.py; without them the grey stand-in is drawn
const FAR := [11.0, 30.0]      # m: where the second and the third, lighter model take over
const PROP_TURN := 9.0        # rad/s of the propellers at full thrust: broad and slow, you can count the blades
const CABIN_SEEN := 420.0      # lm, the same way: one warm lamp under the arch, dim enough to look out past it: by night she and her sofa are seen from behind
const DASH_SEEN := 90.0        # lm: what the line of light and the screens throw on her face and hands
const EMBER := Color(1.0, 0.56, 0.0); const EMBER_SEEN := 15.0; const EMBER_BACK := 4.0; const DARK_S := 5.0; const DASH_AT := Vector3(0, -0.06, -0.70); const EMBER_AT := Vector3(0, -0.19, -0.74)      # the quiet watch: one low warm lamp under the dashboard's lip: it falls on the faces of the cases, on her hands and lap from below, and never into her eyes. As an eye does that sits in the dark with only such a light, hers opens by so many stops in so many seconds: the longer she watches, the more she sees out there; a breath of it from the arch, so that from behind she is seen too
const LAMP_SEEN := 24.0      # lm in exposed units (as in lantern_sponges.gd): what the lamps throw to an eye that is used to the dark
const LAMP_NEAR := 1.9; const LAMP_EASE := 0.6; const LAMP_LEAST := 0.5      # m over the ground (the lamps, they hang 0.85 m over the door) up to which they shine at full strength. Their lens lights the ground evenly from near to far, but the higher the ship the steeper the light falls on it: at 3.4 m over the garden's pale sand it burned to white (Gary, 28 Dec 2026: "How are the flashlight doing. Are they being useful"); so they ease with height, and are full again where no ground lies in their light
var _high := 60.0
static func ease_lamps(high: float) -> float: return lerpf(clampf(pow(LAMP_NEAR / maxf(high + 0.85, 0.1), LAMP_EASE), LAMP_LEAST, 1.0), 1.0, smoothstep(9.0, 18.0, high))
static var LAMP_COUNTS := float(OS.get_environment("AO_LAMP_COUNTS")) if OS.get_environment("AO_LAMP_COUNTS") != "" else 0.5      # lm in exposed units: under this nobody sees what a lamp throws (by day), and it is off. Even dark it was asked at every pixel within its 20 m: 2 to 2.5 ms a picture on the Mac, from near and from far (29 Dec, 60 fps thread)
const LAMP_DAY := 0.02       # so much of it is left to an eye used to the sun: a lamp is no brighter by day than by night, the sea is. (Until 28 Dec all of it: by day they burned the sand to white wherever the ship looked at her)
const SWING := 1.5            # rad/s: how fast the view comes round behind the sub while she boards
const DOOR_ROOM := 10.0        # m it keeps from a door to the next place: she gets out and swims through
const GAZE := 0.20; const EYE_FOV := 84.0; const EYE_BACK := 0.10      # from her eyes: rad the look rests below the way ahead, degrees up and down, m the head leans on its rest: both screens and both hands are in the picture
## The seat stays level while the hull dives, so her own dashboard and lap would hide where the ship is going (seen 27 Dec 2026). A driver bends forward and looks over the dash: as she steers down, her head comes forward and up, and her gaze goes down half as far as the nose does; the rest of the way is told by the ship's yellow arms, which dip round her.
const OVER := Vector3(0, 0.14, -0.38); const LOOKS := 0.5; const BENDS := Vector2(0.10, 0.62)      # m her head comes forward at the steepest; share of the dive her gaze goes along; rad of dive from which, and by which, she has bent over
const LEAN := 0.0045; const LEAN_MOST := 0.028      # m of head for each m/s2, m at most
const ROCK := 0.045            # m it goes up and down with its breath while it waits (it can't rest on the sand: she comes in from below)
const SETTLES := 4.0            # s after anyone has touched it: then it is alone, and works out only what someone could see (_alone)
const ROOMY := 0.35             # m: so much further than the hull reaches is felt at once; if nothing is there, none of its balls has to feel for itself
const WINDOW := 1.26         # m: radius of the clear ball outside
const WALL := 0.10           # m: its glass, good for 200 m
const SHOWN := 0.5           # how much of the wall one sees as a clear edge round the ball (Gary 28 Dec 2026: "Yes, but thinner")
const BEND := -0.10; const WAVE := 0.0015; const LENS_FAR := 40.0      # the ball as a lens: things at its edge are drawn so much further in, its glass is so uneven (of its radius); past this many metres it does nothing (look/ship_lens.gdshaderinc)
const CAM_EASE := 1.8         # s: from following her to following the sub

var game = null
var start := Transform3D()
var id := "small_sub"
var rec := {}
var sub = Sub.new()
var velocity := Vector3.ZERO
var drift := Vector3.ZERO     # m/s: what the water does to it (tests)
var hull := AnimatableBody3D.new()
var body := Node3D.new()      # what is drawn; follows between steps
var _girl = null
var _wq = null
var _driven := false
var _last := Vector3.ZERO
var _x0 := Transform3D(); var _x1 := Transform3D()
var _cam_w := 0.0; var _free := true; var _view := Vector2.ZERO      # the view has its own aim (yaw, pitch) while it is not free
var _env := {}
var _parts := {}; var _bars: Array[Node3D] = []; var _flaps: Array[Node3D] = []; var _flap := 0.0; var _lamps: Array[SpotLight3D] = []; var _cones: Array[MeshInstance3D] = []; var _lit := 0.0; var _cabin: RoundLamp; var _dash: RoundLamp; var _used := 0.0      # _parts: name of a part that moves -> it in each of the three weights
var moves = Moves.new(); var _greeted := 0      # how lamps, engines and tail go (core/m09_vessel/ship_body.gd)
## The ship wakes up when she sits down (core/m09_vessel/ship_start.gd): the engines, the screens and their sound all go by this clock. s since she sat down (below 0 = off), how long it takes, what happened in this tick
const Start := preload("res://core/m09_vessel/ship_start.gd"); var waking := Start.new(); var wake_t: float: get = _wake_t; var wake_all: float: get = _wake_all; var wake_did: Array[String]: get = _wake_did
func _wake_t() -> float: return waking.t
func _wake_all() -> float: return waking.all
func _wake_did() -> Array[String]: return waking.did
func _wake(dt: float) -> void: waking.step(dt, {"sits": girl_aboard() and act().phase in ["seated", "wait_out"], "push": sub.throttle.length() + absf(sub.yaw_rate) * 0.3, "itself": comes.on() and _wakes <= 0.0})
var doors: Array = []         # the place's doors (place_door.gd): shut while she drives
var cockpit: SubCockpit = null      # the driver's two screens and the sight on the glass
var lamps_on := true
var mind = Mind.new()         # who it is: what it looks at, how its light beats, how it holds itself (core/m09_vessel/ship_mind.gd)
var atlas = null      # his node (adapters/godot/atlas.gd) or null: he is the ship's eyes (Gary, 26 Dec 2026), mind.sees = the point he looks at now
var _balks := false; var _switch := 1.0
var _waits := 1.0            # 1 = nobody sits in it: what it feels moves the whole body
var _owed := 0.0; var _since := SETTLES; var _each := 1; var _wait := 0      # s not yet worked out; s since anyone touched it; it works in every how many ticks; ticks since it did
var _eyes_w := 0.0; var _lean := Vector3.ZERO; var _lean_v := Vector3.ZERO; var _was := Vector3.ZERO      # 1 = seen from her own eyes; how far the start or the stop of the sub moves her head, m
var mats := {}               # surface name -> material of the drawn model
var deepest := 0.0            # m: the deepest the hull has been in rock after a step (tests read it)

func _init() -> void:
	name = "SmallSub"
	rec = JSON.parse_string(FileAccess.get_file_as_string(RECORD))
	Aboard.water(rec)      # the way round the hull to the door is laid out now, not as she climbs in (0.09 s)
	for k in rec.drive: sub.config[k] = rec.drive[k]

func plug_ready(services) -> void:
	SeaFloorMap.mark_mover(self)
	if game == null:
		game = get_parent()
		while not game is GameRoot: game = game.get_parent()
	add_to_group("vessels"); add_to_group("jets")
	_girl = game.girl; top_level = true
	if not is_inside_tree(): game.add_child(self)
	hull.sync_to_physics = false; hull.collision_layer = 1; hull.collision_mask = 0; hull.top_level = true
	for q in rec.hull_balls:
		var s := SphereShape3D.new(); s.radius = q[3]; var own := hull.create_shape_owner(hull); hull.shape_owner_add_shape(own, s); hull.shape_owner_set_transform(own, Transform3D(Basis(), Vector3(q[0], q[1], q[2])))      # no node for each: 189 of them heard of every move
	add_child(hull); body.top_level = true; add_child(body)
	if not _draw_model(): _draw_grey()
	elif Dock.there(): _dock = Dock.new(); _dock.ship = self; _dock.position = _dish(); body.add_child(_dock)
	cockpit = SubCockpit.new(); body.add_child(cockpit); cockpit.setup(self); cockpit.sea.wear(_small)
	_wq = WorldQuery.new(get_world_3d(), 1); _wq.exclude.append(hull.get_rid()); _wq.exclude.append(_girl.body.get_rid())
	_env = {"resolve_collisions": _resolve}
	sub.set_pose(start.origin, start.basis.get_euler().y); _last = sub.pos; _x0 = frame(); _x1 = _x0; _place()
	services.actors.add(id, "vessel", 1.6, {"label": "sub", "half_len": 1.0, "axis": Vector3.FORWARD})
	if game.cam != null: game.cam.frame_filter = _follow

func frame() -> Transform3D: return sub.frame()
## what leaves its two ducts, and the valves on its tanks (adapters/godot/craft_air.gd): clear water on its way, air on the boost and as it starts, and the tanks' air when it starts down
func jets_now() -> Dictionary:
	if not _parts.has("pod_l"): return {}
	var f := frame(); var out := []; var hard := 0.0
	for i in 2:
		var s: float = moves.spin[i]; var tip := Basis(Vector3.RIGHT, moves.engine[i]); hard = maxf(hard, absf(s)); out.append([f * ((_parts[["pod_l", "pod_r"][i]][0] as Node3D).position + tip * Vector3(0, 0, DUCT[0] if s >= 0.0 else DUCT[1])), (f.basis * tip * Vector3(0, 0, 1.0 if s >= 0.0 else -1.0)).normalized()])
	return {"who": "ship", "jets": out, "wide": 0.20, "throw": 6.0, "vel": velocity, "push": clampf(hard - 0.05, 0.0, 1.0), "air": 1.0 if sub.is_boosting else 0.22}
func ball_now() -> Vector4: var p := body.global_position; return Vector4(p.x, p.y, p.z, WINDOW + 0.065)      # the glass, and a finger of water
func vents_now() -> Dictionary: var f := frame(); return {"open": sub.throttle.y < -0.4 and girl_aboard(), "at": VENTS.map(func(p: Vector3) -> Vector3: return f * p)}
const DUCT := [1.15, -0.10]      # m along an engine from its axle to where the water leaves, running ahead and backwards
const VENTS := [Vector3(-0.62, 0.55, 1.25), Vector3(0.62, 0.55, 1.25)]      # the tops of the two tanks
## The clear ball turns in its collar (Gary, 26 Dec 2026: "can we do something cool with that"): the hull dives, climbs and leans round it, and the cabin, open below like a diving bell, is kept level by the two driven wheels behind the sofa
## (core/m09_vessel/cradle.gd): a little late, a little too far, seldom quite. Same middle and heading as the hull.
const Cradle = preload("res://core/m09_vessel/cradle.gd")
var cradle = Cradle.new(); var _gained := Vector3.ZERO      # her cabin's velocity in the last tick
func cabin() -> Transform3D: return Transform3D(cradle.ball(), sub.pos)
func _hold_level(dt: float) -> void:
	if sub.pos.distance_to(_held_at) > 2.0: cradle.settle(frame().basis, sub.yaw); _gained = velocity
	_held_at = sub.pos; cradle.step(dt, frame().basis, sub.yaw, Basis(Vector3.UP, -sub.yaw) * (velocity - _gained)); _gained = velocity
var _dock: Node3D = null; var _held_at := Vector3.INF; var _turns := {}      # the wheels that turn the ball: name -> the wheel in each of the three weights
var _rooms: Array[Node3D] = []      # what is drawn of the ball and all that is in it, one for each weight of the model
const ROOM := ["room", "plug", "flap", "charm", "keepsake", "line", "stick_l", "stick_r", "rest_l", "rest_r", "key_call", "key_lamps", "key_sonar", "key_watch", "on_call", "on_lamps", "on_end", "on_sonar", "on_watch", "on_slot"]
func _level(part := 1.0) -> void:      # part: how far from the last tick but one to the last
	var b := body.global_transform.basis.orthonormalized(); var f := _x0.interpolate_with(_x1, part).basis.inverse() * -b.z      # (as it waits the drawn hull sways and turns a little by itself, and the ball with it)
	var to := b.inverse() * Basis(Vector3.UP, atan2(-f.x, -f.z)) * cradle.ball(part)
	for r in _rooms: r.basis = to
	_lens(b * to)
	if cockpit != null and not fault_dial: cockpit.basis = to      # what is lit on her dials rides in the ball too
	for w in _turns: var at: Vector3 = _turns[w][0].position; var a: Array = rec.wheels[w]; var way: Basis = cradle.wheel(Vector3(a[0], a[1], a[2]), WINDOW / (at.length() - WINDOW), part); for n in _turns[w]: n.basis = way
var fault_dial := false
## the ball as it is drawn now, and how far a point is in its air: 0 in the water, 1 a hand's breadth over the water in the ring
func room() -> Transform3D: return _rooms[0].global_transform if not _rooms.is_empty() else cabin()
## the glass ball bends the picture behind it: where it is and how it is turned, each time it is placed
var _lens_now := Vector4.ZERO
func _lens(turn: Basis) -> void:
	var c := body.global_position; var eye := get_viewport().get_camera_3d() if is_inside_tree() else null; var now := Vector4(c.x, c.y, c.z, WINDOW) if eye != null and visible and not mats.is_empty() and eye.global_position.distance_to(c) < LENS_FAR else Vector4.ZERO
	if now.w > 0.0: var a := atan2(-turn.x.z, turn.x.x); RenderingServer.global_shader_parameter_set("ship_lens_way", Vector4(cos(a), sin(a), BEND, WAVE))
	if now != _lens_now: _lens_now = now; HazeProgram.ball = now; RenderingServer.global_shader_parameter_set("ship_lens", now)
func _exit_tree() -> void: if _lens_now.w > 0.0: HazeProgram.ball = Vector4.ZERO; RenderingServer.global_shader_parameter_set("ship_lens", Vector4.ZERO)
func air_at(p: Vector3) -> float: var q := cabin().affine_inverse() * p; return smoothstep(0.0, 0.12, q.y - float(rec.door[1])) if q.length() < WINDOW - 0.085 else 0.0
func act(): return _girl.body.motor.act
func girl_aboard() -> bool: return act().kind == "aboard" and act().aboard.vessel == self and act().holding()
func room_below() -> float:
	var d := frame() * Vector3(rec.door[0], rec.door[1], rec.door[2]); var h: Dictionary = _wq.ray_down(d.x, d.z, d.y + 0.9, 60.0)
	return d.y - (h.position as Vector3).y if not h.is_empty() else 60.0

## input {} = nobody at the sticks
func drive(dt: float, input: Dictionary) -> void:
	_driven = true; _asks = input
	var w = game.services.water; sub.config.surface_y = w.water_y(sub.pos.x, sub.pos.z, game.clock.t) if w != null and w.level > -999.0 else 1e6
	if input.is_empty() and comes.on() and _wakes <= 0.0: input = comes.step(dt, _way_world())
	if input.is_empty():
		var need: float = float(rec.door_room) + 0.1 - room_below(); var rise: float = sub.config.surface_y - sub.config.surface_draft - sub.pos.y      # under the water's top it cannot rise: in 5 m of water its engines pushed on against that for ever, with nobody in it
		input = {"up": clampf(minf(need, rise) * 1.5, 0.0, 0.6), "pitch_delta": clampf(-sub.aim_pitch, -0.8 * dt, 0.8 * dt), "yaw_delta": mind.turn * dt if act().kind != "aboard" else 0.0}
	sub.pos += drift * dt
	var free := thrift and _roomy(); sub.update(dt, input, {} if free else _env)      # with no rock in reach there is nothing to push it out of
	if free: _last = sub.pos
	if scars_on: _scar(dt)
	_balks = _hold_back() and float(input.get("forward", 0.0)) > 0.3; velocity = sub.vel + drift; _hold_level(dt)

## She calls it from outside (hold the companion button) and it comes by itself (core/m09_vessel/ship_comes.gd). Atlas, its eyes, passes her call on; without him it hears her itself. Again while it comes: it listens anew.
var comes = Comes.new(); var _wakes := 0.0; const PASSED_ON := 1.4      # s until Atlas has winked at it
func come() -> bool:
	if act().kind == "aboard": return false
	var told: bool = is_instance_valid(atlas) and atlas.has_method("pass_on")
	if told: atlas.pass_on(sub.pos)
	_wakes = PASSED_ON if told else 0.0; comes.calls(sub.pos, _girl.body.motor.swimmer.pos); _answered = false; _each = 1; return true
var _answered := true
func _coming(dt: float) -> void:
	if act().kind == "aboard": comes.stop(); _answered = true; return      # she climbs in: it holds still for her
	_wakes = maxf(0.0, _wakes - dt)
	if not _answered and _wakes <= 0.0: _answered = true; mind.answers()
	if _was_on and not comes.on() and comes.state != "":
		if comes.state == "here": mind.arrives()
		else: mind.refuses()
	_was_on = comes.on()
var _was_on := false
## how high things stand there: a ball let down from the water's top, as wide as the spots it feels are apart, for a ray slips between the branches of a coral
var _drop: PhysicsShapeQueryParameters3D; const DROP := 90.0; const DROP_R := Comes.FEELER
func _feel_down(x: float, z: float, top: float) -> float:
	if _drop == null: _drop = PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = DROP_R; _drop.shape = s; _drop.collision_mask = 1; _drop.exclude = _wq.exclude
	var low: Dictionary = _wq.ray_down(x, z, top, DROP); var deep: float = top - (low.position as Vector3).y + DROP_R if not low.is_empty() else DROP      # only as far as a ray gets: what lies under that ground need not be felt (a fifth quicker at worst)
	_drop.transform.origin = Vector3(x, top + DROP_R, z); _drop.motion = Vector3(0, -deep, 0)
	var k := get_world_3d().direct_space_state.cast_motion(_drop); return top + DROP_R - deep * k[1] - 0.2 if k[1] < 1.0 else (-INF if low.is_empty() else (low.position as Vector3).y)
func _way_world() -> Dictionary:
	var w = game.services.water; var top: float = w.level if w != null and w.level > -999.0 else sub.pos.y + 20.0
	return {"pos": sub.pos, "vel": sub.vel, "yaw": sub.yaw, "aim_yaw": sub.aim_yaw, "aim_pitch": sub.aim_pitch, "her": _girl.body.motor.swimmer.pos, "water": top, "keep": doors.map(func(d) -> Array: return [d.at, float(d.r) + DOOR_ROOM + 1.0]),
		"top_at": func(x: float, z: float) -> float: var h: Dictionary = _wq.ray_down(x, z, top, 90.0); return (h.position as Vector3).y if not h.is_empty() else -INF, "feel_at": _feel_down.bind(top),
		"sees": func(a: Vector3, b: Vector3) -> bool: return _wq.ray(a, b).is_empty()}

## a soft stop before a door: the nearer it comes, the slower it may go on toward it; along it and away it stays free
func _hold_back() -> bool:
	var held := false
	for d in doors:
		var to: Vector3 = d.at - sub.pos; var far := to.length(); var most := maxf(far - float(d.r) - DOOR_ROOM, 0.0) * 0.7; var toward: float = sub.vel.dot(to / maxf(far, 0.01))
		if toward > most: sub.vel -= to / maxf(far, 0.01) * (toward - most); held = most < 0.6
	return held

var hull_no_floor := true      # (tests plant false)
## what the prompt offers (field_kit.gd)
func board_target() -> Dictionary: return {"id": "board:" + String(name), "pos": frame() * Vector3(rec.door[0], rec.door[1], rec.door[2]), "verb": "Climb in", "range": preload("res://core/m09_vessel/aboard.gd").REACH, "hold": 0.0}

func plug_tick(dt: float, _services) -> void:
	var inp = game.last_inp; _wake(dt)
	if _wait + 1 < _each and not _driven and (inp == null or not inp.board_pressed): _wait += 1; _owed += dt; return      # between two steps of a ship nobody is at
	var a = act()
	_coming(dt)
	_since = 0.0 if a.kind == "aboard" or _driven or comes.on() or _wakes > 0.0 or _cam_w > 0.0 or not _free or drift != Vector3.ZERO else _since + dt
	if thrift and _since > SETTLES: _alone(dt, inp); return
	dt += _owed; _feel(dt); dt -= _owed
	if inp != null and inp.board_pressed:
		if a.kind == "aboard": a.leave_vessel()
		else: _girl.body.motor.request_board(self)
	if not _driven: drive(dt, {})
	_life(dt + _owed); _owed = 0.0; _each = 1; _wait = 0; _driven = false; _sway0 = _sway1; _sway1 = _stir(); _x0 = _x1; _x1 = frame(); _place()
	for d in doors: d.shut = girl_aboard()
	var on := girl_aboard(); var coming: bool = a.kind == "aboard" and a.aboard.vessel == self and a.phase != "leave"      # the view goes to the sub as she sets out for the door, so it never gets caught between her and the hull
	_exclude(_girl.wq, on); _exclude(game.cam, on or coming or _cam_w > 0.0); _exclude(_girl.body.wq, coming and hull_no_floor)      # (while she climbs in the hull is no sea floor to her: she levelled out over its tanks and engines as she does over sand, and could not get down beside it)
	if a.kind == "aboard" and a.aboard.vessel == self and game.cam != null:      # the view belongs to the aim she really has
		game.cam.yaw = _girl.body.motor.swimmer.target_yaw; game.cam.pitch = _girl.body.motor.swimmer.target_pitch
	_turn_view(dt, coming and a.phase != "seated")
	var own: bool = on and a.phase == "seated" and game.cam != null and game.cam.shot == "first_person"; _eyes_w = move_toward(_eyes_w, 1.0 if own else 0.0, dt / 0.35); _loose(dt); _sway(dt)
	_grip(on and a.phase == "seated" and int(a.aboard.seat) == 0, dt)
	_cam_w = move_toward(_cam_w, 1.0 if coming else 0.0, dt / CAM_EASE)
	_low = lerpf(_low, 1.0 if low_lens and a.kind == "aboard" and a.aboard.vessel == self and a.phase in ["to_door", "enter", "leave"] else 0.0, 1.0 - exp(-LOW_RATE * dt))

## Nobody in it and nobody at it: then it only listens, turns to her and stirs (27 Dec 2026, the calm garden's time check: it took as long as Atlas while she just swam past). It works in every n-th tick, the further she is the seldomer, and in
## every one while it makes a gesture; the picture glides from one step to the next as it always does (_process). Its place is worked out only while it turns or drifts. AO_SHIP_THRIFT=0: everything, every tick (tests/test_ship_thrift.gd).
var thrift := OS.get_environment("AO_SHIP_THRIFT") != "0"
const NEAR := 10.0      # m: nearer than this one sees the small things that hang and lie in the cabin
var _naps := 0          # how many steps it has rested
func _alone(dt: float, inp) -> void:
	if inp != null and inp.board_pressed: _girl.body.motor.request_board(self)
	var far: float = _girl.body.motor.swimmer.pos.distance_to(sub.pos); var n := _owed + dt; _owed = 0.0; _wait = 0; var sleeps: bool = mind.state == Mind.ASLEEP and mind.t > 6.0
	_feel(n); _each = 1 if far < 5.0 or mind.lively() or moves._wag > 0.0 else 2 if far < NEAR else 4 if far < 24.0 else 12 if sleeps else 7
	if far < NEAR: _life(n); _loose(n); _grip(false, n)
	elif not sleeps or _naps % 8 == 0: _life(n, false)      # asleep nothing on it moves but its breath
	_sway0 = _sway1; _sway1 = _stir(); _x0 = _x1; _naps += 1
	if _rests() and _naps % 8 != 0:
		if scars.fresh.size() + _limed > 0: _scar(n, false)      # the lime washes off while it lies there
		sub.vel = Vector3.ZERO; velocity = Vector3.ZERO; cradle.rests(); return      # now and then it looks if the ground is still as far away
	drive(n, {}); _driven = false; _x1 = frame(); global_transform = _x1; _move_hull(0.0005 if far < 8.0 else 0.08)
func _rests() -> bool: return absf(mind.turn) < 0.004 and absf(sub.yaw_rate) < 0.002 and absf(sub.pitch_rate) < 0.002 and absf(sub.aim_yaw - sub.yaw) < 0.004 and absf(sub.aim_pitch) + absf(sub.pitch) < 0.004 and absf(sub.roll) < 0.002 and sub.vel.length_squared() < 1.6e-5 and cradle.still()
var _hull_at := Transform3D(Basis(), Vector3.INF)
## the hull is 189 balls in the physics: it is moved only when it stands somewhere else, by so many metres at its tail
func _move_hull(by := 0.0005) -> void:
	if _hull_at.origin.is_finite() and _hull_at.origin.distance_to(_x1.origin) + ((_hull_at.basis.z - _x1.basis.z).length() + (_hull_at.basis.x - _x1.basis.x).length()) * _reach.x < by: return
	hull.global_transform = _x1; _hull_at = _x1
var _reach := Vector3.ZERO; var _all: PhysicsShapeQueryParameters3D      # how far the hull's balls reach: sideways, down, up; the drum that holds them all
## is nothing near enough to touch any of its balls? One drum in the hull's own directions, instead of a ball for each
func _roomy() -> bool:
	if _all == null:
		for q in rec.hull_balls: _reach = Vector3(maxf(_reach.x, Vector2(q[0], q[2]).length() + q[3]), minf(_reach.y, q[1] - q[3]), maxf(_reach.z, q[1] + q[3]))
		for q in [[0.0, 0.0, sub.config.radius, 0.0]] + sub.config.probes: _reach = Vector3(maxf(_reach.x, Vector2(q[0], q[3] if q.size() > 3 else 0.0).length() + q[2]), minf(_reach.y, q[1] - q[2]), maxf(_reach.z, q[1] + q[2]))
		var c := CylinderShape3D.new(); c.radius = _reach.x + ROOMY; c.height = _reach.z - _reach.y + 2.0 * ROOMY; _all = PhysicsShapeQueryParameters3D.new(); _all.shape = c; _all.collision_mask = 1
	_all.exclude = _wq.exclude; var f := frame(); _all.transform = f.translated_local(Vector3(0, (_reach.y + _reach.z) * 0.5, 0))
	return sub.vel.length() < 20.0 and get_world_3d().direct_space_state.intersect_shape(_all, 1).is_empty()

## Her hands work the sub (Gary, 26 Dec 2026: "diegetic design ... Tactile"): they lie on the sticks, which move as she steers; for the sonar and the lamps a hand leaves its stick, presses the plunger or throws the lever,
## and what it does happens at the touch, not at the key. Prior work: Thalassa v20.19 core/ik-rig.js lightButtonTimer (her hand reached for the switch). felt: what the pad should let her fingers feel, taken by field_kit.gd.
var _held := false; var _on := false; var _busy := {}; var _part := {}; var _stick: Array[Node3D] = []; var _down := {}; var felt := []
const Handles := preload("res://core/m09_vessel/ship_handles.gd"); var handles := Handles.new(); var _asks := {}; var _small: Array[MeshInstance3D] = [];       # what her hands work, with its weight; what she asks of the ship in this tick; the ship's outside for the small one in the right display
const LATE := 1.4; const PRESS := 0.16      # s: then it happens even if her hand is still on its way; s the hand stays on what it pressed
func _her(): var b = _girl.mq.skin_body if "mq" in _girl and _girl.mq != null else null; return b if b != null and b.has_method("hold") and b.hands != null and b.hands.ready() else null
func _stick_grip(k: String) -> Array:      # the record in the stick's own frame, so the hand goes along as it leans
	var g: Dictionary = rec.grips[k]
	for s in _stick: if (s.position.x < 0.0) == (k == "L"): var h := g.duplicate(); h.quick = 1.35; h.at = [g.at[0] - s.position.x, g.at[1] - s.position.y, g.at[2] - s.position.z]; return [h, s]
	return [g, body]
## Each armrest slides on a brass rod with a soft spring under it (Gary, 28 Dec 2026: "Arm rest. Comfy. Chair comfy and functional."): it lies under the thick of her forearm wherever lever or stick take it, and comes back when the arm is gone.
const ARM_THICK := 0.064; const REST_LOW := -0.200; const REST_HIGH := -0.092; const TIP_REST := -0.12      # m from the bones to her sleeve's underside, less what the pad gives; how low and high it slides, in the cabin; rad: its front end a little lower
var _pads: Array[MeshInstance3D] = []; var _pad := {}; var _bones: Skeleton3D = null      # _pad: height, its speed, how far it is tipped, where it stands with nobody there
func _ride_arms(dt: float) -> void:
	if _pads.is_empty(): return
	if _held and not is_instance_valid(_bones):
		for q: Skeleton3D in _girl.find_children("*", "Skeleton3D", true, false): if q.find_bone("lowerarm_l") >= 0: _bones = q; break
	var to := cabin().affine_inverse() * _bones.global_transform if _held and is_instance_valid(_bones) else Transform3D()
	for k: String in _pad:
		var r: Array = _pad[k]; var goal: float = r[3]; var tip := TIP_REST
		if _held and is_instance_valid(_bones):
			var e: Vector3 = to * _bones.get_bone_global_pose(_bones.find_bone("lowerarm" + k.right(2))).origin; var w: Vector3 = to * _bones.get_bone_global_pose(_bones.find_bone("hand" + k.right(2))).origin; var on := e - w; var z: float = _pads[0].position.z
			if minf(absf(e.x), absf(w.x)) > 0.24 and on.z > 0.05: goal = clampf(lerpf(w.y, e.y, clampf((z - w.z) / on.z, 0.0, 1.15)) - ARM_THICK, REST_LOW, REST_HIGH); tip = clampf(-atan2(on.y, on.z), -0.40, 0.10)
		r[1] += ((goal - r[0]) * 220.0 - r[1] * 26.0) * dt; r[0] += r[1] * dt; r[2] += (tip - r[2]) * (1.0 - exp(-12.0 * dt))
	for m in _pads: var r: Array = _pad[String(m.name)]; m.position.y = r[0]; m.basis = Basis(Vector3.RIGHT, r[2])
var _grips := {}
func _grip(want: bool, dt: float) -> void:
	var her = _her()
	if want != _held: _held = want; _busy.clear()
	if her != null and want != _on:      # her body may come later than her place in the seat
		_on = want
		for k in ["L", "R"]:
			if not _grips.has(k): _grips[k] = _stick_grip(k)
			if want: her.hold(k, _grips[k][0], _grips[k][1])
			else: her.let_go(k)
	for k in _busy.keys():
		var q: Dictionary = _busy[k]; q.t += dt
		if q.done < 0.0:
			if (her != null and her.hands.now[k].get("way", "") == "hold") or her == null or q.t > LATE: q.done = q.t; _do(q.what)
		elif q.t - q.done > PRESS:
			if her != null: her.hold(k, _grips[k][0], _grips[k][1])
			_busy.erase(k)
	# what they move
	var q_ := _asks if _held else {}; handles.step(dt, {"push": Vector3(q_.get("right", 0.0), q_.get("up", 0.0), q_.get("forward", 0.0)), "boost": sub.is_boosting, "turn": Vector2(wrapf(sub.aim_yaw - sub.yaw, -PI, PI), sub.aim_pitch - sub.pitch) * 1.7 if _held else Vector2.ZERO, "knock": _jolt_v})
	felt.append_array(handles.felt if _held else []); handles.felt.clear()
	for s in _stick:      # left the lever: ahead and back, aside, up; right the stick: where the bow goes
		if s.position.x < 0.0: s.basis = Basis.from_euler(Vector3(-handles.lever.x - handles.shiver(clampf(sub.throttle.length() + (0.6 if sub.is_boosting else 0.0), 0.0, 1.5) if _held else 0.0), 0, -handles.lever.y)); s.position.y = _lever_y(s) + handles.lever.z
		else: s.basis = Basis.from_euler(Vector3(-handles.stick.x, 0, handles.stick.y))
	_ride_arms(dt)
	var stays := {"sonar": 1.0 - cockpit.ready(), "call": 0.45 if calls else 0.0, "lamps": 0.45 if lamps_on and not watching() else 0.0, "watch": 0.45 if watching() else 0.0}      # how far a key stays in: half while what it does goes on; the sonar's comes up as slowly as the sonar gathers itself
	for what: String in rec.controls:
		var c: Dictionary = rec.controls[what]; var q: Dictionary = _busy.get(c.hand, {}); var on: bool = not q.is_empty() and q.what == what and float(q.done) >= 0.0
		_down[what] = move_toward(_down.get(what, 0.0), 1.0 if on else stays[what], dt / (0.05 if on else 0.12)) if on or what != "sonar" else stays[what]
		if not _part.has(c.node): continue
		var way := Vector3(c.way[0], c.way[1], c.way[2]).normalized(); var level := way.cross(Vector3.UP).normalized(); var turn := 0.0      # out of the board; the line it turns round: + = its end goes up
		if c.has("throw"): _thrown = move_toward(_thrown, 1.0 if lamps_on and not watching() else 0.0, dt / 0.09); turn = lerpf(-float(c.throw), float(c.throw), smoothstep(0.0, 1.0, _thrown))      # the lamps' lever: up = on
		var to := Transform3D(Basis(level, turn), (_part[c.node + "_at"] as Vector3) - way * float(c.travel) * _down[what])
		if c.has("slide"): _slid = move_toward(_slid, 1.0 if watching() else 0.0, dt / 0.13); to.origin -= level * float(c.slide) * smoothstep(0.0, 1.0, _slid)      # the quiet watch's slider: to her right = on, her finger goes with it
		_part[c.node].transform = to
		if c.has("throw") and _part.has("on_end"): _part.on_end.transform = to
		if c.has("throw"):      # her finger holds the lever's end, which moves and does not turn, or her wrist would turn with it
			if not _part.has(c.hold): var knob := Node3D.new(); _part[c.node].get_parent().add_child(knob); _part[c.hold] = knob
			_part[c.hold].position = to * (way * float(c.reach))
	if mats.has("line"):
		var sat := _perch() == "sits"; var shows := cockpit.shine * lerpf(0.5, 1.0, cockpit.lit)      # a control's sign, on the leather beside it, is lit while what it does goes on. Atlas's blinks while he is on his way and stays while he sits
		for q in [["on_sonar", shows * 0.9 * waking.tells(2) if cockpit.ready() >= 1.0 else 0.0], ["on_call", 0.0 if not calls else shows * 0.9 * waking.tells(0) if sat else shows * 0.9 * mind.ask * waking.tells(0)], ["on_end", 1.5 * _switch], ["on_lamps", 1.2 * _switch * waking.tells(1)], ["on_watch", cockpit.glow * 0.5 * watch], ["on_slot", cockpit.glow * 0.8 * watch]]:
			var test: float = waking.sign_(SIGNS.find(q[0])) if q[0] in SIGNS else 0.0; (mats[q[0]] as ShaderMaterial).set_shader_parameter("glow", maxf(q[1], test))      # the last thing as it wakes: the four light one after the other, as in any cockpit
			if q[0] in SIGNS: (mats[q[0]] as ShaderMaterial).set_shader_parameter("sign", lerpf(0.9, 0.2, watch))      # printed on the leather; in the quiet watch they go down with the rest
		(mats.line as ShaderMaterial).set_shader_parameter("glow", maxf(cockpit.glow * waking.seam() * lerpf(lerpf(0.55, 1.0, cockpit.lit), 0.8, watch), 0.25 * _lit)); (mats.line as ShaderMaterial).set_shader_parameter("near", cockpit.near_ring()); (mats.line as ShaderMaterial).set_shader_parameter("quiet", watch)
		if mats.has("halo"): (mats.halo as ShaderMaterial).set_shader_parameter("glow", (mats.line as ShaderMaterial).get_shader_parameter("glow")); (mats.halo as ShaderMaterial).set_shader_parameter("near", (mats.line as ShaderMaterial).get_shader_parameter("near")); (mats.halo as ShaderMaterial).set_shader_parameter("quiet", watch)
var _lever_0 := {}; var _thrown := 1.0; var _slid := 0.0      # where the lamps' lever stands: 0 down, 1 up; the quiet watch's slider: 0 left, 1 right
func _lever_y(s: Node3D) -> float: return _lever_0.get_or_add(s, s.position.y)

## she wants something done: "sonar", "lamps", "call" or "watch". False = that hand is busy, or the thing is not ready
func reach(what: String) -> bool:
	var c: Dictionary = rec.controls[what]; var k: String = c.hand
	if not _held or _busy.has(k) or (what == "sonar" and (cockpit.ready() < 1.0 or sub.silent)) or (what == "call" and not is_instance_valid(atlas)): return false
	_busy[k] = {"what": what, "t": 0.0, "done": -1.0}; var her = _her()
	if her != null and _part.has(c.node): her.hold(k, c.grip, _part[c.get("hold", c.node)])
	return true
func _do(what: String) -> void:
	match what:
		"sonar": cockpit.ping(); felt.append(["breach", 1.0])
		"lamps":
			if sub.silent: sub.silent = false; lamps_on = true      # she wants light: the quiet watch is over
			else: lights()
			felt.append(["interact", 1.0])
		"call": calls = not calls; felt.append(["interact", 1.0])
		"watch": sub.silent = not sub.silent; felt.append(["interact", 0.6])

## THE QUIET WATCH (Gary, 28 Dec 2026: "an observation mode with low, warm orange light"). Prior work: Thalassa v20.19 core/silent-observation.js, whose motion (half the speed, quiet screws, boost ends it) lives in submersible.gd
## and whose fish (they gather round who watches quietly and do not flee) live in school_sim.gd. Here: lamps and displays go out, one low warm light stays under the dashboard, and the lamps come back as they were.
var watch := 0.0
func watching() -> bool: return sub.silent and girl_aboard()
func _watch(dt: float) -> void:
	if sub.silent and not girl_aboard(): sub.silent = false      # she has left
	watch = move_toward(watch, 1.0 if sub.silent else 0.0, dt / 1.4); cockpit.quiet = smoothstep(0.0, 1.0, watch)
	var her = game.actors.get_actor("girl") if game != null else null
	if her != null and girl_aboard(): her.guise = "observer" if sub.silent else ""; her.ring_m = 5.5
	elif her != null and _watched: her.guise = ""
	_watched = sub.silent; var wide_ := maxf(1.0 if watch >= 1.0 else 0.0, smoothstep(0.0, 1.0, _cam_w)); _dark = move_toward(_dark, wide_, dt / (DARK_S if wide_ > _dark else 1.2)); var opens := smoothstep(0.0, 1.0, _dark); if game != null and game.world_root != null and (opens > 0.0 or _was_dark):
		game.world_root.dark_eye = opens; _was_dark = opens > 0.0
		game.world_root.dark_most = eye_most(-global_position.y, game.sky_share.seen if game.sky_share != null else 1.0, smoothstep(0.0, 1.0, watch))
## how many stops her eye may open in the ship. In shallow water none: moon, sky and lamps show the way, and the night from the ship is the night she swims in. It opened 1.5 stops there by moonlight and 2.6 in the garden at dusk, and night looked like a grey day (Gary, 2 Jan 2027: "Why is night so bright"). The deep, a roof of rock and the quiet watch keep the wide eye
const OPEN_SHALLOW := 0.0
static func eye_most(deep: float, sky: float, quiet: float) -> float: return lerpf(OPEN_SHALLOW, WorldRoot.DARK_MOST, maxf(blind(deep, sky), quiet))
var _watched := false; var _dark := 0.0; var _was_dark := false

## The dish on the crown is Atlas's place (Gary, 26 Dec 2026: "Atlas is its eyes if you read thalassa"). As in Thalassa he never comes by himself: she calls him with his key on the console, and sends him up again.
## He flies himself (core/m39_companion, its landing state) and asks for: pad() = where the dish is in this tick and how it moves, wants = he is called; pad_drawn() = the same as it is drawn in this frame.
var calls := false
func _dish() -> Vector3: return Vector3(rec.dish[0], rec.dish[1], rec.dish[2])
func pad() -> Dictionary: return {"at": frame().translated_local(_dish()), "vel": velocity, "turn": sub.yaw_rate, "wants": calls and girl_aboard(), "free": rec.get("dish_free", [])}
func pad_drawn() -> Transform3D: return body.global_transform.translated_local(_dish())
func _perch() -> String: return String(atlas.get("perch")) if is_instance_valid(atlas) and atlas.get("perch") != null else "away"

## her head is held by a neck: it stays behind as the sub starts and nods forward as it stops
func _sway(dt: float) -> void:
	var acc := cabin().basis.inverse() * ((velocity - _was) / dt); _was = velocity; var to := (-acc * LEAN).limit_length(LEAN_MOST)
	_lean_v += ((to - _lean) * 90.0 - _lean_v * 19.0) * dt; _lean += _lean_v * dt

## What hangs loose in the cabin tells how the sub moves: the keepsake is a small pendulum, and a knock goes through cabin and hands, never through her eyes.
var _charm: Array[Node3D] = []; var _keep: Array[MeshInstance3D] = []; var _grams := 20.0; var _found: Node3D = null; var _bob := Vector3.ZERO; var _bob_v := Vector3.ZERO; var _hung := Vector3.ZERO; var _jolt := Vector3.ZERO; var _jolt_v := Vector3.ZERO; var _shook := 0.0
const GLARE := 1.56; const THREAD := 0.09; const JOLT := 0.55      # m from its hook to its weight; m/s a full knock gives the cabin
func _loose(dt: float) -> void:
	if _charm.is_empty() or dt <= 0.0: return
	var f := cabin(); var hook := f * _charm[0].position
	if hook.distance_to(_hung) > 1.0: _bob = hook + Vector3.DOWN * THREAD; _bob_v = Vector3.ZERO; _hung = hook
	for i in 2:      # half ticks: its swing takes 0.6 s
		var h := dt * 0.5; var at := _hung.lerp(hook, 0.5 * (i + 1)); _bob_v += (Vector3.DOWN * 9.8 - (_bob_v - velocity) * 3.2 * pow(20.0 / _grams, 0.33)) * h; var to := at + (_bob + _bob_v * h - at).normalized() * THREAD; _bob_v = (to - _bob) / h; _bob = to
	_hung = hook; var down := (f.basis.inverse() * (_bob - hook)).normalized(); down = Vector3(clampf(down.x, -0.45, 0.6), minf(down.y, -0.3), clampf(down.z, -0.6, 0.6)).normalized()      # the display's case beside it stops it
	for c in _charm: c.basis = Basis(Quaternion(Vector3.DOWN, down))
	if sub.shake > _shook + 0.02: _jolt_v += (f.basis.inverse() * (velocity - _was)).limit_length(1.0) * JOLT * sub.shake + Vector3(0, -0.10, 0) * sub.shake
	if sub.shake > _shook + 0.02 and _held: felt.append(["splash", clampf(sub.shake * 2.0, 0.3, 1.0)])
	_shook = sub.shake; _jolt_v += (-_jolt * 900.0 - _jolt_v * 14.0) * dt; _jolt = (_jolt + _jolt_v * dt).limit_length(0.016)

## Another keepsake on the thread (Gary, 28 Dec 2026: "The hanging shell gimbal can be replaced with newer shells she picks up along the way"): hole = where the thread goes through, in the mesh's own metres; a heavy one swings longer and calmer.
## It hangs with its hole at the bead and its -y down; MOST = as large as it may be. hang(null) = the first shell again.
const MOST := Vector3(0.070, 0.075, 0.050); const BEAD := 0.056      # m wide, high, deep; m from the hook to where the thread ends
func hang(mesh: Mesh, skin: Material = null, hole := Vector3.ZERO, grams := 20.0) -> bool:
	if mesh != null and (mesh.get_aabb().size - MOST).max(Vector3.ZERO).length() > 0.004: push_warning("this shell does not fit the hook"); return false
	_grams = clampf(grams, 5.0, 150.0)
	if _found != null: _charm.erase(_found); _found.queue_free(); _found = null
	for k in _keep: k.visible = mesh == null
	if mesh == null or _keep.is_empty(): return true
	_found = Node3D.new(); _found.position = _keep[0].position; _keep[0].get_parent().add_child(_found); _charm.append(_found)      # from further off nobody sees it: one weight is enough
	var o := MeshInstance3D.new(); o.mesh = mesh; o.material_override = skin; o.position = Vector3.DOWN * BEAD - hole; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.visibility_range_end = NEAR; _found.add_child(o)
	return true

## The two lamps (core/m09_vessel/ship_lamps.gd): each a bright core in a soft round of warmer light, the glow they draw in the water, and the specks that cross them.
var optics = Lamps.new(); var _beam := ShaderMaterial.new(); var _specks: MultiMeshInstance3D; var _ahead := 12.0; var _ahead_t := 0.0
const CORE_K := 1.92      # of LAMP_SEEN: the core at its widest. In the blue hour pale sand in it stands at 55 to 61 % of white, unlit at 20 to 38 (agreed with the light thread: lit under about 60); twice as much gave 64 to 70, four times 75 to 83, which no longer looks like a lamp
## (her eye: while she sits in the ship it is as open as the dark round it asks for, lamps lit or not (world_root.gd dark_eye), so that the sea itself shows her the way and is deep blue, never black; not in shallow water, eye_most)
const LIT_COLOUR := 0.4      # and so much of an eye used to lamps (world_root lamp_eye): what they do not reach keeps the evening's own quiet colours
## The picture both lamps throw (ship_lamps.gd disc). Godot throws a light's picture only if that light also keeps a map of shadows (it finds the place in the picture with the map's own matrix), so the lamps have one that nothing is drawn into:
## no layer casts in it and it darkens nothing. A viewport whose lamps shall shine needs room for such a map (positional_shadow_atlas_size over 0): without it they give no light at all there.
## REAL SHADOWS TRIED AND LEFT OUT, 2 Jan 2027: one setting opens them (shadow_caster_mask = 1, shadow_opacity = 1). Beside a rock on bare sand one sees a long one; in the garden hardly any, as the lamps stand beside her eyes and nearly every shadow hides behind what throws it. They would draw the reef twice more in every picture of the night.
static func _lamp_picture() -> ImageTexture:
	var n := 256; var im := Image.create(n, n, false, Image.FORMAT_RGB8); var g := RandomNumberGenerator.new(); g.seed = 4
	for y in n:
		for x in n: var c: Vector3 = Lamps.disc(Vector2(x + 0.5 - n * 0.5, y + 0.5 - n * 0.5).length() / (n * 0.5)); var s := Color(c.x, c.y, c.z).linear_to_srgb(); var d := (g.randf() - 0.5) / 255.0 if c.y > 0.0 else 0.0; im.set_pixel(x, y, Color(s.r + d, s.g + d, s.b + d))      # (half a step of noise: 256 steps alone would show as rings in the dark)
	im.generate_mipmaps(); return ImageTexture.create_from_image(im)
const SPECKS := 420
func _cone() -> ArrayMesh:      # radius 1, length 1, its end closed; look/ship_beam.gdshader gives it its size
	var s := SurfaceTool.new(); s.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 20
	for r: float in [0.0, 1.0]:
		for i in n + 1: var a := TAU * i / n; s.add_vertex(Vector3(cos(a), sin(a), -r))
	s.add_vertex(Vector3(0, 0, -1.0))
	for i in n: for q in [i, i + 1, i + n + 1, i + 1, i + n + 2, i + n + 1, i + n + 1, i + n + 2, 2 * n + 2]: s.add_index(q)
	return s.commit()
func _make_specks() -> void:
	var m := MultiMesh.new(); m.transform_format = MultiMesh.TRANSFORM_3D; m.use_custom_data = true; m.mesh = QuadMesh.new(); m.instance_count = SPECKS; var g := RandomNumberGenerator.new(); g.seed = 9
	for i in SPECKS: m.set_instance_transform(i, Transform3D.IDENTITY); m.set_instance_custom_data(i, Color(g.randf(), g.randf(), g.randf(), g.randf()))
	_specks = MultiMeshInstance3D.new(); _specks.multimesh = m; _specks.top_level = true; _specks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; _specks.custom_aabb = AABB(Vector3.ONE * -7.0, Vector3.ONE * 14.0)
	var sm := ShaderMaterial.new(); sm.shader = load("res://look/lamp_specks.gdshader"); sm.render_priority = 3; _specks.material_override = sm; _specks.visible = false; add_child(_specks)
## ten times a second, while they shine: how far away is what they shine at? Along the axis, and along the lower part of the core: over open ground the axis goes on for ever, and the light lies on the sand long before. (Under rock and in the deep the axis alone: there it is the way that counts, not the ledge in front)
func _look_ahead(dt: float) -> void:
	_ahead_t -= dt
	if _ahead_t > 0.0: return
	_ahead_t = 0.1; var alone: bool = optics.alone > 0.5; var f := frame(); var from := f * Vector3(0, float(rec.lamps[0][1]), float(rec.lamps[0][2]) - 0.6); var way := f.basis * (Basis.from_euler(Vector3(moves.lamp, moves.pan, 0)) * Vector3.FORWARD); _ahead = 30.0
	for low: float in ([0.0, 0.15] if not alone else [0.0]): var h: Dictionary = _wq.ray(from, from + (way + Vector3.DOWN * low).normalized() * 30.0); _ahead = minf(_ahead, from.distance_to(h.position) if not h.is_empty() else 30.0)

var _shone := []      # what its lights were last set by
## how dark it is round the ship, 0 the sunlit shallows, 1 dusk, night, the deep or under rock. ex: the picture's exposure (by day under .0003, from dusk over .01), deep: m under the surface, sky: how much open sky stands over her (sky_share.gd, only in places with a roof)
static func gloom(ex: float, deep: float, sky := 1.0) -> float: return maxf(maxf(smoothstep(-3.4, -2.1, log(maxf(ex, 1e-12)) / log(10.0)), smoothstep(15.0, 45.0, deep)), 1.0 - smoothstep(0.15, 0.6, sky))
## how little the sea itself shows of the way, 0 .. 1: the deep, or a roof of rock
static func blind(deep: float, sky := 1.0) -> float: return maxf(smoothstep(30.0, 80.0, deep), 1.0 - smoothstep(0.15, 0.6, sky))
func _shine() -> void:
	var ex := maxf(WorldRoot.live_exposure, 1e-12); var dark := gloom(ex, -global_position.y, game.sky_share.seen if game != null and game.sky_share != null else 1.0); var by := [_lit, ex, moves.lamp, moves.pan, _cam_w, _eyes_w, global_position.y, dark, watch, _high, optics.heat, optics.focus, optics.toe]; var same := thrift and _shone.size() == by.size()
	if same: for i in by.size(): same = same and absf(by[i] - _shone[i]) <= (absf(ex) * 0.002 if i == 1 else 0.0005)
	if same: return
	_shone = by
	if mats.has("glass"): ((mats.glass as ShaderMaterial).next_pass as ShaderMaterial).set_shader_parameter("made", 0.55 * lerpf(1.0, 0.35, dark) * lerpf(1.0, 0.4, watch))      # from her seat the joint of the ball's halves is all but gone by day; before a dark sea the same light would draw a pale bow through the middle of her view
	if cockpit != null: cockpit.night = lerpf(1.0, SubCockpit.NIGHT, dark)
	for k: String in COATS: if mats.has(k): (mats[k] as ShaderMaterial).set_shader_parameter("hue_k", own_hue(dark))      # by day the paint is as it was
	if mats.has("lamp"): for q in [["lit", _lit], ["heat", optics.heat], ["focus", optics.focus]]: (mats.lamp as ShaderMaterial).set_shader_parameter(q[0], q[1])
	var used := maxf(LIT_COLOUR * _lit, watch) * smoothstep(0.0, 1.0, _cam_w)      # her eye is used to the ship's lamps while she sits in it, and the quiet watch's low warm light keeps its colour
	if game != null and game.world_root != null and (used > 0.0 or _used > 0.0): game.world_root.lamp_eye = used
	_used = used
	# the cabin's two small lights are for dusk, night and the deep: by day they would tint her face
	if _dash != null: _cabin.visible = _lit > 0.0 or watch > 0.0; _dash.visible = _cabin.visible; var dim := _lit * lerpf(1.0, 0.25, _eyes_w) * maxf(smoothstep(-3.2, -1.0, log(ex) / log(10.0)), smoothstep(25.0, 60.0, -global_position.y)) / ex; _cabin.light_intensity_lumens = CABIN_SEEN * dim + EMBER_BACK * watch * (1.0 - 0.8 * _eyes_w) / ex; _cabin.light_color = Color(1.0, 0.60, 0.20).lerp(EMBER, watch); _dash.light_intensity_lumens = DASH_SEEN * dim + EMBER_SEEN * watch / ex; _dash.light_color = Color(0.90, 1.0, 0.94).lerp(EMBER, watch); _dash.omni_range = lerpf(1.2, 1.7, watch); _dash.omni_attenuation = lerpf(1.0, 0.35, watch); _dash.position = DASH_AT.lerp(EMBER_AT, watch); _cabin.visible = _cabin.light_intensity_lumens > 0.0; _dash.visible = _dash.light_intensity_lumens > 0.0      # (by day they give nothing: off, so no pixel asks them)
	var most: float = LAMP_SEEN * ease_lamps(_high) * lerpf(LAMP_DAY, 1.0, dark) * _lit / ex; var core: Color = optics.core_colour(); var ways := []; var ats := []; var deg: float = optics.core_deg()
	for i in _lamps.size():
		var l := _lamps[i]; var ax := Vector3(rec.lamps[i][0], rec.lamps[i][1], 0.0); var at := ax + Basis(Vector3.RIGHT, moves.lamp) * Vector3(0, 0, rec.lamps[i][2]); var to := Vector3(moves.lamp, moves.pan + optics.toe * signf(ax.x), 0)
		l.visible = most * ex > LAMP_COUNTS; l.position = at; l.rotation = to; l.light_color = core; l.spot_angle = optics.all_deg(); l.light_intensity_lumens = most * CORE_K * optics.core_k(); l.spot_range = optics.reach(); _cones[i].visible = _lit > 0.0; _cones[i].transform = l.transform
		var g := body.global_transform * Transform3D(Basis.from_euler(to), at); ats.append(g.origin); ways.append(-g.basis.z.normalized())
	var shown := _lit * maxf(dark, 0.10) * lerpf(0.4, 1.0, optics.focus); var c := core.srgb_to_linear(); var t := tan(deg_to_rad(deg)); _specks.visible = shown > 0.02 and _cam_w > 0.0
	for q in [["lit", shown], ["colour", Vector3(c.r, c.g, c.b)], ["core", t]]: _beam.set_shader_parameter(q[0], q[1]); (_specks.material_override as ShaderMaterial).set_shader_parameter(q[0], q[1])
	if _specks.visible:
		var mid := frame() * Vector3(0, -0.2, -5.6); _specks.global_position = mid
		for q in [["lamp_a", ats[0]], ["lamp_b", ats[1]], ["way_a", ways[0]], ["way_b", ways[1]], ["middle", mid]]: (_specks.material_override as ShaderMaterial).set_shader_parameter(q[0], q[1])

func lights() -> bool: lamps_on = not lamps_on; return lamps_on

## What moves on the hull shows what the ship is doing: lamps first, then engines, then the hull, and the tail lies into the turn (core/m09_vessel/ship_body.gd). The gills' light shortens as the boost runs dry; the round lid in the ball
## and the middle of the sofa swing away while someone comes in or goes out.
func _turn(n: String, b: Basis) -> void: for q in _parts.get(n, []): q.basis = b
func _life(dt: float, near := true) -> void:
	var gap := Vector2(wrapf(sub.aim_yaw - sub.yaw, -PI, PI), sub.aim_pitch - sub.pitch); var greets: bool = mind.nods + mind.byes > _greeted; _greeted = mind.nods + mind.byes
	moves.step(dt, {"throttle": sub.throttle, "yaw_rate": sub.yaw_rate, "gap": gap, "pitch": sub.pitch, "pitch_rate": sub.pitch_rate, "look": gap if mind.what == "ahead" else mind.beam, "ears": Vector2(lerpf(Mind.DROOP, mind.ears.x, waking.lift(0)), lerpf(Mind.DROOP, mind.ears.y, waking.lift(1))) if girl_aboard() else mind.ears, "idle": Vector2(waking.idle(0), waking.idle(1)), "awake": 0.0 if mind.state == Mind.ASLEEP else 1.0, "wag": greets})
	for i in 2:
		var s := "_l" if i == 0 else "_r"; var tip := Basis(Vector3.RIGHT, moves.engine[i]); _turn("pod" + s, tip); _turn("lamp" + s, Basis(Vector3.RIGHT, moves.lamp))
		_prop[i] = wrapf(_prop[i] - moves.spin[i] * PROP_TURN * dt, -PI, PI)
		var ax: Vector3 = _parts["pod" + s][0].position if _parts.has("pod" + s) else Vector3.ZERO
		for q in _parts.get("prop" + s, []): q.basis = tip * Basis(Vector3.BACK, _prop[i]); q.position = ax + tip * (_at("prop" + s) - ax)
	_swing_tail()
	var way: bool = act().kind == "aboard" and act().aboard.vessel == self and act().phase != "seated"; _flap = move_toward(_flap, 1.0 if way else 0.0, dt / 1.1)      # the middle of the sofa stands up while someone comes in or goes out
	if _flap != _swung: for f in _flaps: f.basis = Basis(Vector3.RIGHT, smoothstep(0.0, 1.0, _flap) * 1.5)
	if _flap != _swung: _swung = _flap; _turn("plug", Basis(Vector3.RIGHT, smoothstep(0.0, 0.85, _flap) * PLUG))      # the lid in the ball swings down and forward on its front edge
	var full: float = sub.boost * waking.filled      # they fill in three steps as the ship wakes
	if full != _full: _full = full; for b in _bars: b.scale.y = maxf(_full / 100.0, 0.05)
	if near or cockpit.glow > 0.0: cockpit.step(dt, girl_aboard(), waking)
	var alone: bool = act().kind != "aboard" or act().aboard.vessel != self; _waits = move_toward(_waits, 1.0 if alone else 0.0, dt / (3.0 if alone else 0.6))

const PLUG := 1.92      # rad the lid swings
var _swung := -1.0; var _full := -1.0      # what the flaps and the boost's bars were last set by
var _prop := [0.0, 0.0]; var _rest := {}      # where a part sits while everything is at rest
func _at(n: String) -> Vector3:
	if not _rest.has(n): _rest[n] = _parts[n][0].position
	return _rest[n]
## the fan turns on its hinge, the soft rings over it half as far; each ram's cylinder looks at the rod's eye on the tail, and the rod back at the cylinder
func _swing_tail() -> void:
	if not _parts.has("tail"): return
	var turn := Basis(Vector3.UP, -moves.tail); _turn("tail", turn); _turn("boot", Basis(Vector3.UP, -moves.tail * 0.5)); var j := _at("tail")
	for s in ["_l", "_r"]:
		var a := _at("ram" + s); var b0 := _at("rod" + s); var b := j + turn * (b0 - j); var q := Basis(Quaternion((b0 - a).normalized(), (b - a).normalized())); _turn("ram" + s, q); _turn("rod" + s, q)
		for r in _parts["rod" + s]: r.position = b

## What it can know goes to its mind, and what it feels shows on its body: the light in hatch, stern and door ring, the lamps. The rings and the body follow in _life and _rocking.
func _feel(dt: float) -> void:
	var a = act(); var sw = _girl.body.motor.swimmer; var in_it := girl_aboard()
	var near := Vector2.ZERO; var ring_: PackedFloat32Array = cockpit.near_ring() if in_it else PackedFloat32Array()
	for i in ring_.size(): if ring_[i] > near.x: near = Vector2(ring_[i], -TAU * i / ring_.size())
	mind.step(dt, {"frame": frame(), "her": sw.pos, "her_vel": sw.vel, "aboard": in_it, "boarding": a.kind == "aboard" and a.aboard.vessel == self and a.phase != "seated", "aim": Vector2(wrapf(sub.aim_yaw - sub.yaw, -PI, PI), sub.aim_pitch - sub.pitch),
		"run": 1.0 - sub.boost / 100.0, "close": near, "hurt": sub.last_impact if sub.bumped else 0.0, "balk": _balks, "atlas": atlas.mind.get("sees") if is_instance_valid(atlas) else null, "guest": 0 if not calls or not in_it else 2 if _perch() == "sits" else 1, "called": 0 if not comes.on() or _wakes > 0.0 else 2 if comes.state == "comes" else 1})
	if not in_it and a.kind != "aboard": calls = false      # she has left: nobody calls any more
	_watch(dt); _switch = move_toward(_switch, 1.0 if lamps_on and not sub.silent else 0.0, dt / (0.9 if sub.silent else 0.4))
	if _lit > 0.0: _look_ahead(dt)
	optics.step(dt, 1.0 if lamps_on and not sub.silent else 0.0, _ahead, blind(-global_position.y, game.sky_share.seen if game != null and game.sky_share != null else 1.0)); _lit = mind.lamps * optics.light(); if _lit > 0.0: _high += (minf(room_below(), 60.0) - _high) * (1.0 - exp(-4.0 * dt))
	_shine()
	if not mats.has("pulse"): return
	(mats.pulse as ShaderMaterial).set_shader_parameter("glow", 2.6 * mind.beat); (mats.way as ShaderMaterial).set_shader_parameter("lamp_k", 0.8 * mind.door); (mats.shell as ShaderMaterial).set_shader_parameter("lamp_k", 0.15 + 0.85 * _lit)

func plug_write_actors(services) -> void: services.actors.move(id, frame() * Vector3(0, 0, 0.5), velocity, -frame().basis.z, 1.0)
func _place() -> void: global_transform = _x1; _move_hull(); body.global_transform = _rocking(_x1, _sway1); _level()
## what its mood does to the drawn body: nose, heading, roll, height; and the slow turns it is never without
var _sway0 := [Vector3.ZERO, 0.0]; var _sway1 := [Vector3.ZERO, 0.0]
func _stir() -> Array:
	var k := smoothstep(0.0, 1.0, _waits)
	return [mind.pose * lerpf(0.4, 1.0, k) + Vector3(0.010 * sin(mind.sway * 0.71 + 1.0), 0, 0.014 * sin(mind.sway * 0.53)) * k, (mind.heave + ROCK * mind.breath) * k]
func _rocking(x: Transform3D, stir: Array) -> Transform3D:
	if _jolt.length_squared() > 1e-8: x = x * Transform3D(Basis.from_euler(Vector3(_jolt.z, 0, -_jolt.x) * 0.6), _jolt)
	return x * Transform3D(Basis.from_euler(stir[0]), Vector3(0, stir[1], 0))
func _process(_d: float) -> void:
	if not (ViewSmoother.on or _waits > 0.0): return
	var part := minf((_wait + (Engine.get_physics_interpolation_fraction() if ViewSmoother.on else 1.0)) / _each, 1.0) if _x0.origin.distance_to(_x1.origin) < 1.0 else 1.0
	body.global_transform = _rocking(_x0.interpolate_with(_x1, part), [(_sway0[0] as Vector3).lerp(_sway1[0], part), lerpf(_sway0[1], _sway1[1], part)]); _level(part)

## in the cabin the hull is not a wall for her hands, her camera or her floor
func _exclude(q, on: bool) -> void:
	if q == null: return
	var has: bool = q.exclude.has(hull.get_rid())
	if on and not has: q.exclude.append(hull.get_rid())
	elif not on and has: q.exclude.erase(hull.get_rid())

## Where the view looks. While she swims to the door and climbs in it comes round behind the sub at its own calm pace, whatever way her body turns; once she sits,
## and again after she has left, it finds her own aim and stays with it.
func _turn_view(dt: float, boarding: bool) -> void:
	var sw = _girl.body.motor.swimmer
	var to := Vector2(sub.yaw, sub.aim_pitch) if boarding else Vector2(sw.target_yaw, sw.target_pitch)
	if boarding: _free = false
	elif absf(wrapf(to.x - _view.x, -PI, PI)) + absf(to.y - _view.y) < 0.03: _free = true
	if _free: _view = to; return
	var e := Vector2(wrapf(to.x - _view.x, -PI, PI), to.y - _view.y); var most := SWING * dt; var k := 1.0 - exp(-(3.0 if boarding else 6.0) * dt)
	_view += Vector2(clampf(e.x * k, -most, most), clampf(e.y * k, -most, most)); _view.x = wrapf(_view.x, -PI, PI)

## While she goes in or out through the floor the lens stands lower than the hull's middle, so one sees her dive under it, come up through the ring and sit down behind the glass: from its place over the stern (28 Dec 2026) she was out of the picture for 2 to 4 s and one looked at an empty ship.
const UNDER_Y := -0.45      # m over the ship's middle (rec.camera shoulder_y is 1.3)
const LOW_RATE := 2.2       # 1/s
var _low := 0.0; var low_lens := true      # (tests plant false)
func over() -> float: return 0.0 if fault_dash else smoothstep(BENDS.x, BENDS.y, -_view.y)
var fault_dash := false
func _follow(f: Dictionary, _t: float) -> Dictionary:
	if _cam_w <= 0.0 and _free: return f
	var w := smoothstep(0.0, 1.0, _cam_w); var o := f.duplicate(); o.hers = 1.0 - w; o.yaw = _view.x; o.pitch = _view.y; var c: Dictionary = rec.camera
	o.pos = (f.pos as Vector3).lerp(sub.pos + Vector3.UP * 0.1, w); o.vel = velocity; o.speed = velocity.length(); o.max_speed = sub.config.boost_max_speed; o.is_boosting = sub.is_boosting and w > 0.5
	var level := 1.0
	if girl_aboard() and act().phase == "seated": 
		var eye: Vector3 = cabin() * (act().aboard.eye_local() as Vector3 + Vector3(0, 0, EYE_BACK) + _lean + OVER * over()); o.fp_pos = eye; o.head_pos = eye      # first person: from the driver's own eyes; the cabin turns with the sub and stays level
		var e := smoothstep(0.0, 1.0, _eyes_w); o.pitch = _view.y - (GAZE * (1.0 - 0.6 * over()) + minf(_view.y, 0.0) * (1.0 - LOOKS)) * e; o.fov = lerpf(f.get("fov", 74.0), EYE_FOV, e); level = 1.0 - e
	o.radius = lerpf(f.radius, 1.6, w); o.roll = lerpf(f.roll, sub.roll * level, w); o.surface_ceiling_y = f.surface_ceiling_y; o.floor_margin = lerpf(f.floor_margin, 0.6, w)
	var p: Dictionary = (f.camera_profile as Dictionary).duplicate()
	for k in c: p[k] = lerpf(float(p.get(k, c[k])), float(c[k]), w)
	p.shoulder_y = lerpf(float(p.shoulder_y), UNDER_Y, w * _low)
	o.camera_profile = p
	return o

## One ball of the hull against the world: swept first when it went far in one step, then pushed out of what it touches.
func _resolve(p: Vector3, v: Vector3, r: float) -> Dictionary:
	var out := {"pos": p, "vel": v, "impact": 0.0, "contact": false, "slide_speed": 0.0, "material": "rock"}
	if r == float(sub.config.radius):
		var m := p - _last
		if m.length() > r * 0.35 and m.length() < 5.0:
			var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = r * 0.9; q.shape = s; q.transform.origin = _last; q.motion = m; q.collision_mask = 1; q.exclude = _wq.exclude
			var k := get_world_3d().direct_space_state.cast_motion(q)
			if k[0] < 1.0: p = _last + m * k[1]
	for i in 5:
		var h: Dictionary = _wq.nearest_surface(p, r)
		if h.is_empty(): break
		var n: Vector3 = h.normal; var pen := r - (p - (h.point as Vector3)).dot(n)
		if n.length_squared() < 0.25 or pen < 1e-4: break
		p += n * pen; var vn := v.dot(n); out.contact = true
		if vn < 0.0:
			if -vn >= out.impact: out.point = h.point; out.normal = n
			out.impact = maxf(out.impact, -vn); v -= n * vn
	if out.contact: out.slide_speed = v.length()
	out.pos = p; out.vel = v
	if r == float(sub.config.radius): _last = p
	return out

## one weight of the model: as Godot imported it (an exported game has only that), or straight from its file where nothing was imported
static func _scene(lod: int) -> Node3D:
	if ResourceLoader.exists(DIR % lod): return (load(DIR % lod) as PackedScene).instantiate()
	if not FileAccess.file_exists(DIR % lod): return null
	var d := GLTFDocument.new(); var st := GLTFState.new()
	return d.generate_scene(st) if d.append_from_file(DIR % lod, st) == OK else null

## Its scars: where it was knocked, bare metal stays (core/m09_vessel/ship_scars.gd). It is one ship, so they go with it from place to place; a saved game can keep `_lived` as it is.
const Scars = preload("res://core/m09_vessel/ship_scars.gd"); static var scars_on := OS.get_environment("AO_SHIP_SCARS") != "0"; static var _lived := {}
var scars = Scars.new(); var _box: ImageTexture3D = null; var _sides: ImageTexture3D = null; var _skin_at := {}; var _limed := 0; var _drawn := 0.0; var fault_scar := Vector3.ZERO
func _scar(dt: float, felt := true) -> void:
	var t: Dictionary = sub.touch if felt else {}; scars.step(dt); _drawn += dt
	if t.has("point") and scars.feels(t.impact, (t.vel as Vector3).length()):
		var f := frame().affine_inverse(); var n: Vector3 = f.basis * (t.normal as Vector3); var p := f * (t.point as Vector3); var glass := on_glass(p); var at := on_skin(p, n)
		var ball := cabin().basis.inverse(); if glass != Vector3.INF: glass = (ball * frame().basis * glass).normalized() * WINDOW
		if (at != Vector3.INF or glass != Vector3.INF) and scars.touch(at + fault_scar, t.impact, f.basis * (t.vel as Vector3), skin_side, room_at(at, skin_side) if at != Vector3.INF else Vector3(0.1, 1.0, 0.0), glass, ball * (t.vel as Vector3)): _lived[rec.id] = scars.told()
	if scars.changed and _drawn > 0.15 or scars.fresh.size() + _limed > 0 and _drawn > 0.4: _show_scars()

## the place on the drawn skin a rock touches: the balls it is felt with are rounder than the hull. INF = only glass there (on_glass). An engine is felt as it stands and marked as it would hang at rest.
var skin_side := Vector3.ZERO      # which way the skin looks at the place on_skin found last
func on_skin(p: Vector3, n: Vector3) -> Vector3:
	skin_side = Vector3.ZERO
	if _skin_at.is_empty(): return p
	for i in 2:
		var hub := Vector3(rec.lamps[i][0], rec.lamps[i][1], 0.0)
		if absf(p.x - hub.x) < 0.42 and (p - hub).length() < 1.5: p = hub + Basis(Vector3.RIGHT, -moves.engine[i]) * (p - hub); n = Basis(Vector3.RIGHT, -moves.engine[i]) * n
	var best := 0.32; var at := Vector3.INF; var c := Vector3i((p / 0.25).floor())
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
		for q: Array in _skin_at.get(c + Vector3i(x, y, z), []):
			var r := (q[0] as Vector3) - p; var gap := r.dot(n); var d := absf(gap) + 0.4 * (r - n * gap).length() + 0.12 * maxf(0.0, 0.3 + n.dot(q[1]))      # what stands out farthest towards the rock is what it touches
			if d < best: best = d; at = q[0]; skin_side = q[1]
	if at != Vector3.INF and on_lip(at): skin_side = (skin_side + 0.8 * Vector3(at.x - signf(at.x) * Scars.AXLE.x, at.y - Scars.AXLE.y, 0.0).normalized()).normalized()      # a lip is bent in and scraped over its edge: along its end and its outside alike
	return at

## where a touch met the clear ball, if it lies free there; near the arch that holds it the arch, which stands proud of it, takes the blow
func on_glass(p: Vector3) -> Vector3:
	if p.length() > WINDOW + 0.10: return Vector3.INF
	var q := p.normalized() * WINDOW; var c := Vector3i((q / 0.25).floor())
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2): for s: Array in _skin_at.get(c + Vector3i(x, y, z), []): if (s[0] as Vector3).distance_to(q) < 0.09: return Vector3.INF
	return q

## the front or the back of an engine
func on_lip(at: Vector3) -> bool: const A := Scars.AXLE; return Vector2(absf(at.x) - A.x, at.y - A.y).length() < 0.42 and (absf(at.z - A.z) < Scars.LIP or absf(at.z - A.w) < Scars.LIP)

## how far behind the skin the next wall lies (at most 0.1 m), and how far off the next ring of rubber stands (a lamp's, a wheel's: stiff, and it stays round): a dent goes through neither. Third: 1 = the lip at an engine's front or back, which gives as a whole, rubber and all
func room_at(at: Vector3, side: Vector3) -> Vector3:
	var room := Vector3(0.1, 1.0, 0.0)
	if on_lip(at): room.z = 1.0; return room
	if Vector2(absf(at.x) - Scars.AXLE.x, at.y - Scars.AXLE.y).length() < 0.42: room.y = minf(at.z - Scars.AXLE.z, Scars.AXLE.w - at.z)      # and one between them ends before the lips
	var c := Vector3i((at / 0.25).floor()); if side == Vector3.ZERO: return room
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
		for q: Array in _skin_at.get(c + Vector3i(x, y, z), []):
			var r := at - (q[0] as Vector3); var deep := r.dot(side)
			if q[2]: room.y = minf(room.y, r.length())
			elif deep > 0.004 and deep < room.x and (q[1] as Vector3).dot(side) < -0.2 and (r - side * deep).length() < 0.10: room.x = deep
	return room

func _touchable(mi: MeshInstance3D) -> void:
	for k in mi.mesh.get_surface_count():
		if String(mi.mesh.surface_get_material(k).resource_name) != "hull" or String(mi.name).begins_with("wheel") or String(mi.name).begins_with("prop"): continue      # (a screw turns behind its guard: what comes there meets the guard)
		var a := mi.mesh.surface_get_arrays(k); var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var u: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		for i in p.size(): var q := p[i] + mi.position; var c := Vector3i((q / 0.25).floor()); var here: Array = _skin_at.get_or_add(c, []); here.append([q, n[i], u[i].x > 0.6 and u[i].y > -0.5])

func _show_scars() -> void:
	_drawn = 0.0; var hulls := [mats.get("hull"), mats.get("hull1"), mats.get("hull2")]
	if hulls[0] == null: return
	if scars.changed:
		scars.changed = false
		if scars.sheets.is_empty(): pass      # only the glass was touched so far
		elif _box == null:
			_box = ImageTexture3D.new(); _box.create(Image.FORMAT_RGBA8, Scars.N.x, Scars.N.y, Scars.N.z, false, scars.sheets); _sides = ImageTexture3D.new(); _sides.create(Image.FORMAT_RGBA8, Scars.N.x, Scars.N.y, Scars.N.z, false, scars.sides)
			for m: ShaderMaterial in hulls: m.set_shader_parameter("scar_box", _box); m.set_shader_parameter("scar_side", _sides); m.set_shader_parameter("scar_grain", _grain()); m.set_shader_parameter("scar_k", 1.0)
		else: _box.update(scars.sheets); _sides.update(scars.sides)
		var dents := scars.dents(); for m: ShaderMaterial in hulls: m.set_shader_parameter("dent_at", dents[0]); m.set_shader_parameter("dent_way", dents[1]); m.set_shader_parameter("dent_out", dents[2]); m.set_shader_parameter("dents_n", dents[0].size())
		var torn := scars.gouges(); for m: ShaderMaterial in hulls: m.set_shader_parameter("gouge_at", torn[0]); m.set_shader_parameter("gouge_way", torn[1]); m.set_shader_parameter("gouge_out", torn[2]); m.set_shader_parameter("gouge_ends", torn[3]); m.set_shader_parameter("gouges_n", torn[0].size())
		var pane := scars.pane(); for m: ShaderMaterial in [mats.glass, mats.glass.next_pass]:
			if pane[0].size() > 0: m.set_shader_parameter("pane_grain", _grain()); m.set_shader_parameter("pane_at", pane[0]); m.set_shader_parameter("pane_way", pane[1])
			m.set_shader_parameter("pane_n", pane[0].size())
	var at := []; var way := []; var out := []; _limed = scars.fresh.size()
	for i in 4: var f = scars.fresh[i] if i < _limed else null; at.append(Vector4(f.at.x, f.at.y, f.at.z, f.r) if f != null else Vector4()); way.append(Vector4(f.along.x, f.along.y, f.along.z, f.k) if f != null else Vector4()); var s: Vector3 = f.side if f != null else Vector3.ZERO; out.append(Vector4(s.x, s.y, s.z, 0.0))
	for m: ShaderMaterial in hulls: m.set_shader_parameter("lime_at", at); m.set_shader_parameter("lime_way", way); m.set_shader_parameter("lime_out", out)
static var _grained: ImageTexture = null; const FLAKES := 0.16      # how much the straight edges of flakes show in it
static func _grain() -> ImageTexture:      # the lacquer's own grain, without a seam: large and small flaws and the straight cracks between flakes; beside how fast the paint holds, which way it holds faster, so that a torn edge can catch the light at any distance
	if _grained == null:
		var fn := FastNoiseLite.new(); fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fn.seed = 11; fn.frequency = 0.024; fn.fractal_octaves = 3; fn.fractal_gain = 0.38
		var ce := FastNoiseLite.new(); ce.noise_type = FastNoiseLite.TYPE_CELLULAR; ce.seed = 4; ce.frequency = 0.040; ce.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE; ce.fractal_type = FastNoiseLite.FRACTAL_NONE; ce.cellular_jitter = 1.0
		const S := 256; var a := fn.get_seamless_image(S, S).get_data(); var b := ce.get_seamless_image(S, S).get_data(); var h := PackedFloat32Array(); h.resize(S * S)
		for i in S * S: h[i] = a[i] / 255.0 + (b[i] / 255.0 - 0.5) * FLAKES
		var o := PackedByteArray(); o.resize(S * S * 3)
		for y in S:
			for x in S:
				var i := y * S + x; var dx := h[y * S + (x + 1) % S] - h[y * S + (x + S - 1) % S]; var dy := h[((y + 1) % S) * S + x] - h[((y + S - 1) % S) * S + x]
				o[i * 3] = clampi(int(h[i] * 255.0 + 0.5), 0, 255); o[i * 3 + 1] = clampi(int(127.5 + dx * 1400.0), 0, 255); o[i * 3 + 2] = clampi(int(127.5 + dy * 1400.0), 0, 255)
		var im := Image.create_from_data(S, S, false, Image.FORMAT_RGB8, o); im.generate_mipmaps(); _grained = ImageTexture.create_from_image(im)
	return _grained

## her coat: lacquer that mirrors the sky's round window, and on the two nearer weights the skin painted from the exact forms (tools/small_sub/paint.py)
const SHINE := {"window_k": 1.0, "sun_k": 4.0, "turn_k": 1.0, "lac_k": 1.6}
## her orange from dusk on: in the sea's blue light alone it was grey brown (look/painted_shell.gdshader hue_k)
const HUE := 0.95; const COATS := ["hull", "hull1", "hull2", "shell", "way"]
static func own_hue(dark: float) -> float: return HUE * dark
static func _skin(m: ShaderMaterial, lod: int) -> void:
	for k: String in SHINE: m.set_shader_parameter(k, SHINE[k])
	var p := (DIR % lod).get_basename()
	for q in [["tex_skin", "_n.png"], ["tex_mark", "_m.png"]]:
		if not ResourceLoader.exists(p + q[1]): return
		m.set_shader_parameter(q[0], Kept.shell(p + q[1], q[0] == "tex_mark"))
	m.set_shader_parameter("baked", 1.0); m.set_shader_parameter("halves", 1.0)

## the built model: three weights of it, each drawn in its own distance; glass and the water in the door need no far version of their own
func _draw_model() -> bool:
	var first := _scene(0)
	if first == null: return false
	var shell := func(two: float) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://look/painted_shell.gdshader"); m.set_shader_parameter("two_tone", two); return m
	var film := func(edge: float, sky: float, power: float) -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://look/girl_light_glass.gdshader"); m.set_shader_parameter("edge", edge); m.set_shader_parameter("sky_k", sky); m.set_shader_parameter("power", power); m.render_priority = 2; return m      # after the underwater view (0), which repaints the whole screen
	mats = {"hull": shell.call(0.0), "shell": shell.call(0.0), "bubble": film.call(0.9, 0.5, 2.6), "pool": film.call(0.8, 0.3, 4.0)}
	var ha := ShaderMaterial.new(); ha.shader = load("res://look/sub_halo.gdshader"); ha.render_priority = 5; mats.halo = ha      # after the big dome, which paints over what light was drawn before it
	for k in ["line", "on_call", "on_lamps", "on_end", "on_sonar", "on_watch", "on_slot", "pulse"]: var lm := ShaderMaterial.new(); lm.shader = load("res://look/sub_line.gdshader"); lm.set_shader_parameter("whole", 1.0 if k != "line" else 0.0); lm.set_shader_parameter("quiet", 1.0 if k in ["on_watch", "on_slot"] else 0.0); lm.set_shader_parameter("sign", 1.0 if k in SIGNS else 0.0); lm.set_shader_parameter("own", {"on_end": Color(1.0, 0.84, 0.56), "on_lamps": Color(1.0, 0.74, 0.30), "on_call": Color(1.0, 0.74, 0.30), "on_sonar": Color(1.0, 0.74, 0.30)}.get(k, Color.BLACK)); mats[k] = lm
	var gm := ShaderMaterial.new(); gm.shader = load("res://look/ship_lamp.gdshader"); mats.lamp = gm; mats.way = shell.call(0.0)
	var ball := ShaderMaterial.new(); ball.shader = load("res://look/ship_ball.gdshader"); ball.render_priority = 2; ball.set_shader_parameter("inner", 1.0 - WALL * SHOWN / WINDOW); ball.set_shader_parameter("ball_r", WINDOW); mats.glass = ball      # what a ball of air behind thick glass does under water: its outer part mirrors sea and sand
	var within := ShaderMaterial.new(); within.shader = load("res://look/ship_ball_within.gdshader"); within.render_priority = 2; ball.next_pass = within
	_skin(mats.hull, 0); mats.hull1 = shell.call(0.0); _skin(mats.hull1, 1); mats.hull2 = shell.call(0.0); _skin(mats.hull2, 2)
	(mats.shell as ShaderMaterial).set_shader_parameter("dry_r", 1.13); (mats.shell as ShaderMaterial).set_shader_parameter("finish", 1.0); (mats.shell as ShaderMaterial).set_shader_parameter("face_of", Projection(SubCockpit.lies(rec.screens, 0).affine_inverse())); (mats.shell as ShaderMaterial).set_shader_parameter("worn", rec.worn.map(func(q) -> Vector4: return Vector4(q[0], q[1], q[2], q[3])))      # what of the pale arms the driver sees is dark and matt: the sea stays the brightest thing before her
	var thrown := _lamp_picture()
	for q in rec.lamps:
		# (spot_angle_attenuation: near 0 = even up to the edge, the picture does the rest; high = all of it in the middle. Measured, 28 Dec: 40 left a tenth of the light)
		# the lens spreads its light evenly from near to far, as a car's headlamp does (spot_attenuation 0), and it ends softly at its reach; a bare lamp leaves the sand below plain white and the way ahead black
		var l := SpotLight3D.new(); l.position = Vector3(q[0], q[1], q[2]); l.rotation.x = -0.14; l.spot_range = Lamps.REACH; l.spot_attenuation = 0.0; l.spot_angle_attenuation = 0.01; l.light_projector = thrown; l.shadow_enabled = true; l.shadow_caster_mask = 0; l.shadow_opacity = 0.0; l.visible = false; l.distance_fade_enabled = true; l.distance_fade_begin = 45.0; l.distance_fade_length = 15.0; body.add_child(l); _lamps.append(l)
	var glow := func(at: Vector3, c: Color, far: float) -> RoundLamp: var l := RoundLamp.new(); l.position = at; l.light_color = c; l.omni_range = far; l.omni_attenuation = 1.2; l.visible = false; l.fade(40.0, 15.0); return l
	_cabin = glow.call(Vector3(0, 0.93, 0.50), Color(1.0, 0.60, 0.20), 2.6); body.add_child(_cabin)
	_beam.shader = load("res://look/ship_beam.gdshader"); _beam.render_priority = 3; var cone := _cone()
	for l in _lamps: var c := MeshInstance3D.new(); c.mesh = cone; c.material_override = _beam; c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.visibility_range_end = 40.0; c.custom_aabb = AABB(Vector3(-11, -11, -13.5), Vector3(22, 22, 14)); body.add_child(c); _cones.append(c)      # (beside the lamp, not in it: it glows in the water by day too, when the lamp itself is off)
	_make_specks()
	var box := {}      # the three weights of a part share the near one's box: their turns go by the distance to its middle, and with boxes of their own there were distances where none was drawn
	var mid: Node3D = null
	for lod in 3:
		var n: Node3D = first if lod == 0 else _scene(lod)
		if lod == 1: mid = n
		if n == null: return true
		body.add_child(n); var room := Node3D.new(); room.name = "Room"; body.add_child(room); _rooms.append(room)
		if lod == 0: _dash = glow.call(DASH_AT, Color(0.90, 1.0, 0.94), 1.2); room.add_child(_dash)      # it turns with the ball, as the dash does
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for k in mi.mesh.get_surface_count():
				var nm := String(mi.mesh.surface_get_material(k).resource_name); mi.set_surface_override_material(k, mats[nm + str(lod)] if nm == "hull" and lod > 0 else mats[nm])
			if lod == 0: box[String(mi.name)] = mi.mesh.get_aabb()
			if lod == 2: _touchable(mi)
			if lod == 2 and not String(mi.name) in ROOM and not String(mi.name).begins_with("charge"): _small.append(mi)
			mi.custom_aabb = box[String(mi.name)]; mi.set_instance_shader_parameter("part_at", mi.position + (Vector3(0, 100, 0) if String(mi.name).begins_with("prop") else Vector3.ZERO))      # (a screw turns through the places of the marks and wears none)
			if String(mi.name) in ROOM: mi.reparent(room, false)
			mi.visibility_range_begin = 0.0 if lod == 0 else FAR[lod - 1]; mi.visibility_range_end = FAR[lod] if lod < 2 else 0.0
			if String(mi.name) in ["pod_l", "pod_r", "prop_l", "prop_r", "lamp_l", "lamp_r", "tail", "boot", "ram_l", "ram_r", "rod_l", "rod_r", "plug"]: _parts[String(mi.name)] = _parts.get(String(mi.name), []) + [mi]
			if String(mi.name).begins_with("charge"): _bars.append(mi)
			if String(mi.name).begins_with("flap"): _flaps.append(mi)
			if String(mi.name).begins_with("charm") or String(mi.name).begins_with("keepsake"): _charm.append(mi)
			if String(mi.name).begins_with("keepsake"): _keep.append(mi)
			if String(mi.name).begins_with("stick"): _stick.append(mi)
			if String(mi.name).begins_with("rest_"): _pads.append(mi); _pad[String(mi.name)] = [mi.position.y, 0.0, TIP_REST, mi.position.y]
			if String(mi.name) in ["wheel_l", "wheel_r", "wheel_t"]: _turns[String(mi.name)] = _turns.get(String(mi.name), []) + [mi]
			if lod == 0 and String(mi.name).begins_with("key_"): _part[String(mi.name)] = mi; _part[String(mi.name) + "_at"] = mi.position
			if lod == 0 and String(mi.name) == "on_end": _part.on_end = mi      # the light in the lever's end goes with it
	var light: Array = mid.find_children("*", "MeshInstance3D", true, false) + _rooms[1].find_children("*", "MeshInstance3D", true, false)
	WetBody.of(body, [mats.hull, mats.hull1, mats.hull2, mats.shell], 0.11, light).drops(); WetBody.ball(_rooms[0], [mats.glass, mats.glass.next_pass], 0.10, WINDOW)      # rain and sea water on hull and glass when she lies at the surface; costs nothing under water
	for lod in [1, 2]: _join(lod)
	if _lived.has(rec.id): scars.retold(_lived[rec.id])      # the same ship in the next place
	if scars.changed: _show_scars()
	return true

## From 11 m on nobody sees its small parts move (a ram, a stick, a wheel, the lid in the ball), yet each was a piece of its own to draw, and again for its shadow (To5G's Mac run, 28 Dec 2026). So in the two lighter weights they are one
## with what they sit on, at rest; engines, propellers, tail and, up to 30 m, the lamps still move. The pieces they came from stay as nodes, hidden: whoever turns them need not know. AO_SHIP_JOIN=0 = as before (tests/test_sub_model.gd SM17)
const JOINED := {"body": ["lid", "boot", "ram_l", "ram_r", "rod_l", "rod_r", "wheel_l", "wheel_r", "wheel_t"], "room": ["plug", "flap", "line", "key_call", "key_lamps", "key_sonar", "key_watch", "rest_l", "rest_r", "stick_l", "stick_r"], "charge_l": ["charge_r"]}
const SIGNS := ["on_call", "on_lamps", "on_sonar", "on_watch"]      # the picture beside each of her four controls (tools/small_sub/signs.py)
const TOO_SMALL := ["on_call", "on_lamps", "on_end", "on_sonar", "on_watch", "on_slot"]      # signs of a finger's breadth: under a dot of the picture from 11 m on
var _whole := []      # the joined pieces, for the test
func _join(lod: int) -> void:
	if OS.get_environment("AO_SHIP_JOIN") == "0": return
	var all := {}
	for home: Node in [body.get_child(_rooms[lod].get_index() - 1), _rooms[lod]]:
		for mi in home.find_children("*", "MeshInstance3D", true, false): all[String(mi.name)] = mi
	for main: String in JOINED:
		if not all.has(main): continue
		var base: MeshInstance3D = all[main]; var by := {}; var box := base.get_aabb() if base.custom_aabb.size == Vector3.ZERO else base.custom_aabb; var names: Array = [main] + JOINED[main] + (["lamp_l", "lamp_r"] if main == "body" and lod == 2 else [])
		for nm: String in names:
			var mi: MeshInstance3D = all.get(nm); if mi == null: continue
			var to := base.transform.affine_inverse() * mi.transform; box = box.merge(to * mi.custom_aabb)
			for k in mi.mesh.get_surface_count():
				var m := mi.get_surface_override_material(k)
				if not by.has(m): by[m] = SurfaceTool.new(); by[m].begin(Mesh.PRIMITIVE_TRIANGLES)
				by[m].append_from(mi.mesh, k, to)
			mi.visible = false; mi.set_meta("joined", true)
		var mesh := ArrayMesh.new(); for m in by: by[m].commit(mesh)
		var one := MeshInstance3D.new(); one.name = main + "_whole"; one.mesh = mesh; one.transform = base.transform; one.custom_aabb = box; one.visibility_range_begin = base.visibility_range_begin; one.visibility_range_end = base.visibility_range_end
		var i := 0; for m in by: one.set_surface_override_material(i, m); i += 1
		base.get_parent().add_child(one); one.set_instance_shader_parameter("part_at", base.position); _whole.append(one)
	for nm in TOO_SMALL: if all.has(nm): all[nm].visible = false

## Grey stand-in, the sizes of small_sub.json: hull, window, ducts, skids, seats, the ring.
func _draw_grey() -> void:
	var g := func(m: Mesh, at: Vector3, col: Color, sc := Vector3.ONE, rot := Vector3.ZERO, alpha := 1.0) -> void:
		var i := MeshInstance3D.new(); i.mesh = m; i.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(sc), at)
		var mt := ShaderMaterial.new(); mt.shader = load("res://look/painted_shell.gdshader") if alpha >= 1.0 else load("res://look/girl_light_glass.gdshader")
		if alpha < 1.0: mt.render_priority = 2
		if alpha >= 1.0: mt.set_shader_parameter("plain", col)
		i.material_override = mt; body.add_child(i)
	var tor := func(r: float, w: float) -> TorusMesh: var t := TorusMesh.new(); t.inner_radius = r - w; t.outer_radius = r + w; return t
	var pearl := Color("e6ebf0"); var slate := Color("57636f"); var steel := Color("8599a8"); var ochre := Color("eba338")      # the mission's colours (project files plans/companions/MISSION_LOOK.md): shell, frame, fittings, where a hand goes
	g.call(_shell(), Vector3.ZERO, pearl)
	var dome := SphereMesh.new(); dome.radius = 0.95; dome.height = 0.95; dome.is_hemisphere = true
	g.call(dome, Vector3(0, 0, -0.08), Color(0.7, 0.9, 0.95), Vector3.ONE, Vector3(-PI * 0.5, 0, 0), 0.16)
	g.call(tor.call(1.02, 0.08), Vector3(0, 0, -0.08), slate, Vector3.ONE, Vector3(PI * 0.5, 0, 0)); g.call(tor.call(0.44, 0.05), Vector3(rec.door[0], rec.door[1], rec.door[2]), ochre)
	var bx := SphereMesh.new(); bx.radius = 0.5; bx.height = 1.0
	var sk := CapsuleMesh.new(); sk.radius = 0.08; sk.height = 2.2
	for s: float in [-1.0, 1.0]:
		g.call(tor.call(0.34, 0.07), Vector3(1.16 * s, 0.16, 1.28), steel, Vector3(1, 2.4, 1), Vector3(PI * 0.5, 0, 0)); g.call(sk, Vector3(0.74 * s, -1.30, 0.2), steel, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	for q in rec.seats:
		var a := Vector3(q.at[0], q.at[1], q.at[2]); g.call(bx, a + Vector3(0, -0.08, 0), steel, Vector3(0.46, 0.16, 0.5)); g.call(bx, a + Vector3(0, 0.28, 0.30), steel, Vector3(0.46, 0.56, 0.16))
		for h in q.hands: g.call(bx, Vector3(h[0], h[1] - 0.02, h[2] - 0.02), ochre, Vector3(0.05, 0.09, 0.05))
	g.call(bx, Vector3(0, -0.52, -0.50), slate, Vector3(1.3, 0.2, 0.3)); g.call(bx, Vector3(0, -0.72, -0.05), steel, Vector3(1.2, 0.05, 0.9))

## a round hull open in front and behind (round window) with the ring's hole left out of the belly
func _shell() -> Mesh:
	var pr := [[-0.10, 1.07], [0.45, 1.05], [1.0, 0.88], [1.25, 0.74]]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 48; var m := 28
	var at := func(i: int, j: int) -> Vector3:
		var z := lerpf(-0.10, 1.25, float(i) / m); var r := 0.0
		for k in 3: if z >= pr[k][0] - 1e-6: r = lerpf(pr[k][1], pr[k + 1][1], smoothstep(0.0, 1.0, clampf((z - pr[k][0]) / (pr[k + 1][0] - pr[k][0]), 0, 1)))
		var a := TAU * j / n; return Vector3(cos(a) * r, sin(a) * r * 0.98, z)
	for i in m:
		for j in n:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]; var c: Vector3 = (q[0] + q[2]) * 0.5
			if c.y < 0.0 and Vector2(c.x - float(rec.door[0]), c.z - float(rec.door[2])).length() < 0.42: continue
			for k in [0, 2, 1, 0, 3, 2]: st.set_smooth_group(0); st.add_vertex(q[k])
	st.generate_normals(); return st.commit()
