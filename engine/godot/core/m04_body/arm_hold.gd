## M04 Her hands on things 1.0.0 (26 Dec 2026; Gary: "Girl hands need an upgrade, look good and must function well too with other
## controls/handles/grips", "See if you can use ready made motion too").
## Any thing that can be held is one record (hand_grip.gd, project files plans/companions/GRIPS.md) in the frame of the part it sits on.
##   hold("L", record, part)   her arm reaches, the hand opens on the way and closes on the thing; it stays on it while she and the part move
##   let_go("L")               the hand opens and goes back to what the rest of her does
## This is the last word on the drawn arms, after the suit's room: a hand that holds must be ON the handle, so shoulder, elbow and wrist follow from it.
## The way there and back is a person's: the wrist's speed is a bell (minimum jerk), it comes from the palm's side, and how far the fingers are open at
## each moment is recorded (assets/girl/walk/hands.json, 22 people). Where the fingers end is not recorded but touched: hand_grip.gd closes them on this thing.
extends RefCounted

const BM := preload("res://core/m04_body/body_math.gd")
const HandGrip := preload("res://core/m04_body/hand_grip.gd")
const CURVES := "res://assets/girl/walk/hands.json"
const TIP := 0.35             # rad: so far a wrist tips to the thumb's or the little finger's side with ease (20 degrees)
const LEANS := [1.0, 0.7, 0.4, 0.0]; const LEAN_COST := 0.8      # how much on the slant a bar may lie in her hand (hand_grip.gd slant), and what it costs to give that up for a straighter wrist
const ARRIVE := 0.80          # of the way's time: the wrist is there, the rest is for closing
const LEAVE := 0.30           # the hand is open enough to go
const ASIDE := HandGrip.ASIDE
const NEAR_FAR := Vector2(0.75, 1.25)      # a short way is quicker, a long one slower
const REACH := 0.985          # of the straight arm; past 0.90 the shoulder comes along
const GIRDLE := 0.035         # m the shoulder may come along
const SWIVEL := 1.4           # rad to both sides of an elbow that hangs down and a little out
const SWIVEL_RATE := 3.0      # rad/s
const ROUND := {"bar": 60.0, "stick": 25.0, "pull": 40.0, "button": 0.0}      # deg: a round thing may be held turned about its axis by this much; the record can say its own ("turn")
const LATE := {"there": {"pinky": 0.0, "ring": 0.035, "middle": 0.07, "index": 0.105, "thumb": 0.165}, "back": {"thumb": 0.0, "index": 0.03, "middle": 0.06, "ring": 0.09, "pinky": 0.12}}
const OPEN := {"fingers": {"index": Vector4.ZERO, "middle": Vector4.ZERO, "ring": Vector4.ZERO, "pinky": Vector4.ZERO}, "thumb": HandGrip.THUMB_OPEN, "ready": HandGrip.THUMB_OPEN, "round": [0.0, 0.0, 0.0, 0.0, 0.0], "kind": ""}      # until the hand has to know the thing
const LATE_JOINT := 0.03
const LATE_ALL := 0.165
const WIDE := Vector2(6.0, 9.0)            # deg: before it closes a hand opens a little wider than the thing: knuckle, middle joint,
const FLAT := Vector3(-3.0, 7.0, 4.0)
const FAN := {"index": 5.0, "middle": 0.5, "ring": -4.0, "pinky": -9.0}      # and the fingers stand apart
const LIFT_T := 0.55
const LIFT_EVERY := 6.5                    # s
const LIFTS := [{"index": 0.0}, {"pinky": 0.0, "ring": 0.10, "middle": 0.20, "index": 0.30}, {"index": 0.0, "middle": 0.12}]
const MIR := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

var grip: RefCounted
var curves := {}
var now := {"L": {}, "R": {}}      # side -> {g, part, last, way: "there" | "hold" | "back", s, dur, close, sw}
var miss := {"L": 0.0, "R": 0.0}   # m between the wrist and where it should be: she can't reach that far
var known := {}                    # the holds worked out so far
var busy := {}                     # and those that are being worked out
var palm := {}                     # the bones in her palm (girl_bind.json "palm") as they lie in the open hand: "palm_ring_l" -> in her hand's frame

func _init(bind: Dictionary) -> void:
	grip = HandGrip.new(bind)
	for b: String in (bind.get("palm", {}) as Dictionary).get("bones", []): palm[b] = _rest(bind, "hand_" + b.right(1)).affine_inverse() * _rest(bind, b)
	if FileAccess.file_exists(CURVES): curves = JSON.parse_string(FileAccess.get_file_as_string(CURVES))

static func _rest(bind: Dictionary, b: String) -> Transform3D: var q: Dictionary = bind.bones[b]; return Transform3D(Basis(_v(q.x), _v(q.y), _v(q.z)), _v(q.o))

func ready() -> bool: return grip.ok and not curves.is_empty()

func hold(side: String, g: Dictionary, part: Node3D = null) -> void:
	var h: Dictionary = now[side]
	if h.get("g") == g and h.get("part") == part and h.way != "back": return
	now[side] = {"g": g, "part": part, "way": "there", "s": 0.0, "dur": 0.0, "sw": h.get("sw", 0.0)}; _carry(now[side], h)

## how the hand closes on this thing takes some hundredths of a second to work out, once: that is done beside the game while the arm is on its way
func _ask(g: Dictionary, lean: float) -> String:
	var key := str([g.kind, g.r, g.get("length"), g.get("waves"), g.get("top"), g.get("trigger"), g.get("through"), lean])
	if not known.has(key): var to := {}; var w := g.duplicate(); w.lean = lean; known[key] = to; busy[key] = WorkerThreadPool.add_task(func() -> void: to.merge(grip.close(w)))
	return key

## what was worked out for the thing this hand is on; asked for only once the fingers begin to need it (_hand), so every run is the same to the last digit
func _close(h: Dictionary) -> Dictionary:
	if busy.has(h.key): WorkerThreadPool.wait_for_task_completion(busy[h.key]); busy.erase(h.key)
	return known[h.key]

func let_go(side: String) -> void:
	var h: Dictionary = now[side]
	if h.is_empty() or h.way == "back": return
	# not there yet: the way back begins from as far as she came
	_carry(h, h); h.s = 0.0 if h.way == "hold" else LEAVE; h.way = "back"; h.dur = float(curves[h.g.kind].back.s)

## a change of mind on the way: wrist, turn, fingers and the distance to the thing go on from where they are now, nothing jumps
func _carry(to: Dictionary, h: Dictionary) -> void:
	to.from = h.get("w", 0.0); to.turned = h.get("tn", 0.0); to.shaped = h.get("fw", 0.0); to.apart = h.get("aside", 0.0) if to.from > 0.0 else 1.0; to.mix = 0.0
	if h.has("hand"): to.old = h.hand
func _mixed(h: Dictionary, dt: float) -> Dictionary:
	var c := _hand(h); h.mix = minf(1.0, h.mix + dt / 0.25)
	if h.has("old") and h.mix < 1.0:
		var k := smoothstep(0.0, 1.0, h.mix); c = c.duplicate(true)
		for f in c.fingers: if h.old.fingers.has(f): c.fingers[f] = (h.old.fingers[f] as Vector4).lerp(c.fingers[f], k)
		for i in 5: c.thumb[i] = lerpf(h.old.thumb[i], c.thumb[i], k)
	h.hand = c; return c

func holds(side: String) -> bool: return now[side].get("way", "") == "hold"

static func _bell(x: float) -> float: x = clampf(x, 0.0, 1.0); return x * x * x * (10.0 + x * (6.0 * x - 15.0))

static func _at(c: Array, s: float) -> float:
	var x := clampf(s, 0.0, 1.0) * (c.size() - 1); var i := mini(int(x), c.size() - 2); return lerpf(c[i], c[i + 1], x - i)

## the record as it stands in the world now
static func world(g: Dictionary, x: Transform3D) -> Dictionary:
	var w := g.duplicate(); var b := x.basis.orthonormalized(); w.at = x * _v(g.at); w.axis = b * _v(g.axis); w.palm = b * _v(g.palm); return w
static func _v(a) -> Vector3: return a if a is Vector3 else Vector3(a[0], a[1], a[2])

## how far the hand still is before the thing (1: ASIDE, or the whole window's depth, 0: on it)
static func apart(way: String, s: float, window: bool) -> float:
	if way == "hold": return 0.0
	if way == "there": return 1.0 - smoothstep(0.52 if window else 0.50, ARRIVE + 0.02, s)
	return smoothstep(0.22, 0.60, s) if window else smoothstep(LEAVE - 0.08, 0.65, s)

## and where that is: how far the thing is from her hand's place on it, in the world
static func before(g: Dictionary, to: Transform3D, aside: float) -> Vector3: return HandGrip.before(g, to.basis.y, g.axis, g.palm, aside)

## the hand's angles on the way: as recorded, but ending on this thing instead of the recorded person's. The recordings are a mean of many people, in
## which the fingers' own times are lost; a hand closes in a wave from the little finger to the index finger, the thumb last, and lets go the other way
## round; in each finger the middle joint follows the knuckle and the last one the middle (LATE, of the way's time)
func _hand(h: Dictionary) -> Dictionary:
	if h.way == "hold": return _alive(h)
	var c: Dictionary = OPEN if h.way == "there" and h.s < 0.30 else _close(h)
	var there: bool = h.way == "there"; var rec: Dictionary = curves[h.g.kind]["there" if there else "back"]; var s: float = h.s; var end := 1.0 if there else 0.0
	var late: Dictionary = LATE.there if there else LATE.back; var k := 0.5 if float(h.g.get("through", 0.0)) > 0.0 else 1.0; var span := 1.0 - LATE_ALL * k      # in a window there is less time for a wave
	var wide := smoothstep(0.10, 0.42, s) * (1.0 - smoothstep(0.46, 0.76, s)) if there else smoothstep(0.24, 0.52, s) * (1.0 - smoothstep(0.55, 1.0, s))
	var flat := 0.0      # and long, straight fingers go through a window, else their tips would run into the bar
	if k < 1.0: flat = smoothstep(0.08, 0.32, s) if there else 1.0 - smoothstep(0.62, 0.95, s)
	var out := {"fingers": {}, "thumb": [], "kind": c.kind}
	for f in c.fingers:
		var a: Vector4 = c.fingers[f]; var r: Array = rec[f]; var x := []
		for j in 3: x.append(clampf((s - (late[f] + LATE_JOINT * j) * k) / span, 0.0, 1.0))
		var o := [_on(h, x[0], there), _on(h, x[1], there), _on(h, x[2], there)]
		var m: float = _at(r[0], x[0]) + (a.y - _at(r[0], end)) * o[0]; var p: float = _at(r[1], x[1]) + (a.z - _at(r[1], end)) * o[1]; var p2: float = _at(r[1], x[2])
		var v := Vector4(lerpf(FAN[f] * wide, a.x, o[0]), m - WIDE.x * wide * (1.0 - o[0]), p - WIDE.y * wide * (1.0 - o[1]), lerpf(p2 * 0.5, a.w, o[2]))
		if flat > 0.0: v = Vector4(lerpf(v.x, a.x, flat), lerpf(v.y, FLAT.x, flat * (1.0 - o[0])), lerpf(v.z, FLAT.y, flat * (1.0 - o[1])), lerpf(v.w, FLAT.z, flat * (1.0 - o[2])))
		out.fingers[f] = v
	# the thumb has the longest way: while the thing is still far it moves out of its way (ready), and only when it lies in the hand it closes round it; last to come, first to leave
	var away := 1.0 - smoothstep(0.30, 0.50, s) if there else smoothstep(0.60, 0.92, s); var t := smoothstep(0.70, 1.0, s) if there else 1.0 - smoothstep(0.0, 0.30, s)
	out.thumb = HandGrip.thumb_way(c.ready, c.thumb, c.round, t)
	for i in 5: out.thumb[i] = lerpf(out.thumb[i], HandGrip.THUMB_OPEN[i], away)
	return out
static func _on(h: Dictionary, x: float, there: bool) -> float:      # how far a joint has left the recording for this thing
	if float(h.g.get("through", 0.0)) > 0.0: return smoothstep(0.69, 1.0, x) if there else 1.0 - smoothstep(0.0, 0.34, x)
	return smoothstep(0.55, 1.0, x) if there else 1.0 - smoothstep(0.0, 0.45, x)

## a hand that holds something for long is not a clamp: now and then a finger or two lift off a little and lie down again, one after the other
func _alive(h: Dictionary) -> Dictionary:
	var c := _close(h); var t: float = h.get("held", 0.0); var n := int(t / LIFT_EVERY); var x := t - n * LIFT_EVERY - 1.6; var what: Dictionary = LIFTS[n % LIFTS.size()]
	if c.kind == "button" or x < 0.0 or x > 1.4: return c
	var out := {"fingers": {}, "thumb": c.thumb, "kind": c.kind}
	for f in c.fingers:
		var k := 0.0
		if what.has(f) and f in c.bare: k = pow(sin(PI * clampf((x - what[f]) / LIFT_T, 0.0, 1.0)), 2.0)
		out.fingers[f] = c.fingers[f] - Vector4(0.0, HandGrip.LIFT.x, HandGrip.LIFT.y, HandGrip.LIFT.z) * k
	return out

## bones: her skeleton in the world, last pass; changed in place
func step(b: Dictionary, dt: float) -> void:
	for side in ["L", "R"]:
		var h: Dictionary = now[side]; var sd: String = "_" + side.to_lower()
		if h.is_empty(): continue
		if h.part != null and is_instance_valid(h.part): h.last = (h.part as Node3D).global_transform
		elif not h.has("last"): h.last = Transform3D.IDENTITY
		var g := world(h.g, h.last)
		if not h.has("turn"): var way := _round(b, side, g); h.turn = way.x; h.lean = way.y; h.key = _ask(h.g, h.lean)
		g = _turned(g, h.turn, h.lean); var to: Transform3D = grip.place(g, side); var hx: Transform3D = b["hand" + sd]; hx.basis = hx.basis.orthonormalized()
		if h.dur <= 0.0: h.dur = float(curves[h.g.kind].there.s) * clampf(hx.origin.distance_to(to.origin) / 0.40, NEAR_FAR.x, NEAR_FAR.y)
		if h.way != "hold":
			h.s += dt / h.dur * float(h.g.get("quick", 1.0))      # a control under way is touched in passing: the record may ask for a quicker hand
			if h.s >= 1.0:
				if h.way == "back": now[side] = {}; miss[side] = 0.0; continue
				h.way = "hold"; h.s = 1.0; h.held = 0.0
		else: h.held = float(h.get("held", 0.0)) + dt
		var w := 1.0; var turn := 1.0; var deep: float = h.g.get("through", 0.0); var aside := apart(h.way, h.s, deep > 0.0); var fw := 1.0      # the wrist's share, its turn, m before the thing, the fingers' share
		if h.way == "there":
			w = lerpf(h.from, 1.0, _bell(h.s / ARRIVE)); turn = lerpf(h.turned, 1.0, _bell(h.s / (ARRIVE * 0.85))); fw = maxf(h.shaped, smoothstep(0.0, 0.35, h.s))
		elif h.way == "back":
			w = h.from * (1.0 - _bell((h.s - LEAVE) / (1.0 - LEAVE))); turn = w / maxf(h.from, 1e-6) * h.turned; fw = h.shaped * (1.0 - smoothstep(0.45, 1.0, h.s))
		# a grip in a window (the record's "through", metres): her fingers go in straight, along their own line, and only then she closes; the same way out
		if deep > 0.0:
			if h.way == "there": w = lerpf(h.from, 1.0, _bell(h.s / 0.58)); turn = lerpf(h.turned, 1.0, _bell(h.s / 0.50))
			elif h.way == "back": w = h.from * (1.0 - _bell((h.s - 0.58) / 0.42)); turn = w / maxf(h.from, 1e-6) * h.turned
		if h.way == "there": aside = minf(aside, lerpf(h.apart, 1.0, smoothstep(0.0, 0.40, h.s)))
		elif h.way == "back": aside = maxf(aside, h.apart)
		h.w = w; h.tn = turn; h.fw = fw; h.aside = aside; to.origin -= before(g, to, aside)
		_arm(b, side, to, w, turn, h, dt)
		_fingers(b, side, _mixed(h, dt), fw)

## the elbow's best turn about the line from shoulder to wrist, from hanging and a little out, and how unkind that is: [rad, cost]
func _elbow(S: Vector3, H: Vector3, hb: Basis, l1: float, l2: float, ch: Basis, waist: Vector3, out: float) -> Array:
	var n := (H - S).normalized(); var hang := _hang(n, ch, out); var best := 0.0; var bc := INF
	var dd := clampf((H - S).length(), 0.05, (l1 + l2) * REACH); var along := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd); var high := sqrt(maxf(0.0, l1 * l1 - along * along))
	for i in 15:
		var a := (i - 7) / 7.0 * SWIVEL; var e := S + n * along + Basis(n, a) * hang * high; var f := (S + n * dd - e).normalized()
		var bend := f.angle_to(hb.y); var up := (e - S).normalized(); var fold := -up + f * up.dot(f)
		var roll := (hb.x * -out).dot(fold.normalized()) if fold.length() > 0.05 else 0.0      # the forearm rolls from thumb out to thumb in by way of the side it bends to, never by the other
		var tip := maxf(0.0, absf(asin(clampf(f.dot(hb.x), -1.0, 1.0))) - TIP)
		var c := 1.6 * bend * bend + 12.0 * tip * tip + 0.30 * a * a + 2.0 * pow(maxf(0.0, -roll), 2.0) + 300.0 * pow(maxf(0.0, 0.10 - (e - waist).dot(ch.x * out)), 2.0)
		if c < bc: bc = c; best = a
	return [best, bc]
static func _hang(n: Vector3, ch: Basis, out: float) -> Vector3:
	var h := -ch.y + ch.x * out * 0.45 + ch.x.cross(ch.y) * 0.10; return (h - n * h.dot(n)).normalized()

## a round bar can be held from above, behind or below, and lie more or less on the slant in her hand: she takes it the way that keeps her wrist straight.
## Chosen once, as she reaches: (deg about the axis, lean)
func _round(b: Dictionary, side: String, g: Dictionary) -> Vector2:
	var most: float = g.get("turn", ROUND[g.kind]); var sd: String = "_" + side.to_lower(); var S: Vector3 = b["upperarm" + sd].origin; var E: Vector3 = b["lowerarm" + sd].origin; var best := Vector2(0.0, 1.0); var bc := INF
	var ch := (b["spine_03"] as Transform3D).basis.orthonormalized(); var l2 := E.distance_to(b["hand" + sd].origin)
	for lean: float in (LEANS if g.kind in ["bar", "stick"] else [1.0]):
		for i in 9:
			var t := (i - 4) / 4.0 * most; var x: Transform3D = grip.place(_turned(g, t, lean), side)
			var c: float = _elbow(S, x.origin, x.basis, S.distance_to(E), l2, ch, b["spine_02"].origin, -1.0 if side == "L" else 1.0)[1] + 0.15 * pow(deg_to_rad(t), 2.0) + LEAN_COST * pow(1.0 - lean, 2.0)
			if c < bc - 1e-6: bc = c; best = Vector2(t, lean)
			if most == 0.0: break
	return best
static func _turned(g: Dictionary, deg: float, lean: float) -> Dictionary:
	var w := g.duplicate(); w.lean = lean; w.palm = Basis((g.axis as Vector3).normalized(), deg_to_rad(deg)) * (g.palm as Vector3); return w

func _arm(b: Dictionary, side: String, to: Transform3D, w: float, turn: float, h: Dictionary, dt: float) -> void:
	var sd: String = "_" + side.to_lower(); var out := -1.0 if side == "L" else 1.0
	var ua: Transform3D = b["upperarm" + sd]; var la: Transform3D = b["lowerarm" + sd]; var hx: Transform3D = b["hand" + sd]
	var S := ua.origin; var E := la.origin; var W := hx.origin; var l1 := S.distance_to(E); var l2 := E.distance_to(W)
	var ch := (b["spine_03"] as Transform3D).basis.orthonormalized(); var ahead := -ch.x.cross(ch.y)
	# round the shoulder, not through her chest: direction and distance take their own ways
	var v0 := W - S; var v1 := to.origin - S; var q := Quaternion(v0.normalized(), v1.normalized()) if v0.normalized().dot(v1.normalized()) > -0.999 else Quaternion()
	var H := S + Basis(Quaternion.IDENTITY.slerp(q, w)) * v0.normalized() * lerpf(v0.length(), v1.length(), w)
	var hb := Basis(Quaternion(hx.basis.orthonormalized()).slerp(Quaternion(to.basis.orthonormalized()), turn))
	# a far reach takes the shoulder along
	var far := clampf(((H - S).length() / (l1 + l2) - 0.90) / 0.10, 0.0, 1.0)
	if far > 0.0:
		var d := (H - S).normalized() * GIRDLE * far * w; S += d; E += d; var cl: Transform3D = b["clavicle" + sd]; var t := (ua.origin - cl.origin).normalized()
		b["clavicle" + sd] = Transform3D(Basis(Quaternion(t, (S - cl.origin).normalized())) * cl.basis, cl.origin)
	# the elbow: hanging and a little out, turned about the line from shoulder to wrist by what is kindest to the wrist
	var n := (H - S).normalized(); var hang := _hang(n, ch, out)
	var mine := E - S; mine = mine - n * mine.dot(n)
	var dd := clampf((H - S).length(), 0.05, (l1 + l2) * REACH); var along := (l1 * l1 - l2 * l2 + dd * dd) / (2.0 * dd); var best: float = _elbow(S, H, hb, l1, l2, ch, (b["spine_02"] as Transform3D).origin, out)[0]
	h.sw = move_toward(h.sw, best, SWIVEL_RATE * dt) if h.has("on") else best
	h.on = true
	var side_v := Basis(n, h.sw) * hang
	if mine.length() > 0.01 and w < 1.0: var m := mine.normalized(); side_v = (Basis(Quaternion(m, side_v)) * m if w >= 0.999 else Basis(Quaternion.IDENTITY.slerp(Quaternion(m, side_v), smoothstep(0.0, 0.8, w))) * m) if m.dot(side_v) > -0.99 else side_v
	var pole := BM.anat_pole(S, H, S + n * along + side_v * 0.3, ch.x * out, ch.y, ahead, true)
	var ik: Dictionary = BM.two_bone(S, H, pole, l1, l2, REACH, 0.0, 142.0)
	var q1 := Quaternion((la.origin - ua.origin).normalized(), ((ik.mid as Vector3) - S).normalized()); var f0 := (Basis(q1) * (W - la.origin)).normalized()
	var q2 := Quaternion(f0, ((ik.eff as Vector3) - (ik.mid as Vector3)).normalized())
	b["upperarm" + sd] = Transform3D(Basis(q1) * ua.basis, S); b["lowerarm" + sd] = Transform3D(Basis(q2) * Basis(q1) * la.basis, ik.mid)
	var nx := Transform3D(hb, ik.eff); var carry := nx * Transform3D(hx.basis.orthonormalized(), hx.origin).affine_inverse(); b["hand" + sd] = nx
	for f in ["index_", "middle_", "ring_", "pinky_", "thumb_"]:
		for i in 3: var k: String = "%s0%d%s" % [f, i + 1, sd]; b[k] = carry * (b[k] as Transform3D)
	for k: String in palm: if k.ends_with(sd) and b.has(k): b[k] = carry * (b[k] as Transform3D)
	miss[side] = H.distance_to(ik.eff)

func _fingers(b: Dictionary, side: String, hand: Dictionary, w: float) -> void:
	if w <= 0.0: return
	var sd: String = "_" + side.to_lower(); var hx: Transform3D = b["hand" + sd]; var fr: Dictionary = grip.bones(hand)
	for k in fr:
		var x: Transform3D = fr[k]
		if side == "R": x = Transform3D(MIR * x.basis * MIR, MIR * x.origin)
		var was := hx.affine_inverse() * (b[k + sd] as Transform3D)
		b[k + sd] = hx * Transform3D(Basis(Quaternion(was.basis.orthonormalized()).slerp(Quaternion(x.basis.orthonormalized()), w)), was.origin.lerp(x.origin, w))
	# a hand that holds was tried with the palm at rest: what the free hand did with it goes as the fingers take hold
	for k: String in palm:
		if not (k.ends_with(sd) and b.has(k)): continue
		var p: Transform3D = palm[k]; var was := hx.affine_inverse() * (b[k] as Transform3D)
		b[k] = hx * Transform3D(Basis(Quaternion(was.basis.orthonormalized()).slerp(Quaternion(p.basis.orthonormalized()), w)), was.origin.lerp(p.origin, w))
