## Blockout hatch 0.2.0 (blockout kit, ecosystem thread, 24 Dec 2026): a clownfish clutch on its stone, orange at first and silver with eyes when it is ripe, and the young that come out of it (core/m35_lives/family.gd says how many have opened).
## A thing she can film once they are on their way. Owned by blockout_family.gd.
extends Node3D

const EACH := 4                         # flashes a young fish has going at once (young_spark.gdshader)
const LAST_S := 100.0                   # s: by then the last of them is at the surface
var out := 0; var born := PackedFloat32Array(); var t := 0.0
var _eggs: MultiMesh; var _young: MultiMesh; var _mat: ShaderMaterial; var _sparks: MultiMesh; var _light: ShaderMaterial; var _skin: ShaderMaterial; var _egg := PackedVector3Array(); var _c := []; var _away := Vector3.RIGHT; var _flow := Vector3.ZERO; var _rng := RandomNumberGenerator.new()

## eggs: the patch's middle; away: level, out from the stone; n: how many; top_y: the water's surface; lean: how far the stone faces up (0 a wall).
func setup(eggs: Vector3, away: Vector3, flow: Vector3, n: int, top_y: float, lean := 0.55, skin = null) -> void:      # skin: the wood or stone under them (blockout/drawn_skin.gd Relief); without it they lie on a flat place
	add_to_group("observe_subjects"); _away = away; _flow = flow * 0.025; _rng.seed = 5
	_eggs = MultiMesh.new(); _eggs.transform_format = MultiMesh.TRANSFORM_3D; var b := SphereMesh.new(); b.radius = 0.0027; b.height = 0.0075; b.radial_segments = 6; b.rings = 3; _eggs.mesh = b; _eggs.instance_count = n
	var up: Vector3 = (away + Vector3.UP * lean).normalized() if skin == null else skin.up; var side := up.cross(Vector3.UP).normalized(); var down := side.cross(up); var order := range(n)
	for i in n: var j := _rng.randi_range(i, n - 1); var keep: int = order[i]; order[i] = order[j]; order[j] = keep      # they open here and there
	_egg.resize(n); born.resize(n)
	for i in n:
		var q := sqrt((order[i] + 0.5) / n) * 0.055; var a: float = 2.39996 * order[i]; q *= 1.0 + 0.13 * sin(3.0 * a + 0.7) + 0.09 * sin(5.0 * a + 2.1) + 0.05 * sin(11.0 * a); _egg[i] = eggs + side * cos(a) * q * 1.25 + down * sin(a) * q + side * _rng.randfn() * 0.0009 + down * _rng.randfn() * 0.0007 + up * (0.004 - q * q * 1.2)
		if skin != null: var s: Dictionary = skin.at(_egg[i]); _egg[i] = s.p + s.n * 0.003
		_eggs.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)), _egg[i]))
	_skin = ShaderMaterial.new(); _skin.shader = preload("res://blockout/young_egg.gdshader"); _put(_eggs, _skin)
	_young = MultiMesh.new(); _young.transform_format = MultiMesh.TRANSFORM_3D; _young.use_custom_data = true; _young.mesh = _fry(); _young.instance_count = n; _young.visible_instance_count = 0
	_mat = ShaderMaterial.new(); _mat.shader = preload("res://blockout/young_rise.gdshader"); _mat.set_shader_parameter("top_y", top_y); _mat.set_shader_parameter("away", away); _mat.set_shader_parameter("flow", _flow)
	var m := _put(_young, _mat); m.custom_aabb = AABB(eggs - Vector3(3, 1, 3), Vector3(6, top_y - eggs.y + 1.5, 6))
	_sparks = MultiMesh.new(); _sparks.transform_format = MultiMesh.TRANSFORM_3D; _sparks.use_custom_data = true; var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 8; ball.rings = 4; _sparks.mesh = ball; _sparks.instance_count = n * EACH; _sparks.visible_instance_count = 0
	_light = ShaderMaterial.new(); _light.shader = preload("res://blockout/young_spark.gdshader"); _light.render_priority = 2; for q in [["top_y", top_y], ["away", away], ["flow", _flow]]: _light.set_shader_parameter(q[0], q[1])
	_put(_sparks, _light).custom_aabb = m.custom_aabb
	for i in n: _c.append(Color(1e9, _rng.randf(), _rng.randf(), _rng.randf_range(0.055, 0.105)))
	ripen(3.0)
func _put(mm: MultiMesh, mat: Material) -> MultiMeshInstance3D: var m := MultiMeshInstance3D.new(); m.multimesh = mm; m.top_level = true; m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return m

## Orange yolk at first; toward the eighth day the young show through, silver with dark eyes.
func ripen(days: float) -> void: _skin.set_shader_parameter("tint", Color(0.48, 0.18, 0.07).lerp(Color(0.60, 0.64, 0.68), smoothstep(3.0, 7.5, days)))      # not a metal: by night there is nothing for it to mirror, and it went black

## A clownfish on its first evening, 7 mm (4 in life): a clear sliver of a body, a head that is mostly eyes. The nose is +x.
static func _fry() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var L := 0.007
	var ring := [[0.50, 0.02, 0.02], [0.36, 0.13, 0.10], [0.20, 0.15, 0.10], [0.0, 0.09, 0.05], [-0.28, 0.05, 0.02], [-0.42, 0.10, 0.004]]
	var at := func(i: int, k: int) -> Vector3: var a := TAU * k / 6.0; return Vector3(ring[i][0], cos(a) * ring[i][1], sin(a) * ring[i][2]) * L
	for i in ring.size() - 1:
		for k in 6:
			for q in [[i, k], [i + 1, k], [i, k + 1], [i, k + 1], [i + 1, k], [i + 1, k + 1]]: var p: Vector3 = at.call(q[0], q[1]); st.set_color(Color(0.80, 0.72, 0.62) if q[0] < 3 else Color(0.70, 0.74, 0.78)); st.set_normal(Vector3(0, p.y, p.z * 2.0).normalized()); st.add_vertex(p)
	for s in [1.0, -1.0]:                   # the eyes: silver with a dark middle
		for w in [[0.075, 0.105, Color(0.85, 0.88, 0.92)], [0.040, 0.115, Color(0.02, 0.02, 0.03)]]:
			for k in 6: for q in [[0.0, 0], [1.0, k], [1.0, k + 1]]: var a: float = TAU * float(q[1]) / 6.0; st.set_color(w[2]); st.set_normal(Vector3(0, 0, s)); st.add_vertex(Vector3(0.33 + cos(a) * w[0] * q[0], 0.03 + sin(a) * w[0] * q[0], s * w[1]) * L)
	return st.commit()

## Once a tick. n: how many have opened by now.
func tick(dt: float, n: int, her: Vector3) -> void:
	t += dt
	while out < n:                          # they come over a second or so, not at once
		var c: Color = _c[out]; c.r = t + _rng.randf() * 1.4; _c[out] = c; born[out] = c.r; _young.set_instance_transform(out, Transform3D(Basis.IDENTITY, _egg[out])); _young.set_instance_custom_data(out, c); for k in EACH: _sparks.set_instance_transform(out * EACH + k, Transform3D(Basis.IDENTITY, _egg[out])); _sparks.set_instance_custom_data(out * EACH + k, c)
		_eggs.set_instance_transform(out, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), _egg[out])); out += 1
	_mat.set_shader_parameter("eye", her); _light.set_shader_parameter("eye", her)
func frame(frac: float) -> void:
	_young.visible_instance_count = out if out > 0 and t - born[out - 1] < LAST_S else 0
	_sparks.visible_instance_count = _young.visible_instance_count * EACH
	if out > 0: for q in [_mat, _light]: q.set_shader_parameter("clock", t + frac / Engine.physics_ticks_per_second)

func where_(i: int) -> Vector3:            # as young_rise.gdshader, without its wriggle
	var a := maxf(t - born[i], 0.0); var c: Color = _c[i]; var s := 1.0 - exp(-a / 1.4); return _egg[i] + _away * (0.20 + 0.16 * c.b) * s + Vector3.UP * c.a * (a - 1.5 * (1.0 - exp(-a / 1.5))) + _flow * a * s

## The ones that set out last, together.
func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
	var p := Vector3.ZERO; var n := 0
	for i in range(maxi(0, out - 150), out, 3): p += where_(i) if t - born[i] > 1.0 and t - born[i] < 13.0 else Vector3.ZERO; n += int(t - born[i] > 1.0 and t - born[i] < 13.0)
	if n < 6 or eye.distance_to(p / n) > 8.0: return {}
	return {"id": "young", "species": "clownfish_young", "name": "Clownfish, just hatched", "pos": p / n, "radius": 0.24, "calm": 1.0, "doing": "going up toward the moon"}
