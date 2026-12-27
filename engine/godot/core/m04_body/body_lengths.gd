## M04 body lengths (Route A lever 1, plans/girl_body/BODY_ROUTE.md s4 and s10; lever1.md in route_a/lever1): the
## girl's segment lengths are data measured on an MPFB 2 body (CC0; 11 years, 1.45 m: the WHO 2007 median stature of a
## girl of 11:0), not numbers in the rig. tools/girl_route_a/mpfb_girl.py builds the body and exports its GameEngine
## skeleton, tools/girl_route_a/measure_lengths.py turns that into assets/girl/route_a/girl_route_a_lengths.json
## ("measured", and "thalassa": the 1.38 m stylised child the rig was ported with). The rig takes them at its start
## (body_rig.gd _init); thalassa_exact runs (the golden traces) take Thalassa's. The stand-in body
## (adapters/godot/body_skin.gd) reads the same table for its head and hands.
extends RefCounted

const PeopleWalk := preload("res://core/m04_body/people_walk.gd")
const PATH := "res://assets/girl/route_a/girl_route_a_lengths.json"
## the body's lengths the rig takes from the table, by the rig's own variable names
const RIG_KEYS := ["thigh_len", "shin_len", "upper_arm_len", "forearm_len", "shoulder_half_w", "hip_half_w",
	"pelvis_waist_len", "waist_chest_len", "neck_len", "neck_base", "neck_seg", "head_scale", "head_drop"]

static var _table := {}
## (25 Dec) the finished girl's light body (adapters/godot/girl_model.gd, AO_GIRL_BODY=girl): the same bones, but designed hands
## a quarter larger than the MPFB body's and thick boots. Both are read off her own bind file, so whatever the hands lean on and
## the feet stand on meets the mesh that is drawn
const GIRL_BIND := "res://assets/girl/light/girl_bind.json"
const GIRL_GLB := "res://assets/girl/light/girl.glb"
## Which body she wears: AO_GIRL_BODY (tests and tools), or else what the place asks for (its record's "swimmer", kit_play.gd make_game), or "" = the grey stand-in.
## A place chooses before its ActorRig is made; what was read for the body before is forgotten.
static var _chosen := ""
static func body_name() -> String: return OS.get_environment("AO_GIRL_BODY") if OS.has_environment("AO_GIRL_BODY") else _chosen
static func choose(name_: String) -> void:
	if name_ == _chosen: return
	_chosen = name_; _girl = {}; _girl_read = false; _foot = {}; _foot_read = false; _with_hands = {}
static var _girl := {}
static var _girl_read := false
static func girl_bind() -> Dictionary:
	if not _girl_read:
		_girl_read = true
		if body_name() == "girl" and FileAccess.file_exists(GIRL_BIND) and ResourceLoader.exists(GIRL_GLB):
			var b = JSON.parse_string(FileAccess.get_file_as_string(GIRL_BIND))
			if b is Dictionary: _girl = b
	return _girl

static func _scaled(x, k: float):
	if x is Array: return x.map(func(e): return _scaled(e, k))
	if x is Dictionary:
		var d := {}
		for n in x: d[n] = _scaled(x[n], k)
		return d
	return float(x) * k
const HAND_KEYS := ["hand_len", "fingers", "thumb_cmc", "thumb_len", "finger_r", "thumb_r", "palm_z"]
static var _with_hands := {}
static var _with_neck := {}
const NECK_KEYS := ["neck_back", "neck_rise", "neck_lean", "neck_seg_up", "neck_side"]      # only a body with its own neck joints has them (body_rig.gd)

static func table() -> Dictionary:
	if _table.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f == null:
			push_error("body_lengths: %s missing (tools/girl_route_a/measure_lengths.py)" % PATH)
			return {}
		_table = JSON.parse_string(f.get_as_text())
	return _table

## "measured" (the MPFB body) or "thalassa" (the port's 1.38 m body)
static func values(thalassa: bool = false) -> Dictionary:
	var v: Dictionary = table().get("thalassa" if thalassa else "measured", {})
	if not thalassa and not v.is_empty() and girl_bind().has("hand_rig"):
		# (her hand by an artist, 27 Dec) its own joints, measured on its mesh by tools/girl_light/hands.py, instead of the table's
		if _with_hands.is_empty():
			_with_hands = v.duplicate(true); _with_hands.merge(girl_bind().hand_rig, true)
		v = _with_hands
	elif not thalassa and not v.is_empty() and girl_bind().has("hand_scale"):
		if _with_hands.is_empty():
			_with_hands = v.duplicate(true)
			for k in HAND_KEYS:
				if v.has(k): _with_hands[k] = _scaled(v[k], float(girl_bind().hand_scale))
		v = _with_hands
	if not thalassa and not v.is_empty() and girl_bind().get("neck") is Dictionary:
		# (girl neck) her own neck joints, m up from and behind spine_03 (girl_bind.json "neck": base, upper, head): the neck starts
		# behind the chest's line and leans forward to the skull. The head's joint moves up in the head, so what is measured from
		# it (head_drop) goes down by as much: her face stays where it was
		if _with_neck.is_empty():
			var n: Dictionary = girl_bind().neck
			var pb := Vector2(n.base_up, n.base_back); var pu := Vector2(n.upper_up, n.upper_back); var ph := Vector2(n.head_up, n.head_back)
			_with_neck = v.duplicate(true)
			_with_neck.head_drop = float(v.get("head_drop", 0.0)) + ph.x - float(v.neck_len)
			_with_neck.neck_len = ph.x; _with_neck.neck_base = pb.x; _with_neck.neck_back = pb.y
			_with_neck.neck_rise = pb.distance_to(ph); _with_neck.neck_lean = atan2(pb.y - ph.y, ph.x - pb.x)
			_with_neck.neck_seg = pb.distance_to(pu); _with_neck.neck_seg_up = pu.distance_to(ph)
			_with_neck.neck_side = signf((pb.y - pu.y) * (ph.x - pb.x) - (pb.y - ph.y) * (pu.x - pb.x))      # the upper joint before (+) or behind (-) the line base to skull
		v = _with_neck
	if not thalassa and OS.get_environment("AO_BODY_ODD") == "1" and not v.is_empty():
		# (tests, Gary 13 Dec "model agnostic, so nothing breaks when some newer model is used") an odd-proportioned
		# body: long legs and arms, a short trunk, a long neck, broad shoulders. Every check runs on it as on the others
		v = v.duplicate(true)
		for k in ODD:
			if v.has(k): v[k] = float(v[k]) * float(ODD[k])
	return v
const ODD := {"thigh_len": 1.12, "shin_len": 1.10, "upper_arm_len": 1.10, "forearm_len": 1.12, "pelvis_waist_len": 0.90,
	"waist_chest_len": 0.92, "neck_len": 1.15, "shoulder_half_w": 1.10}

## the stand-in head's own point p (Thalassa's head, head local) on the measured head: scaled about the joint, its
## chin as far under the joint (the skull base) as the measured body's
static func head_pt(p: Vector3, thalassa: bool = false) -> Vector3:
	var v := values(thalassa)
	var s: float = v.get("head_scale", 1.0)
	return Vector3(p.x * s, p.y * s - float(v.get("head_drop", 0.0)), p.z * s)

## a point of Thalassa's hand (hand local: x across toward the thumb, y along to the fingertips, -z the palm's side) on
## the measured hand: along by the palm's length to the knuckles (0.063) and by the fingers' past them, across by the
## knuckle line's width, through the palm by the palm's measured half thickness
static func hand_pt(p: Vector3, thalassa: bool = false) -> Vector3:
	var v := values(thalassa)
	if not v.has("fingers"): return p
	var mid: Array = v.fingers.middle[1]
	var ky: float = float(v.hand_len) / 0.063
	var kf: float = (float(mid[0]) + float(mid[1]) + float(mid[2])) / (0.024 + 0.015 + 0.011)
	var kx: float = absf(float(v.fingers.index[0][0]) - float(v.fingers.pinky[0][0])) / 0.033
	var y := p.y * ky if p.y <= 0.063 else 0.063 * ky + (p.y - 0.063) * kf
	return Vector3(p.x * kx, y, p.z * float(v.get("palm_z", 0.016)) / 0.016)

## m: the arm's reach, shoulder joint to the palm (Thalassa's hand's palm point, 0.045 along her hand, on this hand)
static func arm_reach(thalassa: bool = false) -> float:
	var v := values(thalassa)
	if v.is_empty(): return 0.518
	return float(v.upper_arm_len) + float(v.forearm_len) + hand_pt(Vector3(0, 0.045, 0), thalassa).y

## (lever 1b) m: the swim's skim over the sand (m02 FLOOR_SKIM, "her near hand reaches it", tuned on Thalassa's arm) on this
## body: the whole height scales with the arm's reach to the palm, so the resting arm lies as far off plumb as Thalassa's
## (the stress test's J78 natural band 62-78 deg, the reflex's reach shares)
static func floor_skim(skim_thalassa: float, thalassa: bool = false) -> float:
	return skim_thalassa * arm_reach(thalassa) / arm_reach(true)

## (Route A lever 3a) the foot the MPFB mesh stands on (girl_body_bind.json foot_plate, measured on the mesh by
## tools/girl_route_a/export_body.py), or {} when the stand-in is drawn: only under AO_GIRL_BODY=mpfb and with the bind
## file present (adapters/godot/mannequin.gd draws the mesh under the same conditions). body_rig set_foot takes it.
const BIND_PATH := "res://assets/girl/route_a/girl_body_bind.json"
const GLB_PATH := "res://assets/girl/route_a/girl_body.glb"
static var _foot := {}
static var _foot_read := false
static func foot_plate() -> Dictionary:
	if not _foot_read:
		_foot_read = true
		if body_name() == "mpfb" and FileAccess.file_exists(BIND_PATH) and ResourceLoader.exists(GLB_PATH):
			var b = JSON.parse_string(FileAccess.get_file_as_string(BIND_PATH))
			if b is Dictionary: _foot = b.get("foot_plate", {})
		elif girl_bind().has("foot_plate"): _foot = girl_bind().foot_plate
	return _foot

static func apply(rig, thalassa: bool) -> void:
	var v := values(thalassa)
	if v.is_empty(): return
	for k in RIG_KEYS:
		rig.set(k, float(v[k]))
	rig.stature_m = float(v.stature_m)
	for k in NECK_KEYS:
		if v.has(k): rig.set(k, float(v[k]))
	if not thalassa and girl_bind().has("head_lift"): rig.head_lift = Vector2(float(girl_bind().head_lift[0]), float(girl_bind().head_lift[1]))
	if not thalassa and not girl_bind().is_empty() and "turn_look" in rig: rig.turn_look = float(girl_bind().get("turn_look", 1.0))     # (girl turns) body_rig g_bank
	if not thalassa and not girl_bind().is_empty() and "people_walk" in rig:     # (girl's walk) body_rig _people_walk; AO_GIRL_WALK=own: her own, made of rules
		var w := OS.get_environment("AO_GIRL_WALK") if OS.has_environment("AO_GIRL_WALK") else str(girl_bind().get("people_walk", "both"))      # both: calm, and springy now and then; calm, springy: that one only
		rig.people_walk = "people" if w in ["both", "calm", "springy"] and PeopleWalk.available("people") else ""; rig.pw_mood = w
		rig.people_sprint = OS.get_environment("AO_GIRL_SPRINT") != "0"
		rig.people_jump = OS.get_environment("AO_GIRL_JUMP") != "own" and PeopleWalk.available("jumps")
	if not thalassa and not girl_bind().is_empty() and "arm_stroke" in rig: rig.arm_stroke = float(girl_bind().get("arm_stroke", 1.0))     # (girl strokes) body_rig AS_*
	if not thalassa and not girl_bind().is_empty() and "people_swim" in rig: rig.people_swim = OS.get_environment("AO_GIRL_SWIM") != "own" and rig.PeopleSwim.available()     # (girl's swim) body_rig _people_swim
	if rig.has_method("_lengths_changed"): rig._lengths_changed(v, thalassa)
