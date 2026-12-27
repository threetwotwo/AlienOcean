## Girl swim speed 0.1.0 (27 Dec 2026, Gary: "like a drone flying. Almost as if she's moving in zero gravity"): the player's stick swims her through open water, no pictures;
## every tick's speed, place, lean and stroke go to a table, so what the player sees (does the pull push her?) can be counted.
##   OUT=file.csv   HZ=60      tests/test_girl_weight.gd runs the same swim and judges it
## Run: AO_GIRL_BODY=girl OUT=/tmp/s.csv godot --headless --path . --fixed-fps 60 -s res://tools/girl_swim_speed.gd
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const DEEP := 40.0
# [until (s), stick (right, forward), yaw rate (rad/s), pitch (rad), rise button, run button]
const COURSE := [[1.0, 0, 0, 0, 0, 0, 0], [11.0, 0, 0.55, 0, 0, 0, 0], [14.0, 0, 0, 0, 0, 0, 0], [24.0, 0, 1, 0, 0, 0, 0], [26.0, 0, 1, 0.8, 0, 0, 0], [31.0, 0, 1, 0, 0, 0, 0], [36.0, 0, 1, 0, 0.5, 0, 0],
	[40.0, 0, 1, 0, 0, 0, 0], [45.0, 0, 1, 0, -0.5, 0, 0], [49.0, 0, 1, 0, 0, 0, 0], [53.0, 0, 0, 0, 0, 0, 0], [57.0, 0, 1, 0, 0, 0, 1], [61.0, 0, 0, 0, 0, 0, 0]]
var rig: ActorRig; var t := 0.0; var yaw := 0.0; var pitch := 0.0; var f: FileAccess; var wait := 6; var water := Water.new(); var cam; var rows: Array[Dictionary] = []

class Water:
	var level := 0.0
	func water_y(_x: float, _z: float, _t: float) -> float: return 0.0
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO

func _initialize() -> void:
	Engine.physics_ticks_per_second = int(OS.get_environment("HZ")) if OS.get_environment("HZ") != "" else 60
	rig = ActorRig.new(); root.add_child(rig); rig.spawn(Vector3(0, -DEEP * 0.5, 0), true)
	cam = load("res://adapters/godot/camera_rig.gd").new(); cam.body = rig.body; cam.exclude.append(rig.body.get_rid()); root.add_child(cam)
	if OS.get_environment("OUT") == "": return
	f = FileAccess.open(OS.get_environment("OUT"), FileAccess.WRITE)
	f.store_line("t,x,y,z,v,vy,u,w,ps,kick,yaw,view,pitch,bank,cx,cy,cz,hlx,hly,hlz,hrx,hry,hrz,flx,fly,flz,frx,fry,frz,camx,camy,camz,along")

func _physics_process(dt: float) -> bool:
	if wait > 0: wait -= 1; return false
	var k = Packet.new(); var c: Array = COURSE[-1]
	for r in COURSE:
		if t < r[0]: c = r; break
	yaw += c[3] * dt; pitch = move_toward(pitch, c[4], 1.4 * dt); k.cam_yaw = yaw; k.cam_pitch = pitch; k.move = Vector2(c[1], c[2]); k.thrust = float(c[6])
	rig.tick(dt, k, water, t); t += dt
	if t >= COURSE[-1][0]: _done(); return true
	cam.lie = rig.lie_share(); cam.lie_line = rig.lie_line(); cam.stand = rig.stand_share(); cam.yaw = yaw; cam.pitch = pitch; cam.tick(dt, rig.eye_point(), Vector2.ZERO, 0.0)
	var s = rig.body.motor.swimmer; var q: Dictionary = rig.pose; var g = rig.brig
	if q.is_empty(): return false
	rows.append({"t": t, "v": s.get_speed(), "u": g._as_u, "p": s.pos, "cam": cam.global_position, "ahead": (s.pos - cam.global_position).dot(s.forward(yaw, pitch))})
	if f == null: return false
	var row: Array = [t, s.pos.x, s.pos.y, s.pos.z, s.get_speed(), s.vel.y, g._as_u, g._as_w, g.ps_w, s.kick_ph, s.att_yaw, yaw, s.att_pitch, s.att_roll]
	var ctr: Vector3 = (q.pelvisPos + q.chestPos) * 0.5
	for p: Vector3 in [ctr, q.armL.eff, q.armR.eff, q.legL.ik.eff, q.legR.ik.eff, cam.global_position]: row.append_array([p.x, p.y, p.z])
	row.append(s.att_along(s.forward(s.yaw, s.pitch)))
	f.store_line(",".join(PackedStringArray(row.map(func(x): return "%.5f" % x))))

	return false

func _done() -> void:
	if f != null: f.close()
	quit()
