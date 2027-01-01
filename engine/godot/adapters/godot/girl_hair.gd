## The girl's hair, built to move (25 Dec 2026). Some eighty real locks (tools/girl_light/locks.py), each a closed body, plus one combed crown. 26 guide chains of four joints carry them all (tools/girl_light/guides.py, 29 Dec 2026):
## a lock follows the chains it lies between, so neighbours move together. With a chain for every lock each swung on its own, and they cut through one another.
## Every joint is a small weight in the water: the water drags on it, the lock's own shape pulls it back, and it may not go through her head, neck, collar, shoulders, ear cups or pack.
## So hanging still the ends drift with the swell, on a turn they swing after the head, and in a swim they stream back over her neck. Nothing here is a clip: it follows from her motion.
## Its skeleton hangs on the head bone: girl_model.gd calls step() once per physics tick with the head's place and the neck and pack she has now.
extends Node3D

const DIR := "res://assets/girl/hair/"
var dir := DIR              # tools/girl_hair_pose.gd looks elsewhere for a key picture's own shape
const NJ := 4
## how the water holds a joint, 1/s: hair is light against the water it drags along, so it creeps back into shape rather than swinging like a spring
const DRAG := 18.0; const DRAG_V := 1.0
## how strongly a lock keeps its shape, 1/s2, from the first free joint to its end; share of the shape held against the head itself (the rest against the joint before)
const HOLD := [510.0, 300.0, 198.0, 138.0]; const TO_HEAD := [1.0, 0.65, 0.42, 0.28]
## the water close behind her head travels with her: of her speed u the hair feels u / (1 + u / LEE). That water takes LEE_T seconds to get going, and to come to rest: it carries the hair on a little when she stops
const LEE := 1.5; const LEE_T := [0.25, 0.08]
const FLOAT_UP := 1.0       # m/s2: hair is a little lighter than water
const SWELL := 0.05         # m/s: the water's own slow stir round her head
const FLUTTER := 0.065        # share of her speed that comes back as eddies behind her head
const SKIN := 0.010          # m: half a lock
## out of the water: air hardly holds a lock back (it moves with her head, AIR_ALONG of it), nothing carries its weight, and it swings a little
const AIR_ALONG := 0.92; const AIR_DRAG := 11.0; const AIR_WEIGHT := 2.6; const AIR_CARRY := [0.5, 0.88]      # share of a jolt of her head a lock goes along with at once: long ones, fringe and crown
var air := 0.0               # 0 under water, 1 her head is in the air (girl_model.gd)
var far := PackedByteArray() # 1 = a lock that cannot reach neck, back or arms

var skel := Skeleton3D.new()
var mi: Array[MeshInstance3D] = []
var mat := ShaderMaterial.new()
var n := 0                                  # locks
var rest := PackedVector3Array()            # n * (NJ+1) places in the skeleton's rest space
var seg := PackedVector3Array()             # the way from one joint to the next, rest
var len_ := PackedFloat32Array()
var stiff := PackedFloat32Array()
var low := PackedFloat32Array()             # how deep inside the head's form a joint may lie (as it was made)
var low_cup := PackedFloat32Array()         # how near to its ear cup a joint may come (as it was made)
var grip := PackedFloat32Array()            # how firmly the ear cup above it holds a joint (GRIP)
var wide := PackedFloat32Array()
var over := PackedFloat32Array()             # how much hair lies between a lock and her neck and back: it keeps that far off, or in a swim all rows were pressed into one place and came out of one another
var p := PackedVector3Array(); var v := PackedVector3Array()
var phase := PackedFloat32Array()
var head_rest := Transform3D()              # the head bone's rest frame in her skeleton
var t := 0.0
var started := false
var last := Transform3D()
var usec := 0

## her head without hair, in the skeleton's rest space: middle and half sizes (a little inside the scalp)
const HEAD_C := Vector3(0, 1.440, 0.0); const HEAD_R := Vector3(0.140, 0.165, 0.140)
const ROUND := 0.25      # how fast an end caught behind an ear cup slides round it, a share of the way each tick
const CUP := Vector3(0.177, 1.400, -0.008); const CUP_R := 0.062; const CUP_H := 0.031      # an ear cup is a disc: its middle (hers on the left is the same, mirrored), how far to its rim, half as thick as it is
const GRIP := 0.3      # what is made under an ear cup is held there by its pad, as hair is; the part of the lock above it gives a little: this share of the way back each tick. Until 29 Dec 2026 ends slid out from under the cups, forward over her cheek
const TIE := [0.8, 1.3]      # two guides beside each other come no nearer and go no farther apart than this, a share of how far they were made: hair is a mat, and where one guide ran over the next all locks between them cut each other
var tie_a := PackedInt32Array(); var tie_b := PackedInt32Array(); var tie_l := PackedFloat32Array()
const BEND := 1.2      # so far a guide bends at a joint, radians: hair lies up to 5 cm beside it, and round a sharper bend that would fold into itself
const WIDE := [0.30, 0.022]      # a broad lock keeps its middle line this much of its breadth from the rim, at most so far (m): what is left its own points feel (look/girl_hair.gdshader)

static func available() -> bool: return ResourceLoader.exists(DIR + "girl_hair_0.res") and FileAccess.file_exists(DIR + "girl_hair.json")
func load_from(rest_head: Transform3D) -> void:
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "girl_hair.json")); setup(rest_head, j); _rooms(j); mat.shader = load("res://look/girl_hair.gdshader")
	for i in 3: add_mesh(CornerOrder.mesh(load(dir + "girl_hair_%d.res" % i)), [0.0, 4.5, 11.0][i], [4.5, 11.0, 40.0][i])
	var box := mi[0].mesh.get_aabb()      # one box for the three sizes, or none is drawn at some distance where they change (girl_model.gd _one_box)
	for x in mi: box = box.merge(x.mesh.get_aabb())
	for x in mi: x.custom_aabb = box

## what a lock can touch, for the shader (look/girl_hair.gdshader touched): four small rooms of numbers from tools/girl_light/touch.py. Built once, however many girls there are
static var _kept := {}
func _rooms(j: Dictionary) -> void:
	if not j.has("touch") or OS.get_environment("AO_HAIR_TOUCH") == "0": return
	if not _kept.has(dir):
		var b := FileAccess.get_file_as_bytes(dir + "girl_touch.bin"); var o := 0; var l := []
		for q in j.touch:
			var n := Vector3i(int(q.n[0]), int(q.n[1]), int(q.n[2])); var im: Array[Image] = []; var one := n.x * n.y * 4
			for z in n.z: im.append(Image.create_from_data(n.x, n.y, false, Image.FORMAT_RGBA8, b.slice(o, o + one))); o += one
			var t3 := ImageTexture3D.new(); t3.create(Image.FORMAT_RGBA8, n.x, n.y, n.z, false, im); l.append(t3)
		_kept[dir] = l
	for i in j.touch.size():
		var q: Dictionary = j.touch[i]; var k: String = q.name; mat.set_shader_parameter("room_" + k, _kept[dir][i]); mat.set_shader_parameter(k + "_at", Vector3(q.at[0], q.at[1], q.at[2])); mat.set_shader_parameter(k + "_size", Vector3(q.size[0], q.size[1], q.size[2]))
	feels = true
var feels := false
## where her chest, neck, shoulders and sleeves are now, seen from her head. chest, neck, arms: from how she was made to the world, two for each arm, the left first (girl_model.gd _shoulders); sleeves: [from, to, radius] in the world
const MIRROR := Transform3D(Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)), Vector3.ZERO)
func touches(chest: Transform3D, neck: Transform3D, arms: Array, sleeves: Array) -> void:
	if not feels: return
	var x := skel.global_transform; var inv := x.affine_inverse(); var a := PackedVector4Array(); var b := PackedVector3Array()
	for z in sleeves: var p0: Vector3 = inv * z[0]; a.append(Vector4(p0.x, p0.y, p0.z, z[2])); b.append(inv * z[1])
	mat.set_shader_parameter("to_chest", chest.affine_inverse() * x); mat.set_shader_parameter("to_neck", neck.affine_inverse() * x); var to := []
	for i in arms.size(): to.append(Projection((MIRROR if i > 1 else Transform3D.IDENTITY) * (arms[i] as Transform3D).affine_inverse() * x))
	mat.set_shader_parameter("to_arm", to); mat.set_shader_parameter("sleeve_a", a); mat.set_shader_parameter("sleeve_b", b); mat.set_shader_parameter("touch_on", 1.0)

func setup(rest_head: Transform3D, m: Dictionary) -> void:
	head_rest = rest_head; add_child(skel)
	skel.add_bone("root"); var nn: int = m.locks.size(); n = nn
	for i in n:
		var l: Dictionary = m.locks[i]
		for j in NJ + 1: rest.append(Vector3(l.j[j][0], l.j[j][1], l.j[j][2]))
		far.append(1 if float(l.j[NJ][1]) > 1.42 else 0); stiff.append(l.stiff); var e_: Array = l.j[NJ]; phase.append(1.6 * atan2(e_[0], e_[2]) + 9.0 * float(e_[1]))      # the water's stir runs round her head as a wave: neighbours feel nearly the same
		wide.append(minf(float(l.get("w", 0.05)) * WIDE[0], WIDE[1])); over.append(0.0); for z in l.get("over", [0.0, 0.0, 0.0, 0.0]): over.append(float(z))
		for j in NJ:
			var a := rest[i * (NJ + 1) + j]; var b := rest[i * (NJ + 1) + j + 1]; seg.append(b - a); len_.append((b - a).length())
			skel.add_bone("h%d_%d" % [i, j]); skel.set_bone_rest(1 + i * NJ + j, Transform3D(Basis(), a)); skel.set_bone_pose_position(1 + i * NJ + j, a)
	for q in rest: low.append(minf(1.0, _level(q))); low_cup.append(minf(SKIN, _cup(q, 0.0)))
	grip.resize(rest.size())
	for i in n:
		var on := false
		for j in range(NJ, 0, -1):
			var q := rest[i * (NJ + 1) + j]; var under := absf(q.x) < CUP.x and Vector2(q.y - CUP.y, q.z - CUP.z).length() < CUP_R - 0.006; on = on or under; grip[i * (NJ + 1) + j] = 1.0 if under else GRIP if on else 0.0
	p = rest.duplicate(); v.resize(p.size())
	for i in rest.size(): beside.append(PackedInt32Array())
	for i in n - 1:
		if int(m.locks[i].get("kind", 0)) != int(m.locks[i + 1].get("kind", 0)) or stiff[i] != stiff[i + 1] or m.locks[i].has("lock"): continue
		for j in range(1, NJ + 1):
			for j2 in range(maxi(1, j - 1), mini(NJ, j + 1) + 1):
				var q := i * (NJ + 1) + j; var k := (i + 1) * (NJ + 1) + j2; tie_a.append(q); tie_b.append(k); tie_l.append(rest[q].distance_to(rest[k]))
				if j == j2: beside[q].append(k); beside[k].append(q)
	for i in n:
		for j in range(1, NJ + 1):
			var q := i * (NJ + 1) + j; if beside[q].is_empty(): continue
			beside[q].append(q - 1); if j < NJ: beside[q].append(q + 1)

## how far a place is from the nearer ear cup, minus = in it
static func _cup(q: Vector3, more: float) -> float: return maxf(absf(absf(q.x) - CUP.x) - CUP_H, Vector2(q.y - CUP.y, q.z - CUP.z).length() - CUP_R - more)
static func _level(q: Vector3) -> float: return ((q - HEAD_C) / (HEAD_R + Vector3.ONE * SKIN)).length()

func add_mesh(m: Mesh, near: float, far: float) -> void:
	var x := MeshInstance3D.new(); x.mesh = m; var sk := Skin.new(); sk.add_bind(0, Transform3D())
	for i in n:
		for j in NJ: sk.add_bind(1 + i * NJ + j, Transform3D(Basis(), -rest[i * (NJ + 1) + j]))
	x.skin = sk; x.material_override = mat; x.visibility_range_begin = near; x.visibility_range_end = far; x.extra_cull_margin = 0.4; skel.add_child(x); x.skeleton = x.get_path_to(skel); mi.append(x)

## the room her head is in, when it moves with her (the ball of the small sub), else null: its air goes along, so her hair feels only how she moves in it, not how fast the ship is. Call before step, every picture
var _room = null
func ride(room) -> void:
	if room != null and _room != null and started:
		var m: Transform3D = (room as Transform3D) * (_room as Transform3D).affine_inverse(); var b := m.basis
		for i in p.size(): p[i] = m * p[i]; v[i] = b * v[i]
		last = m * last; _lee = b * _lee; _vh = b * _vh
		if _hc != Vector3.INF: _hc = m * _hc
	_room = room

## head: the head bone now, in the world. neck: [from, to, radius] capsules in the world (neck, collar, shoulders, pack) no lock goes through. flow: the water's own current, m/s
func step(head: Transform3D, solids: Array, dt: float, flow := Vector3.ZERO) -> void:
	var t0 := Time.get_ticks_usec(); var x := head * head_rest.affine_inverse()
	if not started or x.origin.distance_to(last.origin) > 1.0:
		for i in p.size(): p[i] = x * rest[i]; v[i] = Vector3.ZERO
		started = true; last = x; _hc = Vector3.INF; _lee = Vector3.ZERO; _vh = Vector3.ZERO
	var left := minf(dt, 0.1); var k := maxi(1, ceili(left * 60.0 - 0.01)); var h := left / k
	for s in k: _tick(last.interpolate_with(x, float(s + 1) / k), solids, h, flow)
	last = x; _pose(x); usec = Time.get_ticks_usec() - t0

func _tick(x: Transform3D, solids: Array, h: float, flow: Vector3) -> void:
	t += h; var b := x.basis; var inv := x.affine_inverse(); var vh := (x.origin + b * HEAD_C - _hc) / h if _hc != Vector3.INF else Vector3.ZERO; _hc = x.origin + b * HEAD_C
	var u := minf(vh.length(), 4.0); var lt := vh * (1.0 - 1.0 / (1.0 + u / LEE)); _lee = _lee.lerp(lt, 1.0 - exp(-h / (LEE_T[0] if lt.length() > _lee.length() else LEE_T[1]))); var s0 := SWELL + FLUTTER * minf(u, 1.6); var om := 1.1 + 3.2 * minf(u, 2.0); _ph += h * om; var side := b.x; var up := Vector3.UP
	var near := solids.filter(func(z): return Geometry3D.get_closest_point_to_segment(_hc, z[0], z[1]).distance_to(_hc) < 0.34 + z[2]); var drag := lerpf(DRAG, AIR_DRAG, air); var lift := lerpf(FLOAT_UP, -AIR_WEIGHT, air); s0 *= 1.0 - 0.8 * air; var hush: Array = []
	var jolt := (vh - _vh) * air; _vh = vh
	for i in n:
		solids = hush if far[i] == 1 else near
		var a := i * (NJ + 1); var st: float = stiff[i]; p[a] = x * rest[a]; v[a] = Vector3.ZERO; var turn := Quaternion(b); var f: float = phase[i]
		for j in NJ:
			var q := a + j + 1; var o := p[q]; v[q] += jolt * float(AIR_CARRY[1 if st >= 3.0 else 0]); var d := turn * seg[i * NJ + j]; var L: float = len_[i * NJ + j]
			var to: Vector3 = (p[q - 1] + d).lerp(x * rest[q], TO_HEAD[j])
			var w := flow + _lee + side * (s0 * sin(_ph + f - j * 0.8)) + up * (s0 * 0.6 * sin(_ph * 0.73 + f * 1.7 - j * 0.6)) if st < 3.0 else vh
			if air > 0.0 and st < 3.0: w = w.lerp(vh * AIR_ALONG, air)
			var rel := w - v[q]; var c := 1.0 - exp(-(drag + DRAG_V * rel.length()) * h); var vv: Vector3 = v[q] + rel * c + ((to - o) * (HOLD[j] * st) + up * lift) * h
			vv *= 1.0 / (1.0 + HOLD[j] * st * h * h)      # stays calm at any stiffness
			var e := o + vv * h
			# her head, ear cups, neck and pack: a joint may lie as deep as it was made, no deeper. Pushed out, then back to its length, twice, so that neither undoes the other
			var way := d / L
			for r2 in 2:
				var hit := false; var l := inv * e
				var ry := l.y - CUP.y; var rz := l.z - CUP.z; var far_ := CUP_R + wide[i] + SKIN
				if absf(ry) < far_ and absf(rz) < far_:
					var rad := sqrt(ry * ry + rz * rz); var ax := absf(l.x) - CUP.x; var dx := absf(ax) - CUP_H; var own := rest[q]; var oy := own.y - CUP.y; var oz := own.z - CUP.z; var ol := sqrt(oy * oy + oz * oz); var R := CUP_R + clampf(ol - CUP_R, 0.0, wide[i]); var lim: float = low_cup[q]
					if ax < 0.0 and ol > CUP_R: dx = -1.0      # what was made beside the cup may not slip in between cup and head
					if maxf(dx, rad - R) < lim:      # out of the cup: a lock that hangs beside it goes back over the rim and round it to the side it was made on (the shortest way out alone left an end caught between cup and head after a quick turn, folded like a hook), one that hangs under it or lies on it out by that side
						if (ol > CUP_R and (rad - R > dx or ax < 0.0) or ax > 0.0 and (ol > CUP_R or absf(own.x) < CUP.x) and absf((inv * p[q - 1]).x) < CUP.x) and rad > 1e-4:      # and an end whose lock comes from her side of the cup never stands on its outside: it would run through it
							var uy := ry / rad; var uz := rz / rad; var turn_ := ROUND * smoothstep(0.8, 0.3, (oy * uy + oz * uz) / ol); uy += oy / ol * turn_; uz += oz / ol * turn_; var ul := (R + lim) / maxf(sqrt(uy * uy + uz * uz), 1e-4); e = x * Vector3(l.x, CUP.y + uy * ul, CUP.z + uz * ul)
						else: e = x * Vector3(signf(l.x) * (CUP.x + (CUP_H + lim) * (1.0 if ax > 0.0 else -1.0)), l.y, l.z)
						hit = true
				for z in solids:
					var ab: Vector3 = z[1] - z[0]; var cc: Vector3 = z[0] + ab * clampf((e - z[0]).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0); var g := e - cc; var gl := g.length(); var rr: float = z[2] + SKIN + over[q]
					if gl < rr and gl > 1e-5: e = cc + g * (rr / gl); hit = true
				l = inv * e; var m := ((l - HEAD_C) / (HEAD_R + Vector3.ONE * SKIN)).length()      # her head last: what the cup pushes away must not end in her ear
				if m < low[q] and m > 1e-4: e = x * (HEAD_C + (l - HEAD_C) * (low[q] / m)); hit = true
				var w2 := e - p[q - 1]; var wl := w2.length(); if wl > 1e-6: way = w2 / wl
				if r2 == 0 or not hit: e = p[q - 1] + way * L
				if not hit: break
			var an := (d / L).angle_to(way)
			if an > BEND: way = (d / L).slerp(way, BEND / an); e = p[q - 1] + way * L
			if grip[q] > 0.0: e = e.lerp(x * rest[q], grip[q]); way = (e - p[q - 1]).normalized()
			v[q] = (e - o) / h; p[q] = e; turn = Quaternion(d / L, way) * turn
	for r in 3:
		for i in tie_l.size():
			var q := tie_a[i]; var k := tie_b[i]; var w := p[k] - p[q]; var l := w.length(); var to := clampf(l, tie_l[i] * TIE[0], tie_l[i] * TIE[1])
			if l != to and l > 1e-5:
				var a := 1.0 - grip[q]; var c := 1.0 - grip[k]; if a + c < 0.01: continue
				var g := w * ((l - to) / (l * (a + c))); p[q] += g * a; p[k] -= g * c; v[q] += g * a / h; v[k] -= g * c / h
		for q in p.size():
			if q % (NJ + 1) == 0 or far[q / (NJ + 1)] == 1 or grip[q] > 0.0: continue
			for z in near:
				var ab: Vector3 = z[1] - z[0]; var cc: Vector3 = z[0] + ab * clampf((p[q] - z[0]).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0); var g := p[q] - cc; var gl := g.length(); var rr: float = z[2] + SKIN + over[q]
				if gl < rr and gl > 1e-5: g *= rr / gl - 1.0; p[q] += g; v[q] += g / h
var _hc := Vector3.INF
var _ph := 0.0
var _vh := Vector3.ZERO
var _lee := Vector3.ZERO      # how the water behind her head moves, m/s

## a mat of hair has no kinks: where a sleeve pushes one joint aside, those beside it give way too. The guides themselves are not changed by it, only what is drawn
var beside: Array[PackedInt32Array] = []      # the joints next to each: on the guides to its left and right, and above and below it
const EVEN := 0.5; const EVENLY := 2      # so much of its way a joint takes over from them, so many times
var at := PackedVector3Array()                # where each joint is drawn, in the head's made pose
func drawn(q: int) -> Vector3: return last * at[q]
func _pose(x: Transform3D) -> void:
	skel.global_transform = x; var inv := x.affine_inverse(); at.resize(p.size())
	for q in p.size(): at[q] = inv * p[q] - rest[q]
	for r in EVENLY:
		var was := at.duplicate()
		for q in p.size():
			var l := beside[q]; if l.is_empty() or grip[q] >= 1.0: continue
			var sum := Vector3.ZERO
			for k in l: sum += was[k]
			at[q] = was[q].lerp(sum / l.size(), EVEN * (1.0 - grip[q]))
	for q in p.size(): at[q] += rest[q]
	for i in n:
		var a := i * (NJ + 1); var turn := Quaternion.IDENTITY
		for j in NJ:
			var bn := 1 + i * NJ + j; var o := at[a + j]; var way := (at[a + j + 1] - o).normalized(); var d := turn * seg[i * NJ + j]; turn = Quaternion(d.normalized(), way) * turn
			skel.set_bone_pose_position(bn, o); skel.set_bone_pose_rotation(bn, turn)
