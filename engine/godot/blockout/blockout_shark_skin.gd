## Blockout shark skin 0.2.0 (ecosystem thread, 23 Dec 2026; a file of its own since 25 Dec): one shark of blockout_heap.gd: a soft body over a row of bones laid along the way its nose came, a wave down to
## the tail, and something she can film. This one is the plain grey one; the real one is blockout_shark.gd.
extends Node3D

const Heap := preload("res://core/m35_lives/heap.gd")
const BONES := 14
var a; var owner_; var label := ""; var bones := Skeleton3D.new(); var _ph := 0.0; var _still := -1.0; var _lean := 0.0      # _still: 1 = it lies and is soft, 0 = it swims; -1 = not drawn yet
const LEAN := 1.2      # rad: how far the tail of one that lies still sinks over, to the inside of its bend: no muscle holds it up. At 0.7 the tip still hung over the sand and its shadow lay beside it as a loose dark hair
func make(shark, look: Dictionary, o):
	a = shark; owner_ = o; name = "Shark_" + String(a.name).replace(" ", "_"); label = "%s, %s" % [o.label, a.name]; add_to_group("observe_subjects"); top_level = true
	for i in bone_count(): var u := i / (bone_count() - 1.0); bones.add_bone("b%d" % i); bones.set_bone_rest(i, Transform3D(Basis(), rest_at(u))); bones.reset_bone_pose(i)
	_dress(look); add_child(bones); return self
func bone_count() -> int: return 9
func mid(u: float) -> float: return 0.045 * (1.0 - 0.6 * u)      # how high its middle lies when it lies on the sand, x its length
func rest_at(u: float) -> Vector3: return Vector3(0, mid(u), u) if bone_count() == BONES else Vector3(0, 0, u * a.length)
func _dress(look: Dictionary) -> void:
	var L: float = a.length; var mi := MeshInstance3D.new(); mi.mesh = _mesh(L, look.get("torn", false)); bones.add_child(mi); mi.skin = bones.create_skin_from_rest_transforms(); mi.skeleton = NodePath("..")
	var mat := ShaderMaterial.new(); mat.shader = preload("res://blockout/blockout_grey.gdshader"); mat.set_shader_parameter("base", (Color(0.62, 0.56, 0.48) * float(look.get("shade", 1.0))).clamp()); mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-4, -4, -4), Vector3(8, 8, 8))
## head to tail along +z, as long as it is; ring: half width, half height over u
func _mesh(L: float, torn: bool) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(0); var rows := []; var n := 26
	for i in n + 1:
		var u := float(i) / n; var wide := 0.084 * pow(clampf(u / 0.16, 0.0, 1.0), 0.45) * (1.0 - smoothstep(0.28, 0.86, u) * 0.86); var high := 0.072 * pow(clampf(u / 0.2, 0.0, 1.0), 0.5) * (1.0 - smoothstep(0.3, 0.86, u) * 0.80)
		if i == 0 or i == n: wide = 0.0; high = 0.0
		var row := []
		for j in 14: var g := TAU * j / 14.0; row.append(Vector3(cos(g) * wide * L, (sin(g) * high * (1.0 if sin(g) > 0.0 else 0.62)) * L, u * L))
		rows.append(row)
	for i in n:
		for j in 14:
			var q := [rows[i][j], rows[i][(j + 1) % 14], rows[i + 1][j], rows[i + 1][(j + 1) % 14]]
			for k in [0, 2, 1, 1, 2, 3]:      # outside out (Godot: clockwise)
				_v(st, q[k], L)
	# fins: two rounded ones on the back, low and far back as in its kind, the long tail, and broad ones at the sides
	st.set_smooth_group(-1)      # both faces of a fin share their edge: smoothed together they would cancel
	_fin(st, L, [Vector2(0.44, 0.055), Vector2(0.52, 0.125), Vector2(0.57, 0.135 if not torn else 0.085), Vector2(0.575, 0.10 if not torn else 0.045), Vector2(0.60, 0.115 if not torn else 0.105), Vector2(0.60, 0.05)], 0)
	_fin(st, L, [Vector2(0.63, 0.035), Vector2(0.68, 0.085), Vector2(0.72, 0.085), Vector2(0.725, 0.03)], 0)
	_fin(st, L, [Vector2(0.74, 0.012), Vector2(0.88, 0.05), Vector2(0.99, 0.085), Vector2(1.0, 0.055), Vector2(0.93, -0.005), Vector2(0.86, -0.045), Vector2(0.78, -0.02)], 0)
	for sd in [-1, 1]: _fin(st, L, [Vector2(0.20, 0.06), Vector2(0.27, 0.145), Vector2(0.32, 0.17), Vector2(0.345, 0.15), Vector2(0.33, 0.06)], sd)
	st.generate_normals(); return st.commit()
func _fin(st: SurfaceTool, L: float, corners: Array, sd: int) -> void:
	var m := Vector2.ZERO; var edge := []; var c := corners.size()          # the corners rounded, the root left straight
	for i in c:
		edge.append(corners[i])
		if i < c - 1: for k in [0.25, 0.5, 0.75]: edge.append((corners[i] as Vector2).cubic_interpolate(corners[i + 1], corners[maxi(i - 1, 0)], corners[mini(i + 2, c - 1)], k))
	for e in edge: m += e / edge.size()
	var at := func(e: Vector2, k: float) -> Vector3: return Vector3(k, e.y, e.x) * L if sd == 0 else Vector3(sd * e.y, -0.022 - 0.12 * maxf(0.0, e.y - 0.06) + k, e.x) * L
	for i in edge.size():
		var b: Vector2 = edge[(i + 1) % edge.size()]
		for q in [[edge[i], b, 0.006], [b, edge[i], -0.006]]: _v(st, at.call(m, q[2]), L); _v(st, at.call(q[0], 0.0), L); _v(st, at.call(q[1], 0.0), L)
		for q in [[b, edge[i], 0.006], [edge[i], b, -0.006]]: _v(st, at.call(m, q[2]), L); _v(st, at.call(q[0], 0.0), L); _v(st, at.call(q[1], 0.0), L)
func _v(st: SurfaceTool, p: Vector3, L: float) -> void:
	var u := clampf(p.z / L, 0.0, 0.9999) * (bone_count() - 1); var i := int(u); st.set_bones(PackedInt32Array([i, i + 1, 0, 0])); st.set_weights(PackedFloat32Array([1.0 - (u - i), u - i, 0.0, 0.0])); st.add_vertex(p)
func draw(dt: float, eye: Vector3) -> void:
	var b = a.body; visible = b.pos.distance_to(eye) < 60.0
	if not visible: return
	var bed: bool = owner_.heap.in_bed(a) or a.state == Heap.SETTLE; var first := _still < 0.0
	if first: _still = 1.0 if bed else 0.0                 # one that sleeps when the level opens lies already: a picture taken in the first second had all three hanging over the sand
	_still = lerpf(_still, 1.0 if bed else 0.0, 1.0 - exp(-1.5 * dt)); _ph += dt * (2.2 + 3.2 * b.speed) * (1.0 - _still); global_transform = Transform3D(Basis(), b.pos)
	var L: float = a.length; var n := bone_count(); var k_: float = 1.0 / bones.scale.x; var end: float = (b.trail.size() - 1) * 0.05; var at: Array = []; var lifted: float = b.pos.y - owner_.heap._lie(a).y
	for i in n:
		var u := i / (n - 1.0); var q: Vector3 = b.back(u * L); var f: Vector3 = b.back(maxf(u * L - 0.12, 0.0)) - b.back(minf(u * L + 0.12, end)); f = f.normalized() if f.length() > 0.01 else b.fwd()
		q += f.cross(Vector3.UP).normalized() * (0.012 + 0.075 * u * u) * L * sin(_ph - u * 4.4) * (1.0 - _still) * clampf(b.speed / 0.4, 0.25, 1.2)
		var low: float = owner_.floor_at(q.x, q.z) + mid(u) * L
		if _still > 0.01: q.y = lerpf(q.y, low + _under(q) + maxf(lifted, 0.0) * (1.0 - u), _still)      # at rest it is soft: every part of it lies on what is under it
		at.append(Vector3(q.x, maxf(q.y, low), q.z))
	var h0: Vector3 = b.back(L * 0.2) - b.back(L * 0.45); var h1: Vector3 = b.back(L * 0.6) - b.back(L * 0.85); _lean = lerpf(_lean, (LEAN if h1.cross(h0).y > 0.02 * h0.length() * h1.length() else -LEAN) * _still, 1.0 if first else 1.0 - exp(-0.8 * dt))
	for i in n:
		var f: Vector3 = (at[maxi(i - 1, 0)] - at[mini(i + 1, n - 1)]).normalized()
		if i == 0: f = (f * _still + b.fwd() * (1.001 - _still)).normalized()
		var side := f.cross(Vector3.UP).normalized().rotated(f, _lean * smoothstep(0.62, 0.9, i / (n - 1.0))); bones.set_bone_pose_position(i, (at[i] - b.pos) * k_); bones.set_bone_pose_rotation(i, Basis(side, side.cross(f), -f).get_rotation_quaternion())
func _under(q: Vector3) -> float:                          # the last to lie down lies on the others
	var up := 0.0; var all: Array = owner_.heap.sharks
	for o in all:
		if o == a or not owner_.heap.in_bed(o) or o.order > a.order: continue
		for k in 7: var c: Vector3 = o.body.back(o.length * k / 6.0); up = maxf(up, 0.11 * o.length * (1.0 - 0.7 * k / 6.0) * smoothstep(0.55, 0.15, Vector2(c.x - q.x, c.z - q.z).length()))
	return up
func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	var m: Vector3 = a.body.back(a.length * 0.35)
	if m.distance_to(eye) > 22.0: return {}
	return {"id": name, "species": owner_.species, "name": label, "pos": m, "radius": a.length * 0.5, "calm": 0.1 if a.state == Heap.FLEE else 1.0, "doing": Heap.DOING[a.state]}
