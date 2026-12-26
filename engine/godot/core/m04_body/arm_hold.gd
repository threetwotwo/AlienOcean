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
const ARRIVE := 0.80          # of the way's time: the wrist is there, the rest is for closing
const LEAVE := 0.30           # the hand is open enough to go
const ASIDE := {"bar": 0.050, "stick": 0.050, "pull": 0.040, "button": 0.030}      # m: so far before the thing she waits with an open hand
const NEAR_FAR := Vector2(0.75, 1.25)      # a short way is quicker, a long one slower
const REACH := 0.985          # of the straight arm; past 0.90 the shoulder comes along
const GIRDLE := 0.035         # m the shoulder may come along
const SWIVEL := 1.4           # rad to both sides of an elbow that hangs down and a little out
const SWIVEL_RATE := 3.0      # rad/s
const ROUND := {"bar": 60.0, "stick": 25.0, "pull": 40.0, "button": 0.0}      # deg: a round thing may be held turned about its axis by this much; the record can say its own ("turn")
const MIR := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))

var grip: RefCounted
var curves := {}
var now := {"L": {}, "R": {}}      # side -> {g, part, last, way: "there" | "hold" | "back", s, dur, close, sw}
var miss := {"L": 0.0, "R": 0.0}   # m between the wrist and where it should be: she can't reach that far
var known := {}                    # the holds worked out so far

func _init(bind: Dictionary) -> void:
	grip = HandGrip.new(bind)
	if FileAccess.file_exists(CURVES): curves = JSON.parse_string(FileAccess.get_file_as_string(CURVES))

func ready() -> bool: return grip.ok and not curves.is_empty()

func hold(side: String, g: Dictionary, part: Node3D = null) -> void:
	var h: Dictionary = now[side]
	if h.get("g") == g and h.get("part") == part and h.way != "back": return
	var key := str([g.kind, g.r, g.get("length"), g.get("waves"), g.get("top"), g.get("trigger")])
	if not known.has(key): known[key] = grip.close(g)
	now[side] = {"g": g, "part": part, "way": "there", "s": 0.0, "dur": 0.0, "close": known[key], "sw": h.get("sw", 0.0)}; _carry(now[side], h)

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

## the hand's angles on the way: as recorded, but ending on this thing instead of the recorded person's
func _hand(h: Dictionary) -> Dictionary:
	var c: Dictionary = h.close
	if h.way == "hold": return c
	var there: bool = h.way == "there"; var rec: Dictionary = curves[h.g.kind]["there" if there else "back"]; var s: float = h.s
	var on := smoothstep(0.55, 1.0, s) if there else 1.0 - smoothstep(0.0, 0.45, s); var end := 1.0 if there else 0.0
	if float(h.g.get("through", 0.0)) > 0.0: on = smoothstep(0.74, 1.0, s) if there else 1.0 - smoothstep(0.0, 0.26, s)
	var out := {"fingers": {}, "thumb": [], "kind": c.kind}
	for f in c.fingers:
		var a: Vector4 = c.fingers[f]; var r: Array = rec[f]
		var m := _at(r[0], s) + (a.y - _at(r[0], end)) * on; var p := _at(r[1], s) + (a.z - _at(r[1], end)) * on
		out.fingers[f] = Vector4(lerpf(a.x * 0.4, a.x, on), m, p, lerpf(p * 0.5, a.w, on))
	var open := [-14.0, 0.0, 6.0, 10.0, 12.0]
	for i in 5: out.thumb.append(lerpf(open[i], c.thumb[i], on))
	return out

## bones: her skeleton in the world, last pass; changed in place
func step(b: Dictionary, dt: float) -> void:
	for side in ["L", "R"]:
		var h: Dictionary = now[side]; var sd: String = "_" + side.to_lower()
		if h.is_empty(): continue
		if h.part != null and is_instance_valid(h.part): h.last = (h.part as Node3D).global_transform
		elif not h.has("last"): h.last = Transform3D.IDENTITY
		var g := world(h.g, h.last)
		if not h.has("turn"): h.turn = _round(b, side, g)
		g = _turned(g, h.turn); var to: Transform3D = grip.place(g, side); var hx: Transform3D = b["hand" + sd]; hx.basis = hx.basis.orthonormalized()
		if h.dur <= 0.0: h.dur = float(curves[h.g.kind].there.s) * clampf(hx.origin.distance_to(to.origin) / 0.40, NEAR_FAR.x, NEAR_FAR.y)
		if h.way != "hold":
			h.s += dt / h.dur * float(h.g.get("quick", 1.0))      # a control under way is touched in passing: the record may ask for a quicker hand
			if h.s >= 1.0:
				if h.way == "back": now[side] = {}; miss[side] = 0.0; continue
				h.way = "hold"; h.s = 1.0
		var w := 1.0; var turn := 1.0; var aside := 0.0; var fw := 1.0      # the wrist's share, its turn, m before the thing, the fingers' share
		if h.way == "there":
			w = lerpf(h.from, 1.0, _bell(h.s / ARRIVE)); turn = lerpf(h.turned, 1.0, _bell(h.s / (ARRIVE * 0.85))); fw = maxf(h.shaped, smoothstep(0.0, 0.35, h.s)); aside = 1.0 - smoothstep(0.50, ARRIVE + 0.02, h.s)
		elif h.way == "back":
			w = h.from * (1.0 - _bell((h.s - LEAVE) / (1.0 - LEAVE))); turn = w / maxf(h.from, 1e-6) * h.turned; fw = h.shaped * (1.0 - smoothstep(0.45, 1.0, h.s)); aside = smoothstep(LEAVE - 0.08, 0.65, h.s)
		# a grip in a window (the record's "through", metres): her fingers go in straight, along their own line, and only then she closes; the same way out
		var deep: float = h.g.get("through", 0.0)
		if deep > 0.0:
			if h.way == "there": w = lerpf(h.from, 1.0, _bell(h.s / 0.58)); turn = lerpf(h.turned, 1.0, _bell(h.s / 0.50)); aside = 1.0 - smoothstep(0.52, ARRIVE + 0.02, h.s)
			elif h.way == "back": w = h.from * (1.0 - _bell((h.s - 0.58) / 0.42)); turn = w / maxf(h.from, 1e-6) * h.turned; aside = smoothstep(0.22, 0.60, h.s)
		if h.way == "there": aside = minf(aside, lerpf(h.apart, 1.0, smoothstep(0.0, 0.40, h.s)))
		elif h.way == "back": aside = maxf(aside, h.apart)
		h.w = w; h.tn = turn; h.fw = fw; h.aside = aside; to.origin -= to.basis.y.normalized() * deep * aside if deep > 0.0 else (g.palm as Vector3).normalized() * float(ASIDE[h.g.kind]) * aside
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
		var c := 1.6 * bend * bend + 0.30 * a * a + 2.0 * pow(maxf(0.0, -roll), 2.0) + 300.0 * pow(maxf(0.0, 0.10 - (e - waist).dot(ch.x * out)), 2.0)
		if c < bc: bc = c; best = a
	return [best, bc]
static func _hang(n: Vector3, ch: Basis, out: float) -> Vector3:
	var h := -ch.y + ch.x * out * 0.45 + ch.x.cross(ch.y) * 0.10; return (h - n * h.dot(n)).normalized()

## a round bar can be held from above, behind or below: she takes it the way that keeps her wrist straight. Chosen once, as she reaches; deg about the axis
func _round(b: Dictionary, side: String, g: Dictionary) -> float:
	var most: float = g.get("turn", ROUND[g.kind]); var sd: String = "_" + side.to_lower(); var S: Vector3 = b["upperarm" + sd].origin; var E: Vector3 = b["lowerarm" + sd].origin; var best := 0.0; var bc := INF
	var ch := (b["spine_03"] as Transform3D).basis.orthonormalized(); var l2 := E.distance_to(b["hand" + sd].origin)
	for i in 9:
		var t := (i - 4) / 4.0 * most; var x: Transform3D = grip.place(_turned(g, t), side); var c: float = _elbow(S, x.origin, x.basis, S.distance_to(E), l2, ch, b["spine_02"].origin, -1.0 if side == "L" else 1.0)[1] + 0.15 * pow(deg_to_rad(t), 2.0)
		if c < bc - 1e-6: bc = c; best = t
		if most == 0.0: break
	return best
static func _turned(g: Dictionary, deg: float) -> Dictionary:
	if deg == 0.0: return g
	var w := g.duplicate(); w.palm = Basis((g.axis as Vector3).normalized(), deg_to_rad(deg)) * (g.palm as Vector3); return w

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
	miss[side] = H.distance_to(ik.eff)

func _fingers(b: Dictionary, side: String, hand: Dictionary, w: float) -> void:
	if w <= 0.0: return
	var sd: String = "_" + side.to_lower(); var hx: Transform3D = b["hand" + sd]; var fr: Dictionary = grip.bones(hand)
	for k in fr:
		var x: Transform3D = fr[k]
		if side == "R": x = Transform3D(MIR * x.basis * MIR, MIR * x.origin)
		var was := hx.affine_inverse() * (b[k + sd] as Transform3D)
		b[k + sd] = hx * Transform3D(Basis(Quaternion(was.basis.orthonormalized()).slerp(Quaternion(x.basis.orthonormalized()), w)), was.origin.lerp(x.origin, w))
