## Blockout ray's table 0.1.0 (blockout kit, ecosystem thread, 22 Dec 2026): draws core/m35_lives/table.gd in plain shapes: the small fish,
## the cloud of sand, what the ray turns up, and the pits it leaves (a row of pits is a trail she can follow to the ray). A child of blockout_lives.gd.
## The small fish are one more thing she can film, while they are at the ray's or have come to her.
extends Node3D

const PITS := 24
const BITS := 14
var T                                    # the table
var fish: MultiMesh
var silt: MultiMesh
var bits: MultiMesh
var pits: MultiMesh
var _yaw := PackedFloat32Array()

func setup(table) -> void: T = table

func _ready() -> void:
	name = "RaysTable"; add_to_group("observe_subjects")
	var grey := func(c: Color) -> ShaderMaterial:
		var m := ShaderMaterial.new(); m.shader = preload("res://blockout/blockout_grey.gdshader"); m.set_shader_parameter("base", c); return m
	fish = _many(preload("res://blockout/blockout_colony.gd").new()._fish_mesh(), T.small.size(), grey.call(Color(0.90, 0.80, 0.30)), false)
	var bit := SphereMesh.new(); bit.radius = 0.022; bit.height = 0.03; bit.radial_segments = 6; bit.rings = 3
	bits = _many(bit, BITS, grey.call(Color(0.95, 0.90, 0.80)), false)
	pits = _many(_pit_mesh(), PITS, grey.call(Color(0.50, 0.47, 0.42)), false)
	var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 16; ball.rings = 8
	var sm := ShaderMaterial.new(); sm.shader = preload("res://blockout/blockout_silt.gdshader"); sm.render_priority = 2;      # after the underwater view
	silt = _many(ball, T.silt.MOST, sm, true)
	_yaw.resize(T.small.size())

func _many(mesh: Mesh, n: int, mat: Material, custom: bool) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = custom; mm.mesh = mesh; mm.instance_count = n; mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mat; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if custom else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var box := AABB(T.sand[0].c, Vector3.ZERO)
	for s in T.sand: box = box.expand(s.c)
	mi.custom_aabb = box.grow(25.0); add_child(mi); return mm

func _process(dt: float) -> void:
	if T == null or dt <= 0.0: return
	fish.visible_instance_count = T.small.size()
	for i in T.small.size():
		var f = T.small[i]; var v: Vector3 = f.vel; var flat := Vector2(v.x, v.z).length()
		var aim: float = atan2(-v.x, -v.z) if flat > 0.12 else atan2(-(T.ray.body.pos - f.pos).x, -(T.ray.body.pos - f.pos).z) if f.state == "table" else _yaw[i]
		_yaw[i] = lerp_angle(_yaw[i], aim, 1.0 - exp(-7.0 * dt))
		var peck := -0.5 if f.food != null else -0.25 if f.state == "table" else 0.0      # nose down, looking into the cloud
		fish.set_instance_transform(i, Transform3D((Basis(Vector3.UP, _yaw[i] + 0.12 * sin(T.L.t * 11.0 + f.ang * 5.0) * clampf(flat, 0.3, 1.0)) * Basis(Vector3.RIGHT, peck)).scaled(Vector3.ONE * 1.15), f.pos))
	var n: int = mini(T.silt.puffs.size(), T.silt.MOST); silt.visible_instance_count = n
	for i in n:
		var q: Dictionary = T.silt.puffs[i]; var s: float = sqrt(T.silt.s0 * T.silt.s0 + 2.0 * T.silt.k * q.age) * 1.5; var u: float = q.age / T.silt.life
		var h := fmod(absf(sin(q.born * 91.7)) * 437.5, 1.0); var h2 := fmod(h * 17.3, 1.0); var spread: float = T.silt.s0 / (s / 1.5)
		var off := Vector3(cos(h * TAU), 0.0, sin(h * TAU)) * 0.55 * s * h2 + Vector3.UP * (0.30 * h2 * (1.0 - exp(-q.age * 0.6)) + 0.25 * (1.0 - exp(-q.age * 0.5)) - 0.2 * u)
		silt.set_instance_transform(i, Transform3D(Basis(Vector3.UP, h * TAU + q.age * 0.05).scaled(Vector3(s, s * (0.5 + 0.3 * h2), s) * (0.7 + 0.6 * h)), q.p + off))
		silt.set_instance_custom_data(i, Color(float(q.s) * smoothstep(0.0, 0.6, q.age) * pow(1.0 - clampf(u, 0.0, 1.0), 1.5) * spread * spread, h, 0, 0))
	bits.visible_instance_count = mini(BITS, T.bits.size())
	for i in bits.visible_instance_count: bits.set_instance_transform(i, Transform3D(Basis.IDENTITY, T.bits[i].p))
	var k: int = mini(PITS, T.pits.size()); pits.visible_instance_count = k
	for i in k:
		var q: Dictionary = T.pits[T.pits.size() - k + i]; pits.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(maxf(q.r, 0.01), maxf(q.r, 0.01), maxf(q.r, 0.01))), q.p))

func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	var at: Array = T.small.filter(func(f): return f.state == "table" and f.of != "an old cloud")
	if at.size() < 2: return {}
	var c := Vector3.ZERO; for f in at: c += f.pos / at.size()
	if c.distance_to(eye) > 25.0: return {}
	var r := 0.5; for f in at: r = maxf(r, f.pos.distance_to(c))
	return {"id": name, "species": "wrasse", "name": "Sand wrasses", "pos": c, "radius": minf(r, 1.6), "calm": 1.0, "doing": "following a ray" if at[0].of == "ray" else "looking at the sand you stirred"}

## A shallow bowl with a raised rim, 1 m in radius, lying on the sand.
func _pit_mesh() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := [[0.0, 0.015], [0.55, 0.02], [0.85, 0.13], [1.0, 0.15], [1.3, 0.0]]; var m := 18
	for i in rows.size() - 1:
		for k in m:
			var a := TAU * k / m; var b := TAU * (k + 1) / m; var p := func(q: Array, t: float) -> Vector3: return Vector3(cos(t) * q[0], q[1], sin(t) * q[0] * (1.0 + 0.08 * sin(t * 3.0)))
			for v in [p.call(rows[i], a), p.call(rows[i + 1], a), p.call(rows[i + 1], b), p.call(rows[i], a), p.call(rows[i + 1], b), p.call(rows[i], b)]: st.add_vertex(v)
	st.generate_normals(); return st.commit()
