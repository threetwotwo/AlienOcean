## Her backpack (27 Dec 2026, Gary: "Backpack could use some upgrade too. Match the quality of atlas and ship, while adding subtle physics and diegetic feel"). Built by tools/girl_pack/ (README there).
## It makes her air and pushes her along, and what it does can be seen on it, without a word on the screen:
##  - it breathes with her: the soft lung between shell and frame fills, the shell rises 5 mm, and the ring of light in its middle fills and empties with her breath;
##  - its five petals are shutters over the intake: a crack open while she rests, wide open when she swims hard; behind them a fan draws the water in, and the two jets below spin up and run on for a while.
## And it is a thing of its own on her back: it hangs from its straps, so its foot swings out a little when she stops or turns; the loose ends of her belt trail behind it, the lifting loop nods.
## One way only: she moves the pack, the pack never moves her. girl_model.gd calls step() last, after her pose is final. Off: AO_GIRL_PACK=0 (tests: test_girl_pack.gd).
extends Node3D
const DIR := "res://assets/girl/pack/"
const SHINE := {"lamp_k": 1.0, "turn_k": 1.0, "window_k": 0.45, "sun_k": 2.2, "shade_k": 0.35, "dust_k": 0.03}      # nearly Atlas's own; no pale dust settles on a back that swims (it turned the red petals pink)
const ON := {"spine_01": 0.55, "spine_02": 0.45}      # what carries it: as the cloth under it (tools/girl_light/weights.py PACK)
const LIFT := 0.0055                    # m the shell rises on a full breath
const WIDE := deg_to_rad(58.0)          # a petal all the way open
const HANG := 95.0; const HANG_DAMP := 11.0; const HANG_MAX := deg_to_rad(4.0)      # 1/s2, 1/s, rad: how it hangs from its straps: it swings out once and comes to rest
const SWAY_MAX := deg_to_rad(3.2)
const TAIL := {"n": 5, "seg": 0.0185, "at": Vector3(0.1260, 0.0490, -0.0320), "wide": 0.0068, "thick": 0.0018}      # a strap's loose end: joints, m between them, where it leaves the belt's buckle (the pack's own axes, x mirrored)
const LIE := [-0.049, -0.045, -0.028, -0.023, -0.020, -0.018, -0.006, -0.001, -0.006, -0.029]; const THICK := 0.0032; const RIM := 0.117      # m: how far out her jacket stands beside the pack, from 0.06 above its middle down in steps of 0.02: the ends lie on it
const TAIL_DRAG := [9.0, 1.2]; const TAIL_FALL := [0.5, 9.0]; const TAIL_STIFF := 42.0      # 1/s in water, in air; m/s2; 1/s2: webbing likes to be straight
const TAIL_RUB := 9.0; const TAIL_FAST := 1.1      # 1/s: where they lie on her jacket they rub on it; m/s: never faster than that against her
const TAIL_BEND := 14.0      # 1/s: webbing loses its swing in its own bending, link by link
const FAR := {"0": [0.0, 4.5], "1": [4.5, 13.0], "2": [13.0, 0.0]}

var breath := 0.4      # 0 empty .. 1 full (the brain's breathSignal), set by actor_rig.gd
var push := 0.0        # 0 rest .. 1 as fast as she can swim: how hard the jets work
var wash: JetWash = null
var jet := -1.0        # 0..1 how fast the jets' fan turns, from what drives her (actor_rig.gd); under 0: nothing does, it follows push
var air := 0.0         # 1 out of the water
var open := 0.1; var _open_v := 0.0; var spin := 0.0; var draw_in := 0.0
var swing := 0.0; var _swing_v := 0.0      # rad its foot stands off her back
var sway := 0.0; var _sway_v := 0.0        # rad it leans to one side of her
var nod := 0.0; var _nod_v := 0.0
var part := [{}, {}, {}]; var rest := [{}, {}, {}]; var home := Transform3D(); var mats: Array = []; var ring_mat: ShaderMaterial
var _was = null; var _v := Vector3.ZERO; var _room = null; var _turn := 0.0; var _fan := 0.0; var _t := 0.0
var wild := false      # a planted fault for tests/test_girl_pack.gd: nothing stops the swing, the cabin's own way is felt
var lie := []      # what each end lies on just now, from the top down: how high, how far out, in the pack's own axes (girl_model.gd carry_pack; LIE without her)
var tail_p := PackedVector3Array(); var tail_v := PackedVector3Array(); var tails: Skeleton3D; var usec := 0

static func available() -> bool: return ResourceLoader.exists(DIR + "pack_0.glb") and OS.get_environment("AO_GIRL_PACK") != "0"

func _init() -> void:
	for s in 2:
		var l := PackedVector2Array()
		for i in LIE.size(): l.append(Vector2(0.06 - 0.02 * i, LIE[i]))
		lie.append(l)
	ring_mat = ShaderMaterial.new(); ring_mat.shader = load("res://look/pack_ring.gdshader")
	for i in 3:
		if not ResourceLoader.exists(DIR + "pack_%d.glb" % i): continue
		var m := ShaderMaterial.new(); m.shader = load("res://look/painted_shell.gdshader"); mats.append(m)
		for k: String in SHINE: m.set_shader_parameter(k, SHINE[k])
		if ResourceLoader.exists(DIR + "pack_%d_n.png" % i):
			for q in [["tex_skin", "_n.png"], ["tex_mark", "_m.png"]]: var im: Image = (load(DIR + "pack_%d" % i + q[1]) as Texture2D).get_image(); im.generate_mipmaps(); m.set_shader_parameter(q[0], ImageTexture.create_from_image(im))
			m.set_shader_parameter("baked", 1.0)
		var root: Node3D = (load(DIR + "pack_%d.glb" % i) as PackedScene).instantiate(); add_child(root)
		for n: Node3D in root.find_children("*", "Node3D", true, false):
			part[i][String(n.name)] = n; rest[i][String(n.name)] = n.transform
			if n is MeshInstance3D:
				n.material_override = ring_mat if String(n.name) == "ring" else m; n.visibility_range_begin = FAR[str(i)][0]; n.visibility_range_end = FAR[str(i)][1]; n.extra_cull_margin = 0.4
				if String(n.name) == "ring" or i == 2: n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if String(n.name) == "ring" else n.cast_shadow
				n.custom_aabb = n.transform.affine_inverse() * AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4)) if String(n.name) == "body" else AABB(Vector3(-0.2, -0.2, -0.2), Vector3(0.4, 0.4, 0.4))
	home = rest[0]["body"]; _make_tails()

## which of its versions is drawn, for pictures (girl_pose_film.gd LOD=)
func only(lod: int) -> void:
	for i in 3:
		for n in part[i].values(): if n is MeshInstance3D: n.visible = i == lod; n.visibility_range_begin = 0.0; n.visibility_range_end = 0.0

## the loose ends of her belt: two bands of webbing with a stitched red end, each on a chain of joints
func _make_tails() -> void:
	tails = Skeleton3D.new(); add_child(tails); tails.top_level = true; var n: int = TAIL.n; var st := SurfaceTool.new(); st.set_skin_weight_count(SurfaceTool.SKIN_4_WEIGHTS); st.begin(Mesh.PRIMITIVE_TRIANGLES); var skin := Skin.new()
	for s in 2:
		for j in n + 1: tails.add_bone("t%d_%d" % [s, j]); skin.add_bind(s * (n + 1) + j, Transform3D(Basis(), Vector3(0, float(j) * TAIL.seg, 0)))
	var rows := n * 3 + 1; var ring := [Vector2(-1, -1), Vector2(-0.9, -1), Vector2(0.9, -1), Vector2(1, -1), Vector2(1, 1), Vector2(0.9, 1), Vector2(-0.9, 1), Vector2(-1, 1)]; var teal := Color(sqrt(0.0066), sqrt(0.053), sqrt(0.079)); var red := Color(sqrt(0.22), sqrt(0.0035), sqrt(0.0060)); var id := 0
	for s in 2:
		var first := id
		for i in rows + 1:
			var last := i == rows; var t := float(mini(i, rows - 1)) / (rows - 1); var y: float = -t * n * TAIL.seg; var end := t > 0.80; var fat: float = TAIL.thick * (1.7 if end else 1.0); var w: float = TAIL.wide * (0.55 if last else (0.93 if i == rows - 1 else 1.0))
			if last: y -= 0.0042; fat *= 0.55      # a rounded tip
			var f := t * n; var a := mini(int(f), n - 1); var k := f - a; k = k * k * (3.0 - 2.0 * k)
			for q: Vector2 in ring:
				st.set_color(red if end else teal); st.set_uv(Vector2(0.72, 0.0)); st.set_uv2(Vector2(-1, -1)); st.set_bones(PackedInt32Array([s * (n + 1) + a, s * (n + 1) + a + 1, 0, 0])); st.set_weights(PackedFloat32Array([1.0 - k, k, 0, 0])); st.set_normal(Vector3(0.6 * signf(q.x) if absf(q.x) > 0.95 else 0.0, 0, signf(q.y)).normalized()); st.add_vertex(Vector3(q.x * w, y, q.y * fat)); id += 1
		for i in rows:
			for q in 8: var a := first + i * 8 + q; var b := first + i * 8 + (q + 1) % 8; for v in [a, b, a + 8, b, b + 8, a + 8]: st.add_index(v)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.skin = skin; mi.material_override = _plain(); mi.visibility_range_end = 13.0; mi.extra_cull_margin = 0.5; tails.add_child(mi); mi.skeleton = mi.get_path_to(tails)
	tail_p.resize(2 * (n + 1)); tail_v.resize(2 * (n + 1))
func _plain() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://look/painted_shell.gdshader"); m.set_shader_parameter("turn_k", 1.0); m.set_shader_parameter("shade_k", 0.35); m.set_shader_parameter("coat_k", 0.2); mats.append(m); return m
func _anchor(b: Transform3D, s: int) -> Vector3: var a: Vector3 = TAIL.at; return b * Vector3(a.x * (1.0 if s == 0 else -1.0), a.y, a.z)

## the ship's cabin she is in, when it moves with her (as girl_hair.gd ride): only how she moves in it is felt. Call before step
func ride(room) -> void:
	if room != null and _room != null and _was != null and not wild:
		var m: Transform3D = (room as Transform3D) * (_room as Transform3D).affine_inverse(); _was = m * (_was as Transform3D); _v = m.basis * _v
		for i in tail_p.size(): tail_p[i] = m * tail_p[i]; tail_v[i] = m.basis * tail_v[i]
	_room = room

## carried: made pose -> now, in the world (girl_model.gd blends the two joints that carry it)
func step(carried: Transform3D, dt: float) -> void:
	var t0 := Time.get_ticks_usec(); carried = carried.orthonormalized(); var x := carried * home      # its place if it sat fast
	if _was == null or x.origin.distance_to((_was as Transform3D).origin) > 0.8: _was = x; _v = Vector3.ZERO; swing = 0.0; _swing_v = 0.0; sway = 0.0; _sway_v = 0.0; nod = 0.0; _nod_v = 0.0; _settle(x)
	var left := minf(dt, 0.1); var k := maxi(1, ceili(left * 60.0 - 0.01)); var h := left / k
	if dt > 0.0:
		var from: Transform3D = _was
		for i in k: _tick(from.interpolate_with(x, float(i) / k), from.interpolate_with(x, float(i + 1) / k), h)
	_was = x; _pose(carried, x)
	if jet >= 0.0 and dt > 0.0:
		if wash == null: wash = JetWash.new(); add_child(wash)
		wash.step(nozzles(), _v, jet * (1.0 - air), dt)
	usec = Time.get_ticks_usec() - t0

func _tick(a: Transform3D, x: Transform3D, h: float) -> void:
	_t += h; var v := (x.origin - a.origin) / h; var acc := ((v - _v) / h).limit_length(30.0); _v = v; var b := x.basis
	var pull := b.inverse() * acc      # what she does to it, in its own axes: z points out from her back, so a jolt towards her front leaves it behind
	var g := (b.inverse() * Vector3.DOWN) * 9.8 * air
	_swing_v += (-HANG * swing - HANG_DAMP * _swing_v + g.z * 0.25 - pull.z * 2.4 + absf(pull.x) * 0.5) * h; swing += _swing_v * h
	if swing < 0.0: swing = 0.0; _swing_v = 0.0
	if swing > HANG_MAX and not wild: swing = HANG_MAX; _swing_v = minf(_swing_v, 0.0)
	_sway_v += (-HANG * sway - HANG_DAMP * 0.6 * _sway_v + pull.x * 1.5 - g.x * 0.25) * h; sway += _sway_v * h      # its foot stays behind when she goes to one side or rolls
	if absf(sway) > SWAY_MAX and not wild: sway = clampf(sway, -SWAY_MAX, SWAY_MAX); _sway_v = 0.0
	_nod_v += (-140.0 * nod - 9.0 * _nod_v + clampf(-pull.z, -12.0, 12.0) * 2.2 - (b.inverse() * v).z * 5.0) * h; nod = clampf(nod + _nod_v * h, -0.35, 0.60)
	# petals, fan, jets
	var want := clampf(0.07 + 0.16 * breath + 0.80 * push, 0.0, 1.0); var quick := 2.6 if jet >= 0.0 and want > open else 1.0; _open_v += ((want - open) * 60.0 * quick * quick - _open_v * 12.0 * quick) * h; open = clampf(open + _open_v * h, 0.0, 1.05)
	draw_in += (0.10 + 0.9 * open - draw_in) * (1.0 - exp(-h / 0.7)); spin += (maxf(push * 0.25, jet) - spin) * (1.0 - exp(-h / (0.05 if jet > spin else 1.2))) if jet >= 0.0 else (push - spin) * (1.0 - exp(-h / (0.35 if push > spin else 1.6)))
	_fan = fposmod(_fan + h * TAU * 1.1 * draw_in, TAU); _turn = fposmod(_turn + h * TAU * (0.05 + 2.4 * spin), TAU)
	# the straps' loose ends
	var n: int = TAIL.n; var drag := lerpf(TAIL_DRAG[0], TAIL_DRAG[1], air); var fall := lerpf(TAIL_FALL[0], TAIL_FALL[1], air); var away := b.z; var down := -b.y; var inv := x.affine_inverse()
	for s in 2:
		var q := s * (n + 1); tail_p[q] = _anchor(x, s); tail_v[q] = v; var dir := (down + away * 0.25 + b.x * (0.18 if s == 0 else -0.18)).normalized(); var flow := v * 0.35 * (1.0 - air)      # the water close to her goes along with her in part
		for j in range(1, n + 1):
			var i := q + j; var to := tail_p[i - 1] + dir * TAIL.seg; var c := 1.0 - exp(-drag * h)
			var stir := (b.x * sin(_t * 5.1 + j * 0.9 + s * 2.0) + away * cos(_t * 4.3 + j * 0.8 + s)) * minf(v.length(), 3.0) * 0.55 * (1.0 - air)
			var w: Vector3 = tail_v[i].lerp(tail_v[i - 1], 1.0 - exp(-TAIL_BEND * h)) + (flow + stir * 0.25 - tail_v[i]) * c + ((to - tail_p[i]) * TAIL_STIFF * (2.2 if j == 1 else 1.0) + Vector3.DOWN * fall) * h
			var p := tail_p[i] + w * h; p = _link(tail_p[i - 1], p, dir)
			var rub := false
			for k in 6:      # it lies on her jacket and beside the pack, not in them: a link that is pushed out swings about the one before it, so that takes a few steps
				var at := inv * p; var out_ := _beside(at.x, s); var off := absf(out_ - at.x); at.x = out_; var on := _lie(at); if k == 0: rub = at.z < on + 0.002
				if off < 0.0005 and at.z > on - 0.0005: break
				at.z += maxf(on - at.z, 0.0) * 1.4; p = tail_p[i - 1] + (x * at - tail_p[i - 1]).normalized() * TAIL.seg
			var u := v + ((p - tail_p[i]) / h - v).limit_length(TAIL_FAST); tail_v[i] = u.lerp(v, 1.0 - exp(-TAIL_RUB * h)) if rub else u; tail_p[i] = p; dir = (dir * 0.35 + (p - tail_p[i - 1]) / TAIL.seg * 0.65).normalized()

## where the water leaves its two jets and which way, [[world, direction], [..]]; empty before it is drawn. The jets are canted: outward, so that the water passes beside her
## legs and not over them (straight back it lay on her trousers as two white stripes; Gary's film of 27 Dec), and a little up from her back
const CANT := [0.82, 0.06]      # rad: outward (between her hip and the hand that steers), away from her back
func nozzles() -> Array:
	var out := []
	for k in ["prop_l", "prop_r"]:
		if part[0].has(k) and is_inside_tree(): var x: Transform3D = (part[0][k] as Node3D).global_transform.orthonormalized(); out.append([x.origin - x.basis.z * 0.016, _cant(-x.basis.z, k == "prop_l")])
	return out

func _cant(d: Vector3, left: bool) -> Vector3:
	var b := global_transform.basis.orthonormalized(); var s: Vector3 = b.x * (part[0]["prop_l" if left else "prop_r"].global_position - part[0]["prop_r" if left else "prop_l"].global_position).dot(b.x); return (d + s.normalized() * tan(CANT[0]) + b.z * tan(CANT[1])).normalized()

func _link(from: Vector3, p: Vector3, dir: Vector3) -> Vector3:      # one length away, and never folded back on the link before it
	var w := p - from; if w.dot(dir) < 0.25 * w.length(): w += dir * (0.25 * w.length() - w.dot(dir) + 1e-5)
	return from + w.normalized() * TAIL.seg
func _beside(x: float, s: int) -> float: return maxf(x, RIM) if s == 0 else minf(x, -RIM)      # the pack itself stands there: they hang beside it, not under it
func _lie(q: Vector3) -> float:      # how far out her jacket stands at that height, at the end on that side
	var l: PackedVector2Array = lie[0 if q.x >= 0.0 else 1]; var i := 0
	while i < l.size() - 2 and q.y < l[i + 1].x: i += 1
	var f := clampf((l[i].x - q.y) / maxf(l[i].x - l[i + 1].x, 0.002), 0.0, 1.0); return lerpf(l[i].y, l[i + 1].y, f) + THICK - maxf(absf(q.x) - 0.133, 0.0) * 0.8
func _settle(x: Transform3D) -> void:      # at rest: they hang down over her jacket
	var n: int = TAIL.n; var inv := x.affine_inverse(); var down := (-x.basis.y + x.basis.z * 0.12).normalized()
	for s in 2:
		var q := s * (n + 1); tail_p[q] = _anchor(x, s); tail_v[q] = Vector3.ZERO
		for i in range(q + 1, q + n + 1):
			var p: Vector3 = tail_p[i - 1] + down * TAIL.seg
			for _k in 2: var at := inv * p; p = _link(tail_p[i - 1], p + x.basis.z * maxf(_lie(at) - at.z, 0.0) * 1.2, down)
			tail_p[i] = p; tail_v[i] = Vector3.ZERO

## a moment to keep, and to put back (tools/girl_clip_dump.gd, girl_pose_film.gd); from: the place its belt ends are counted from
func state(from: Vector3) -> PackedFloat32Array:
	var o := PackedFloat32Array([breath, spin, open, swing, nod, _fan, _turn, sway])
	for p in tail_p: o.append_array([p.x - from.x, p.y - from.y, p.z - from.z])
	return o
func put_back(q: PackedFloat32Array, carried: Transform3D, from: Vector3) -> void:
	breath = q[0]; spin = q[1]; open = q[2]; swing = q[3]; nod = q[4]; _fan = q[5]; _turn = q[6]; sway = q[7]
	for i in tail_p.size(): tail_p[i] = from + Vector3(q[8 + i * 3], q[9 + i * 3], q[10 + i * 3])
	carried = carried.orthonormalized(); _was = carried * home; _pose(carried, _was)

func _pose(carried: Transform3D, x: Transform3D) -> void:
	var top_ := Vector3(0, 0.100, 0.010); var hang := Transform3D(Basis(), top_) * Transform3D(Basis(Vector3.BACK, sway) * Basis(Vector3.RIGHT, -swing), Vector3.ZERO) * Transform3D(Basis(), -top_)      # it turns about the two buckles at its top
	global_transform = x * hang * home.affine_inverse(); var up := clampf(breath, 0.0, 1.15)
	for i in part.size():
		var p: Dictionary = part[i]; var r: Dictionary = rest[i]
		if p.is_empty(): continue
		if p.has("shell"): p["shell"].transform = (r["shell"] as Transform3D).translated(Vector3(0, 0, LIFT * up))
		if p.has("lung"): p["lung"].transform = (r["lung"] as Transform3D) * Transform3D(Basis.from_scale(Vector3(1.0 + 0.012 * up, 1.0 + 0.012 * up, 1.0 + LIFT * up / 0.0135)), Vector3.ZERO)
		for q in 5: if p.has("petal_%d" % q): p["petal_%d" % q].transform = (r["petal_%d" % q] as Transform3D) * Transform3D(Basis(Vector3.BACK, WIDE * open), Vector3.ZERO)
		if p.has("fan"): p["fan"].transform = (r["fan"] as Transform3D) * Transform3D(Basis(Vector3.BACK, _fan), Vector3.ZERO)
		for q in [["prop_l", 1.0], ["prop_r", -1.0]]: if p.has(q[0]): p[q[0]].transform = (r[q[0]] as Transform3D) * Transform3D(Basis(Vector3.BACK, _turn * q[1]), Vector3.ZERO)
		if p.has("loop"): p["loop"].transform = (r["loop"] as Transform3D) * Transform3D(Basis(Vector3.RIGHT, nod + 0.10), Vector3.ZERO)
	ring_mat.set_shader_parameter("full", clampf(breath, 0.0, 1.0)); ring_mat.set_shader_parameter("push", spin)
	var n: int = TAIL.n; tails.global_transform = Transform3D(Basis(), x.origin); var o := x.origin
	for s in 2:
		var outw := x.basis.z
		for j in n + 1:
			var i := s * (n + 1) + j; var y := -(tail_p[mini(i + 1, s * (n + 1) + n)] - tail_p[maxi(i - 1, s * (n + 1))]).normalized(); var side := y.cross(outw).normalized(); var z := side.cross(y); tails.set_bone_pose_position(i, tail_p[i] - o); tails.set_bone_pose_rotation(i, Basis(side, y, z).orthonormalized().get_rotation_quaternion())
