## Sub film 0.1.0 (thread "Design and build the ships", 25 Dec 2026): the girl boards the small sub from below, drives a round and climbs out, through the game's own
## input and camera, over plain sand (three minutes on the cloud; the light over the stand-in floor is too bright, judge movement only). CAM=game the player's own camera, CAM=first from her eyes, CAM=side|under|cabin|seats a camera beside the sub, CAM=cut all in one take, CAM=turn its eight views, CAM=at from EYE=x,y,z,x,y,z (where from, where to, in the place's own measure).
## OUT=dir W=1280 HH=720 FROM=0 TO=24 (s) EVERY=2 (frames) ROCKS=1 stones to steer by, PLACE=a place's profile.json with SUB=x,y,z,degrees, PING=s the sonar goes out then, DEEP=2.6 HIGH=0.9 5 m of water, START=x,y,z SWELL=1.6,0 (boarding in a swell), WAY=slides, SEAT=0|1|2 she sits there from the start. Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl OUT=/tmp/sub xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/sub_film.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var v: VesselRig; var frame := 0; var n := 0; var t := 0.0; var cam: Camera3D = null; var sat := -1.0; var placed := false
const VIEWS := [Vector3(0, 0, -5.2), Vector3(3.6, 1.0, -3.6), Vector3(5.2, 0, 0), Vector3(3.4, 1.9, 3.4), Vector3(0, 0.6, 5.2), Vector3(-3.6, -1.9, -3.2), Vector3(0, 2.45, 0.01), Vector3(0.01, -5.4, 0)]
var turn_ := 0; var _set := false; var eye: Node
const AT := Vector3(110, 0, 110)      # away from the lagoon's own ground
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
static var DEEP := float(_env("DEEP", "4.6"))      # m the sand lies under the stand-in lagoon's: 7 m of water (2.6: 5 m)
var start := _env("START", "1.4,-1.0,3.4").split_floats(","); var swell := _env("SWELL", "0,0").split_floats(",")      # where she is in the ship's frame; how hard the water shoves her on her way to the door (m/s2) and which way first, as in tests/test_sub_play.gd
var out := _env("OUT", "/tmp/sub"); var to_ := float(_env("TO", "24")); var from_ := float(_env("FROM", "0")); var every := int(_env("EVERY", "2")); var view := _env("CAM", "game")

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(out)
	if _env("PLACE", "") != "":      # a real place with a sub of its own
		g = preload("res://adapters/godot/kit_play.gd").make_game(_env("PLACE", "")); g.input_source = _inp; root.add_child(g); return
	g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = AT + Vector3(start[0], float(_env("HIGH", "-0.6")) + start[1], start[2]); g.spawn_swim = true; g.start_hour = float(_env("HOUR", "11")); g.schools = []; g.tide_on = false; root.add_child(g)

func _inp(_t: float):
	var k = Packet.new(); var a = g.girl.body.motor.act
	if a.kind == "aboard" and a.phase == "seated" and sat < 0.0: sat = t; print("SUB seated at %.1f s" % sat)
	k.board_pressed = (absf(t - 1.0) < 0.009 and _env("SEAT", "") == "") or (sat > 0.0 and absf(t - sat - 9.0) < 0.009)
	if sat > 0.0:
		var s := t - sat
		if s > 1.0 and s < 8.0: k.move = Vector2(0, 1)
		if s > 2.0 and s < 6.5: k.look = Vector2(0.6, 0.0)
	return k

func _physics_process(dt: float) -> bool:
	if g.ready_done and not placed and _env("PLACE", "") != "":
		placed = true; v = g.get_tree().get_nodes_in_group("vessels")[0]; var q := _env("SUB", "").split_floats(",")      # x right, y away, z over the sea, compass degrees
		if q.size() == 4: v.sub.set_pose(Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1]), preload("res://blockout/blockout_level.gd").yaw_of(q[3])); v._last = v.sub.pos; v._x0 = v.frame(); v._x1 = v._x0; v._place()
		_sit()
	if g.ready_done and not placed:
		placed = true; g.lagoon.find_child("StandInFloor", true, false).position.y = -DEEP; g.world_root.floor_y = -DEEP; v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), AT + Vector3(0, float(_env("HIGH", "-0.6")), 0)); g.add_child(v); g.register_plug(v); g.ticked.connect(_shove)
		if _env("ROCKS", "") != "":      # stones to steer by, felt and drawn
			for q in [[-9, -13, 4.5, 3.4], [-4, -22, 3.0, 5.5], [8, -17, 3.6, 2.6], [15, -28, 6.0, 5.0], [-17, -30, 6.5, 6.4], [4.2, -6.5, 1.5, 1.7], [22, -12, 4.0, 3.0], [-20, -8, 3.5, 2.2]]:
				var b := StaticBody3D.new(); var sh := CollisionShape3D.new(); var sp := SphereMesh.new(); sp.radius = q[2]; sp.height = q[2] * 2.0; sh.shape = sp.create_convex_shape(); b.add_child(sh); var mi := MeshInstance3D.new(); mi.mesh = sp; var mt := ShaderMaterial.new(); mt.shader = load("res://look/painted_shell.gdshader"); mt.set_shader_parameter("plain", Color("8d8573")); mi.material_override = mt; b.add_child(mi)
				g.add_child(b); b.global_position = AT + Vector3(q[0], -DEEP, q[1]); sh.scale = Vector3(1, q[3] / q[2], 1); mi.scale = sh.scale
		_sit()
	if v != null and not _set:
		_set = true
		if view == "first": g.cam.request("first_person"); view = "game"
		if view != "game": cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.make_current()
		eye = preload("res://tools/film_eye.gd").new(g, _see); root.add_child(eye)      # the camera is placed once she and the sub are drawn between the game's steps
	if v != null and _env("PING", "") != "" and absf(t - float(_env("PING", "")) + 0.5 * dt) < 0.5 * dt:      # the sonar goes out over a few swimming things
		if _env("PLACE", "") == "":
			for q in 7: g.actors.add("dot%d" % q, "creature", 0.2 + 0.25 * (q % 3)); g.actors.open = true; g.actors.move("dot%d" % q, AT + Vector3(-14 + 5.0 * q, -2, -8 - 4.0 * (q % 4)), Vector3.ZERO)
			v.doors = [{"at": AT + Vector3(60, 0, -70), "r": 5.0}]
		v.reach("sonar")
	if v != null and _env("CARD", "") != "": v.cockpit.card = [["R1", "sonar"], ["D-pad up", "lamps"], ["R3", "her eyes"], ["Triangle", "climb out"]]
	if v != null and _env("LAMPS", "") != "" and absf(t - float(_env("LAMPS", "")) + 0.5 * dt) < 0.5 * dt: v.reach("lamps")
	t += dt
	return false

## the water shoves her about; WAY=slides: as it was before 28 Dec 2026, for a before and after
func _shove(_n: int) -> void:
	var a = g.girl.body.motor.act
	if _env("WAY", "") == "slides":
		v.hull_no_floor = false
		if a.kind == "aboard": a.aboard.follows = false
	if swell[0] > 0.0 and a.kind == "aboard" and a.aboard.phase == "to_door": var q := t - 0.5; g.girl.body.motor.swimmer.vel += Vector3(sin(q * 2.1 + swell[1] * 1.7), 0.7 * sin(q * 1.7 + swell[1] * 2.3), cos(q * 1.9 + swell[1])) * swell[0] / 60.0

func _sit() -> void:
	if _env("SEAT", "") == "": return
	var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = int(_env("SEAT", "0")); ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated"); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw

const EYES := {"front": Vector3(1.7, 0.9, -5.6), "back": Vector3(0.9, 0.7, 6.8), "crown": Vector3(1.5, 2.15, -2.1), "side": Vector3(3.9, 0.5, -2.4), "under": Vector3(2.6, -1.5, 3.0), "cabin": Vector3(-0.9, 0.35, -2.3), "seats": Vector3(1.75, 0.75, -1.35)}
func _beside(f: Transform3D, eye: String) -> void:
	cam.look_at_from_position(f.origin + Basis(Vector3.UP, v.sub.yaw) * (EYES[eye] as Vector3), f * (Vector3(0, 1.15, -0.1) if eye == "crown" else Vector3(0, -0.5 if eye == "under" else -0.1, 0.2))); g.world_root.set_fov(50.0)

func _see() -> void:
	if cam != null and view != "turn":
		var f: Transform3D = eye.sub(v); var now := view
		if view == "cut": now = "side" if sat < 0.0 else ("cabin" if t < sat + 3.4 else "game")      # beside her on her way in, before the window as she drives off, then what the player sees
		if now == "at": var e := _env("EYE", "").split_floats(","); cam.look_at_from_position(Vector3(e[0], e[2] + LagoonWaterField.SURFACE_Y, -e[1]), Vector3(e[3], e[5] + LagoonWaterField.SURFACE_Y, -e[4])); g.world_root.set_fov(60.0)
		elif now == "game": cam.global_transform = g.cam.global_transform; g.world_root.set_fov(g.cam.fov)
		else: _beside(f, now)

func _process(_d: float) -> bool:
	frame += 1
	if v == null: return false
	RenderingServer.render_loop_enabled = t > from_ - 0.7      # what is not saved is not drawn
	if view == "turn" and t >= from_:      # eight views and the way in, the sub standing still; then the end
		if turn_ > 0 and frame % 6 == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.93); n += 1
		if n >= VIEWS.size(): print("SUB turn ", n, " pictures, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
		turn_ = 1; var q: Vector3 = VIEWS[n]; cam.look_at_from_position(v.frame() * (Vector3(0, -0.05, 0.35) + q), v.frame() * Vector3(0, -0.05, 0.35), Vector3.UP if absf(q.x) + absf(q.z) > 0.1 else Vector3.FORWARD); g.world_root.set_fov(40.0 if n != 6 else 88.0)
		return false
	if _env("LENS", "") != "" and t >= from_ and frame % every == 0:      # his picture alone, and what it cost beside the eye's own (triangles, calls; the shadows' apart)
		var l = v.cockpit.lens; var a = v.atlas; print("LENS t %.2f k %.2f drawn %d sees %s gaze %s" % [t, l.k if l != null else -1.0, l.drawn if l != null else 0, a.mind.sees if a != null else null, a.mind.gaze if a != null else ""])
		if l != null and l.k > 0.0:
			l._vp.get_texture().get_image().save_jpg("%s/s%04d.jpg" % [out, n], 0.95); var rs := RenderingServer; var c := []
			for q in [l._vp.get_viewport_rid(), root.get_viewport_rid()]: for ty in [0, 1]: for i in [1, 2]: c.append(rs.viewport_get_render_info(q, ty, i))
			print("LENS cost [triangles, calls, shadow triangles, calls]: his ", c.slice(0, 4), " hers ", c.slice(4))
	if t >= from_ and frame % every == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92); n += 1
	if t >= to_: v.cockpit._page.get_texture().get_image().save_png(out + "/screens.png"); print("SUB film ", n, " pictures, seated at %.1f s, " % sat, Time.get_ticks_msec() / 1000, " s"); quit(); return true
	return false
