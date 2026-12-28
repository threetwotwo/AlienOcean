## Sand cloud 0.1.0 (feeding thread, 28 Dec 2026): the fine sand a bite stirs up. Grains fall (fish/suction.gdshader); the dust between them hangs and spreads, and is what one sees from afar: a puff
## where the mouth hits the bottom, then smoke from under the gill covers each time they open while the fish works its mouthful. Soft balls of the stirred sand that a digging shark has
## (blockout/blockout_silt.gdshader), sized to the mouth. One a school, made at the first bite of sand; nothing is drawn when nothing hangs.
extends MultiMeshInstance3D

const MOST := 72          # DEFAULT: balls at a time
const LIFE := 2.6         # DEFAULT (s): until one is too thin to see
const SPREAD := 0.55      # DEFAULT, ESTIMATE: how fast one widens, in gapes squared a second
const DRAG := 3.2         # DEFAULT (1/s): how soon it has lost the push it left with
const SINK := 0.25        # DEFAULT (gapes/s)
const SHADER := preload("res://blockout/blockout_silt.gdshader")

var puffs: Array = []     # {p, v, r (m), g (gape, m), s (0..1), age, h (its own number)}
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	_rng.seed = 977; var ball := SphereMesh.new(); ball.radius = 1.0; ball.height = 2.0; ball.radial_segments = 12; ball.rings = 6
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_custom_data = true; multimesh.mesh = ball; multimesh.instance_count = MOST; multimesh.visible_instance_count = 0
	var m := ShaderMaterial.new(); m.shader = SHADER; m.render_priority = 2; m.set_shader_parameter("full", 0.85); m.set_shader_parameter("soft", 0.012); m.set_shader_parameter("fine", 4.6); m.set_shader_parameter("lit", Vector2(0.62, 1.12)); m.set_shader_parameter("near_by", Vector2(0.03, 0.15)); material_override = m
	top_level = true; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED; visible = false

func puff(at: Vector3, v: Vector3, gape: float, wide: float, strength: float) -> void:
	if puffs.size() >= MOST: puffs.pop_front()
	puffs.append({"p": at, "v": v, "r": wide * gape * _rng.randf_range(0.8, 1.25), "g": gape, "s": strength, "age": 0.0, "h": _rng.randf()})

## The mouth comes down at `at` on ground that faces n: dust goes out from under it on all sides.
func strike(at: Vector3, n: Vector3, gape: float) -> void:
	var u := n.cross(Vector3(0.31, 0.2, 0.93)).normalized(); var w := n.cross(u); var a := _rng.randf() * TAU
	for k in 16: a += TAU / 16.0 * 3.0 + _rng.randf_range(-0.25, 0.25); var out := u * cos(a) + w * sin(a); puff(at + (out * 0.5 + n * 0.25) * gape, (out * _rng.randf_range(0.8, 5.0) + n * _rng.randf_range(0.6, 1.8)) * gape, gape, _rng.randf_range(0.28, 0.6), _rng.randf_range(0.5, 1.0))

func step(dt: float) -> void:
	if puffs.is_empty(): visible = false; return
	var k := exp(-DRAG * dt); var lo := Vector3.INF; var hi := -Vector3.INF
	for q in puffs: q.age += dt; q.p += (q.v + Vector3.DOWN * SINK * q.g) * dt; q.v *= k
	while not puffs.is_empty() and puffs[0].age > LIFE: puffs.pop_front()
	for i in puffs.size():
		var q: Dictionary = puffs[i]; var r: float = sqrt(q.r * q.r + 2.0 * SPREAD * q.g * q.g * q.age); var thin: float = pow(q.r / r, 1.2)
		multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, q.h * TAU).scaled(Vector3(r, r * (0.7 + 0.3 * q.h), r)), q.p)); multimesh.set_instance_custom_data(i, Color(q.s * thin * smoothstep(0.0, 0.08, q.age) * pow(1.0 - minf(q.age / LIFE, 1.0), 1.2), q.h, 0.0, 0.0))
		lo = lo.min(q.p - Vector3.ONE * r); hi = hi.max(q.p + Vector3.ONE * r)
	multimesh.visible_instance_count = puffs.size(); custom_aabb = AABB(lo, hi - lo) if not puffs.is_empty() else AABB(); visible = not puffs.is_empty()
