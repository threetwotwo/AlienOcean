## Aquarium sandbox (S1) main scene: the room and tank from profile.json, then one GameRoot (the same one the lagoon
## runs) with the profile's schools living in the tank's water. No logic of its own (sandboxes/README.md rule 2).
## Env: AO_AQ_PROFILE (another profile.json), AO_AQ_SHOT=<png> (fixed gallery view; AO_AQ_VIEW=<name> picks viewer.shots[name], AO_AQ_TANKS=<id,id> builds only those tanks, saves after AO_AQ_FRAMES frames, quits).
extends Node

const Tank := preload("res://sandboxes/aquarium/tank.gd")
const SchoolSpecies := preload("res://core/m31_school/school_species.gd")

var g: GameRoot
var tank: Node3D
var _shot := ""
var _frames := 0
var _shot_at := 50

static func load_profile(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	return JSON.parse_string(f.get_as_text()) if f else {}

const BodyLen := preload("res://core/m04_body/body_lengths.gd")

func _ready() -> void:
	BodyLen.choose("girl")      # the finished girl (AO_GIRL_BODY=standin: the grey one)
	var path := OS.get_environment("AO_AQ_PROFILE")
	var prof := load_profile(path if path != "" else "res://sandboxes/aquarium/profile.json")
	prof = apply_style(prof, AoStyle.current())
	WaterVolume.enable_boxes()   # before the first tank loads a shader: the first one to register would switch it anyway, but then every shader loaded so far is built twice
	tank = Tank.new(); add_child(tank); tank.build(prof)
	g = make_game(prof, tank)
	add_child(g)
	await get_tree().physics_frame; await get_tree().physics_frame
	print("AQ SEAT ", tank.seat_dress())
	_shot = OS.get_environment("AO_AQ_SHOT")
	if OS.get_environment("AO_AQ_FRAMES") != "": _shot_at = int(OS.get_environment("AO_AQ_FRAMES"))

## The project style switch (plans/look/STYLE_AB.md: AO_STYLE=nemo, unset = today's look; Gary picked A = nemo 12 Dec, abzu dropped): the profile's
## styles[name] overrides its top-level keys and, per tank id, the tank's keys. The candidates live in the profile (this
## sandbox's own record), never as scene-side overrides; water, rock, coral and fish candidates come from their owners.
static func apply_style(prof: Dictionary, style: String) -> Dictionary:
	if style == "" or not prof.get("styles", {}).has(style): return prof
	var st: Dictionary = prof.styles[style]
	for k in st:
		if k == "tanks": continue
		prof[k] = st[k]
	for t in prof.tanks:
		var o: Dictionary = st.get("tanks", {}).get(String(t.id), {})
		for k in o: t[k] = o[k]
	print("AQ STYLE ", style)
	return prof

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
		# only species whose record carries no home of its own (18 Dec: the damsel's 0.8 m over its coral was overwritten)
		var rec_home := float(SchoolSpecies.params(String(s.species)).get("R_home", 0.0))
		if not par.has("R_home_m") and not par.has("R_home") and rec_home <= 0.0:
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
		# shot settings: MSAA OFF by default, as in the game (FSR1 + TAA, no MSAA) and coherence_shots 0.5.0; MSAA 4x drew a
		# speckled, blooming seagrass meadow and a green/blue flicker spot here that the game never shows (22 Dec, 60 fps thread
		# report; AO_AQ_MSAA=4 to see it), 1.5x supersample; the frame count (AO_AQ_FRAMES, default 48 + 2) lets TAA settle
		var vp := get_viewport()
		var ms := int(OS.get_environment("AO_AQ_MSAA")) if OS.get_environment("AO_AQ_MSAA") != "" else 0
		vp.msaa_3d = {0: Viewport.MSAA_DISABLED, 2: Viewport.MSAA_2X, 4: Viewport.MSAA_4X, 8: Viewport.MSAA_8X}.get(ms, Viewport.MSAA_4X)
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR; vp.scaling_3d_scale = float(OS.get_environment("AO_AQ_SS")) if OS.get_environment("AO_AQ_SS") != "" else 1.5
	if _frames == _shot_at:
		get_viewport().get_texture().get_image().save_png(_shot)
		print("AQ SHOT ", _shot, " frames ", _frames)
		get_tree().quit()
