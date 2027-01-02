## A swimmer's wake 1.0.0 (white water, 2 Jan 2027; Gary: "Girl doesn’t make her own wake yet?"): she comes up, then swims along the top, over plain sand in the game's calm sea. tools/bubble_girl.gd does the rest (her air, drops, rings).
##   STICK 0..1 how hard she swims, JETS 0..1 the button of her jets, from s 3 on; STOP=s she lets go then; GEARS=1 slow from 3 s, her own full speed from 5.5, her jets from 8; TURN=degrees a second she bends her way
##   CAM=game her own camera | over behind and above | top from straight above | side along her, low.   OUT W HH FROM TO EVERY HOURS as the others. Needs --fixed-fps 60
extends "res://tools/bubble_girl.gd"
func _input_at(s: float):
	var k = Packet.new(); var on := s > 3.0 and s < float(_env("STOP", "99")); yaw += deg_to_rad(float(_env("TURN", "0"))) / 60.0 * (1.0 if on else 0.0)
	k.cam_yaw = yaw; k.ascend = s > 0.1 and s < 1.25; var g := [float(_env("STICK", "1")), float(_env("JETS", "0"))] if _env("GEARS", "") == "" else [0.3, 0.0] if s < 5.5 else [1.0, 0.0] if s < 8.0 else [1.0, 1.0]
	k.move = Vector2(0, g[0] if on else 0.0); k.thrust = g[1] if on else 0.0; k.cam_pitch = float(_env("PITCH", "0")); return k
func _initialize() -> void:
	super._initialize(); wr._surface._drawn = 1000      # (the sea's first pictures go by turns through all its programs, half of them know nothing of touched water: a film draws only the pictures it saves, and those were these)
const MINE := ["over", "top", "side"]
func _aim(v: String, at: Vector3, turn: float) -> void: if not v in MINE: super._aim(v, at, turn)
func _process(d: float) -> bool:
	var o := super._process(d); if o or wait > 0 or rig.pose.is_empty(): return o
	var c := rig.centre(); var b := Basis(Vector3.UP, yaw); var l := Vector3(c.x, 0.0, c.z); var v := _env("CAM", "over")      # (she swims toward -z of her own frame)
	if v == "over": cam.look_at_from_position(l + b * Vector3(1.1, 2.1, 3.4), l + b * Vector3(0.0, 0.0, 0.9), Vector3.UP); wr.set_fov(62.0)
	elif v == "top": cam.look_at_from_position(l + b * Vector3(0.0, 7.5, 2.9), l + b * Vector3(0.0, 0.0, 2.8), b * Vector3.FORWARD); wr.set_fov(50.0)
	elif v == "side": cam.look_at_from_position(l + b * Vector3(4.2, 0.9, 0.6), l + b * Vector3(0.0, 0.0, 1.2), Vector3.UP); wr.set_fov(50.0)
	else: return o
	wr.apply(cam.global_position.y)
	if int(t * 60.0) % 30 == 0: print("WAKE t %.2f %.2f m/s, head %.2f over the water, hips %.2f, feet %.2f, %.1f us; the pool: awake %s, worn %s, %d steps, its middle %s, she is at %s" % [t, rig.body.motor.swimmer.vel.length(), rig.pose.headMat.origin.y, rig.pose.pelvisMat.origin.y, rig.pose.legL.ik.eff.y, touch.touch_us if touch else 0.0, touch.awake, SeaTouch.worn, touch.pool.steps, touch.pool.middle[0], Vector2(l.x, -l.z)])
	return o
