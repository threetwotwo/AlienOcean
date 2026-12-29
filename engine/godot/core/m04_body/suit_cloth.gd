## M04 Suit cloth 1.0.0 (26 Dec 2026): her baggy suit moves by itself. Gary: "keep the suit baggy, but make it absolutely robust and add cloth physics. Lore wise it's a comfortable insulation material".
## Over trunk, sleeves and trouser legs lies a net of knots (tools/girl_light/clothmap.py). Each knot is a small weight tied to the place where the cloth would lie if it were stiff: the water drags on it, its
## neighbours pull it along, the air trapped in the padding lifts it a little, on land it sags. Look/girl_light.gdshader lays the cloth smoothly over the knots.
## Why it can't break: a knot may never go farther from its place than the cloth has slack, nor deeper in than the padding is thick (the "max distance" and "backstop" of game cloth, NvCloth, Unreal), so the worst it can
## do is look stiff. And where two trouser legs, or shank and thigh of a folded knee, meet, each side ends at the plane between them, point by point in the shader: pads press flat, they never go through each other.
## Where she bends, the cloth has too much length: every knot knows how far its neighbours above and below have come together (`pleat`), and the shader lays folds across the limb there, in the crook of an
## elbow, behind a knee, at her waist (27 Dec 2026). Nothing says "elbow": it is the cloth's own shortening, so it holds for every pose.
## Her breath lies under it (28 Dec 2026, Gary: "Is the girl breathing?" .. "Add life to her"): her chest and belly swell by `lungs`, and the padding is carried out by them and falls back a moment later, by the same springs. Her
## bones alone moved her chest by some 6 mm, and 4 cm of padding on it lay still.
## One way only: her arms and legs move the cloth, the cloth never moves them. Last pass on the drawn pose, 60 steps a second whatever the picture does.
extends RefCounted
const SLACK := [0.004, 0.040]          # m a knot may leave its place: where the cloth sits tight, where it is loosest
const HOLD := [250.0, 105.0]            # 1/s2: where it sits tight, where it is loosest: jacket and trouser legs swing on slowly when she stops or turns, 1.6 times a second
const FIRM := 1.5                       # and so much stiffer again at the end of its slack
const DAMP := [14.0, 7.0]               # 1/s, the same two: thick padding swings back once or twice and rests, it does not wobble
const NEXT := 110.0                     # 1/s2 to each neighbour: a tug runs along the cloth
const FULL := 140.0                     # 1/s2: a ring keeps the air it holds, pressed on one side it swells on the other
const DRAG := [7.0, 0.8]               # m/s2: how hard water, or air, can hold the cloth back at most ...
const HALF := 0.9                       # m/s: ... and at what speed through it half of that: so a fast stroke fills the sleeve and never tears at it
const WEIGHT := [0.10, 0.38]           # share of a jolt of her limb that the cloth feels, in water and in air: on land the only thing that swings it, so more
const JOLT := 14.0                      # m/s2: more than this is softened
const LIFT := 0.8; const SAG := 1.8    # m/s2: trapped air in the water; its weight on land
const LEE := 1.6                        # m/s: the water close to her goes with her: of her speed u the cloth feels u / (1 + u / LEE)
const PRESS := 2.6                      # m/s2 at 1 m/s and faster: the stream lays the padding against her, so she is slim when she is fast
const STIR := 1.8                       # m/s2 at 1 m/s: ripples that run down the cloth in the stream
const PLEAT := [0.05, 0.12]              # s: how fast folds rise where she bends, how slowly they smooth out again
const GAP := 0.0015                     # m of air between two cloths that press together
## Her breath is in her RIBS, over the belt (Gary, 28 Dec, on the second film: "also expanding at the wrong spot"): rows 3 and 4 were taken for her belly, but they hang under the belt, which holds the jacket in. What swelled there was the loose hem
const LUNG := [[0.0060, 0.0030, 0.0040], [0.0220, 0.0190, 0.0100], [0.0240, 0.0210, 0.0110], [0.0030, 0.0030, 0.0030], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]      # m her jacket is carried out by a full breath at rest, row by row (collar, chest, the lowest ribs, then under the belt: loins, loose cloth, hem): before, at the sides, behind
const BELLY := [0.0, 0.15, 0.45, 0.85, 1.0, 1.0]      # ... how much of a row is her belly's, the rest is her chest's
const AXES := [["arm", "upperarm_l", "lowerarm_l", "hand_l"], ["arm", "upperarm_r", "lowerarm_r", "hand_r"], ["leg", "thigh_l", "calf_l", "foot_l"], ["leg", "thigh_r", "calf_r", "foot_r"]]

var ok := false; var usec := 0
var wild := false                               # a planted fault for tests/test_suit_cloth.gd: no end to a knot's way
var nu := 8; var nv := 6
var act := PackedInt32Array()                   # knots that move
var side := []                                  # knot -> its neighbours among the moving ones
var kj := []; var kw := []; var kp := []; var kn := []      # knot -> joints, their shares, its place and way out seen from each
var deep := PackedFloat32Array(); var most := PackedFloat32Array(); var row := PackedInt32Array(); var phase := PackedFloat32Array()
var used := {}                                  # joint -> number in _m
var d := PackedVector3Array(); var v := PackedVector3Array()      # how far a knot is from its place, and how fast that changes
var a0 := PackedVector3Array(); var av := PackedVector3Array()     # its place in the last picture, and how fast that went
var now_n := PackedVector3Array()               # the way out of the cloth at every knot in this picture
var hold := PackedFloat32Array(); var damp := PackedFloat32Array()
var pleat := PackedFloat32Array()               # share of its length the cloth has lost here
var beside := []                                # the moving knots left and right of it: a fold runs on round the limb and ends at its side
var pair := []; var gap0 := PackedFloat32Array()      # the two moving knots above and below, and how far apart they are in the made pose
var out := PackedVector4Array()                 # for the shader: how far every knot is from its place, and its pleat
var axis := PackedVector4Array()                # the way down of every row
var mid := PackedVector4Array()                 # the plane between the two legs, for every row of each leg
var fold := PackedVector4Array()                # the plane through a folded elbow or knee, and in fold2 how much it counts
var fold2 := PackedVector4Array()
var rest := {}; var len2 := {}
var lungs := Vector2.ZERO                       # chest, belly: 0 breathed out, 1 a full breath at rest, 2 and more after hard work (body_rig.gd lungs)
var swell := PackedVector2Array()                # knot -> how far her chest and her belly carry it out, m
var started := false; var ph := 0.0; var lee := Vector3.ZERO; var was := Vector3.ZERO

func _init(bind: Dictionary, r: Dictionary) -> void:
	if not bind.has("cloth"): return
	var c: Dictionary = bind.cloth; nu = c.nu; nv = c.nv; rest = r; var K: Array = c.knots; var at := {}
	for i in K.size():
		if K[i] == null or float(K[i].l) < 0.05: continue
		at[i] = act.size(); act.append(i)
	for i in act:
		var q: Dictionary = K[i]; var js := []; var ps := []; var ns := []; var p := Vector3(q.p[0], q.p[1], q.p[2]); var n := Vector3(q.n[0], q.n[1], q.n[2])
		for b in q.b:
			if not used.has(b): used[b] = used.size()
			js.append(used[b]); ps.append(p); ns.append(n)
		kj.append(js); kw.append(q.w); kp.append(p); kn.append(n); deep.append(float(q.i)); most.append(lerpf(SLACK[0], SLACK[1], float(q.l))); hold.append(lerpf(HOLD[0], HOLD[1], float(q.l))); damp.append(lerpf(DAMP[0], DAMP[1], float(q.l))); var s := i / (nu * nv); var j := (i / nu) % nv; var u := i % nu; row.append(s * nv + j); phase.append(u * 0.9 + s * 1.7 - j * 1.25)
		var near := []
		for t in [s * nu * nv + j * nu + (u + 1) % nu, s * nu * nv + j * nu + (u + nu - 1) % nu, i + nu if j < nv - 1 else -1, i - nu if j > 0 else -1]: if at.has(t): near.append(at[t])
		side.append(near); var ri: int = s * nu * nv + j * nu + (u + 1) % nu; var le: int = s * nu * nv + j * nu + (u + nu - 1) % nu; beside.append([at.get(ri, at[i]), at.get(le, at[i])])
		var below: int = at[i + nu] if j < nv - 1 and at.has(i + nu) else at[i]; var above: int = at[i - nu] if j > 0 and at.has(i - nu) else at[i]; pair.append([above, below]); var pa: Dictionary = K[act[above]]; var pb: Dictionary = K[act[below]]
		gap0.append(Vector3(pa.p[0], pa.p[1], pa.p[2]).distance_to(Vector3(pb.p[0], pb.p[1], pb.p[2])))
	for i in act.size():
		var at_row: int = row[i]; var n: Vector3 = kn[i]
		if at_row >= nv: swell.append(Vector2.ZERO); continue
		var L: Array = LUNG[at_row]; var q := n.x * n.x + n.z * n.z; var m := ((float(L[0]) if n.z < 0.0 else float(L[2])) * n.z * n.z + float(L[1]) * n.x * n.x) / maxf(q, 1e-4); swell.append(Vector2(m * (1.0 - BELLY[at_row]), m * BELLY[at_row]))
	av.resize(act.size()); v.resize(act.size()); a0.resize(act.size()); pleat.resize(act.size()); d.resize(act.size()); out.resize(5 * nu * nv); axis.resize(5 * nv); mid.resize(2 * nv); fold.resize(4); fold2.resize(4); ok = true

## the room she is in, when it moves with her (the ball of the small sub), else null: the cloth feels only how she moves in it, not how fast the ship is (as girl_hair.gd ride). Call before step, every picture
var _room = null
func ride(room) -> void:
	if room != null and _room != null and started:
		var x: Transform3D = (room as Transform3D) * (_room as Transform3D).affine_inverse(); var b := x.basis
		for i in a0.size(): a0[i] = x * a0[i]; d[i] = b * d[i]; v[i] = b * v[i]; if av[i] != Vector3.INF: av[i] = b * av[i]
		was = x * was; lee = b * lee
	_room = room

## m: joint -> Transform3D(made pose -> now, in the skeleton's space) for every joint in `used`; o: the skeleton's place in the world; bones: where the joints themselves are, in the skeleton's space.
## air: 0 in the water, 1 out of it. dt: s since the last picture, 0 = begin anew
func step(m: Array, o: Vector3, bones: Dictionary, air: float, dt: float) -> void:
	var t0 := Time.get_ticks_usec(); var n := act.size(); var A := PackedVector3Array(); A.resize(n); var N := PackedVector3Array(); N.resize(n)
	for i in n:
		var js: Array = kj[i]; var ws: Array = kw[i]; var p: Vector3 = kp[i]; var w: Vector3 = kn[i]; var a := Vector3.ZERO; var g := Vector3.ZERO
		for k in js.size(): var M: Transform3D = m[js[k]]; var f: float = ws[k]; a += (M * p) * f; g += (M.basis * w) * f
		N[i] = g.normalized(); A[i] = a + o + N[i] * swell[i].dot(lungs)
	now_n = N; var slow := 1.0 - exp(-dt / PLEAT[1]); var quick := 1.0 - exp(-dt / PLEAT[0])
	var own := PackedFloat32Array(); own.resize(n)
	for i in n: if gap0[i] > 0.02: own[i] = clampf(1.0 - A[pair[i][0]].distance_to(A[pair[i][1]]) / gap0[i], 0.0, 0.6)
	for i in n:
		var lost := maxf(own[i], 0.5 * maxf(own[beside[i][0]], own[beside[i][1]])); pleat[i] += (lost - pleat[i]) * (1.0 if not started or dt <= 1e-5 else quick if lost > pleat[i] else slow)
	if not started or A[0].distance_to(a0[0]) > 1.0:
		a0 = A; v.fill(Vector3.ZERO); d.fill(Vector3.ZERO); av.fill(Vector3.INF); started = true; lee = Vector3.ZERO; was = o
	elif dt > 1e-5:
		var left := minf(dt, 0.1); var k := maxi(1, ceili(left * 60.0 - 0.01)); var h := left / k; var body := (o - was) / left; was = o; var speed := body.length(); lee = lee.lerp(body * (1.0 - 1.0 / (1.0 + speed / LEE)), 1.0 - exp(-left / 0.15))
		var hard := lerpf(DRAG[0], DRAG[1], air); var up := Vector3(0, lerpf(LIFT, -SAG, air), 0); var stir := STIR * minf(speed, 1.6) * (1.0 - air); var heavy := lerpf(WEIGHT[0], WEIGHT[1], air); var flat := PRESS * smoothstep(0.4, 2.0, speed) * (1.0 - air)
		var push := PackedVector3Array(); push.resize(n)      # what her limbs' own way through the water does to the cloth: the same for all steps of this picture
		for i in n:
			var va := (A[i] - a0[i]) / left; var rel := lee - va; var acc := (va - av[i]) / left if av[i] != Vector3.INF else Vector3.ZERO; av[i] = va
			push[i] = rel * (hard / (HALF + rel.length())) - acc * (heavy / (1.0 + acc.length() / JOLT)) + up
		a0 = A
		for s in k:
			ph += h * (3.0 + 6.0 * minf(speed, 2.0)); var ring := PackedFloat32Array(); ring.resize(5 * nv); var cnt := PackedFloat32Array(); cnt.resize(5 * nv)
			for i in n: ring[row[i]] += d[i].dot(N[i]); cnt[row[i]] += 1.0
			var was_d := d.duplicate()
			for i in n:
				var e := was_d[i]; var nn := N[i]; var r := row[i]; var far: float = most[i]; var f := push[i] + nn * (stir * sin(ph + phase[i]) - flat - FULL * (ring[r] / cnt[r] + flat / hold[i]))
				for q in side[i]: f += (was_d[q] - e) * NEXT
				var K := hold[i] * (1.0 + FIRM * e.length_squared() / (far * far)); var w := (v[i] + (f - e * K) * h) / (1.0 + damp[i] * h + K * h * h); var to := e + w * h
				var g := to.dot(nn); if g < -deep[i] and not wild: to += nn * (-deep[i] - g)
				var l := to.length(); if l > far and not wild: to *= far / l
				v[i] = (to - e) / h; d[i] = to
	for i in n: var e := d[i] + N[i] * swell[i].dot(lungs); out[act[i]] = Vector4(e.x, e.y, e.z, pleat[i])
	_planes(bones); usec = Time.get_ticks_usec() - t0

## the way down of every row, the plane between the legs, the planes in folded elbows and knees; all in the skeleton's space
const ARM_L := 0.39; const LEG_TOP := 0.74; const LEG_LOW := 0.205
func _planes(b: Dictionary) -> void:
	var up: Vector3 = b["spine_02"] - b["pelvis"]; up = -up.normalized()
	for j in nv: axis[j] = Vector4(up.x, up.y, up.z, 0.0)
	var line := []
	for s in 4:
		var q: Array = AXES[s]; var a: Vector3 = b[q[1]]; var e: Vector3 = b[q[2]]; var w: Vector3 = b[q[3]]; var l1 := (e - a).length(); var l2 := (w - e).length(); var u1 := (e - a) / l1; var u2 := (w - e) / l2; line.append([a, e, w])
		for j in nv:
			var t := (j + 0.5) / nv * (ARM_L if s < 2 else LEG_TOP - LEG_LOW) - (0.0 if s < 2 else LEG_TOP - (rest[q[1]] as Transform3D).origin.y)
			var g := u1.lerp(u2, smoothstep(-0.05, 0.05, t - l1)).normalized(); axis[(s + 1) * nv + j] = Vector4(g.x, g.y, g.z, 0.0)
			if s >= 2: line.append(a + u1 * t if t < l1 else e + u2 * (t - l1))
		var way := (-u1 - u2); var bent := acos(clampf(u1.dot(u2), -1.0, 1.0)); var f := way.normalized() if way.length() > 1e-3 else -u1; fold[s] = Vector4(f.x, f.y, f.z, f.dot(e)); fold2[s] = Vector4(smoothstep(0.9, 1.5, bent), l1 if s < 2 else l1 + LEG_TOP - (rest[q[1]] as Transform3D).origin.y, 0, 0)
	var L := [line.slice(3, 3 + nv), line.slice(4 + nv, 4 + 2 * nv)]; var T := [line[2], line[3 + nv]]; var hips: Vector3 = b["thigh_l"] - b["thigh_r"]; hips = hips.normalized()
	for s in 2:
		var other: Array = T[1 - s]; var sg := 1.0 if s == 0 else -1.0
		for j in nv:
			var p: Vector3 = L[s][j]; var q1 := Geometry3D.get_closest_point_to_segment(p, other[0], other[1]); var q2 := Geometry3D.get_closest_point_to_segment(p, other[1], other[2]); var q := q1 if p.distance_squared_to(q1) < p.distance_squared_to(q2) else q2
			var g := p - q; var way := (g.normalized() + hips * sg * 0.25).normalized(); var m := (p + q) * 0.5; mid[s * nv + j] = Vector4(way.x, way.y, way.z, way.dot(m) + GAP)

## a kept moment put back (tools/girl_pose_film.gd)
func set_all(q: Array) -> void:
	var r: PackedFloat32Array = q[0]; var o: int = q[1]
	for w in 5:
		var a := PackedVector4Array(); a.resize([out, axis, mid, fold, fold2][w].size())
		for i in a.size(): a[i] = Vector4(r[o], r[o + 1], r[o + 2], r[o + 3]); o += 4
		match w:
			0: out = a
			1: axis = a
			2: mid = a
			3: fold = a
			4: fold2 = a
