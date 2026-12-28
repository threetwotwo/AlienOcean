## M04 Room for the suit 1.0.0 (25 Dec 2026). The rig moves a slim bare body (its lengths are the bare body's), the girl wears a padded suit, a jacket, a pack and a big head with headphones.
## ROOT of "lots of clipping" (Gary, 25 Dec): nobody told the pose how thick she is. Measured with tools/girl_light/clip.py: walking, her forearms stood 40 to 50 mm inside the jacket in 95 of 100
## poses; swimming, one leg 35 to 40 mm in the other. This is the last word on the pose: arms, hands and swimming legs turn outwards at shoulder, elbow and hip by the least that gives the suit its room,
## as a child in a snowsuit holds them. 
## An arm that the slim pose sends through her big head has to come out somewhere, and always on the same side, or a hand jumps from one side to the other between two pictures (the nearest way out did that,
## 40 cm in a tick). So every way out begins at a point deep on the other side of her (HEAD_POLE, TRUNK_POLE): a left arm comes out to the left and in front, wherever it went in. Sizes come from her mesh (tools/girl_light/room.py: girl_bind.json "room", girl_room.bin).
extends RefCounted

const SOFT := 0.008                              # m: she begins to give way this far before the cloths touch
const SOFT_HEAD := 0.130                         # ... and before her head, where strokes come by fast
const GIVE_HEAD := 0.012                         # m her sleeve may press in against chin or ear cup
const GIVE_UP := [0.0, 0.042, 0.022, 0.008]    # m of padding that may press together: the shoulder (unused), the upper arm by the armpit, its middle, the elbow
const GIVE_FORE := 0.003
const GIVE_LEG := [0.016, 0.008, 0.004]          # thighs touch at the top, that is how padded trousers sit
const STEPS := 9
const MORE := 1.4                                # each round goes a little farther than it must, or the last mm take for ever
const CALM := [28.0, 12.0]; const CALM_LAND := [55.0, 14.0]      # rad/s: how the room follows when the pose changes its mind (a hand that passes her chin): gives way at an arm's own speed, comes back slowly, never a jump
const MOST := 8.5                              # rad/s: no turn she gives is faster, wherever in a stroke a hard turn catches her sleeve (27 Dec 2026; 12 to 13 at some moments, an elbow 47 mm a tick)
const HURRY := 1.3                               # times CALM's first: how fast it follows, giving way or coming back, while what she gives now lets the arm press (it had given way to her head, and kept to that as the stroke went on it stood 28 mm in the baggy jacket)
const GATHERS := 130.0                           # rad/s2 it speeds up at most
const SPARE := 0.006                             # m of room more than it takes beside the trunk: she gives way for where the arm will be in a moment, where it is drawn is a few mm beside that
const WISH := 0.2                                # how much keeping well clear of her head counts beside a sleeve that really presses
const NONE := 0.0004                             # m: nobody sees less
const REACH := 0.10                             # m: what is farther apart than this cannot meet in one turn
const LOW := 0.12                                # m: an arm this close to the ground gives way along it, not into it
const FLAT := Vector2(0.015, 0.150)              # m: a hand whose palm lies this close to the ground stays as flat and as high as it was put; higher up it goes with its forearm
const LETS_GO := 7.0                             # 1/s: ... and that ends no faster, or her elbow jumps as she pushes off from the sand (57 mm in a tick)
const TIPS := 0.6                                # rad: so far her wrist bends back to keep her fingertips out of the ground
const ENDS := {"thumb_03_": 0.025, "index_03_": 0.025, "ring_03_": 0.025, "pinky_03_": 0.022}      # m: her other fingers' ends beyond their last joint
const ROUND := 0.010                             # m: and how thick they are there
const STILL := Vector2(0.03, 0.20)               # m/s: a wrist slower than this over the ground is one that rests, faster than that one that goes
const KEEP := 0.14                               # m: so far from where her suit would have it a palm that rests may be left behind
const COMES := 6.0                               # 1/s: how fast it comes after once it no longer rests
const STRAIGHT := 0.985                          # of her arm's length: no straighter while the ground has a say, or a mm at the wrist is 3 cm at the elbow
const ELBOW_UP := 0.05                           # m: so much her elbow leans away from the ground there: near the line from shoulder to wrist it would else flip from one side to the other
const STEEP := 0.35                              # so much of its way out must be along the ground, or it would have to go endlessly far
const FINGERS := ["index_", "middle_", "ring_", "pinky_", "thumb_"]
const SH_MAX := 1.5; const EL_MAX := 0.9         # rad: more than this is another pose, not room
const HEAD_POLE := Vector3(0.09, 1.47, 0.08)     # for the left arm, in the made pose (x to her right, y up, z behind her); the right arm's is its mirror
const TRUNK_POLE := Vector2(0.06, 0.03)          # x, z at every height
const THIGH_POLE := 0.05                         # m to the other side of the thigh's own middle

var ok := false
var rest := {}                                   # bone -> its frame in the made pose
var cell := 0.0125
var fld := []                                    # [data, origin, nx, ny, nz] trunk, head
var spine: Array = []; var sy0 := 0.0; var sdy := 0.02; var sw: Array = []
var arm := {}; var leg := {}                     # side -> [[bone, place in the bone's frame, radius, padding that may give, part (0 upper, 1 fore)]]
var usec := 0
const LEAD_MAX := 0.5                            # rad
var pace := CALM                                 # CALM, or on land, where her arms swing faster and shorter, CALM_LAND
var hop := false                                 # a planted fault for tests/test_suit_room.gd: what is asked is given at once
var arm_was := {}                                # side -> the turns of her arm, forearm and hand, each in the one before, as posed in the last picture
var held := {}                                   # side -> [turn of the arm, turn of the forearm against it, the speed of each] as last given, seen from her chest; "head" -> [turn, speed]
var last := {}                                   # the skeleton as last given
## what her arms may not go into: side -> [a point of the ground or rock by that hand, its normal], or none (actor_rig.gd). Her reflex lays a palm on the sand, but it knows a slim body: beside her big head and in her thick
## sleeves the arm gave way downwards, 28 cm into the sand (27 Dec 2026). Now it goes wide, and the palm stays where the sand is
var ground := {}
var blind := false                               # a planted fault for tests/test_suit_room.gd: she knows nothing of the ground
var flat := {}                                   # side -> how much of that holds now
var stays := {}                                  # side -> [her wrist as posed, as the room would have it, m along the ground it is held away from there]: a palm that rests keeps its place in the sand while she turns her head
var bent := {}                                   # side -> [m her wrist is lifted, rad it is bent back, how much her elbow heeds the ground] to keep hand and sleeve out of it

func _init(bind: Dictionary, path: String) -> void:
	if not bind.has("room") or not FileAccess.file_exists(path): return
	var r: Dictionary = bind.room; cell = r.cell; spine = r.spine; sy0 = r.spine_y0; sdy = r.spine_dy; sw = r.spine_w
	for b in bind.bones: var f: Dictionary = bind.bones[b]; rest[b] = Transform3D(Basis(_v(f.x), _v(f.y), _v(f.z)), _v(f.o))
	var all := FileAccess.get_file_as_bytes(path); var at := 0
	for k in ["trunk", "head"]: var n: Array = r[k].n; var size := int(n[0]) * int(n[1]) * int(n[2]) * 6; fld.append([all.slice(at, at + size), _v(r[k].o), int(n[0]), int(n[1]), int(n[2])]); at += size
	for s in ["l", "r"]:
		var a := []; var i := 0
		for q in r.balls["upperarm_" + s]: a.append(_ball("upperarm_" + s, q, GIVE_UP[i], 0)); i += 1
		for q in r.balls["lowerarm_" + s]: a.append(_ball("lowerarm_" + s, q, GIVE_FORE, 1))
		i = 0
		for q in r.balls["hand_" + s]: a.append(_ball(["hand_", "hand_", "hand_", "middle_02_", "middle_03_"][i] + s, q, 0.0 if i < 3 else 0.002, 1)); i += 1
		arm[s] = a; var l := []; i = 0
		for b in ["thigh_", "calf_", "foot_"]:
			for q in r.balls[b + s]: l.append(_ball(b + s, q, GIVE_LEG[mini(i, 2)], 0)); i += 1
		leg[s] = l
	ok = true

static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])
func _ball(b: String, q: Array, give: float, part: int) -> Array: return [b, (rest[b] as Transform3D).affine_inverse() * Vector3(q[0], q[1], q[2]), float(q[3]), give, part]

## how far a point of the made pose lies outside a field's surface, and the way out; far away or outside the box: INF
var _n := Vector3.ZERO
func _dist(f: Array, p: Vector3) -> float:
	var q: Vector3 = (p - (f[1] as Vector3)) / cell; var i := int(q.x + 0.5); var j := int(q.y + 0.5); var k := int(q.z + 0.5)
	if q.x < 0.0 or q.y < 0.0 or q.z < 0.0 or i >= f[2] or j >= f[3] or k >= f[4]: return INF
	var at: int = ((i * int(f[3]) + j) * int(f[4]) + k) * 6; var d: PackedByteArray = f[0]
	_n = Vector3(d.decode_s8(at + 2), d.decode_s8(at + 3), d.decode_s8(at + 4)) / 127.0
	return d.decode_s16(at) * 1e-4 + _n.dot((q - Vector3(i, j, k)) * cell)

## the least push, m, for a ball that has d metres to spare: nothing far off, soft over SOFT, all of it inside
static func _push(d: float, soft := SOFT) -> float: return 0.0 if d >= soft else (-d if d <= -soft else (soft - d) * (soft - d) / (4.0 * soft))

## the turn about a joint (axis times rad, in _w) that carries a point at arm r by push along n. A point close to the joint can't be carried far: it turns the arm less
var _w := Vector3.ZERO
func _turn(r: Vector3, n: Vector3, push: float) -> void:
	var to := r + n * push; var a := r.cross(to); var l := a.length(); if l < 1e-9: _w = Vector3.ZERO; return
	var rr := r.length_squared(); _w = a * (atan2(l, r.dot(to)) / l * rr / (rr + 0.010))
static func _q(w: Vector3) -> Quaternion:
	var g := w.length(); return Quaternion(w / g, g) if g > 1e-6 else Quaternion.IDENTITY

## the turn as axis times rad. Not get_axis(): so close to no turn at all that the axis is lost in rounding, it logs an error every tick
static func _w_of(q: Quaternion) -> Vector3:
	if q.w < 0.0: q = -q
	var v := Vector3(q.x, q.y, q.z); var l := v.length(); return v * (2.0 * atan2(l, q.w) / l) if l > 1e-6 else Vector3.ZERO
## what she gives, x (axis times rad), after what the pose asks, to: critically damped, so the arm has a speed of its own. Asked anew every picture, `to` hops about by some degrees from one to the next,
## and followed straight away her hands shook by up to 44 mm to and fro. Seen, 26 Dec 2026: "Do you see the girl jittering around when swimming"
func _calm(x: Vector3, v: Vector3, to: Vector3, dt: float, hurry := 0.0) -> Array:
	if hop: return [to, Vector3.ZERO]
	var w: float = lerpf(pace[0] if (to - x).dot(to) > 0.0 else pace[1], pace[0] * HURRY, hurry)
	var d := x - to; var j := (v + d * w) * dt; var e := exp(-w * dt); var nx := to + (d + j) * e; var nv := (v - j * w) * e
	# (an arm is a mass: asked to be far off from one picture to the next, it gathers speed, it does not have it. Her left hand was thrown 22 mm aside by her helmet as a stroke began in a hard turn)
	if (nv - v).length() > GATHERS * dt and nv.dot(nv - v) > 0.0: nv = v + (nv - v).limit_length(GATHERS * dt); nx = x + (v + nv) * 0.5 * dt
	if (nx - x).length() > MOST * dt: nv = nv.limit_length(MOST); nx = x + (nx - x).limit_length(MOST * dt)
	return [nx, nv]
static func _cap(q: Quaternion, most: float) -> Quaternion:
	return _q(_w_of(q).limit_length(most))

## her arm where it will be in as long as she takes to give way (2 / CALM s) if it goes on as it goes: room is asked for there, so that an arm that gives way at its own speed has given way in time
func _soon(bones: Dictionary, s: String, dt: float) -> Dictionary:
	var at: Transform3D = bones["spine_03"]; var to := at; var out := {}; var was: Array = arm_was.get(s, []); var now := []; var i := 0
	for b in ["upperarm_" + s, "lowerarm_" + s, "hand_" + s]:
		var x: Transform3D = at.affine_inverse() * (bones[b] as Transform3D); var q := x.basis.get_rotation_quaternion(); now.append(q); var y := x
		if dt > 1e-4 and was.size() == 3: y.basis = Basis(_q((_w_of(q * (was[i] as Quaternion).inverse()) * (2.0 / float(pace[0]) / dt)).limit_length(LEAD_MAX))) * x.basis
		at = bones[b]; to = to * y; out[b] = to; i += 1
	arm_was[s] = now; var hand := to * at.affine_inverse()      # (the fingers go with the hand)
	for q in arm[s]: if not out.has(q[0]): out[q[0]] = hand * (bones[q[0]] as Transform3D)
	return out

## bones: the rig's skeleton in the world (name -> Transform3D). on_land 0 to 1: feet that stand stay where they stand. Gives the same skeleton with room for the suit.
## dt: s since the last picture, 0 = begin anew.
func clear(bones: Dictionary, on_land := 0.0, dt := 0.0) -> Dictionary:
	if not ok or not bones.has("upperarm_l"): return bones
	var t0 := Time.get_ticks_usec(); var out := bones.duplicate(); pace = [lerpf(CALM[0], CALM_LAND[0], on_land), lerpf(CALM[1], CALM_LAND[1], on_land)]
	if on_land < 0.5: _legs(out, 1.0 - 2.0 * on_land)
	# the made pose seen from each spine joint and the head, so that the fields are asked where they were made
	var back: Array[Transform3D] = []
	for b in spine: back.append((rest[b] as Transform3D) * (bones[b] as Transform3D).affine_inverse())
	var hb: Transform3D = (rest["head"] as Transform3D) * (bones["head"] as Transform3D).affine_inverse()
	var st := {}; var across := (bones["pelvis"] as Transform3D).basis.x.normalized() * THIGH_POLE
	for s in arm:
		var soon := _soon(bones, s, dt); var c := PackedVector3Array(); for q in arm[s]: c.append((soon[q[0]] as Transform3D) * (q[1] as Vector3))
		st[s] = [(bones["upperarm_" + s] as Transform3D).origin, (soon["lowerarm_" + s] as Transform3D).origin, c, Quaternion.IDENTITY, Quaternion.IDENTITY, c.duplicate(), 0.0, Vector3.ZERO, 0.0, Vector3.ZERO, 0.0]      # shoulder, elbow, balls as posed, turn of the arm, turn of the forearm, balls now, m its hand can have moved so far
	var lc := []      # [middle, radius] of the thighs and the upper calves
	for s in leg:
		for k in 5: var q: Array = leg[s][k]; lc.append([(out[q[0]] as Transform3D) * (q[1] as Vector3), float(q[2])])
	# the ground under each arm: how high its balls may stand at least, never higher than the pose itself has them (a palm that rests is flatter than its ball)
	var low := {}
	for s in arm:
		if blind or not ground.has(s): continue
		var P: Vector3 = ground[s][0]; var N: Vector3 = ground[s][1]; var need := PackedFloat32Array(); var least := INF
		for i in arm[s].size(): var q: Array = arm[s][i]; var c: Vector3 = (bones[q[0]] as Transform3D) * (q[1] as Vector3); var h := (c - P).dot(N); need.append(minf(q[2], h)); if q[4] == 1: least = minf(least, h - float(q[2]))
		low[s] = [P, N, need, least]
	# who can meet whom: [side, ball, part, room it needs, field or null, the made pose seen from there, the way back, her head? (or the middle of a thigh ball), how far the arm may still move before it is worth asking again]
	var near := []; var maps := {}; var hw := hb.basis.transposed()
	for s in arm:
		var a: Array = st[s]
		for i in arm[s].size():
			var q: Array = arm[s][i]; var c: Vector3 = a[2][i]; var r: float = q[2] - q[3]
			var h := clampi(int(((back[1] * c).y - sy0) / sdy + 0.5), 0, sw.size() - 1); h = clampi(int((((_seen(maps, back, h)[0] as Transform3D) * c).y - sy0) / sdy + 0.5), 0, sw.size() - 1)
			var m: Array = _seen(maps, back, h)
			if i > 0: near.append([s, i, q[4], r + SPARE, fld[0], m[0], m[1], false, 0.0])
			near.append([s, i, q[4], float(q[2]) - (GIVE_HEAD if q[4] == 0 else float(q[3])), fld[1], hb, hw, true, 0.0])
			if q[4] == 1:
				for L in lc: if c.distance_to(L[0]) - r - float(L[1]) < REACH: near.append([s, i, 1, r + float(L[1]), null, hb, hw, L[0], 0.0])
	for step in STEPS:
		var hit := false
		for q in near:
			var a: Array = st[q[0]]
			if a[6] < q[8]: continue
			var c := _now(a, q[1], q[2]); var push := 0.0; var way := Vector3.ZERO; var soft_only := false
			if q[4] != null:
				var x: Transform3D = q[5]; var p := x * c; var d := _dist(q[4], p) - float(q[3]); var soft := SOFT_HEAD if q[7] else SOFT
				if d >= soft: q[8] = a[6] + minf(d, 0.10) - soft
				else:      # out along the line from the pole, as far as it takes
					var side := 1.0 if q[0] == "l" else -1.0; var pole := Vector3(HEAD_POLE.x * side, HEAD_POLE.y, HEAD_POLE.z) if q[7] else Vector3(TRUNK_POLE.x * side, p.y, TRUNK_POLE.y)
					var dir := (p - pole).normalized(); var gone := 0.0
					for go in 8:
						if d >= 0.0: break
						gone += maxf(-d, 0.002); d = _dist(q[4], p + dir * gone) - float(q[3])
					soft_only = gone <= 0.0 and q[7]; push = gone + _push(maxf(d, 0.0), soft); way = ((q[6] as Basis) * dir).normalized()
			else:
				var pole: Vector3 = (q[7] as Vector3) + across * (1.0 if q[0] == "l" else -1.0); way = c - (q[7] as Vector3); var gl := way.length(); var d := gl - float(q[3])
				if d >= SOFT: q[8] = a[6] + d - SOFT
				else:
					way = (c - pole).normalized(); var g := c - (q[7] as Vector3); var h := g.dot(way); var need: float = q[3]; push = maxf(0.0, -h + sqrt(maxf(0.0, h * h - g.length_squared() + need * need))) if d < 0.0 else 0.0; push += _push(maxf(d, 0.0))
			if push <= 1e-5: continue
			if push > NONE: hit = true
			if low.has(q[0]):
				var g: Array = low[q[0]]; var N: Vector3 = g[1]; var into := way.dot(N)
				if into < 0.0:
					var flat := way - N * into * (1.0 - smoothstep(0.0, LOW, (c - (g[0] as Vector3)).dot(N) - (g[2] as PackedFloat32Array)[q[1]])); var fl := flat.length()
					if fl > 1e-4: way = flat / fl; push /= maxf(fl, STEEP)
			var S: Vector3 = a[0]; var w := push * push * (WISH if soft_only else 1.0)      # what stands deepest counts most
			if q[2] == 0: _turn(c - S, way, push); a[7] += _w * w; a[8] += w
			else:
				_turn(c - S, way, push * 0.7); a[7] += _w * w; a[8] += w
				var el: Vector3 = S + (a[3] as Quaternion) * ((a[1] as Vector3) - S); _turn(c - el, way, push * 0.4); a[9] += _w * w; a[10] += w
		for s in low:
			var a: Array = st[s]; var g: Array = low[s]; var N: Vector3 = g[1]
			for i in range(1, arm[s].size()):
				var part: int = arm[s][i][4]; var c := _now(a, i, part); var push: float = (g[2] as PackedFloat32Array)[i] - (c - (g[0] as Vector3)).dot(N)
				if push <= NONE: continue
				hit = true; var S: Vector3 = a[0]; var w := push * push; _turn(c - S, N, push * (1.0 if part == 0 else 0.7)); a[7] += _w * w; a[8] += w
				if part == 1: var el: Vector3 = S + (a[3] as Quaternion) * ((a[1] as Vector3) - S); _turn(c - el, N, push * 0.4); a[9] += _w * w; a[10] += w
		if (st.l[5][8] as Vector3).distance_to(st.r[5][8]) < 0.5: hit = _hands(st, across.normalized()) or hit
		for s in arm:
			var a: Array = st[s]
			if a[8] > 0.0:
				var w: Vector3 = a[7] * MORE / float(a[8]); var t := _q(w); a[3] = t * (a[3] as Quaternion); a[4] = t * (a[4] as Quaternion); a[6] += w.length() * 0.6
				if a[10] > 0.0: w = a[9] * MORE / float(a[10]); a[4] = _q(w) * (a[4] as Quaternion); a[6] += w.length() * 0.35
				a[7] = Vector3.ZERO; a[8] = 0.0; a[9] = Vector3.ZERO; a[10] = 0.0
		if not hit: break
	for s in arm:
		var a: Array = st[s]; var S: Vector3 = a[0]; var R := _cap(a[3], SH_MAX)
		var bend := _cap((a[3] as Quaternion).inverse() * (a[4] as Quaternion), EL_MAX); var ch := (bones["spine_03"] as Transform3D).basis.get_rotation_quaternion()
		if dt > 0.0 and held.has(s):
			var h: Array = held[s]
			# how deep she would stand in jacket or head with what she gives now
			a[3] = _q(ch * (h[0] as Vector3)); a[4] = (a[3] as Quaternion) * _q(ch * (h[1] as Vector3)); var deep := -1.0
			for q in near: if q[0] == s and q[4] != null: deep = maxf(deep, float(q[3]) - _dist(q[4], (q[5] as Transform3D) * _now(a, q[1], q[2])))
			var hurry := smoothstep(-SPARE, 0.010 - SPARE, deep)
			var r := _calm(h[0], h[2], ch.inverse() * _w_of(R), dt, hurry); var b := _calm(h[1], h[3], ch.inverse() * _w_of(bend), dt, hurry); held[s] = [r[0], b[0], r[1], b[1]]
			R = _q(ch * (r[0] as Vector3)); bend = _q(ch * (b[0] as Vector3))
		else: held[s] = [ch.inverse() * _w_of(R), ch.inverse() * _w_of(bend), Vector3.ZERO, Vector3.ZERO]
		var F := R * bend
		# (what the ground did to her hand dies away also when her arm needs no room any more: cut off, her wrist fell 16 mm in one picture)
		var b0: Array = bent.get(s, [0.0, 0.0, 0.0]); var says: bool = low.has(s) and (float(b0[0]) > 1e-4 or float(b0[1]) > 1e-4 or float(b0[2]) > 1e-3 or stays.has(s) and ((stays[s] as Array)[2] as Vector3).length() > 1e-3)
		if R.get_angle() < 1e-5 and bend.get_angle() < 1e-5 and not says: flat.erase(s); bent.erase(s); stays.erase(s); continue
		var e0: Vector3 = (bones["lowerarm_" + s] as Transform3D).origin; var el: Vector3 = S + R * (e0 - S); var hang := Transform3D(Basis(F), el - F * e0); var up: Transform3D = out["upperarm_" + s]; out["upperarm_" + s] = Transform3D(Basis(R) * up.basis, S)
		for b in out: if (b as String).ends_with("_" + s) and ((b as String).begins_with("lowerarm_") or (b as String).begins_with("hand_") or _finger(b)): out[b] = hang * (out[b] as Transform3D)
		if low.has(s): _palm(out, bones, s, low[s], dt)
		else: flat.erase(s); bent.erase(s); stays.erase(s)
	_chin(out, dt)
	usec = Time.get_ticks_usec() - t0; last = out
	return out

## a palm on or just over the ground: as high over it and as flat as the pose had it, turned about the ground's normal with its forearm; elbow and shoulder follow the wrist
func _palm(out: Dictionary, bones: Dictionary, s: String, g: Array, dt: float) -> void:
	var P: Vector3 = g[0]; var N: Vector3 = g[1]; var hb := "hand_" + s; var was: Transform3D = bones[hb]; var now: Transform3D = out[hb]; var k := 1.0 - smoothstep(FLAT.x, FLAT.y, float(g[3])); if dt > 0.0 and flat.has(s): k = move_toward(float(flat[s]), k, LETS_GO * minf(1.0, 0.05 / maxf(absf((was.origin - now.origin).dot(N)), 0.001)) * dt)      # (the farther her wrist has to go, the slower)
	flat[s] = k
	var S: Vector3 = (out["upperarm_" + s] as Transform3D).origin; var E: Vector3 = (out["lowerarm_" + s] as Transform3D).origin; var W := now.origin; var to := W + N * ((was.origin - W).dot(N) * k)
	# where it rests it stays, unless she needs still more room
	var keep := Vector3.ZERO
	if stays.has(s) and dt > 0.0:
		var st: Array = stays[s]; var go: Vector3 = was.origin - (st[0] as Vector3); go -= N * go.dot(N); var r := k * (1.0 - smoothstep(STILL.x, STILL.y, go.length() / dt)); var slid: Vector3 = to - (st[1] as Vector3)
		keep = (st[2] as Vector3) - (slid - N * slid.dot(N)) * r; keep *= exp(-COMES * (1.0 - r) * dt); var side := W - (out["spine_03"] as Transform3D).origin; side = (side - N * side.dot(N)).normalized()
		keep = (keep - side * minf(keep.dot(side), 0.0)).limit_length(KEEP)
	stays[s] = [was.origin, to, keep]; to += keep
	var f0 := was.origin - (bones["lowerarm_" + s] as Transform3D).origin; var f1 := W - E; f0 -= N * f0.dot(N); f1 -= N * f1.dot(N); var turn := Quaternion.IDENTITY
	if f0.length() > 0.02 and f1.length() > 0.02: turn = Quaternion(N, f0.signed_angle_to(f1, N))
	var hand := now.basis.get_rotation_quaternion().slerp(turn * was.basis.get_rotation_quaternion(), k)
	# no palm, cuff or fingertip in the ground: her wrist is lifted, then bent back. At once, and given back slowly
	var hq := hand * now.basis.get_rotation_quaternion().inverse(); var up_ := 0.0; var deep := 0.0; var tips := []
	for i in range(4, arm[s].size()):
		var q: Array = arm[s][i]; if q[4] != 1: continue
		var c := (out[q[0]] as Transform3D) * (q[1] as Vector3) - W; var fore: bool = q[0] == "lowerarm_" + s; if fore and c.length() > 0.10: continue
		var r := c if fore else hq * c; var miss: float = (g[2] as PackedFloat32Array)[i] - (to + r - P).dot(N); var reach := (r - N * r.dot(N)).length()
		if fore or reach < 0.06: up_ = maxf(up_, miss)
		else: tips.append([miss, reach])
	# (the balls run along her middle finger; a hand that is tipped to one side has its first or last finger lower)
	var on := (out["middle_03_" + s] as Transform3D).origin - W; on = hq * on; on = (on - N * on.dot(N)).normalized()
	for f: String in ENDS:
		var e := Vector3(0, float(ENDS[f]) - ROUND, 0); var r := hq * ((out[f + s] as Transform3D) * e - W); var reach := r.dot(on)
		var miss := minf(ROUND, ((bones[f + s] as Transform3D) * e - P).dot(N)) - (to + r - P).dot(N)
		var w := smoothstep(0.03, 0.09, reach); up_ = maxf(up_, miss * (1.0 - w)); tips.append([miss * w, maxf(reach, 0.06)])      # (her thumb's end lies between: near the wrist lifting helps, far from it bending)
	var was_b: Array = bent.get(s, [0.0, 0.0, k]); up_ = maxf(up_, move_toward(float(was_b[0]), 0.0, 0.4 * dt)); to += N * up_
	for q in tips: deep = maxf(deep, (float(q[0]) - up_) / float(q[1]))
	deep = minf(maxf(deep, move_toward(float(was_b[1]), 0.0, 2.5 * dt)), TIPS); var say := move_toward(float(was_b[2]), maxf(k, minf(up_ / 0.02, 1.0)), LETS_GO * dt); bent[s] = [up_, deep, say]      # (say: how much her elbow heeds the ground)
	if deep > 0.0:
		var ahead := hq * ((out["middle_03_" + s] as Transform3D).origin - W); hq = Quaternion(ahead.cross(N).normalized(), deep) * hq; hand = hq * now.basis.get_rotation_quaternion()
	if k <= 0.0 and deep <= 0.0 and up_ <= 0.0 and say <= 0.0 and keep.length() < 1e-4: return
	# the arm to the new wrist, its elbow on the side where it was
	var a := S.distance_to(E); var b := E.distance_to(W); var most := (a + b) * lerpf(0.9998, STRAIGHT, say)
	var d := clampf(S.distance_to(to), absf(a - b) + 1e-4, most); var x := (to - S).normalized(); to = S + x * d; var y := (E - S) - x * (E - S).dot(x)
	y += (N - x * N.dot(x)) * ELBOW_UP * say; if y.length() < 1e-4: return
	var c := (a * a + d * d - b * b) / (2.0 * d); var el := S + x * c + y.normalized() * sqrt(maxf(a * a - c * c, 0.0))
	var up := Quaternion((E - S).normalized(), (el - S).normalized()); var fo := Quaternion((W - E).normalized(), (to - el).normalized())
	for bn: String in out:
		if not bn.ends_with("_" + s): continue
		var t: Transform3D = out[bn]
		if bn.begins_with("upperarm_"): out[bn] = Transform3D(Basis(up) * t.basis, S + up * (t.origin - S))
		elif bn.begins_with("lowerarm_"): out[bn] = Transform3D(Basis(fo) * t.basis, el + fo * (t.origin - E))
		elif bn == hb or _finger(bn): out[bn] = Transform3D(Basis(hq) * t.basis, to + hq * (t.origin - W))

## the made pose seen from a height of the trunk (its spine joints share by height), and the way back; each height is worked out once a picture
func _seen(maps: Dictionary, back: Array[Transform3D], h: int) -> Array:
	if maps.has(h): return maps[h]
	var w: Array = sw[h]; var m := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	for k in 4:
		var e: float = w[k]
		if e > 0.0: var x := back[k]; m.basis.x += x.basis.x * e; m.basis.y += x.basis.y * e; m.basis.z += x.basis.z * e; m.origin += x.origin * e
	maps[h] = [m, m.basis.transposed()]; return maps[h]

static func _finger(b: String) -> bool:
	for f in FINGERS: if b.begins_with(f): return true
	return false

func _now(a: Array, i: int, part: int) -> Vector3:
	var S: Vector3 = a[0]; var c: Vector3 = (a[2] as PackedVector3Array)[i]
	if part == 0: c = S + (a[3] as Quaternion) * (c - S)
	else: c = S + (a[3] as Quaternion) * ((a[1] as Vector3) - S) + (a[4] as Quaternion) * (c - (a[1] as Vector3))
	(a[5] as PackedVector3Array)[i] = c; return c

## what the arms could not make room for in time, her head does: it lifts its chin from the sleeve by up to CHIN rad
const CHIN := 0.30; const GIVE_CHIN := 0.002; const ON_HEAD := ["head", "jaw", "eye_l", "eye_r", "lid_l", "lid_r"]
func _chin(out: Dictionary, dt: float) -> void:
	var h: Transform3D = out["head"]; var R := Quaternion.IDENTITY; var back := (rest["head"] as Transform3D) * h.affine_inverse(); var balls := []
	for s in arm:
		for q in arm[s]:
			var c: Vector3 = (out[q[0]] as Transform3D) * (q[1] as Vector3); var r: float = float(q[2]) - (GIVE_CHIN if q[4] == 0 else minf(q[3], GIVE_CHIN)); if _dist(fld[1], back * c) - r < 0.03: balls.append([c, r])
	for step in 3:
		var sum := Vector3.ZERO; var ws := 0.0
		for b in balls:
			var c: Vector3 = h.origin + R.inverse() * ((b[0] as Vector3) - h.origin); var d := _dist(fld[1], back * c) - float(b[1]); if d >= 0.0: continue
			var n := R * (back.basis.transposed() * _n); _turn((b[0] as Vector3) - h.origin, n, -d); sum -= _w * d * d; ws += d * d
		if ws <= 0.0: break
		R = _q(sum / ws) * R
	R = _cap(R, CHIN); var ch := (out["spine_03"] as Transform3D).basis.get_rotation_quaternion(); var l: Array = [ch.inverse() * _w_of(R), Vector3.ZERO]
	if dt > 0.0 and held.has("head"): l = _calm(held["head"][0], held["head"][1], l[0], dt)
	held["head"] = l; R = _q(ch * (l[0] as Vector3)); if R.get_angle() < 1e-5: return
	var x := Transform3D(Basis(R), h.origin - R * h.origin)
	for b in ON_HEAD: if out.has(b): out[b] = x * (out[b] as Transform3D)

## one forearm and hand against the other: each gives way by half, the left one to the left (hands that pass through each other must not change their mind on which side they are)
func _hands(st: Dictionary, right: Vector3) -> bool:
	var hit := false; var A: Array = st["l"]; var B: Array = st["r"]; var n: int = arm["l"].size()
	for i in range(4, n): _now(A, i, 1); _now(B, i, 1)
	for i in range(5, n):
		for j in range(5, n):
			var a: Vector3 = A[5][i]; var b: Vector3 = B[5][j]; var g := a - b; var gl := g.length(); var need: float = float(arm["l"][i][2]) + float(arm["r"][j][2])
			if gl - need >= SOFT: continue
			var way := (g / maxf(gl, 1e-6) - right * 1.5).normalized(); var h := g.dot(way); var e := maxf(0.0, -h + sqrt(maxf(0.0, h * h - gl * gl + need * need))) if gl < need else 0.0; e = (e + _push(maxf(gl - need, 0.0))) * 0.5
			if e > NONE: hit = true
			for q in [[A, a, way], [B, b, -way]]:
				var x: Array = q[0]; var S: Vector3 = x[0]; var c: Vector3 = q[1]; var w := e * e; _turn(c - S, q[2], e * 0.7); x[7] += _w * w; x[8] += w
				var el: Vector3 = S + (x[3] as Quaternion) * ((x[1] as Vector3) - S); _turn(c - el, q[2], e * 0.4); x[9] += _w * w; x[10] += w
	return hit

## the two legs in the water: both hips open by the least that keeps the trousers and boots apart
func _legs(out: Dictionary, share: float) -> void:
	var H := {}; var c := {}; var R := {"l": Quaternion.IDENTITY, "r": Quaternion.IDENTITY}; var n: int = leg["l"].size()
	for s in leg:
		H[s] = (out["thigh_" + s] as Transform3D).origin; var p := PackedVector3Array(); for q in leg[s]: p.append((out[q[0]] as Transform3D) * (q[1] as Vector3))
		c[s] = p
	var near := []
	for i in n:
		for j in range(maxi(0, i - 4), mini(n, i + 5)):
			var least: float = float(leg.l[i][2]) + float(leg.r[j][2]) - maxf(float(leg.l[i][3]), float(leg.r[j][3])); if (c.l[i] as Vector3).distance_to(c.r[j]) < least + 0.03: near.append([i, j, least])
	for step in STEPS:
		var hit := false
		for q in near:
			var a: Vector3 = H.l + R.l * (c.l[q[0]] - H.l); var b: Vector3 = H.r + R.r * (c.r[q[1]] - H.r); var g := a - b; var gl := g.length(); var e := _push(gl - float(q[2]))
			if e <= 1e-5: continue
			if e > NONE: hit = true
			g /= maxf(gl, 1e-6); _turn(a - H.l, g, e * 0.5); R.l = _q(_w) * R.l; _turn(b - H.r, -g, e * 0.5); R.r = _q(_w) * R.r
		if not hit: break
	for s in leg:
		var q := Quaternion.IDENTITY.slerp(_cap(R[s], SH_MAX), share); if q.get_angle() < 1e-5: continue
		var x := Transform3D(Basis(q), H[s] - q * (H[s] as Vector3))
		for b in ["thigh_", "calf_", "foot_", "ball_"]: out[b + s] = x * (out[b + s] as Transform3D)

## For tests: how deep, m, the worst ball of arms and hands stands in trunk, head or thighs beyond the padding that may give, and one leg in the other
func worst(bones: Dictionary) -> Dictionary:
	var out := {"arms": 0.0, "legs": 0.0}; var back: Array[Transform3D] = []; var maps := {}
	for b in spine: back.append((rest[b] as Transform3D) * (bones[b] as Transform3D).affine_inverse())
	var hb: Transform3D = (rest["head"] as Transform3D) * (bones["head"] as Transform3D).affine_inverse()
	for s in arm:
		for i in arm[s].size():
			var q: Array = arm[s][i]; var c: Vector3 = (bones[q[0]] as Transform3D) * (q[1] as Vector3); var r: float = q[2] - q[3]; var h := clampi(int(((back[1] * c).y - sy0) / sdy + 0.5), 0, sw.size() - 1)
			if i > 0: out.arms = maxf(out.arms, r - _dist(fld[0], (_seen(maps, back, h)[0] as Transform3D) * c))
			out.arms = maxf(out.arms, float(q[2]) - (GIVE_HEAD if q[4] == 0 else float(q[3])) - _dist(fld[1], hb * c))
			if q[4] == 1:
				for l in leg:
					for k in 5: var t: Array = leg[l][k]; out.arms = maxf(out.arms, r + float(t[2]) - c.distance_to((bones[t[0]] as Transform3D) * (t[1] as Vector3)))
	for a in leg.l:
		for b in leg.r: out.legs = maxf(out.legs, float(a[2]) + float(b[2]) - maxf(float(a[3]), float(b[3])) - ((bones[a[0]] as Transform3D) * (a[1] as Vector3)).distance_to((bones[b[0]] as Transform3D) * (b[1] as Vector3)))
	return out
