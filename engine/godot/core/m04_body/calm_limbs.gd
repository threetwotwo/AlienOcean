## Calm limbs 1.0.0 (26 Dec 2026): no limb of the drawn girl jumps from one picture to the next.
## Her rules are many, and some of them switch (she lets go of the stick, a hand passes a rock, a boot leaves the ground): the pose is right before and right after, but a foot could be 6 cm
## farther in one tick. Gary: "Do you see the girl jittering around when swimming". What games do about it (inertialization, D. Bollo, Gears of War, GDC 2018): the limb goes on from where it was
## drawn, with the speed it had, and what it is off from the new pose dies away. A limb that moves evenly, however fast, is left as it is.
## On land the legs are left alone (a boot that stands must not slide); the arms are not.
## Prior work: tools/mocap clips change over the same way (people_walk.gd oq, ow); this one works on the finished pose, whoever made it.
extends RefCounted
const FREE := 3.0          # deg out of line in a tick: less is nobody's jump
const HARD := 24000.0      # deg/s2: a limb may start and stop this hard by itself
const THIGH := 0.5         # share of that for a thigh: it carries the whole leg, 5 deg there are 6 cm at the boot
const HL := 0.045          # s: half life of what is left
const CHAINS := [["spine_03", "upperarm_", "lowerarm_", "hand_"], ["pelvis", "thigh_", "calf_", "foot_"]]
var was := {}              # bone -> [turn against its parent as posed, turn as drawn, step as drawn (axis times rad), what is off, its speed, step as posed]
var caught := 0            # jumps taken so far

static func _w(q: Quaternion) -> Vector3:
	if q.w < 0.0: q = -q
	var v := Vector3(q.x, q.y, q.z); var l := v.length(); return v * (2.0 * atan2(l, q.w) / l) if l > 1e-6 else Vector3.ZERO
static func _q(w: Vector3) -> Quaternion:
	var g := w.length(); return Quaternion(w / g, g) if g > 1e-6 else Quaternion.IDENTITY

## bones: the skeleton in the world; dt: s since the last picture, 0 = begin anew. Gives the same skeleton, its limbs without jumps
func step(bones: Dictionary, on_land: float, dt: float) -> Dictionary:
	if dt <= 1e-4: was.clear(); hips = []; return bones
	var out := bones; var y := 2.0 * 0.69314718 / HL; var e := exp(-y * dt); var most := deg_to_rad(maxf(FREE, HARD * dt * dt))
	var bowed := _hips(bones, on_land, dt, y, e)
	if bowed != Transform3D.IDENTITY:
		out = bones.duplicate(); var p0: Transform3D = bones["pelvis"]; out["pelvis"] = bowed * p0      # (her lower spine shares it out)
		for i in 2:
			var b: String = ["spine_01", "spine_02"][i]
			if bones.has(b): var part := Transform3D.IDENTITY.interpolate_with(bowed, [0.67, 0.33][i]); var x: Transform3D = bones[b]; out[b] = part * x
	for c in CHAINS:
		for s in ["l", "r"]:
			if not bones.has(c[1] + s): continue
			# as posed: each joint's turn, the step it made, and if one of them has jumped. They are taken over together: bent elbow and turned shoulder carry a hand evenly only as one
			var up0: Transform3D = bones[c[0]]; var ls := []; var qs := []; var gos := []; var jumped := false
			for i in range(1, 4):
				var b: String = c[i] + s; var x0: Transform3D = bones[b]; var l := up0.affine_inverse() * x0; var q := l.basis.get_rotation_quaternion(); ls.append(l); qs.append(q); up0 = x0
				if was.has(b):
					var h: Array = was[b]; var go := _w(q * (h[0] as Quaternion).inverse()); gos.append(go)
					if (h[5] as Vector3).is_finite() and (go - (h[5] as Vector3)).length() > most * (THIGH if i == 1 and c[0] == "pelvis" else 1.0 + 1.5 * on_land): jumped = true
				else: gos.append(Vector3.ZERO)
			jumped = (jumped or hips_jumped and c[0] == "pelvis") and (c[0] == "spine_03" or on_land < 0.5) and was.has(c[3] + s)
			if jumped: caught += 1
			var up: Transform3D = out[c[0]]; var moved: bool = not is_same(out, bones) and c[0] == "pelvis" and bowed != Transform3D.IDENTITY
			for i in range(1, 4):
				var b: String = c[i] + s; var q: Quaternion = qs[i - 1]; var go: Vector3 = gos[i - 1]; var l: Transform3D = ls[i - 1]
				if not was.has(b): was[b] = [q, q, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; up = up * ls[i - 1]; continue
				var h: Array = was[b]; var off: Vector3 = h[3]; var v: Vector3 = h[4]
				if jumped: off = _w(_q(h[2]) * (h[1] as Quaternion) * q.inverse()); v = Vector3.ZERO; go = Vector3(NAN, 0, 0)      # (the tick of a jump tells nothing of the limb's own way)
				else:
					if not (h[5] as Vector3).is_finite(): v = ((h[2] as Vector3) - go) / dt      # (the one after it shows the new pose's own speed: she comes over to that too)
					var j := (v + off * y) * dt; off = (off + j) * e; v = (v - j * y) * e
				var d := _q(off) * q; was[b] = [q, d, _w(d * (h[1] as Quaternion).inverse()), off, v, go]; moved = moved or off.length_squared() > 1e-10
				var x0: Transform3D = bones[b]; var x := up * Transform3D(Basis(_q(off)) * l.basis, l.origin); up = x
				if moved:
					if is_same(out, bones): out = bones.duplicate()
					out[b] = x
					if i == 3:
						var by := x * x0.affine_inverse()
						for f in bones: if (f as String).ends_with("_" + s) and (_finger(f) if c[0] == "spine_03" else (f as String).begins_with("ball_")): out[f] = by * (bones[f] as Transform3D)
	return out

## her hips against her chest, the same way: gives the move, in the world, that takes the posed hips to the drawn ones
const HIPS := Vector2(0.004, 1.2)      # m, deg out of line in a tick (at 60 a second)
var hips := []; var hips_jumped := false      # [place, turn, step of each, what is off, its speed; seen from her chest]
func _hips(bones: Dictionary, on_land: float, dt: float, y: float, e: float) -> Transform3D:
	hips_jumped = false
	if not bones.has("pelvis"): return Transform3D.IDENTITY
	var ch: Transform3D = bones["spine_03"]; var l := ch.affine_inverse() * (bones["pelvis"] as Transform3D); var q := l.basis.get_rotation_quaternion(); var p := l.origin
	if hips.is_empty(): hips = [p, q, Vector3.ZERO, Vector3.ZERO, p, q, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]; return Transform3D.IDENTITY
	var h := hips; var gp: Vector3 = p - h[0]; var gq := _w(q * (h[1] as Quaternion).inverse()); var k := maxf(1.0, dt * dt * 3600.0)
	var op: Vector3 = h[8]; var oq: Vector3 = h[9]; var vp: Vector3 = h[10]; var vq: Vector3 = h[11]; var sp := gp; var sq := gq
	if on_land < 0.5 and (h[2] as Vector3).is_finite() and ((gp - (h[2] as Vector3)).length() > HIPS.x * k or (gq - (h[3] as Vector3)).length() > deg_to_rad(HIPS.y) * k):
		hips_jumped = true; op = (h[4] as Vector3) + (h[6] as Vector3) - p; oq = _w(_q(h[7]) * (h[5] as Quaternion) * q.inverse()); vp = Vector3.ZERO; vq = Vector3.ZERO; sp = Vector3(NAN, 0, 0); sq = Vector3.ZERO
	else:
		if not (h[2] as Vector3).is_finite(): vp = ((h[6] as Vector3) - gp) / dt; vq = ((h[7] as Vector3) - gq) / dt
		var j := (vp + op * y) * dt; op = (op + j) * e; vp = (vp - j * y) * e; j = (vq + oq * y) * dt; oq = (oq + j) * e; vq = (vq - j * y) * e
	var dp := p + op; var dq := _q(oq) * q; hips = [p, q, sp, sq, dp, dq, dp - (h[4] as Vector3), _w(dq * (h[5] as Quaternion).inverse()), op, oq, vp, vq]
	if op.length_squared() < 1e-10 and oq.length_squared() < 1e-10: return Transform3D.IDENTITY
	return ch * Transform3D(Basis(_q(oq)) * l.basis, dp) * (bones["pelvis"] as Transform3D).affine_inverse()

static func _finger(b: String) -> bool:
	for f in ["index_", "middle_", "ring_", "pinky_", "thumb_"]: if b.begins_with(f): return true
	return false
