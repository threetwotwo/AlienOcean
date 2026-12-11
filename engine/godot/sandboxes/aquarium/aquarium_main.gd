## Aquarium sandbox (S1) main scene: the room and tank from profile.json, then one GameRoot (the same one the lagoon
## runs) with the profile's schools living in the tank's water. No logic of its own (sandboxes/README.md rule 2).
## Env: AO_AQ_PROFILE (another profile.json), AO_AQ_SHOT=<png> (fixed gallery view; AO_AQ_VIEW=<name> picks viewer.shots[name], AO_AQ_TANKS=<id,id> builds only those tanks, saves after AO_AQ_FRAMES frames, quits).
extends Node

const Tank := preload("res://sandboxes/aquarium/tank.gd")

var g: GameRoot
var tank: Node3D
var _shot := ""
var _frames := 0
var _shot_at := 240

static func load_profile(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f else {}

func _ready() -> void:
	var path := OS.get_environment("AO_AQ_PROFILE")
	var prof := load_profile(path if path != "" else "res://sandboxes/aquarium/profile.json")
	tank = Tank.new(); add_child(tank); tank.build(prof)
	g = make_game(prof, tank)
	add_child(g)
	await get_tree().physics_frame; await get_tree().physics_frame
	print("AQ SEAT ", tank.seat_dress())
	_shot = OS.get_environment("AO_AQ_SHOT")
	if OS.get_environment("AO_AQ_FRAMES") != "": _shot_at = int(OS.get_environment("AO_AQ_FRAMES"))

static func make_game(prof: Dictionary, t: Node3D) -> GameRoot:
	var gr := GameRoot.new()
	var fy := float(prof.floor_y)
	gr.start_hour = float(prof.get("hour", 22.0))
	gr.use_sea = false
	gr.interior_lux = float(prof.get("meter_lux", 0.0))
	gr.bubbles_on = false
	var sf: Array = prof.viewer.spawn_feet
	gr.spawn_feet = Vector3(float(sf[0]), float(sf[1]) + fy, float(sf[2])); gr.spawn_swim = false
	for s in prof.schools:
		if not t.has_tank(String(s.get("tank", ""))): continue
		var h: Array = s.home
		# a tank is closed water: every school keeps to a home sized to its tank (open-water species carry no tether, so
		# in a tank they swam until a wall stopped them and stayed there, out of the window's view)
		var par: Dictionary = s.get("params", {}).duplicate()
		if not par.has("R_home_m") and not par.has("R_home"):
			var ts: Vector3 = t.tank_size(String(s.get("tank", "")))
			par["R_home_m"] = 0.25 * minf(ts.x, ts.z)
		gr.schools.append({"species": String(s.species), "count": int(s.count), "seed": int(s.seed),
			"home": Vector3(float(h[0]), float(h[1]) + fy, float(h[2])), "tethered": bool(s.get("tethered", true)),
			"water_y": t.water_y_callable(String(s.get("tank", ""))), "current": t.current_callable(String(s.get("tank", ""))), "params": par})
	return gr

func _process(_d: float) -> void:
	if _shot == "": return
	_frames += 1
	if _frames == 2:
		var v: Dictionary = tank.prof.viewer; var fy: float = tank.floor_y
		var sh := {"eye": v.shot_eye, "look": v.shot_look, "fov": v.get("shot_fov", 60.0)}
		var view := OS.get_environment("AO_AQ_VIEW")
		if view != "" and v.get("shots", {}).has(view): sh = v.shots[view]
		var cam := Camera3D.new(); cam.name = "ShotCam"; add_child(cam)
		cam.global_position = Vector3(float(sh.eye[0]), float(sh.eye[1]) + fy, float(sh.eye[2]))
		cam.look_at(Vector3(float(sh.look[0]), float(sh.look[1]) + fy, float(sh.look[2])))
		cam.fov = float(sh.fov); cam.attributes = g.world_root.cam_attr; cam.current = true
	if _frames == _shot_at:
		get_viewport().get_texture().get_image().save_png(_shot)
		print("AQ SHOT ", _shot, " frames ", _frames)
		get_tree().quit()
