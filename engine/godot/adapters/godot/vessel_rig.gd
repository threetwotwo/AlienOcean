## A small sub in the world, Godot adapter 0.1.0 (thread "Design and build the ships", 25 Dec 2026): one plug of GameRoot that owns the sub's drive
## (core/m09_vessel/submersible.gd), its solid hull, its drawing and the eased way of the camera from her to the sub and back.
##   var v := VesselRig.new(); v.game = game; v.start = Transform3D(...); game.register_plug(v)
## Who moves it: while she sits in the driver's seat her own motor does (aboard.gd calls drive), so seat and girl are of the same step; else plug_tick.
## With nobody at the sticks it stands still in the water and lifts itself until a child can swim in under the door.
class_name VesselRig
extends Node3D

const Sub := preload("res://core/m09_vessel/submersible.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
const RECORD := "res://core/m09_vessel/small_sub.json"
const CAM_EASE := 1.8         # s: from following her to following the sub

var game = null
var start := Transform3D()
var id := "small_sub"
var rec := {}
var sub = Sub.new()
var velocity := Vector3.ZERO
var drift := Vector3.ZERO     # m/s: what the water does to it (tests)
var hull := AnimatableBody3D.new()
var body := Node3D.new()      # what is drawn; follows between steps
var _girl = null
var _wq = null
var _driven := false
var _last := Vector3.ZERO
var _x0 := Transform3D(); var _x1 := Transform3D()
var _cam_w := 0.0
var _env := {}
var deepest := 0.0            # m: the deepest the hull has been in rock after a step (tests read it)

func _init() -> void:
	name = "SmallSub"
	rec = JSON.parse_string(FileAccess.get_file_as_string(RECORD))
	for k in rec.drive: sub.config[k] = rec.drive[k]

func plug_ready(services) -> void:
	SeaFloorMap.mark_mover(self)
	if game == null: game = get_parent()
	_girl = game.girl; top_level = true
	if not is_inside_tree(): game.add_child(self)
	hull.sync_to_physics = false; hull.collision_layer = 1; hull.collision_mask = 0; hull.top_level = true
	for q in rec.hull_balls:
		var c := CollisionShape3D.new(); var s := SphereShape3D.new(); s.radius = q[3]; c.shape = s; c.position = Vector3(q[0], q[1], q[2]); hull.add_child(c)
	add_child(hull); body.top_level = true; add_child(body); _draw_grey()
	_wq = WorldQuery.new(get_world_3d(), 1); _wq.exclude.append(hull.get_rid()); _wq.exclude.append(_girl.body.get_rid())
	_env = {"resolve_collisions": _resolve}
	sub.set_pose(start.origin, start.basis.get_euler().y); _last = sub.pos; _x0 = frame(); _x1 = _x0; _place()
	services.actors.add(id, "vessel", 1.6, {"label": "sub", "half_len": 1.0, "axis": Vector3.FORWARD})
	if game.cam != null: game.cam.frame_filter = _follow

func frame() -> Transform3D: return sub.frame()
func act(): return _girl.body.motor.act
func girl_aboard() -> bool: return act().kind == "aboard" and act().aboard.vessel == self and act().holding()
func room_below() -> float:
	var d := frame() * Vector3(rec.door[0], rec.door[1], rec.door[2]); var h: Dictionary = _wq.ray_down(d.x, d.z, d.y + 0.9, 60.0)
	return d.y - (h.position as Vector3).y if not h.is_empty() else 60.0

## input {} = nobody at the sticks
func drive(dt: float, input: Dictionary) -> void:
	_driven = true
	var w = game.services.water; sub.config.surface_y = w.water_y(sub.pos.x, sub.pos.z, game.clock.t) if w != null and w.level > -999.0 else 1e6
	if input.is_empty():
		var need: float = float(rec.door_room) + 0.1 - room_below()
		input = {"up": clampf(need * 1.5, -0.0, 0.6), "pitch_delta": clampf(-sub.aim_pitch, -0.8 * dt, 0.8 * dt)}
	sub.pos += drift * dt
	sub.update(dt, input, _env); velocity = sub.vel + drift

func plug_tick(dt: float, _services) -> void:
	var a = act(); var inp = game.last_inp
	if inp != null and inp.board_pressed:
		if a.kind == "aboard": a.leave_vessel()
		else: _girl.body.motor.request_board(self)
	if not _driven: drive(dt, {})
	_driven = false; _x0 = _x1; _x1 = frame(); _place()
	var on := girl_aboard(); _exclude(on)
	if a.kind == "aboard" and a.aboard.vessel == self and game.cam != null:      # the view belongs to the aim she really has
		game.cam.yaw = _girl.body.motor.swimmer.target_yaw; game.cam.pitch = _girl.body.motor.swimmer.target_pitch
	_cam_w = move_toward(_cam_w, 1.0 if on and act().phase != "leave" else 0.0, dt / CAM_EASE)

func plug_write_actors(services) -> void: services.actors.move(id, frame() * Vector3(0, 0, 0.5), velocity, -frame().basis.z, 1.0)
func _place() -> void: global_transform = _x1; hull.global_transform = _x1; body.global_transform = _x1
func _process(_d: float) -> void:
	if ViewSmoother.on and _x0.origin.distance_to(_x1.origin) < 1.0: body.global_transform = _x0.interpolate_with(_x1, Engine.get_physics_interpolation_fraction())

## in the cabin the hull is not a wall for her hands, her camera or her floor
func _exclude(on: bool) -> void:
	for q in [_girl.wq, game.cam]:
		if q == null: continue
		var has: bool = q.exclude.has(hull.get_rid())
		if on and not has: q.exclude.append(hull.get_rid())
		elif not on and has: q.exclude.erase(hull.get_rid())

func _follow(f: Dictionary, _t: float) -> Dictionary:
	if _cam_w <= 0.0: return f
	var w := smoothstep(0.0, 1.0, _cam_w); var o := f.duplicate(); var c: Dictionary = rec.camera
	o.pos = (f.pos as Vector3).lerp(sub.pos + Vector3.UP * 0.1, w); o.vel = velocity; o.speed = velocity.length(); o.max_speed = sub.config.boost_max_speed; o.is_boosting = sub.is_boosting and w > 0.5
	o.radius = lerpf(f.radius, 1.6, w); o.roll = lerpf(f.roll, sub.roll, w); o.surface_ceiling_y = f.surface_ceiling_y; o.floor_margin = lerpf(f.floor_margin, 0.6, w)
	var p: Dictionary = (f.camera_profile as Dictionary).duplicate()
	for k in c: p[k] = lerpf(float(p.get(k, c[k])), float(c[k]), w)
	o.camera_profile = p
	return o

## One ball of the hull against the world: swept first when it went far in one step, then pushed out of what it touches.
func _resolve(p: Vector3, v: Vector3, r: float) -> Dictionary:
	var out := {"pos": p, "vel": v, "impact": 0.0, "contact": false, "slide_speed": 0.0, "material": "rock"}
	if r == float(sub.config.radius):
		var m := p - _last
		if m.length() > r * 0.35 and m.length() < 5.0:
			var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = r * 0.9; q.shape = s; q.transform.origin = _last; q.motion = m; q.collision_mask = 1; q.exclude = _wq.exclude
			var k := get_world_3d().direct_space_state.cast_motion(q)
			if k[0] < 1.0: p = _last + m * k[1]
	for i in 5:
		var h: Dictionary = _wq.nearest_surface(p, r)
		if h.is_empty(): break
		var n: Vector3 = h.normal; var pen := r - (p - (h.point as Vector3)).dot(n)
		if n.length_squared() < 0.25 or pen < 1e-4: break
		p += n * pen; var vn := v.dot(n); out.contact = true
		if vn < 0.0: out.impact = maxf(out.impact, -vn); v -= n * vn
	if out.contact: out.slide_speed = v.length()
	out.pos = p; out.vel = v
	if r == float(sub.config.radius): _last = p
	return out

## Grey stand-in, the same sizes as the design (A): hull, window, ears, ducts, skids, seats, the ring.
func _draw_grey() -> void:
	var g := func(m: Mesh, at: Vector3, col: Color, sc := Vector3.ONE, rot := Vector3.ZERO, alpha := 1.0) -> void:
		var i := MeshInstance3D.new(); i.mesh = m; i.transform = Transform3D(Basis.from_euler(rot) * Basis.from_scale(sc), at)
		var mt := StandardMaterial3D.new(); mt.albedo_color = Color(col, alpha); mt.roughness = 0.6; mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		if alpha < 1.0: mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		i.material_override = mt; body.add_child(i)
	var tor := func(r: float, w: float) -> TorusMesh: var t := TorusMesh.new(); t.inner_radius = r - w; t.outer_radius = r + w; return t
	var yel := Color("f4aa18"); var cre := Color("f7edd8"); var tea := Color("1d5866"); var red := Color("b3202c")
	g.call(_shell(), Vector3.ZERO, yel)
	var dome := SphereMesh.new(); dome.radius = 0.95; dome.height = 0.95; dome.is_hemisphere = true
	g.call(dome, Vector3(0, 0, -0.08), Color(0.7, 0.9, 0.95), Vector3.ONE, Vector3(-PI * 0.5, 0, 0), 0.16)
	g.call(tor.call(1.02, 0.08), Vector3(0, 0, -0.08), red, Vector3.ONE, Vector3(PI * 0.5, 0, 0)); g.call(tor.call(0.44, 0.05), Vector3(rec.door[0], rec.door[1], rec.door[2]), red)
	var cy := CylinderMesh.new(); cy.top_radius = 0.36; cy.bottom_radius = 0.36; cy.height = 0.34; var bx := SphereMesh.new(); bx.radius = 0.5; bx.height = 1.0
	var sk := CapsuleMesh.new(); sk.radius = 0.08; sk.height = 2.2
	for s: float in [-1.0, 1.0]:
		g.call(cy, Vector3(1.10 * s, 0.02, -0.05), red, Vector3(0.9, 0.6, 0.9), Vector3(0, 0, PI * 0.5)); g.call(tor.call(0.34, 0.07), Vector3(1.16 * s, 0.16, 1.28), cre, Vector3(1, 2.4, 1), Vector3(PI * 0.5, 0, 0)); g.call(sk, Vector3(0.74 * s, -1.30, 0.2), cre, Vector3.ONE, Vector3(PI * 0.5, 0, 0))
	for q in rec.seats:
		var a := Vector3(q.at[0], q.at[1], q.at[2]); g.call(bx, a + Vector3(0, -0.08, 0), cre, Vector3(0.46, 0.16, 0.5)); g.call(bx, a + Vector3(0, 0.28, 0.30), cre, Vector3(0.46, 0.56, 0.16))
		for h in q.hands: g.call(bx, Vector3(h[0], h[1] - 0.02, h[2] - 0.02), red, Vector3(0.05, 0.09, 0.05))
	g.call(bx, Vector3(0, -0.52, -0.50), tea, Vector3(1.3, 0.2, 0.3)); g.call(bx, Vector3(0, -0.72, -0.05), cre, Vector3(1.2, 0.05, 0.9))

## a round hull open in front and behind (round window) with the ring's hole left out of the belly
func _shell() -> Mesh:
	var pr := [[-0.10, 1.07], [0.45, 1.05], [1.0, 0.88], [1.25, 0.74]]; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var n := 48; var m := 28
	var at := func(i: int, j: int) -> Vector3:
		var z := lerpf(-0.10, 1.25, float(i) / m); var r := 0.0
		for k in 3: if z >= pr[k][0] - 1e-6: r = lerpf(pr[k][1], pr[k + 1][1], smoothstep(0.0, 1.0, clampf((z - pr[k][0]) / (pr[k + 1][0] - pr[k][0]), 0, 1)))
		var a := TAU * j / n; return Vector3(cos(a) * r, sin(a) * r * 0.98, z)
	for i in m:
		for j in n:
			var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]; var c: Vector3 = (q[0] + q[2]) * 0.5
			if c.y < 0.0 and Vector2(c.x - float(rec.door[0]), c.z - float(rec.door[2])).length() < 0.42: continue
			for k in [0, 2, 1, 0, 3, 2]: st.set_smooth_group(0); st.add_vertex(q[k])
	st.generate_normals(); return st.commit()
