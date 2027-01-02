## The mother at her nest, in her place and from the player's own camera (sandboxes/grey_nest/PASS.md): --fixed-fps 30 --path . --script res://tests/test_nest.gd -- [--record res://...] [--film DIR --every 3 --cut 0 60 --size 1280 720]
## She comes in over the nest, is warned, goes up, is seen out on the way up, turns to the side, is let go, hangs still and watches the mother at her eggs.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var a := {"--record": "res://sandboxes/grey_nest/profile.json", "--film": "", "--every": "3"}; var cuts: Array = []; var size_ := Vector2i(1280, 720); var m: KitPlay; var g: GameRoot; var plug; var t := 0.0; var n := 0; var leg := 0; var since := 0.0; var near := 1e9; var was := -1; var look := Vector3.ZERO; var rock := 0; var ball := PhysicsShapeQueryParameters3D.new()
## [where to (from the nest, m; y over the sand), pace, seconds it may take, what she looks at: 1 the fish, 0 ahead]
const TREES := [[Vector3(-4.0, 2.4, -4.5), 0.42, 20.0, 1], [Vector3(-4.0, 2.4, -4.5), 0.0, 3.5, 1], [Vector3(-1.3, 1.7, -1.2), 0.42, 8.0, 1], [Vector3(-1.4, 1.9, -1.2), 0.0, 3.0, 1], [Vector3(-1.4, 6.2, -1.2), 0.5, 7.0, 1], [Vector3(-1.4, 6.2, -1.2), 0.0, 4.0, 1], [Vector3(12.0, 2.6, -0.5), 0.6, 15.0, 1], [Vector3(12.0, 2.6, -0.5), 0.0, 4.0, 1], [Vector3(7.5, 2.4, -2.2), 0.42, 11.0, 1], [Vector3(7.5, 2.4, -2.2), 0.0, 24.0, 1], [Vector3(3.6, 1.5, -1.7), 0.12, 16.0, 1], [Vector3(3.6, 1.5, -1.7), 0.0, 12.0, 1]]      # the same way in the coral trees' hollow: in from the north west over the stone, out to the east
var LEGS := OPEN
const OPEN := [[Vector3(-5.4, 1.5, 1.0), 0.42, 20.0, 1], [Vector3(-5.4, 1.5, 1.0), 0.0, 3.5, 1], [Vector3(-1.6, 1.7, 0.6), 0.42, 7.0, 1], [Vector3(-1.8, 1.9, 0.6), 0.0, 3.0, 1], [Vector3(-1.8, 6.2, 0.6), 0.5, 7.0, 1], [Vector3(-1.8, 6.2, 0.6), 0.0, 4.0, 1], [Vector3(-4.5, 3.4, 13.0), 0.6, 14.0, 1], [Vector3(-4.5, 3.4, 13.0), 0.0, 4.0, 1], [Vector3(-3.1, 1.6, 4.5), 0.42, 11.0, 1], [Vector3(-3.1, 1.6, 4.5), 0.0, 28.0, 1]]
func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for i in u.size():
		if a.has(u[i]): a[u[i]] = u[i + 1]
		if u[i] == "--cut": cuts.append([float(u[i + 1]), float(u[i + 2])])
		if u[i] == "--size": size_ = Vector2i(int(u[i + 1]), int(u[i + 2]))
	if "tree" in a["--record"]: LEGS = TREES
	if cuts.is_empty(): cuts = [[0.0, 85.0]]
	if a["--film"] != "": DirAccess.make_dir_recursive_absolute(a["--film"]); DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)
func _packet(_t: float) -> Object:
	var p = Packet.new(); if leg >= LEGS.size(): return p
	var l: Array = LEGS[leg]; var her: Vector3 = g.girl.centre(); var to: Vector3 = plug.mind.nest + l[0] - her; var see: Vector3 = (plug.mind.fish[0].pos if plug.mind.fish[0].pos.distance_to(her) < 14.0 else plug.mind.nest) - g.cam.global_position; look = look.lerp(see, 0.06) if look != Vector3.ZERO else see      # as the camera sees her, and held to one side of the diver
	var dt := 1.0 / Engine.physics_ticks_per_second; g.cam.yaw = rotate_toward(g.cam.yaw, atan2(-look.x, -look.z) - 0.33, 1.5 * dt); g.cam.pitch = move_toward(g.cam.pitch, clampf(atan2(look.y, Vector2(look.x, look.z).length()) - 0.08, -0.9, 0.5), 0.9 * dt)
	if to.length() > 0.4:      # the stick is held toward where she goes, whatever she looks at
		var f := Vector3(-sin(g.cam.yaw), 0, -cos(g.cam.yaw)); var r := f.cross(Vector3.UP); var d := to.normalized(); p.move = Vector2(d.dot(r), d.dot(f)) * (l[1] * clampf(to.length() / 1.5, 0.4, 1.0) if l[1] > 0.0 else minf(0.3 * to.length(), 0.4)); p.ascend = to.y > 0.35; p.descend_amount = clampf(-to.y - 0.2, 0.0, 1.0); p.descend = p.descend_amount > 0.5
	return p
func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done or m.kit == null: return false
	if plug == null:
		for q in g.level.plugs: if q.get("rec") != null and q.rec is Dictionary and q.rec.get("mind") == "nester": plug = q
		g.input_source = _packet
	t += dt; since += dt; var her: Vector3 = g.girl.centre(); var l: Array = LEGS[mini(leg, LEGS.size() - 1)]; var f = plug.mind.fish[0]; near = minf(near, f.pos.distance_to(g.girl.eye_point()))
	if since > l[2] or l[1] > 0.0 and her.distance_to(plug.mind.nest + l[0]) < 0.6: print("  leg %d over at %.1f s, she %s" % [leg, t, (her - plug.mind.nest).snappedf(0.1)]); leg += 1; since = 0.0
	if f.state != was: was = f.state; print("%.1f s %s, %.1f m off, she %s, inside %.1f m, trust %.2f" % [t, plug.mind.State.find_key(was), f.far, (her - plug.mind.nest).snappedf(0.1), plug.mind.inside(her), plug.mind.trust])
	if ball.shape == null: ball.shape = SphereShape3D.new(); ball.shape.radius = 0.2; ball.collision_mask = 1
	ball.transform.origin = f.pos
	if not root.get_world_3d().direct_space_state.intersect_shape(ball, 1).is_empty(): rock += 1; if rock % 15 == 1: print("  in rock or sand at %.1f s, %s from the nest" % [t, (f.pos - plug.mind.nest).snappedf(0.1)])
	if leg < LEGS.size() and t < cuts[-1][1]: return false
	print("nearest %.2f m, %.3f ms a tick, %d runs, %d ticks with her body in rock or sand" % [near, plug.tick_ms / maxi(plug.ticks, 1), plug.mind.runs, rock]); return true
func _process(_d: float) -> bool:
	if a["--film"] == "" or plug == null: return false
	n += 1; var e := int(a["--every"]); var on: bool = cuts.any(func(c): return t >= c[0] - 0.8 and t <= c[1]) and (n + 1) % e < 2; root.disable_3d = not on
	if on and n % e == 0 and cuts.any(func(c): return t >= c[0] and t <= c[1]): var f := "%s/%05d.jpg" % [a["--film"], int(round(t * 30))]; RenderingServer.frame_post_draw.connect(func(): root.get_texture().get_image().save_jpg(f, 0.92), CONNECT_ONE_SHOT)
	return false
