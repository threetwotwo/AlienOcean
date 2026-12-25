## Girl from the player's own camera 1.0.0 (25 Dec 2026): the game's third person camera (adapters/godot/camera_rig.gd) behind her while the stick swims her over plain sand.
## What the player sees most of the time: the back of her head, her neck, her pack. Loads in about a minute.
## CAM=over (0.6 m above her head and 1.25 m behind it, the raised camera for a girl who lies flat) | back (close, her head and neck) | game (default)
## Env as tools/girl_film.gd (OUT W HH FROM TO EVERY HOURS); SHOTS="2.5,7,11.5" saves only these seconds; NEAR=1 looks at head and neck alone (28 degrees)
extends "res://tools/girl_film.gd"
const Rig := preload("res://adapters/godot/camera_rig.gd")
var pc: Camera3D; var shots: Array = []; var near := false
func _initialize() -> void:
	super._initialize()
	near = _env("NEAR", "") == "1"
	for s in _env("SHOTS", "").split(",", false): shots.append(float(s))
	pc = Rig.new(); pc.probe_enabled = false; pc.body = rig.body; pc.current = false; root.add_child(pc); cam.current = true
## STICK=clip: twelve seconds that show the hair: hang, swim, turn left, turn right, let go
func _input_at(s: float):
	if _env("STICK", "") != "clip": return super._input_at(s)
	var k = Packet.new()
	if s > 1.8 and s < 9.5: k.move = Vector2(0, 0.85)
	if s > 4.5 and s < 6.3: yaw += 1.25 / 60.0
	if s > 6.8 and s < 9.0: yaw -= 1.45 / 60.0
	k.cam_yaw = yaw; return k
func _physics_process(dt: float) -> bool:
	if wait > 0: return false
	var inp = _input_at(t); rig.tick(dt, inp, water, t); t += dt
	if rig.has_method("lie_share") and "lie" in pc: pc.lie = rig.lie_share()
	pc.yaw = inp.cam_yaw; pc.pitch = inp.cam_pitch - 0.14; pc.tick(dt, rig.body.motor.swimmer.pos, Vector2.ZERO, 0.0)
	return false
func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1
		if wait > 0: _aim("q", Vector3(0, -DEEP + 2.6, 0), 0.0); return false
	if rig.pose.is_empty(): return false
	rig.draw(1.0)
	# between the pictures asked for nothing is drawn (software renderer: a second or more each); four frames before one it starts again, for what builds up over frames
	RenderingServer.render_loop_enabled = shots.is_empty() or t >= shots[0] - 4.0 / 30.0
	var take: bool = frame > 0 and (t >= shots[0] if not shots.is_empty() else (frame % every == 0 and t >= from_))
	if take:
		root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_env("OUT", "/tmp/girl"), n], 0.95); n += 1; print("VIEW ", n, " t ", snappedf(t, 0.01), " ", Time.get_ticks_msec() / 1000, " s")
		if not shots.is_empty(): shots.pop_front()
	frame += 1
	cam.global_transform = pc.global_transform; var fv := pc.fov if _env("ZOOM", "") == "" else float(_env("ZOOM", ""))      # ZOOM=44: the same place, a longer lens, for a phone
	var yb := Basis(Vector3.UP, rig.body.motor.facing_yaw); var hp: Vector3 = (rig.pose.headMat as Transform3D) * Vector3(0, 0.10, 0.02)
	if _env("CAM", "") == "over": fv = 55.0; cam.look_at_from_position(hp + yb * Vector3(0.22, 0.62, 1.25), hp + yb * Vector3(0, -0.02, -0.25))
	if _env("CAM", "") == "back": fv = 30.0; cam.look_at_from_position(hp + yb * Vector3(0.25, 0.55, 1.05), hp + Vector3(0, -0.03, 0))
	if _env("ZOOM", "") != "":      # from the same place, but turned to her, so that she fills a phone's picture
		cam.look_at(hp + Vector3(0, -0.16, 0))
	if near: var h: Transform3D = rig.pose.headMat; cam.look_at(h * Vector3(0, 0.02, 0.03), pc.global_transform.basis.y); fv = 26.0
	wr.set_fov(fv); wr.apply(cam.global_position.y)
	if t >= to_ or (shots.is_empty() and _env("SHOTS", "") != ""): print("GIRL film ", n, " frames, ", Time.get_ticks_msec() / 1000, " s"); quit(); return true
	return false
