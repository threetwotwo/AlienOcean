## ActorRig 0.1.0 (adapters/godot; game root thread, 27 Nov 2026): one assembled player actor = the motor's body
## (adapters/godot/player_body.gd, M02), the body rig (core/m04_body/body_rig.gd, M04) and the girl mannequin
## (adapters/godot/mannequin.gd). Architecture review 27 Nov follow-up: "a small ActorRig assembler shared by
## game_root, motion_film and test_body_stress, so tools stop depending on tests/". The wiring is the film tool's
## (tools/motion_film.gd, gameplay thread), unchanged: body.tick -> surface_y at the feet -> WorldQuery top at the eye
## -> body rig update_timers + update_swim -> mannequin.apply. Only this file knows that order; callers give it t
## (from SimClock) and a water object (WaterQuery contract), and read back what the registry needs.
## The rig and the mannequin are the body thread's; this file only calls them.
class_name ActorRig
extends Node3D

const BodyLen := preload("res://core/m04_body/body_lengths.gd")
const Body := preload("res://adapters/godot/player_body.gd")
const BodyRig := preload("res://core/m04_body/body_rig.gd")
const Mannequin := preload("res://adapters/godot/mannequin.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
const BrainSenses := preload("res://adapters/godot/brain_senses.gd")

@export var with_mannequin := true      # false: motor only (headless stress runs that don't need the pose)
var body: CharacterBody3D
var brig = BodyRig.new()
var mq: Node3D = null
var wq = null
var benv := {}
var soft_top := Callable()     # where the grass's tips are, for her hands (GrassField.grass_top); given before her first tick
var pose := {}
var head_visible := true
var senses = null              # BrainSenses (adapters/godot/brain_senses.gd): what her brain sees and hears; null = nothing
var capsule := {"centre": Vector3.ZERO, "axis": Vector3.UP, "half_len": 0.44, "radius": 0.25}

func _init() -> void:
	name = "ActorRig"
	body = Body.new(); body.name = "PlayerBody"

func _ready() -> void:
	SeaFloorMap.mark_mover(self)   # moves: never frozen into the sea floor map (the water drew stale copies, Gary 28 Nov)
	add_child(body)
	# treading floats her with the head out of the water (eye 8 cm above the waterline, chin at it), not Thalassa's eye 14 cm under
	body.motor.swimmer.config["tread_eye"] = 0.08
	if with_mannequin:
		mq = Mannequin.new(); mq.name = "Mannequin"
		add_child(mq)    # the mannequin poses in world space (global transforms), so where it hangs doesn't matter

## Place the body (feet) before the first tick. swim = start in the water (Motor.Mode.SWIM).
func spawn(feet: Vector3, swim := false) -> void:
	body.position = feet
	if swim: body.motor.mode = body.motor.Mode.SWIM

## One physics tick. inp: an InputPacket (core/m01_input). water: WaterQuery (level, water_y, current). t: SimClock.t.
func tick(dt: float, inp, water, t: float) -> void:
	body.tick(dt, inp, water, t)
	if mq == null: return
	var s = body.motor.swimmer
	var p: Vector3 = body.global_position
	s.config.surface_y = water.water_y(p.x, p.z, t) if water.level > -999.0 else -1000.0
	if wq == null:
		wq = WorldQuery.new(get_world_3d(), 1); wq.exclude.append(body.get_rid()); benv = wq.as_env(); benv["soft_top"] = soft_top
	if senses != null and senses.wq == null: senses.wq = wq; senses.hears = hear; add_to_group("her_ears")      # (her_ears: whatever makes a sound calls hear on this group)
	if senses != null: var seen_ = brig.brain_out.get("focusId"); senses.watched = "" if seen_ == null else String(seen_)
	wq.top = s.pos.y + 0.05      # floor rays start at the eye (from higher up a cave roof reads as floor)
	brig.update_timers(dt)
	_limbs_at = -1; pose = brig.update_swim(dt, s, null, t, benv, senses.sense(s.pos, brig.brain_out.get("gazeDirWorld", Vector3.ZERO)) if senses != null else null)
	_capsule_from_pose()

## Draw the pose (after the camera decided whether the head shows). alpha: the camera's body_alpha.
func draw(alpha := 1.0) -> void:
	if mq == null or pose.is_empty(): return
	mq.own_eyes = not head_visible and body.motor.act.kind == "aboard" and body.motor.act.phase == "seated" and mq.can_hide_head()      # at the sticks she sees her own arms and hands
	mq.set_alpha(1.0 if mq.own_eyes else alpha)
	if mq.skin_body != null and "on_land" in mq.skin_body: mq.skin_body.on_land = clampf(body.motor.swimmer.ground_walk_blend, 0.0, 1.0)      # (suit_room.gd) feet that stand stay where they stand
	if mq.skin_body != null and "room" in mq.skin_body and mq.skin_body.room != null: mq.skin_body.room.ground = _by_her_hands()
	if mq.skin_body != null and "in_air" in mq.skin_body: mq.skin_body.in_air = smoothstep(0.0, 0.12, (pose.headMat as Transform3D).origin.y - float(body.motor.swimmer.config.get("surface_y", 0.0))) if float(body.motor.swimmer.config.get("surface_y", 0.0)) > -900.0 else 1.0
	if mq.skin_body != null and "rides" in mq.skin_body:      # in a vessel's cabin there is air, and it goes along with her
		var ab = body.motor.act.aboard if body.motor.act.kind == "aboard" else null; var dry: float = ab.vessel.air_at((pose.headMat as Transform3D).origin) if ab != null and ab.vessel != null and ab.vessel.has_method("air_at") else 0.0
		mq.skin_body.rides = ab.vessel.room() if dry > 0.0 else null; mq.skin_body.in_air = maxf(mq.skin_body.in_air, dry)
	if mq.skin_body != null and "LID_DOWN" in mq.skin_body: brig.lid_down = mq.skin_body.LID_DOWN if OS.get_environment("AO_GIRL_EYE_SIDE") != "0" else brig.LID_TRACK      # (girl_model.gd) her lids as she looks down
	if mq.skin_body != null and "cloth" in mq.skin_body and mq.skin_body.cloth != null: mq.skin_body.cloth.lungs = brig.lungs      # her chest and belly swell under her jacket
	if mq.skin_body != null and "pack" in mq.skin_body and mq.skin_body.pack != null:      # her backpack breathes with her and pushes while she swims (girl_pack.gd)
		var pk = mq.skin_body.pack; pk.breath = clampf(float(brig.brain_out.get("breathSignal", 0.4)), 0.0, 1.0)
		var sw = body.motor.swimmer; var swims := clampf((sw.vel.length() - 0.6) / 4.2, 0.0, 1.0)
		if sw.jets: pk.jet = maxf(sw.jet_n, 0.0); swims = maxf(0.25 * swims, sw.jet_want)      # they push her (m02 jets): its petals open for what she asks, its fan turns as fast as it pushes; swimming by herself it only breathes a little harder
		pk.push = swims * (1.0 - mq.skin_body.on_land) * (1.0 - mq.skin_body.in_air) if body.motor.act.kind != "aboard" else 0.0
	# Not drawn at all (the lens passes through her head, or is her eye) she is posed on all the same: left out, she came back with the missed steps taken for one, and her hair flew apart (tests/test_head_pass.gd, 29 Dec 2026)
	mq.apply(pose, head_visible or (alpha <= 0.01 and not mq.own_eyes))

## (suit_room.gd) the ground or rock her arms may not give way into: what a hand's reflex reaches for or rests on, else the floor under it, if it is near
const HAND_NEAR := 0.60      # m
func _by_her_hands() -> Dictionary:
	var out := {}
	if wq == null or not pose.has("skel") or body.motor.act.kind == "aboard": return out
	for s in ["l", "r"]:
		var h: Vector3 = (pose.skel["hand_" + s] as Transform3D).origin; var r: Dictionary = brig.reflex_out.get(s.to_upper(), {})
		if r.get("point") != null and float(r.get("w", 0.0)) > 0.0: out[s] = [r.point, r.normal]; continue
		var f: Dictionary = wq.ray_down(h.x, h.z, maxf(h.y, body.motor.swimmer.pos.y) + 0.05, HAND_NEAR + 0.5)
		if not f.is_empty() and h.y - float(f.position.y) < HAND_NEAR: out[s] = [f.position, f.normal]
	return out

func _capsule_from_pose() -> void:
	## the body as a capsule from the head to the ankles (the fish school's perceived-actor shape, radius 0.25)
	var head: Vector3 = pose.headMat.origin
	var feet: Vector3 = (pose.legL.ik.eff + pose.legR.ik.eff) * 0.5
	var v := head - feet
	var L := v.length()
	capsule.centre = (head + feet) * 0.5
	capsule.axis = v / L if L > 1e-4 else Vector3.UP
	capsule.half_len = maxf(L * 0.5 - capsule.radius + 0.12, 0.0)   # + head radius above the head joint

## Her body in the parts that move by themselves, as [from, to, radius] (m, world): what soft things make way for (the seagrass). Empty before the first pose.
var _limbs: Array = []; var _limbs_at := -1      # what parts() said last, and at which tick: the grass, the soft life and the anemone's fish all ask it
func parts() -> Array:
	if pose.is_empty() or not visible: return []
	if _limbs_at == Engine.get_physics_frames(): return _limbs
	_limbs = _parts_now(); _limbs_at = Engine.get_physics_frames(); return _limbs
func _parts_now() -> Array:
	var head: Transform3D = pose.headMat; var hip: Vector3 = pose.pelvisMat.origin; var chest: Vector3 = pose.chestMat.origin
	var suit := not BodyLen.girl_bind().is_empty()      # the girl in her suit is wider than the bare body all over, and carries a pack
	var r: Dictionary = {"head": 0.20, "trunk": 0.16, "thigh": 0.105, "shin": 0.09, "arm": 0.07} if suit else {"head": 0.13, "trunk": 0.13, "thigh": 0.08, "shin": 0.06, "arm": 0.045}
	var out := [[head * Vector3(0, 0.12 if suit else 0.10, 0), head * Vector3(0, 0.06, 0), r.head], [chest, hip, r.trunk]]
	if suit:
		var back: Vector3 = (pose.chestMat as Transform3D).basis.z.normalized(); var line := chest - hip; var mid := hip + line * 0.65 + back * 0.20
		out.append([mid - line * 0.2, mid + line * 0.2, 0.12])
	for k in ["legL", "legR"]:
		var ik: Dictionary = pose[k].ik; var shin := (ik.eff as Vector3) - (ik.mid as Vector3)
		out.append([ik.root, ik.mid, r.thigh]); out.append([ik.mid, (ik.eff as Vector3) + shin.normalized() * 0.10, r.shin])
	for k in ["armL", "armR"]:
		var ik: Dictionary = pose[k]
		out.append([ik.root, ik.mid, r.arm]); out.append([ik.mid, (ik.eff as Vector3) + ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized() * 0.10, r.arm])
	return out

## How far she lies stretched out along where she looks, 0 upright .. 1 (the camera stands over her back then); 0 for the grey swimmer and on land.
func lie_share() -> float:
	if pose.is_empty() or BodyLen.girl_bind().is_empty(): return 0.0
	var s = body.motor.swimmer; var line: Vector3 = ((pose.chestMat as Transform3D).origin - (pose.pelvisMat as Transform3D).origin).normalized()
	var fwd := Vector3(-sin(s.yaw) * cos(s.pitch), sin(s.pitch), -cos(s.yaw) * cos(s.pitch))
	return smoothstep(0.35, 0.85, line.dot(fwd)) * (1.0 - smoothstep(0.0, 0.5, clampf(s.ground_walk_blend, 0.0, 1.0))) * (1.0 - clampf(float(pose.get("holdW", 0.0)), 0.0, 1.0))      # (riding or seated the camera is the ride's)

## What her hand touches or reaches for as she swims past it (feel_along.gd), or INF.
func touching() -> Vector3: return brig.along.touching() if not pose.is_empty() else Vector3.INF
## ... and the hand she has up on a roof: where it is, and w: -1 her left, 1 her right, 0 none is.
func overhead() -> Vector4:
	var w: float = brig.along.overhead() if not pose.is_empty() else 0.0
	if w == 0.0: return Vector4.ZERO
	var h: Vector3 = (pose.skel["hand_l" if w < 0.0 else "hand_r"] as Transform3D) * Vector3(0, 0.12, 0); return Vector4(h.x, h.y, h.z, w)

## Where her body lies as she swims: the hips and the line from them through her chest (empty for the grey swimmer).
## The camera stays over that line; the look alone does not say it, her body follows a turn of the look 20 deg behind.
func lie_line() -> Array:
	if pose.is_empty() or BodyLen.girl_bind().is_empty(): return []
	var hips: Vector3 = (pose.pelvisMat as Transform3D).origin
	return [hips, ((pose.chestMat as Transform3D).origin - hips).normalized()]

## The lower edge of her jacket at her back, left, middle and right of it (the made girl's; her pelvis carries it): no lower the player's picture goes when it tilts to her hands.
const HEM := [Vector3(-0.11, -0.078, 0.085), Vector3(0, -0.078, 0.103), Vector3(0.11, -0.078, 0.085), Vector3(-0.155, -0.078, 0.0), Vector3(0.155, -0.078, 0.0)]      # (the last two at her sides: lens beside her under a roof)
func jacket_hem() -> Array:
	if pose.is_empty() or BodyLen.girl_bind().is_empty(): return []
	var P: Transform3D = pose.skel["pelvis"]; return HEM.map(func(q: Vector3) -> Vector3: return P * q)

## How far she is on her feet, 0..1 (the camera looks over her pack then); 0 for the grey swimmer.
func stand_share() -> float:
	if pose.is_empty() or BodyLen.girl_bind().is_empty(): return 0.0
	return smoothstep(0.3, 1.0, clampf(body.motor.swimmer.ground_walk_blend, 0.0, 1.0)) * (1.0 - clampf(float(pose.get("holdW", 0.0)), 0.0, 1.0))

## A sound she may turn to (the brain's hearing organ): kind, where, how loud (0.1..1; >= 0.78 interrupts what she
## watches), how long it rings (s).
func hear(kind: String, pos: Vector3, intensity := 0.65, max_age := 1.8) -> void:
	brig.brain.register_sound_event(kind, pos, intensity, max_age)

## Hold her gaze on a target the game names (Thalassa engageObjectiveFocus): call every tick while it stands; the hold
## ends hold_sec after the last call. Same as brig.brain.engage_objective_focus.
func engage_objective_focus(label: String, target_pos = null, target_dir = null, hold_sec := 0.55) -> void:
	brig.brain.engage_objective_focus(label, target_pos, target_dir, hold_sec)

## The brain's last output: breath (phase, signal, centred, rate, amp, exertion), gaze, focus, mood.
func brain_state() -> Dictionary:
	return brig.brain_out

func eye_point() -> Vector3:
	return body.eye_point()

func centre() -> Vector3:
	return capsule.centre if not pose.is_empty() else body.global_position + Vector3(0, 0.6, 0)

func velocity() -> Vector3:
	return body.motor.swimmer.vel

func mode_name() -> String:
	return body.motor.mode_name()
