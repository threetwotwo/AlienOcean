## Sound track of the girl over plain sand 1.0.0 (29 Dec 2026, sound thread): runs tools/bubble_girl.gd's swim without a picture and keeps, tick by tick, what the ear
## hears of the game (SoundEar), so its sound can be mixed again and again in seconds with tools/sound/play_track.gd. No sound card and no graphics card needed.
## STORY=1 (default) in 38 s: she hangs, swims, turns, jets, coasts, climbs, leaps out, falls back in, hangs in her bubbles. Else as bubble_girl.gd (HANG, JET, DIVE, LEAP, TO).
## Run: AO_GIRL_BODY=girl TRACK=/tmp/a.track godot --headless --fixed-fps 60 --path . --script res://tools/sound/track_girl.gd
extends "res://tools/bubble_girl.gd"
var ear := SoundEar.new(); var track: Array = []; var done_ := false
func _env2(k: String, d: String) -> String: return _env(k, d)
func _initialize() -> void:
	OS.set_environment("CAM", "game"); super._initialize(); ear.girl = rig; ear.bubbles = bub; bub.listen = true; to_ = float(_env("TO", "38"))
	if touch != null: touch.went_in.connect(ear.went_in)
func _input_at(s: float):
	if _env("STORY", "1") != "1": return super._input_at(s)
	var k = Packet.new(); k.cam_yaw = yaw
	if s < 6.0: return k
	if s < 11.0: k.move = Vector2(0, 0.85)
	elif s < 13.5: k.move = Vector2(0, 1); yaw += 0.7 / 60.0
	elif s < 17.5: k.move = Vector2(0, 1); k.thrust = 1.0
	elif s < 20.5: pass
	elif s < 21.9: k.move = Vector2(0, 0.6); k.ascend = true; k.thrust = 1.0; k.cam_pitch = 0.5
	elif s < 24.5: k.cam_pitch = -0.6; k.move = Vector2(0, 0.8); k.descend_amount = 0.6
	return k
func _physics_process(dt: float) -> bool:
	if wait > 0 or done_: return false
	super._physics_process(dt); if rig.pose.is_empty(): return false
	ear.eye = gcam.global_transform; ear.tick(dt, t, sv); track.append([t, ear.numbers.duplicate(), ear.said.duplicate(true), ear.eye, ear.her.duplicate()])
	if t >= to_:
		done_ = true; var f := FileAccess.open(_env("TRACK", "/tmp/girl.track"), FileAccess.WRITE); f.store_var(track); f.close(); print("TRACK births ", bub.births, " ", track.size(), " ticks, ", Time.get_ticks_msec() / 1000, " s"); quit()
	return false
func _process(d: float) -> bool:
	if wait > 0: wait -= 1
	return done_
