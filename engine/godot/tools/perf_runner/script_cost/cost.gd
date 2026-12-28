## What each function of the game's scripts costs in a place, 1.0.0 (28 Dec 2026). Started by run.sh; read.py adds up what Godot's own profiler writes.
extends SceneTree
var play: KitPlay
func _initialize() -> void:
	play = KitPlay.new(); play.g = KitPlay.make_game(OS.get_environment("PLACE")); _run.call_deferred()
func _spot(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])
func _run() -> void:
	root.add_child(play)
	while not play.g.ready_done or play.kit == null: await process_frame
	var g := play.g; var want := OS.get_environment("VIEW")
	var at := g.girl.body.global_position; var way := Vector3.FORWARD
	for v in JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("VIEWS"))): if v[0] == want: at = _spot(v[1]); way = _spot(v[2]) - at
	var b = g.girl.body; g.clock.paused = false; b.motor.mode = b.motor.Mode.SWIM; b.started = false; g.cam.core = g.cam.core.get_script().new(); g.cam.shot = "explore"
	var stand := func() -> void:      # she hangs there in the water, held as place_time.gd holds her
		b.global_position = at; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; g.cam.yaw = atan2(-way.x, -way.z); g.cam.pitch = atan2(way.y, Vector2(way.x, way.z).length())
	physics_frame.connect(stand); stand.call(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw
	for k in 200: await physics_frame
	print("COST ", want, ", her mode: ", g.girl.mode_name(), ", eye ", g.cam.global_position)
	print("COST start")
	for k in 900: await process_frame
	print("COST end"); OS.kill(OS.get_process_id())
