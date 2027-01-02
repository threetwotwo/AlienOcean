## The rain's sound on film 1.0.0 (2 Jan 2027, sound thread): 36 s over plain sand in the game itself. She hangs a few metres under a sea it rains on, swims up into the rain, floats in it while it grows
## to a downpour, and dives under it again. The sky is the storm's, the sea calm (as in the rain thread's own film), so that the rain is heard for itself; SEA=storm: the storm's own sea.
## SHIP=0.7: she sits in the small ship instead, which lies with its middle that many metres under the sea and goes down after half the time (by itself it lies so deep that only waves bare its glass).
## Sound only:  AO_SOUND=1 AO_SOUND_NEW=1 AO_SOUND_TRACK=/tmp/r.track AO_GIRL_BODY=girl godot --headless --fixed-fps 10 --path . --script res://tools/sound/rain_story.gd
## The film: without --headless, with OUT=dir FROM= TO= EVERY=2 W=960 HH=540, as tools/sub_film.gd; then tools/sound/play_track.sh for its sound.
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
const AT := Vector3(110, 0, 110)      # away from the lagoon's own ground
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var g: GameRoot; var t := 0.0; var t0 := -1.0; var n := 0; var frame := 0; var up_at := -1.0; var v: VesselRig = null
var out := _env("OUT", ""); var to_ := float(_env("TO", "36")); var from_ := float(_env("FROM", "0")); var every := int(_env("EVERY", "2"))
## s, mm an hour: between them it grows evenly
const RAIN := [[0.0, 10.0], [9.0, 12.0], [20.0, 48.0], [99.0, 48.0]]
const DIVES := 25.0
func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	if out != "": DirAccess.make_dir_recursive_absolute(out)
	g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = AT + Vector3(0, -4.6, 0); g.spawn_swim = true; g.start_hour = float(_env("HOUR", "14")); g.schools = []; g.tide_on = false; root.add_child(g)
func rain_at(s: float) -> float:
	for i in range(1, RAIN.size()): if s <= RAIN[i][0]: return lerpf(RAIN[i - 1][1], RAIN[i][1], (s - RAIN[i - 1][0]) / (RAIN[i][0] - RAIN[i - 1][0]))
	return RAIN[-1][1]
func _inp(_t: float):
	var k = Packet.new(); if t0 < 0.0 or g.girl == null: return k
	var s := t - t0; var e: Vector3 = g.girl.eye_point(); var over: float = e.y - g.services.water_y(e.x, e.z)
	if v != null: k.descend = s > DIVES - 7.0 and s < DIVES + 2.0; k.descend_amount = 1.0 if k.descend else 0.0; k.cam_yaw = 0.4 * sin(s * 0.3); k.cam_pitch = 0.1; return k
	k.cam_yaw = 0.35 * sin(s * 0.16)
	if s < 3.5: k.cam_pitch = 0.42
	elif up_at < 0.0:      # up to the light
		k.cam_pitch = 0.55; k.move = Vector2(0, 0.55); k.ascend = true
		if over > 0.02: up_at = s; print("STORY up at %.1f s" % s)
	elif s < DIVES: k.cam_pitch = 0.04; k.ascend = over < 0.10; k.move = Vector2(0, 0.12 if fmod(s, 5.0) < 2.5 else 0.0); k.cam_yaw = 0.35 * sin(3.5 * 0.16) + 0.5 * sin((s - up_at) * 0.22)
	elif s < DIVES + 6.5: k.cam_pitch = -0.55; k.move = Vector2(0, 0.9); k.descend = true; k.descend_amount = 1.0; k.cam_yaw = 0.35 * sin(3.5 * 0.16) + 0.5 * sin((DIVES - up_at) * 0.22)
	else: k.cam_pitch = 0.3; k.move = Vector2(0, 0.3); k.cam_yaw = 0.35 * sin(3.5 * 0.16) + 0.5 * sin((DIVES - up_at) * 0.22)
	return k
func _physics_process(dt: float) -> bool:
	if g == null or not g.ready_done: return false
	if t0 < 0.0:
		var m: Dictionary = SkyMap.moods()["storm"].duplicate(true); m.rain = RAIN[0][1]
		if _env("SEA", "") != "storm": m.erase("open_sea"); m.sea = {"U10": 4.0, "swell_hs": 0.12}; m.wind.m_s = 5.0
		SkyMap.DRAFTS = true; SkyMap.moods()["rain_story"] = m; g.world_root.floor_y = -7.0; var f = g.lagoon.find_child("StandInFloor", true, false); if f != null: f.position.y = -4.6
		if not ResourceLoader.exists("res://adapters/godot/rain.gd"): print("STORY there is no rain in this game yet (PR 1056)"); quit(1); return true
		if g.world_root.get("rain") == null: g.world_root.set("rain", load("res://adapters/godot/rain.gd").new()); g.world_root.add_child(g.world_root.get("rain"))      # without a picture no sea is made, and no rain with it
		g.world_root.set_sky_mood("rain_story"); g.world_root.get("rain").set_now(m.rain); t0 = t
		if _env("SHIP", "") != "":
			v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), AT + Vector3(0, LagoonWaterField.SURFACE_Y - AT.y - float(_env("SHIP", "")), 0)); g.add_child(v); g.register_plug(v)
			for q in root.find_children("*", "GameSound", true, false): print("STORY ear knows ", q.ear.ship.ships.size(), " ships")
	if v != null: v.sub.config.surface_draft = float(_env("SHIP", ""))
	if v != null and not _sat and v.is_inside_tree() and v._girl != null: _sit()
	t += dt; g.world_root.get("rain").mm_h = rain_at(t - t0); return t - t0 > to_ and out == ""
var _sat := false
func _sit() -> void:
	_sat = true; var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = 0; ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated"); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw
func _process(_d: float) -> bool:
	if g == null or t0 < 0.0 or out == "": return false
	var s := t - t0; frame += 1; RenderingServer.render_loop_enabled = s > from_ - 0.7      # what is not saved is not drawn
	if s >= from_ and frame % every == 0:
		root.get_texture().get_image().save_jpg("%s/f_%05d.jpg" % [out, n], 0.93); n += 1
		if n % 24 == 1: print("STORY %.2f s  picture %d  %d s" % [s, n, Time.get_ticks_msec() / 1000])
	return s > to_
