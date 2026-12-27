## Bubbles on the girl 1.0.0 (bubble thread, 27 Dec 2026): tools/girl_film.gd with the game's bubbles: her breath, kicks and jets over plain sand, a picture in about a minute.
## Env as tools/girl_film.gd (OUT W HH FROM TO EVERY HOURS CAM), and AT="4.0,4.4" saves only these seconds; HANG=1 she hangs still; JET=1 she swims, then jets from 1.5 s to OFF (4). Needs --fixed-fps 60.
extends "res://tools/girl_film.gd"
const Lab := preload("res://tools/bubble_lab.gd")
var bub: Bubbles; var sv := Lab.Services.new(); var at: Array = []
func _initialize() -> void:
	super._initialize(); bub = Bubbles.new(); root.add_child(bub); sv.water = sv; bub.services = sv; bub.girl = rig
	for s in _env("AT", "").split(",", false): at.append(float(s))
	if not at.is_empty(): to_ = 1e9
func _input_at(s: float):
	if _env("JET", "") == "1": var j = Packet.new(); j.cam_yaw = yaw; j.move = Vector2(0, 1.0 if s > 0.3 else 0.0); j.thrust = 1.0 if s > 1.5 and s < float(_env("OFF", "4")) else 0.0; return j
	if _env("HANG", "") != "1": return super._input_at(s)
	var k = Packet.new(); k.cam_yaw = yaw; return k
func _physics_process(dt: float) -> bool:
	if wait > 0: return false
	super._physics_process(dt); sv.clock.t = t; bub.plug_tick(dt, sv); return false
func _process(d: float) -> bool:
	if wait > 0: root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); return super._process(d)
	if at.is_empty(): return super._process(d)
	if rig.pose.is_empty(): return false
	if t >= at[0] + 0.5 / 60.0:
		root.get_texture().get_image().save_png("%s/g%04d.png" % [_env("OUT", "/tmp/girl"), n]); if _env("WHERE", "") != "": print("BUBBLE LAB where head ", rig.pose.headMat.origin, " jets ", bub.girl.mq.skin_body.pack.nozzles(), " lens ", cam.global_position, " newest ", bub.newest(700).filter(func(r): return r[3].g > 1.5).map(func(r): var tau := 0.28; var a: float = t - r[2]; var q: Vector3 = r[0] + r[1] * tau * (1.0 - exp(-a / tau)); return [Vector2i(cam.unproject_position(q)), snappedf(a, 0.01), snappedf(cam.global_position.distance_to(q), 0.01), snappedf(r[4], 0.001), snappedf(r[3].a, 0.01), snappedf(r[3].b, 0.01)]))
		print("BUBBLE LAB girl t ", snappedf(t, 0.01), " exhales ", rig.brig.underwater_exhales, " ", bub.births); n += 1; at.pop_front()
		if at.is_empty(): quit(); return true
	rig.draw(1.0); _drawn(t >= at[0] - float(_env("LEAD", "1.6")) / 60.0)      # what is not saved is not drawn
	var c := rig.centre()
	if _env("CAM", "q").begins_with("head"):
		var h: Transform3D = rig.pose.headMat; var o: Vector3 = {"headq": Vector3(-0.5, 0.1, -0.95), "headside": Vector3(1.15, 0.1, 0), "headback": Vector3(-0.5, 0.35, 1.0), "headfront": Vector3(0, 0.05, -1.1)}[_env("CAM", "q")]
		var a := h * Vector3(0, 0.12, 0); cam.look_at_from_position(a + h.basis.orthonormalized() * o, a, h.basis.y); wr.set_fov(34.0); wr.apply(cam.global_position.y)
	elif gcam != null: cam.global_transform = gcam.global_transform; wr.set_fov(gcam.fov); wr.apply(cam.global_position.y)
	else: _aim(_env("CAM", "q"), c - Vector3(0, 0.82, 0), rig.body.motor.facing_yaw)
	return false
