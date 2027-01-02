## A swimmer's wake 1.0.0 (white water, 2 Jan 2027; Gary: "Girl doesn’t make her own wake yet?"): she comes up, then swims along the top, over plain sand in the game's calm sea. tools/bubble_girl.gd does the rest (her air, drops, rings).
##   STICK 0..1 how hard she swims, JETS 0..1 the button of her jets, from s 3 on; STOP=s she lets go then; GEARS=1 slow from 3 s, her own full speed from 5.5, her jets from 8; TURN=degrees a second she bends her way
##   MAP=1 every half second how thick her foam lies (map_*.png, white = 3 layers) and how her water goes and is beaten (map_*w.png)
##   CAM=game her own camera | over behind and above | top from straight above | side along her, low.   OUT W HH FROM TO EVERY HOURS as the others. Needs --fixed-fps 60
extends "res://tools/bubble_girl.gd"
func _input_at(s: float):
	if _env("DIVE", "") != "": return super._input_at(s)      # (bubble_girl's leap and dive, with the white she leaves on the water)
	var k = Packet.new(); var on := s > 3.0 and s < float(_env("STOP", "99")); yaw += deg_to_rad(float(_env("TURN", "0"))) / 60.0 * (1.0 if on else 0.0)
	k.cam_yaw = yaw; k.ascend = s > 0.1 and s < 1.25; var g := [float(_env("STICK", "1")), float(_env("JETS", "0"))] if _env("GEARS", "") == "" else [0.3, 0.0] if s < 5.5 else [1.0, 0.0] if s < 8.0 else [1.0, 1.0]
	k.move = Vector2(0, g[0] if on else 0.0); k.thrust = g[1] if on else 0.0; k.cam_pitch = float(_env("PITCH", "0")); return k
func _initialize() -> void:
	super._initialize(); wr._surface._drawn = 1000      # (the sea's first pictures go by turns through all its programs, half of them know nothing of touched water: a film draws only the pictures it saves, and those were these)
const MINE := ["over", "top", "side", "near", "under"]
func _aim(v: String, at: Vector3, turn: float) -> void: if not v in MINE: super._aim(v, at, turn)
## HOLD=s: at that second everything stands still and waits for a file OUT/go, one line of JSON: {"name": "a", "cams": ["over", "game"]} saves a_over.png, a_game.png with look/'s foam shaders as they stand now; "run": 0.5 lets her swim on so long first; {"quit": 1} ends it. (CAM=game keeps her own camera for "game")
var hold := float(_env("HOLD", "0")); var jobs := []; var rest := 0; var kept := Transform3D(); var kept_fov := 70.0; var texts := {}
func _look() -> void:
	for f in ["foam_grains.gdshaderinc", "foam_near.gdshaderinc", "sea_touch_white.gdshaderinc", "splash_events.gdshaderinc", "splash_drops.gdshader", "splash_sheet.gdshader", "splash_mist.gdshader"]:
		var c := FileAccess.get_file_as_string("res://look/" + f); if texts.get(f, load("res://look/" + f).code) != c: load("res://look/" + f).code = c; print("WAKE read ", f)
		texts[f] = c
func _held() -> bool:
	if rest > 0:
		rest -= 1; if rest > 0: return false
		root.get_texture().get_image().save_png("%s/%s.png" % [_env("OUT", "/tmp/girl"), jobs.pop_front()]); print("WAKE saved")
	if jobs.is_empty():
		var go := _env("OUT", "/tmp/girl") + "/go"; RenderingServer.render_loop_enabled = false; while not FileAccess.file_exists(go): OS.delay_msec(100)
		OS.delay_msec(50); var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(go)); DirAccess.remove_absolute(go); RenderingServer.render_loop_enabled = true; if not o is Dictionary: return false
		if o.has("quit"): quit(); return true
		_look(); for c: String in o.get("cams", ["over"]): jobs.append("%s_%s" % [o.get("name", "a"), c])
		if o.has("run"): hold = t + float(o.run); return false
	var v: String = jobs[0].get_slice("_", jobs[0].get_slice_count("_") - 1); if v == "game": cam.global_transform = kept; wr.set_fov(kept_fov); wr.apply(cam.global_position.y)
	else: _stand(v)
	rest = 14; return false
func _stand(v: String) -> bool:      # (she swims toward -z of her own frame)
	var c := rig.centre(); var b := Basis(Vector3.UP, yaw); var l := Vector3(c.x, 0.0, c.z)
	if v == "over": cam.look_at_from_position(l + b * Vector3(1.1, 2.1, 3.4), l + b * Vector3(0.0, 0.0, 0.9), Vector3.UP); wr.set_fov(62.0)
	elif v == "top": cam.look_at_from_position(l + b * Vector3(0.0, 7.5, 2.9), l + b * Vector3(0.0, 0.0, 2.8), b * Vector3.FORWARD); wr.set_fov(50.0)
	elif v == "side": cam.look_at_from_position(l + b * Vector3(4.2, 0.9, 0.6), l + b * Vector3(0.0, 0.0, 1.2), Vector3.UP); wr.set_fov(50.0)
	elif v == "near": cam.look_at_from_position(l + b * Vector3(0.5, 0.75, 3.6), l + b * Vector3(-0.1, 0.0, 1.9), Vector3.UP); wr.set_fov(60.0)
	elif v == "under": cam.look_at_from_position(l + b * Vector3(1.3, -1.5, 3.0), l + b * Vector3(0.0, 0.0, 1.0), Vector3.UP); wr.set_fov(66.0)
	else: return false
	wr.apply(cam.global_position.y); return true
func _physics_process(dt: float) -> bool: return false if hold > 0.0 and t >= hold else super._physics_process(dt)      # (held: she stays where she is between two pictures, else she swims out of them)
func _process(d: float) -> bool:
	if hold > 0.0 and t >= hold and wait <= 0: return _held()
	var o := super._process(d); if o or wait > 0 or rig.pose.is_empty(): return o
	kept = cam.global_transform; kept_fov = cam.fov; if hold > 0.0: RenderingServer.render_loop_enabled = true if t > hold - 0.1 else RenderingServer.render_loop_enabled
	if not _stand(_env("CAM", "over")): return o
	var c := rig.centre(); var l := Vector3(c.x, 0.0, c.z)
	if _env("MAP", "") != "" and int(t * 60.0) % 30 == 0 and touch != null and touch.pool.grains != null: RenderingServer.call_on_render_thread(_map.bind(touch.pool, "%s/map_%04d" % [_env("OUT", "/tmp/girl"), int(t * 60.0)]))
	if int(t * 60.0) % 30 == 0: print("WAKE t %.2f %.2f m/s, head %.2f over the water, hips %.2f, feet %.2f, %.1f us; the pool: awake %s, worn %s, %d steps, its middle %s, she is at %s" % [t, rig.body.motor.swimmer.vel.length(), rig.pose.headMat.origin.y, rig.pose.pelvisMat.origin.y, rig.pose.legL.ik.eff.y, touch.touch_us if touch else 0.0, touch.awake, SeaTouch.worn, touch.pool.steps, touch.pool.middle[0], Vector2(l.x, -l.z)])
	return o
static func _map(pool: TouchPool, to: String) -> void:
	var g := pool.grains; if g == null or not g._im.has("map"): return
	var rd := RenderingServer.get_rendering_device(); var n := FoamGrains.M; var d := rd.texture_get_data(g._im.map, 0); var o := PackedByteArray(); o.resize(n * n)
	for j in n * n: o[j] = int(clampf(d.decode_half(j * 4) * 8.0 / 3.0, 0.0, 1.0) * 255.0)
	Image.create_from_data(n, n, false, Image.FORMAT_L8, o).save_png(to + ".png")
	var w := rd.texture_get_data(g._im.field, 0); Image.create_from_data(FoamGrains.F, FoamGrains.F, false, Image.FORMAT_RGBAH, w).save_exr(to + "w.exr")
