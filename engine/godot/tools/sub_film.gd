## Sub film 0.1.0 (thread "Design and build the ships", 25 Dec 2026): the girl boards the small sub from below, drives a round and climbs out, through the game's own
## input and camera, over plain sand (three minutes on the cloud; the light over the stand-in floor is too bright, judge movement only). CAM=game the player's own camera, CAM=first from her eyes, CAM=side|under|cabin|seats a camera beside the sub, CAM=cut all in one take, CAM=turn its eight views.
## OUT=dir W=1280 HH=720 FROM=0 TO=24 (s) EVERY=2 (frames) ROCKS=1 stones to steer by, PING=s the sonar goes out then, SEAT=0|1|2 she sits there from the start. Run: GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl OUT=/tmp/sub xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/sub_film.gd
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var v: VesselRig; var frame := 0; var n := 0; var t := 0.0; var cam: Camera3D = null; var sat := -1.0; var placed := false
const VIEWS := [Vector3(0, 0, -5.2), Vector3(3.6, 1.0, -3.6), Vector3(5.2, 0, 0), Vector3(3.4, 1.9, 3.4), Vector3(0, 0.6, 5.2), Vector3(-3.6, -1.9, -3.2), Vector3(0, 2.45, 0.01), Vector3(0.01, -5.4, 0)]
var turn_ := 0
const AT := Vector3(110, 0, 110)      # away from the lagoon's own ground
const DEEP := 4.6      # m the sand lies under the stand-in lagoon's: 7 m of water
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var out := _env("OUT", "/tmp/sub"); var to_ := float(_env("TO", "24")); var from_ := float(_env("FROM", "0")); var every := int(_env("EVERY", "2")); var view := _env("CAM", "game")

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); DirAccess.make_dir_recursive_absolute(out)
	g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = AT + Vector3(1.4, -1.6, 3.4); g.spawn_swim = true; g.start_hour = 11.0; g.schools = []; g.tide_on = false; root.add_child(g)

func _inp(_t: float):
	var k = Packet.new(); var a = g.girl.body.motor.act
	if a.kind == "aboard" and a.phase == "seated" and sat < 0.0: sat = t
	k.board_pressed = (absf(t - 1.0) < 0.009 and _env("SEAT", "") == "") or (sat > 0.0 and absf(t - sat - 9.0) < 0.009)
	if sat > 0.0:
		var s := t - sat
		if s > 1.0 and s < 8.0: k.move = Vector2(0, 1)
		if s > 2.0 and s < 6.5: k.look = Vector2(0.6, 0.0)
	return k

func _physics_process(dt: float) -> bool:
	if g.ready_done and not placed:
		placed = true; g.lagoon.find_child("StandInFloor", true, false).position.y = -DEEP; g.world_root.floor_y = -DEEP; v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), AT + Vector3(0, -0.6, 0)); g.add_child(v); g.register_plug(v)
		if _env("ROCKS", "") != "":      # stones to steer by, felt and drawn
			for q in [[-9, -13, 4.5, 3.4], [-4, -22, 3.0, 5.5], [8, -17, 3.6, 2.6], [15, -28, 6.0, 5.0], [-17, -30, 6.5, 6.4], [4.2, -6.5, 1.5, 1.7], [22, -12, 4.0, 3.0], [-20, -8, 3.5, 2.2]]:
				var b := StaticBody3D.new(); var sh := CollisionShape3D.new(); var sp := SphereMesh.new(); sp.radius = q[2]; sp.height = q[2] * 2.0; sh.shape = sp.create_convex_shape(); b.add_child(sh); var mi := MeshInstance3D.new(); mi.mesh = sp; var mt := ShaderMaterial.new(); mt.shader = load("res://look/painted_shell.gdshader"); mt.set_shader_parameter("plain", Color("8d8573")); mi.material_override = mt; b.add_child(mi)
				g.add_child(b); b.global_position = AT + Vector3(q[0], -DEEP, q[1]); sh.scale = Vector3(1, q[3] / q[2], 1); mi.scale = sh.scale
		if _env("SEAT", "") != "": var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = int(_env("SEAT", "0")); ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated")
		if view == "first": g.cam.request("first_person"); view = "game"
		if view != "game": cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.make_current()
	if v != null and _env("PING", "") != "" and absf(t - float(_env("PING", "")) + 0.5 * dt) < 0.5 * dt:      # the sonar goes out over a few swimming things
		for q in 7: g.actors.add("dot%d" % q, "creature", 0.2 + 0.25 * (q % 3)); g.actors.open = true; g.actors.move("dot%d" % q, AT + Vector3(-14 + 5.0 * q, -2, -8 - 4.0 * (q % 4)), Vector3.ZERO)
		v.doors = [{"at": AT + Vector3(60, 0, -70), "r": 5.0}]; v.cockpit.ping()
	t += dt
	return false

const EYES := {"side": Vector3(3.9, 0.5, -2.4), "under": Vector3(2.6, -1.5, 3.0), "cabin": Vector3(-0.9, 0.35, -2.3), "seats": Vector3(1.75, 0.75, -1.35)}
func _beside(f: Transform3D, eye: String) -> void:
	cam.look_at_from_position(f.origin + Basis(Vector3.UP, v.sub.yaw) * (EYES[eye] as Vector3), f * Vector3(0, -0.5 if eye == "under" else -0.1, 0.2)); g.world_root.set_fov(50.0)

func _process(_d: float) -> bool:
	frame += 1
	if v == null: return false
	RenderingServer.render_loop_enabled = t > from_ - 0.7      # what is not saved is not drawn
	if cam != null and view != "turn":
		var f := v.frame(); var now := view
		if view == "cut": now = "side" if sat < 0.0 else ("cabin" if t < sat + 3.4 else "game")      # beside her on her way in, before the window as she drives off, then what the player sees
		if now == "game": cam.global_transform = g.cam.global_transform; g.world_root.set_fov(g.cam.fov)
		else: _beside(f, now)
	if view == "turn" and t >= from_:      # eight views and the way in, the sub standing still; then the end
		if turn_ > 0 and frame % 6 == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.93); n += 1
		if n >= VIEWS.size(): print("SUB turn ", n, " pictures, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
		turn_ = 1; var q: Vector3 = VIEWS[n]; cam.look_at_from_position(v.frame() * (Vector3(0, -0.05, 0.35) + q), v.frame() * Vector3(0, -0.05, 0.35), Vector3.UP if absf(q.x) + absf(q.z) > 0.1 else Vector3.FORWARD); g.world_root.set_fov(40.0 if n != 6 else 88.0)
		return false
	if t >= from_ and frame % every == 0: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [out, n], 0.92); n += 1
	if t >= to_: print("SUB film ", n, " pictures, seated at %.1f s, " % sat, Time.get_ticks_msec() / 1000, " s"); quit(); return true
	return false
