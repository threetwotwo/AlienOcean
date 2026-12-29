## Blockout puzzle 0.1.0 (blockout kit, thread "Add puzzles to the world", 29 Dec 2026): the moving part of a puzzle place, from a plain record. Gary: "The world should give player some challenge/platforming puzzle."
## She swims, so a gap is nothing to her: here MOVING WATER does what gravity does in other games. Record "puzzle" (metres, as the level's; the terrain kit writes it):
##   rivers [{id, at: [[x, y, z], ...], half: m each side, speed, soft, top, bottom, pulse: [s, share at its weakest, share of the time it is weak], stone, when: 0|1}]
##          a wide body of water that moves as one from bed to surface; "pulse" = it breathes; "stone" + "when" = it runs only while that stone stands so
##   lees   [{at, r, long, top}]      calm water behind a rock, `long` m down the river. STAND-IN for flow round solids (LagoonCurrent.solid_distance, water thread): remove when that exists
##   stones [{id, at (hinge), pivot: true = the hinge is in its middle, long, high, closed: [e, n], open: [e, n]}]      a slab that turns on a hinge when she swims against it; the water follows it over TURN s
##   sparks {hush: s}                  living lights: they flash where water is stirred. Her own light drowns the current's, so she must hang still to see the way
##   goal   {at, r}                    noted in `events` when she is there
## The water is seen by streaks that drift with it (none in calm water): no sign, no display.
class_name BlockoutPuzzle
extends Node3D

const StirS := preload("res://blockout/blockout_stir.gd")
const Kit := preload("res://blockout/blockout_kit.gd")
const STREAKS := 1500
const FAR := 26.0
const TURN := 2.5
var rivers: Array = []; var lees: Array = []; var stones: Array = []; var goal := {}; var sparks := {}
var events: Array = []                 # [t, what]
var stir = null
var t := 0.0
var y0 := 0.0
var _flow: LagoonCurrent = null
var _mm: MultiMesh; var _p := PackedVector3Array(); var _v := PackedVector3Array(); var _age := PackedFloat32Array(); var _life := PackedFloat32Array(); var _next := 0
var _rng := RandomNumberGenerator.new()

func setup(rec: Dictionary, surface_y: float) -> void:
	name = "Puzzle"; y0 = surface_y; _rng.seed = 5; goal = rec.get("goal", {}); sparks = rec.get("sparks", {})
	for q: Dictionary in rec.get("rivers", []):
		var l := PackedVector3Array(); for a: Array in q.at: l.append(_w(a))
		var o := {"id": q.get("id", ""), "l": l, "half": float(q.half), "speed": float(q.speed), "soft": float(q.get("soft", 1.5)), "top": y0 + float(q.get("top", 1.0)), "bottom": y0 + float(q.get("bottom", -60.0)), "pulse": q.get("pulse", []), "stone": q.get("stone", ""), "when": int(q.get("when", 1)), "gain": 1.0}
		var b := AABB(l[0], Vector3.ZERO); for a in l: b = b.expand(a)
		b = b.grow(o.half + o.soft); b.position.y = o.bottom - o.soft; b.end.y = o.top + o.soft; o.box = b; rivers.append(o)
	for q: Dictionary in rec.get("lees", []): lees.append({"p": _w(q.at), "r": float(q.r), "long": float(q.long), "top": y0 + float(q.get("top", 0.0))})
	for q: Dictionary in rec.get("stones", []): stones.append(_stone(q))
	for r in rivers: r.gain = _want(r)
	if not sparks.is_empty(): stir = StirS.new(); add_child(stir)
	var box := SphereMesh.new(); box.radius = 0.5; box.height = 1.0; box.radial_segments = 6; box.rings = 5      # thin, pointed at both ends
	var m := StandardMaterial3D.new(); m.albedo_color = Color.WHITE; m.vertex_color_use_as_albedo = true; m.roughness = 1.0; box.material = m
	_mm = MultiMesh.new(); _mm.transform_format = MultiMesh.TRANSFORM_3D; _mm.use_colors = true; _mm.mesh = box; _mm.instance_count = STREAKS
	var mi := MultiMeshInstance3D.new(); mi.name = "Streaks"; mi.multimesh = _mm; mi.top_level = true; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.custom_aabb = AABB(Vector3(-500, -200, -500), Vector3(1000, 400, 1000)); mi.visible = sparks.is_empty(); add_child(mi)
	_p.resize(STREAKS); _v.resize(STREAKS); _age.resize(STREAKS); _life.resize(STREAKS); _life.fill(0.0)
	for i in STREAKS: _mm.set_instance_color(i, Color(0.95, 0.97, 1.0) if i % 5 > 1 else Color(0.50, 0.44, 0.38)); _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-3), Vector3(0, -900, 0)))

func _w(a: Array) -> Vector3: return Vector3(a[0], float(a[2]) + y0, -float(a[1]))

## ---- the water ----
func _want(r: Dictionary) -> float:
	var k := 1.0
	if r.stone != "": var s: Dictionary = stones.filter(func(q): return q.id == r.stone)[0]; k = s.k if r.when == 1 else 1.0 - s.k
	return k * breath(r, t)

## how strong a breathing river runs at `at` s: full, then a lull, eased over 0.8 s
static func breath(r: Dictionary, at: float) -> float:
	if r.pulse.is_empty(): return 1.0
	var T := float(r.pulse[0]); var weak := T * float(r.pulse[2]); var x := fposmod(at + (float(r.pulse[3]) if r.pulse.size() > 3 else 0.0), T)      # a fourth number: seconds ahead of the others
	return lerpf(1.0, float(r.pulse[1]), smoothstep(0.0, 0.8, x) * (1.0 - smoothstep(weak - 0.8, weak, x)))

func water(p: Vector3) -> Vector3:
	var v := Vector3.ZERO
	for r: Dictionary in rivers:
		if absf(r.gain) < 0.01 or not (r.box as AABB).has_point(p): continue
		var l: PackedVector3Array = r.l; var best := INF; var dir := Vector3.ZERO; var tall := absf(l[-1].y - l[0].y) > 2.0      # a river that climbs is a pipe; a level one reaches from its bed to the surface
		for i in l.size() - 1:
			var a := l[i]; var b := l[i + 1]; var q := p
			if not tall: a.y = 0.0; b.y = 0.0; q.y = 0.0
			var c := Geometry3D.get_closest_point_to_segment(q, a, b); var d := q.distance_to(c)
			if d < best: best = d; dir = (b - a).normalized()
		var k: float = (1.0 - smoothstep(r.half - r.soft, r.half, best)) * r.gain
		if not tall:
			var a0 := l[0]; var a1 := l[1]; var b0 := l[-2]; var b1 := l[-1]; var over := maxf((a0 - p).dot((a1 - a0).normalized()), (p - b1).dot((b1 - b0).normalized())); k *= 1.0 - smoothstep(0.0, 4.0, over)      # its ends are square, not round
			k *= smoothstep(r.bottom - 0.6, r.bottom + 0.2, p.y) * (1.0 - smoothstep(r.top - 0.2, r.top + 0.6, p.y))
			for e: Dictionary in lees: k *= 1.0 - shield(e, dir, p)
		v += dir * (r.speed * k)
	return v

static func shield(e: Dictionary, dir: Vector3, p: Vector3) -> float:
	var d := Vector2(p.x - e.p.x, p.z - e.p.z); var u := Vector2(dir.x, dir.z).normalized(); var a := d.dot(u); var s := absf(d.dot(Vector2(-u.y, u.x)))
	return smoothstep(-e.r * 1.3, -e.r * 0.4, a) * (1.0 - smoothstep(e.long * 0.75, e.long, a)) * (1.0 - smoothstep(e.r * 0.85, e.r * 1.25, s)) * (1.0 - smoothstep(e.top, e.top + 1.2, p.y))

## ---- the stones ----
func _stone(q: Dictionary) -> Dictionary:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; b.collision_layer = 1; add_child(b); var long := float(q.long); var high := float(q.high)
	var m := SphereMesh.new(); m.radius = 0.5; m.height = 1.0; var mi := MeshInstance3D.new(); mi.mesh = m; mi.scale = Vector3(1.1, high, long); mi.position = Vector3(0, 0, -long * 0.46) if not q.get("pivot", false) else Vector3.ZERO; var mat := Kit.grey_material().duplicate(); mat.set_shader_parameter("base", Color(0.74, 0.60, 0.42)); mi.material_override = mat; b.add_child(mi)
	var sh := ConvexPolygonShape3D.new(); var pts := PackedVector3Array(); for v in m.get_faces(): pts.append(v * mi.scale + mi.position)
	sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; b.add_child(cs)
	var a := atan2(-float(q.closed[0]), float(q.closed[1])); var c := a + wrapf(atan2(-float(q.open[0]), float(q.open[1])) - a, -PI, PI)
	b.position = _w(q.at); b.rotation.y = a; return {"id": q.id, "b": b, "a": a, "c": c, "long": long, "high": high, "mid": -long * 0.46 if not q.get("pivot", false) else 0.0, "x": 0.0, "goal": 0, "was": 0, "since": 9.0, "k": 0.0}

func _push(s: Dictionary, dt: float, services) -> void:
	var girl = services.actors.player(); var b: AnimatableBody3D = s.b; var tall: float = s.high; var far: float = s.long
	var q: Vector3 = b.global_transform.affine_inverse() * (girl.pos as Vector3); var mid: float = s.mid; var near: bool = absf(q.x) < 1.7 and absf(q.z - mid) < far * 0.5 + 0.5 and absf(q.y) < tall * 0.5 + 0.6
	var f := Vector3.ZERO; var gr = get_parent().get_parent()
	if near and gr is GameRoot and gr.last_inp != null: f = b.global_transform.basis.inverse() * (Basis.from_euler(Vector3(gr.last_inp.cam_pitch, gr.last_inp.cam_yaw, 0)) * Vector3(gr.last_inp.move.x, 0, -gr.last_inp.move.y))
	var turn := 0.0
	if f.x * -signf(q.x) > 0.3: turn = clampf(q.cross(f).y / (far * 0.35), -1.0, 1.0)      # she leans on it: the further from its hinge, the easier; dead on the hinge nothing moves
	if absf(turn) > 0.08: s.x = clampf(s.x + dt * 0.42 * turn * signf(s.c - s.a), -1.0 if mid == 0.0 else 0.0, 1.0)      # slow and heavy; a stone hinged in its middle turns either way
	elif s.x != 0.0 and absf(s.x) < 1.0: s.x = move_toward(s.x, signf(s.x) if absf(s.x) > 0.5 else 0.0, dt * 0.35)      # past half way the water takes it, before that it falls back
	var now := 1 if absf(s.x) > 0.5 else 0
	if now != s.goal: s.goal = now; events.append([snappedf(t, 0.01), "stone %s %s" % [s.id, ["back", "turned"][now]]])
	s.since = 0.0 if now != s.was else s.since + dt; s.was = now
	if s.since > 1.2: s.k = move_toward(s.k, float(now), dt / TURN)      # the water needs a moment to find its new way
	b.rotation.y = s.a + (s.c - s.a) * signf(s.x) * smoothstep(0.0, 1.0, absf(s.x))

## ---- every tick ----
func plug_ready(services) -> void: _flow = services.water.flow; _flow.more = water

const CARRY := 0.78                    # what the motor's own soft current leaves out (measured: it moves her at about a quarter of the water's speed)

func plug_tick(dt: float, services) -> void:
	t += dt; var her: Vector3 = services.actors.player().pos; var gr = get_parent().get_parent()
	if gr is GameRoot and not gr.girl.body.carry.is_valid(): gr.girl.body.carry = func(p: Vector3) -> Vector3: return water(p) * CARRY
	for s in stones: _push(s, dt, services)
	if gr is GameRoot: _leave(gr.girl)
	for r in rivers: r.gain = _want(r)
	if not goal.is_empty() and events.filter(func(e): return e[1] == "goal").is_empty() and her.distance_to(_w(goal.at)) < float(goal.r): events.append([snappedf(t, 0.01), "goal"])
	if stir != null: _glow(dt, her, services.actors.player().vel)
	else: _streaks(dt, her)

## Rising water carries her on the outside of her own speed; when it ends at the surface that speed is still hers (she was moving that fast), so rising water makes a higher leap.
var _lift := 0.0
func _leave(girl) -> void:
	var sw = girl.body.motor.swimmer; var up: float = water(sw.pos).y * CARRY
	if sw.pos.y > y0 - 0.15 and sw.pos.y < y0 + 0.45 and sw.vel.y > 0.0: return      # her own last kick through the surface comes first (swimmer_locomotion, the breach)
	if sw.pos.y > y0 - 0.15:
		if _lift > 0.4 and sw.vel.y > 1.0: sw.vel.y += _lift; events.append([snappedf(t, 0.01), "leaps with %.1f m/s of the water's" % _lift])
		_lift = 0.0
	else: _lift = maxf(up, _lift - 0.15)

func _low(q: Vector3) -> Vector3:
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(q.x, minf(q.y + 3.0, y0 - 1.0), q.z), Vector3(q.x, y0 - 30.0, q.z)))
	return q if h.is_empty() else (h.position as Vector3) + Vector3.UP * _rng.randf_range(0.06, 0.5)

func _streaks(dt: float, her: Vector3) -> void:
	var eye := get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() != null else her
	for i in STREAKS:
		_age[i] += dt
		if _age[i] >= _life[i]:
			_life[i] = 0.0
			if (i + _next) % 6 != 0: continue
			var q := her; var v := Vector3.ZERO
			for k in 4:                                       # looks for moving water a few times: a narrow river gets as many as a wide one
				q = her + Vector3(_rng.randf_range(-FAR, FAR), _rng.randf_range(-9.0, 9.0), _rng.randf_range(-FAR, FAR)) * sqrt(_rng.randf()); v = water(q)
				if v.length() >= 0.5: break
			if absf(v.y) > 0.5 * v.length() and i % 7 > 0: v = Vector3.ZERO      # a narrow rising stream would fill up with them
			if i % 5 < 2 and absf(v.y) < 0.5 * v.length(): q = _low(q); v = water(q)      # sand runs low over the bed: bare quiet sand is calm water
			if q.y > y0 - 0.3 or v.length() < 0.5: _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-3), Vector3(0, -900, 0))); continue
			_p[i] = q; _v[i] = v; _age[i] = 0.0; _life[i] = _rng.randf_range(1.2, 2.4)
		if (i + _next) % 6 == 0: _v[i] = _v[i].lerp(water(_p[i]), 0.6)
		_p[i] += _v[i] * dt; var sp := _v[i].length()
		if sp < 0.4 or _p[i].y > y0 - 0.25: _life[i] = 0.0; _mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 1e-3), Vector3(0, -900, 0))); continue
		var wide := clampf(_p[i].distance_to(eye) * 0.0032, 0.006, 0.05) * smoothstep(1.5, 4.0, _p[i].distance_to(eye))      # about as thin near her as far off
		var f := sin(PI * clampf(_age[i] / maxf(_life[i], 0.1), 0.0, 1.0)); var z := _v[i] / sp; var x := z.cross(Vector3.UP); x = x.normalized() if x.length() > 0.05 else Vector3.RIGHT
		_mm.set_instance_transform(i, Transform3D(Basis(x * f * wide, x.cross(z) * f * wide, z * (0.12 + sp * 0.16) * f), _p[i]))
	_next = (_next + 1) % 6

## in the dark: she lights what she stirs; the current lights its own way, fainter, and only as far as she can tell it from her own light
func _glow(dt: float, her: Vector3, vel: Vector3) -> void:
	stir.stir(her, vel, 0.45, dt); stir.stir(her, vel, 0.45, dt)
	for i in 14:
		var q := her + Vector3(_rng.randf_range(-14, 14), _rng.randf_range(-6, 6), _rng.randf_range(-14, 14)); var v := water(q)
		if v.length() > 0.3: stir.stir(q, v, 0.25, 0.10)
	stir.tick(dt)
