## The wash behind ducted jets (27 Dec 2026, 2.0.0): girl's backpack now, made for Atlas and the ships too (their jets are the same part, larger: set `wide` to the nozzle's radius).
## The water that leaves a jet is air too fine to see, in puffs: each leaves the nozzle, is slowed by the water it runs into, swells, tears and is gone in half a second. A puff is
## written once, when it is born; the card moves it from there (look/jet_wash.gdshader), so a jet costs her step a few numbers. It bends behind a turn by itself.
## (1.0.0 was one tube a jet: in bright sun two white stripes, and wider, two cones of glass. A cloud has no outline, so nothing with an outline can draw it.)
## Use: add_child(wash); each tick wash.step([[where, which way], ..], how fast its owner goes (m/s, world), 0..1 how hard they push, dt)
class_name JetWash
extends MultiMeshInstance3D
const RATE := 110.0     # puffs a second and jet at full push
const LIFE := 0.56      # s
const EACH := 66        # places for each jet: RATE x LIFE and a few
var wide := 0.019       # m, a nozzle's radius
var throw := 5.4        # m/s: how fast the water leaves at full push, past the water it is thrown into
var far := 14.0         # m: not drawn beyond
var born := 0
var _t := 0.0; var _due := 0.0; var _next := 0; var _last := -99.0; var _was: Array = []

func _init() -> void:
	top_level = true; name = "JetWash"; cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; gi_mode = GeometryInstance3D.GI_MODE_DISABLED; visible = false
	var m := ShaderMaterial.new(); m.shader = load("res://look/jet_wash.gdshader"); m.render_priority = 1; m.set_shader_parameter("life", LIFE); material_override = m

func _grow(n: int) -> void:      # before they are needed, so that the first push does not wait for their shader
	if multimesh != null and multimesh.instance_count >= n * EACH: return
	var q := QuadMesh.new(); q.size = Vector2(2, 2); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = n * EACH
	for i in mm.instance_count: mm.set_instance_custom_data(i, Color(-99.0, 0, 0, 0)); mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-4), Vector3.ZERO))
	multimesh = mm; _next = 0

func step(jets: Array, vel: Vector3, push: float, dt: float) -> void:
	_grow(jets.size())
	if push <= 0.01 and _t - _last > LIFE: visible = false; _was = []; return      # off, and the last of it gone
	_t += dt; var mid := Vector3.ZERO
	for j in jets: mid += j[0] as Vector3
	mid /= maxi(jets.size(), 1)
	if _was.size() != jets.size() or (jets.size() > 0 and (_was[0] as Vector3).distance_to(jets[0][0]) > 1.5): _was = jets.map(func(j): return j[0]); _due = 0.0
	if push > 0.01:
		_last = _t; _due += dt * RATE * (0.45 + 0.55 * push); var n := mini(int(_due), EACH); _due -= n
		for k in n:
			var old := (float(n - 1 - k) + fposmod(_due, 1.0)) / (RATE * (0.45 + 0.55 * push))      # s since it left, so that they stand evenly whatever the picture rate
			for i in jets.size():
				var to: Vector3 = jets[i][1]; var at: Vector3 = (jets[i][0] as Vector3).lerp(_was[i], clampf(old / maxf(dt, 1e-5), 0.0, 1.0))
				var u := to * throw * (0.35 + 0.65 * push) + vel * 0.10; var run := u - vel      # against the water, and against her: what is just out of the nozzle is drawn as long as the gap to the next
				multimesh.set_instance_transform(_next, Transform3D(Basis(u, run, Vector3(run.length() / RATE, 0, 0)), at))
				multimesh.set_instance_custom_data(_next, Color(_t - old, randf(), push * push, wide)); _next = (_next + 1) % multimesh.instance_count; born += 1
	for i in jets.size(): _was[i] = jets[i][0]
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null; visible = cam == null or cam.global_position.distance_to(mid) < far
	custom_aabb = AABB(mid - Vector3.ONE * 4.5, Vector3.ONE * 9.0); (material_override as ShaderMaterial).set_shader_parameter("now", _t)
