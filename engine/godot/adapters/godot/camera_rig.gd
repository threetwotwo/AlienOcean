## M03 Camera, Godot adapter 0.2.0: a Camera3D driven by the Thalassa-ported no-cut camera (core/m03_camera/
## nocut_camera.gd). Owns the look angles (Thalassa input.js look rates integrate here, then reach the swimmer through
## the packet's cam_yaw / cam_pitch, which is where Thalassa's swimmer.applyLook puts them).
## The spring arm asks the world through Jolt: floor_height = a ray down, nearest_surface = a sphere overlap.
## Shots: "explore" / "swim" = third person over the shoulder, "first_person" / "observe" = first person
## (M06 core/m06_observe sets lens_fov / lens_blend for the camera in her hands).
extends Camera3D

const Cam := preload("res://core/m03_camera/nocut_camera.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")

var core = Cam.new()
var exclude: Array[RID] = []    # bodies the spring arm ignores (the player); handed to the world query
var wq = null
var lens_fov := 0.0             # the camera in her hands (M06): its view angle, blended in by lens_blend (Thalassa handheldCameraFov / Blend)
var lens_blend := 0.0
var carried_by := 0.0           # m: half the size of the animal that carries her (0 = none): the lens stands back far enough to see it with her on it
var _carried := 0.0
## (girl; Gary 25 Dec: "especially looking at the back of the head, in which we will do most of the time") the lens hangs from
## her eye, 1.4 m back along her line: lying flat to swim, that is behind her soles, and the picture was boots, seat and pack.
## Swimming, it stands over her back instead and looks down along her at the back of her head. lie: 0 upright .. 1 stretched
## out along the look (actor_rig.gd lie_share, 0 for the grey swimmer); OVER_BACK: the camera profile at 1.
var lie := 0.0
var _lie = Cam.Spring1.new()
const LIE_HL := 0.48            # s: so that a turn of her body never swings the lens (0.30 nodded the view 58 deg/s as a climb began; 35 at most)
## (27 Dec: 0.4 m higher and 0.26 m further back, counted on her own swim: before, her hands left the picture's lower edge in a fifth of all moments, so the stroke that drives her was
## not seen; roof_near: where a roof or a wall brings the lens down it also comes nearer; over_pack: the lens stays at least 36 deg over the line of her body, seen from her hips: in a
## steep climb her body follows the look late, and the lens sank to 16 deg, behind her boots)
const OVER_BACK := {"dist": 1.60, "dist_speed_add": 0.10, "dist_boost_add": 0.06, "shoulder_x": 0.14, "shoulder_y": 1.35, "look_ahead": 1.6, "steep_shoulder": 1.0, "roof_duck": 1.0, "roof_near": 0.55, "over_pack": 0.72, "close": 0.60}
## The girl on her feet (26 Dec): stand 0..1 raises the camera over her shoulder, so that the view goes over her pack to what lies ahead; the
## old height, her own eyes', stood close behind her hips and hid the place (actor_rig.gd stand_share, 0 for the grey swimmer).
var stand := 0.0
var lie_line := []          # [hips, line through her chest] while she swims (actor_rig.gd lie_line)
var _stand = Cam.Spring1.new()
const OVER_PACK := {"dist": 1.75, "shoulder_x": 0.36, "shoulder_y": 0.55, "look_ahead": 3.6, "steep_shoulder": 1.0, "roof_duck": 1.0, "close": 0.60}
## (27 Dec; Gary: "like a drone flying ... zero gravity") the lens was fixed to her to the millimetre, so no push of hers ever showed: the
## world slid past a girl nailed to the picture. Swimming, it goes with her PACE and she moves in the picture: ahead of it on each push,
## back toward it on the ride, out to the side in a turn. FOLLOW: rad/s it closes up at; never more than FOLLOW_MAX from where it was (no
## lag at a steady speed). Only over the finished girl's back (lie), and not where a wall stands close to her.
const FOLLOW := 1.9
const FOLLOW_MAX := 0.30        # m
const FOLLOW_ROOM := 0.55       # m
var foresee := OS.get_environment("AO_CAM_FORESEE") != "0"      # (27 Dec) it feels narrow places and comes close there, softly (nocut_camera.gd TIGHT PLACES); false = the way before
var follow_on := OS.get_environment("AO_GIRL_WEIGHT") != "0"
var _fo_p := Vector3.INF
var _fo_v := Vector3.ZERO
var _fo_room := 1.0
## A MOMENT WORTH SEEING (28 Dec, Atlas scans a new species): from 3 m behind her a small fish is 40 dots of the picture, and hidden by her own head. While lean_at names a point the lens
## comes to her shoulder and narrows, and the look turns gently to it. It only offers: the player's stick takes the look back at once (HANDS_OFF s), her raised camera is never touched. INF = no such moment.
var lean_at := Vector3.INF
const LEAN := {"dist": 1.12, "dist_speed_add": 0.10, "dist_boost_add": 0.06, "shoulder_x": 1.02, "shoulder_y": 0.50, "ots_fov": 35.0, "ots_fov_speed_add": 0.0, "over_pack": 0.0, "steep_shoulder": 1.0}
const LEAN_NEAR := 2.4          # m: what is worth seeing farther from the lens than this is drawn nearer by a longer lens, so it stays as large (29 Dec: a fish 4 m off was half as large as the snapper)
const LEAN_LONG := 0.55         # the longest lens: so much of the usual width
const LEAN_HL := 0.70           # s
const HANDS_OFF := 1.6          # s without the stick before the look turns by itself again
const LEAN_TURN := 0.60         # rad/s at most
var _lean = Cam.Spring1.new()
var _lean_p := Vector3.INF
var _hands := 0.0
var _lean_v := Vector2.ZERO
## WHAT HER HAND TOUCHES (29 Dec): over her back the picture ends at her shoulders, and a hand that combs the grass or runs along a rock was at its lower edge or under it. While touch_at names the place her
## hand is on (actor_rig.gd touching), the picture is drawn a little lower, just so far that the hand stands in it, and stays so for a while (in a meadow she touches again and again: it must not nod with each).
## Never lower than the lower edge of her jacket at the picture's lower edge (hem): over her back the picture is her head, her pack and her hands.
## Only the picture: her way, the stick and where the lens stands know nothing of it. INF = nothing.
var touch_at := Vector3.INF
const TOUCH_LOW := 0.56         # of the way from the middle of the picture to its edge: there her hand may stand
const TOUCH_TILT := 0.14        # rad at most
const TOUCH_HL := 0.62          # s
const TOUCH_BACK := 0.34        # s: so fast it gives way when she swims up out of it
const TOUCH_STAYS := 2.6        # s
const TOUCH_BELT := 1.02        # of the way from the middle of the picture to its edge: no higher than there the lower edge of her jacket
## UNDER A LOW ROOF (1 Jan 2027, her hands along ceilings): over her back is no room for the lens there. It came down on top of her, half a metre off, and the hand she runs along the rock filled the picture's corner.
## While a hand of hers is up there (overhead, actor_rig.gd) the lens glides to her other side, beside her shoulder: her head, her raised arm and the rock she feels are in the picture, and the way ahead.
var overhead := Vector4.ZERO    # where that hand is, and w: -1 her left, 1 her right, 0 none is up there
const UNDER_ROOF := {"dist": 0.78, "dist_speed_add": 0.05, "dist_boost_add": 0.03, "shoulder_y": 0.22, "over_pack": 0.0, "roof_near": 0.0, "look_ahead": 3.2, "close": 1.0}
const UNDER_ROOF_X := 0.66      # m to that side
const UNDER_ROOF_HL := 0.50     # s
const UNDER_ROOF_STAYS := 0.9   # s: between one hold and the next it does not swing back
var _aside = Cam.Spring1.new(); var _aside_to := 0.0; var _aside_t := 0.0
## ... and the picture turns, a little sideways and up, so that two things hold: her hand stands in it, and her jacket's lower edge (hem) does not: under a roof the lens lies so low beside her that
## it came into the picture's lower corner. Each tick the turn goes one small step to what is better.
const SWING := 0.52             # rad sideways at most
const SWING_UP := 0.42          # rad upward at most
const SWING_HL := Vector2(0.16, 0.30)       # s, sideways and up (quicker up it nodded with every knob of the rock)
const SWING_HAND := Vector2(0.74, 0.90)     # of the way from the middle of the picture to its edge, sideways and up: there her hand may stand
const SWING_HEM := Vector2(2.40, 1.12)      # ... and no nearer than there her jacket's lower edge: while the lens still glides past her, and beside her
const SWING_STEP := 0.03        # rad
var swing = Cam.Spring1.new(); var swing_up = Cam.Spring1.new(); var _swing := Vector2.ZERO
func _swing_cost(w: Vector2, hand: Vector3, edge: Array, half: Vector2, hold: float) -> float:
	var r := Basis.from_euler(Vector3(w.y, 0, 0)).inverse() * Basis.from_euler(Vector3(0, w.x, 0)).inverse(); var c := 0.12 * absf(w.x) + 0.9 * w.y; var q := r * hand      # (up only where it must: else it nodded)
	if hold > 0.0: var z := maxf(-q.z, 0.05); c += hold * (maxf(0.0, absf(q.x) / z / half.x - SWING_HAND.x) + maxf(0.0, absf(q.y) / z / half.y - SWING_HAND.y))
	var deep := 0.0; var hem_at := lerpf(SWING_HEM.x, SWING_HEM.y, hold)
	for e: Vector3 in edge:
		var b := r * e; if b.z > -0.05: continue
		deep = maxf(deep, minf(hem_at - absf(b.x / b.z) / half.x, hem_at - b.y / b.z / half.y))
	return c + 4.0 * deep
func _roof_swing(dt: float) -> void:
	var on := clampf(maxf(absf(_aside.x) * 4.0, core._duck.x * 3.0 if lie > 0.5 else 0.0), 0.0, 1.0)      # (as soon as a roof brings the lens down)
	if on > 0.02 and not hem.is_empty():
		var inv := global_transform.affine_inverse(); var hv := tan(deg_to_rad(fov) * 0.5); var half := Vector2(hv * 16.0 / 9.0, hv); var hand := inv * Vector3(overhead.x, overhead.y, overhead.z); var edge: Array = hem.map(func(q: Vector3) -> Vector3: return inv * q)
		var hold := smoothstep(0.55, 1.0, absf(_aside.x)) if overhead.w != 0.0 else 0.0      # (first past her, then to her hand)
		var side := signf(_aside.x)      # (only ever toward her: away from her to hide the edge, and back to her hand, she slipped through the picture twice)
		for i in 2:
			var best := _swing; var least := _swing_cost(_swing, hand, edge, half, hold)
			for d: Vector2 in [Vector2(SWING_STEP, 0), Vector2(-SWING_STEP, 0), Vector2(0, SWING_STEP), Vector2(0, -SWING_STEP)]:
				var w := Vector2(clampf(_swing.x + d.x, minf(0.0, side * SWING), maxf(0.0, side * SWING)), clampf(_swing.y + d.y, 0.0, SWING_UP)); var c := _swing_cost(w, hand, edge, half, hold); if c < least - 1e-4: least = c; best = w
			_swing = best
	else: _swing = _swing.move_toward(Vector2.ZERO, 0.8 * dt)
	swing.step(_swing.x * on, SWING_HL.x, dt); swing_up.step(_swing.y * on, SWING_HL.y, dt)
	if absf(swing.x) > 1e-5: rotate_object_local(Vector3.UP, swing.x)
	if absf(swing_up.x) > 1e-5: rotate_object_local(Vector3.RIGHT, swing_up.x)
var hem := []                   # three points along it at her back, and one at each side (actor_rig.gd jacket_hem); none: no tilt
var tilt = Cam.Spring1.new()
var _tilt_to := 0.0; var _tilt_t := 0.0
func _touch_tilt(dt: float, share: float) -> void:
	var half := tan(deg_to_rad(fov) * 0.5); var most := TOUCH_TILT if not hem.is_empty() else 0.0
	for q: Vector3 in hem.slice(0, 3):
		var b := global_transform.affine_inverse() * q
		if b.z < -0.05: most = minf(most, clampf(atan2(-b.y, -b.z) - atan(half * TOUCH_BELT), 0.0, TOUCH_TILT))
	if touch_at.is_finite() and share > 0.5:
		var p := global_transform.affine_inverse() * touch_at; _tilt_t = TOUCH_STAYS
		if p.z < -0.05: _tilt_to = clampf(atan2(-p.y, -p.z) - atan(half * TOUCH_LOW), 0.0, TOUCH_TILT)
	else: _tilt_t = maxf(0.0, _tilt_t - dt)
	var want: float = _tilt_to if _tilt_t > 0.0 and share > 0.5 else 0.0
	tilt.step(minf(want, most), TOUCH_HL if tilt.x < most else TOUCH_BACK, dt)
	if absf(tilt.x) > 1e-5: rotate_object_local(Vector3.RIGHT, -tilt.x)
var body = null                 # adapters/godot/player_body.gd (actor frame source)
var shot := "explore"
var frame_filter := Callable()  # (her frame, t) -> frame: who else is followed (a sub she sits in); eased by the owner, so nothing cuts; "hers" in it: the share of the view that is still hers
var yaw := 0.0
var pitch := -0.14
var pitch_limit := 1.42         # Thalassa swimmer pitchLimit
var probe_enabled := true       # tests switch it off to prove the checks catch a camera inside walls
var last := {}
const HEAD_NEAR := 0.38     # m: nearer than this the lens is in her hair (it stands out to 0.31 m), and nothing of her is drawn (at 0.25 the view came out of her eyes through the inside of her hair, tests/test_head_pass.gd)
const HEAD_FAR := 0.45      # m from her head: beyond this her body is always drawn whole
var last_frame := {}
var t := 0.0
var hard_snaps := 0             # kept for the stress report (the Thalassa arm has no hard snap)
var water_gap := 0.2
var water_spring = Cam.Spring1.new()
const WATER_FF_MAX := 8.0       # m/s: (swim r6) the most of the push's goal speed fed to its spring (a faster change is a step)
var _water_goal := 0.0          # (swim r6) last tick's push goal, whether the push held, and on which side
var _water_held := false
var _water_side := 0.0

func request(name: String) -> void:
	shot = name

func _query():
	if wq == null:
		wq = WorldQuery.new(get_world_3d(), 1)
	wq.exclude = exclude
	return wq

func _floor_height(x: float, z: float) -> float:
	var q = _query()
	q.top = last_frame.pos.y if not last_frame.is_empty() else 0.0
	q.depth = 60.0
	return q.floor_height(x, z)

func _nearest_surface(p: Vector3, r: float) -> Dictionary:
	return _query().nearest_surface(p, r)

var _look_done := false

## Integrate this tick's look before the motor reads cam_yaw / cam_pitch (game root's input phase). FIX against the
## 0.2.0 order, where tick() integrated after the motor and the packet carried last tick's yaw; Thalassa applied the
## look in the same tick (swimmer.applyLook). tick() then skips its own integration this tick; callers that never call
## this (motion_film, test_camera, the golden test) keep the old behaviour.
func integrate_look(dt: float, look: Vector2) -> void:
	_integrate(dt, look)
	_look_done = true

func _lean_look(dt: float, look: Vector2) -> Vector2:
	_hands = HANDS_OFF if look.length() > 0.05 else maxf(0.0, _hands - dt)
	var want := Vector2.ZERO
	if lean_at.is_finite() and shot != "observe" and shot != "first_person" and not last_frame.is_empty():
		_lean_p = _lean_p.lerp(lean_at, 1.0 - exp(-2.5 * dt)) if _lean_p.is_finite() else lean_at
		if _hands <= 0.0:
			var d: Vector3 = _lean_p - last_frame.pos
			want = Vector2(-wrapf(atan2(-d.x, -d.z) - yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - pitch).limit_length(0.4) * 1.5
	_lean_v = _lean_v.move_toward(want.limit_length(LEAN_TURN), 1.2 * dt) if _hands <= 0.0 else Vector2.ZERO
	return look + _lean_v

func _integrate(dt: float, look: Vector2) -> void:
	look = _lean_look(dt, look)
	yaw = wrapf(yaw - look.x * dt, -PI, PI)
	pitch = clampf(pitch + look.y * dt, -pitch_limit, pitch_limit)

## Once per physics tick after the player moved. look: rad/s (x = turn right, y = up). Returns the frame plus
## body_alpha (0 when the lens is inside the head) and blend (1 = settled in the requested shot).
func tick(dt: float, _eye: Vector3, look: Vector2, _water_y: float) -> Dictionary:
	t += dt
	if not _look_done: _integrate(dt, look)
	_look_done = false
	var tp := not (shot == "first_person" or shot == "observe")
	last_frame = body.motor.swimmer.get_actor_frame(t)
	if frame_filter.is_valid(): last_frame = frame_filter.call(last_frame, t)
	_carried = lerpf(_carried, carried_by, 1.0 - exp(-0.9 * dt))
	if _carried > 0.02:
		var cp: Dictionary = Cam.DEFAULT_PROFILE.duplicate(); cp.merge(last_frame.get("camera_profile", {}), true)
		cp.dist = float(cp.dist) + 1.1 * _carried; cp.shoulder_y = float(cp.shoulder_y) + 0.35 * _carried; last_frame["camera_profile"] = cp
	var over: float = clampf(_lie.step(lie, LIE_HL, dt), 0.0, 1.0)
	var up: float = clampf(_stand.step(stand, LIE_HL, dt), 0.0, 1.0 - over)
	# where the lens stands over HER belongs to her alone: while the view is lent to a sub (frame "hers" < 1) it fades out, or the lens
	# went from 4.9 m to 1.8 m behind the sub, into its glass, because the girl climbing into it was upright
	var hers: float = last_frame.get("hers", 1.0); over *= hers; up *= hers
	if over > 1e-3 or up > 1e-3:
		var op: Dictionary = Cam.DEFAULT_PROFILE.duplicate(); op.merge(last_frame.get("camera_profile", {}), true)
		var was := op.duplicate()
		for k in OVER_BACK: op[k] = lerpf(float(op[k]), float(OVER_BACK[k]), over)
		for k in OVER_PACK: op[k] = float(op[k]) + (float(OVER_PACK[k]) - float(was[k])) * up
		last_frame["camera_profile"] = op
	if overhead.w != 0.0: _aside_to = -overhead.w; _aside_t = UNDER_ROOF_STAYS
	else: _aside_t = maxf(0.0, _aside_t - dt)
	var aside: float = _aside.step(_aside_to if _aside_t > 0.0 and lie > 0.5 else 0.0, UNDER_ROOF_HL, dt) * hers
	if absf(aside) > 1e-3:
		var ap: Dictionary = Cam.DEFAULT_PROFILE.duplicate(); ap.merge(last_frame.get("camera_profile", {}), true)
		for k in UNDER_ROOF: ap[k] = lerpf(float(ap[k]), float(UNDER_ROOF[k]), minf(absf(aside), 1.0))
		ap.roof_near = clampf(1.0 - float(UNDER_ROOF.dist) / maxf(float(ap.dist), 0.1), 0.0, 1.0)      # (as near as the roof had brought it, all the way round: between the two it fell back 20 cm and then saw her jacket's lower edge, and the picture turned away from her and back)
		ap.shoulder_x = lerpf(float(ap.shoulder_x), UNDER_ROOF_X * signf(aside), minf(absf(aside), 1.0)); last_frame["camera_profile"] = ap
	var near: float = clampf(_lean.step(1.0 if lean_at.is_finite() else 0.0, LEAN_HL, dt), 0.0, 1.0) * hers
	if near > 1e-3:
		var np: Dictionary = Cam.DEFAULT_PROFILE.duplicate(); np.merge(last_frame.get("camera_profile", {}), true)
		for k in LEAN: np[k] = lerpf(float(np[k]), float(LEAN[k]), near)
		if not last.is_empty() and _lean_p.is_finite(): np.ots_fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(float(np.ots_fov)) / 2.0) * lerpf(1.0, clampf(LEAN_NEAR / maxf(last.pos.distance_to(_lean_p), 0.1), LEAN_LONG, 1.0), near)))
		np.look_ahead = lerpf(float(np.look_ahead), clampf(_lean_p.distance_to(last_frame.pos), 0.9, 6.0), near); last_frame["camera_profile"] = np
	else: _lean_p = Vector3.INF
	if over > 1e-3 and lie_line.size() == 2: last_frame["line_at"] = lie_line[0]; last_frame["line_dir"] = lie_line[1]
	last_frame.pos -= _follow(last_frame.pos, last_frame.vel, over * lie if tp else 0.0, dt)
	var env := {}
	if probe_enabled:
		env = {"floor_height": _floor_height, "nearest_surface": _nearest_surface}
		if foresee: env.ray = _query().ray
	last = core.update_for_actor(dt, last_frame, {"third_person": tp,
		"landing_impact": body.motor.swimmer.shore_landing_impact, "braking_impulse": body.motor.swimmer.shore_braking_impulse}, env)
	var lens: Vector3 = last.pos
	# Water line (kept from M03 0.1.0, not in Thalassa): a lens within water_gap of the surface shows a half-above,
	# half-below frame. Thalassa keeps the lens under the surface only once the swimmer is 0.35 m down; at the surface
	# and in the shallows nothing stops it, so the lens is lifted or dropped off the line toward the eye's side.
	var want_dy := 0.0
	var side := 0.0
	if _water_y > -1e8 and absf(lens.y - _water_y) < water_gap:
		side = 1.0 if last_frame.pos.y >= _water_y else -1.0
		var to := Vector3(lens.x, _water_y + side * water_gap, lens.z)
		if not probe_enabled or _nearest_surface(to, 0.12).is_empty():
			want_dy = to.y - lens.y
	# a fast critically damped spring on the push: when the eye crosses the surface the lens changes side in about
	# three ticks instead of jumping 2 x water_gap in one (no cut)
	# third person only: in first person the lens is the eye (Thalassa treads with the eye 0.14 m under the surface)
	# (swim r6) ROOT of a lens held inside the line's band (M03 monkey seed 2003 at t=276.45, on the path swim round 6's
	# motor gave the monkey): the push's goal is an offset from the core's lens, so it moves as fast as that lens does
	# (a shot's blend sweeps it through the band at 4-7 m/s), and the spring trailed it by 5-7 cm: a lens meant to sit
	# water_gap (0.20 m) off the line sat 0.13 m off it for 4 ticks. The spring now follows the goal's own speed
	# (velocity feed-forward), fed only while the push holds on one side: its start, its end and a change of side are
	# steps, eased as before. Unfed, the step is Spring1's exactly.
	var wgoal := want_dy * smoothstep(0.25, 0.45, last.third_person_blend)
	var wrate := 0.0
	if want_dy != 0.0 and _water_held and side == _water_side and dt > 1e-5:
		wrate = clampf((wgoal - _water_goal) / dt, -WATER_FF_MAX, WATER_FF_MAX)
	lens.y += _spring_ff(water_spring, wgoal, wrate, 0.025, dt)
	_water_goal = wgoal; _water_held = want_dy != 0.0; _water_side = side
	last.pos = lens
	global_position = lens
	if lens.distance_to(last.look_target) > 0.01:
		look_at(last.look_target, last.up)
	fov = lerpf(last.fov, clampf(lens_fov, 22.0, 88.0), lens_blend) if lens_blend > 0.001 else last.fov
	_touch_tilt(dt, over * last.third_person_blend * (1.0 - near))
	_roof_swing(dt)
	var b: float = last.third_person_blend
	var settled: bool = (b == 1.0) if tp else core._was_rigid_1p     # 1P is settled once the core locks rigid
	var head_d: float = lens.distance_to(last_frame.head_pos)        # final lens (after the water-line push)
	# Thalassa's rule alone (a share of the way, 0.18) takes her head away at 0.4 m behind a swimmer, but at 1.2 m behind the small sub,
	# whose camera stands 4.8 m back: a distance is the same for every body she may ride in.
	last["show_head"] = last.show_head or (shot != "observe" and head_d > HEAD_FAR)
	last["body_alpha"] = 0.0 if (not last.show_head or last.hide_self_body or head_d <= HEAD_NEAR) else 1.0
	last["blend"] = 1.0 if settled else 0.5
	last["fp_pos"] = Cam.actor_frame(last_frame).fp_pos
	return last


## how far the lens hangs back from her: her place less a slower follower of it
func _follow(p: Vector3, v: Vector3, share: float, dt: float) -> Vector3:
	if not follow_on or share < 1e-3 or not _fo_p.is_finite() or _fo_p.distance_to(p) > 3.0: _fo_p = p; _fo_v = v; return Vector3.ZERO
	var e := p - _fo_p
	_fo_v += e * (FOLLOW * FOLLOW * dt); _fo_p += (_fo_v + e * (2.0 * FOLLOW)) * dt
	e = p - _fo_p
	var room := 1.0
	if probe_enabled: room = 1.0 if _nearest_surface(p, FOLLOW_ROOM).is_empty() else 0.0
	_fo_room = move_toward(_fo_room, room, dt / (0.4 if room < _fo_room else 1.0))
	var l := e.length()
	return e * (FOLLOW_MAX * tanh(l / FOLLOW_MAX) / l * share * smoothstep(0.0, 1.0, _fo_room)) if l > 1e-6 else Vector3.ZERO

## (swim r6) a critically damped step of Spring1 s toward a goal moving at 'rate' (the goal given is this tick's; the
## step runs in the goal's frame, so a steady motion is followed with no lag). rate 0: Spring1.step exactly.
static func _spring_ff(s, goal: float, rate: float, hl: float, dt: float) -> float:
	var y := (4.0 * 0.6931471805599453) / maxf(1e-4, hl)
	var j0: float = s.x - (goal - rate * dt)
	var j1: float = (s.v - rate) + j0 * y
	var e := exp(-y * dt)
	s.x = goal + e * (j0 + j1 * dt)
	s.v = rate + e * ((s.v - rate) - j1 * y * dt)
	return s.x
