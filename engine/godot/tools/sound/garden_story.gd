## The film the sound is judged by 1.0.0 (29 Dec 2026, sound thread): the calm garden through the player's own camera (SIDE=game), 45 s that hold every sound there is: she hangs before the
## garden, swims in among the fish, rests there, jets away over the corals, climbs, leaps out of the water, falls back in and hangs in her bubbles.
## Sound only (a minute):  AO_SOUND=1 AO_SOUND_TRACK=/tmp/g.track SIDE=game AO_GIRL_BODY=girl godot --headless --fixed-fps 10 --path . --script res://tools/sound/garden_story.gd -- --who calm --cut 0 60
## The film: as tools/girl_garden_film.gd says, with the same AO_SOUND_TRACK; then tools/sound/play_track.sh for its sound.
extends "res://tools/girl_garden_film.gd"
func _calm() -> Array:
	return [["mark", "start"], ["wait", func(): return step_t > 6.5, 7.5, func(): return w(-1.5, -7.0, -7.8)], ["go", w(-1.7, -7.6, -7.7), 0.9, 0.9], ["go", w(0.1, -3.6, -7.8), 0.8, 0.9], ["mark", "garden"], ["go", w(0.4, 2.2, -7.5), 0.7, 0.8], ["wait", func(): return step_t > 6.0, 7.0, func(): return w(0.8, 7.0, -7.9)],
		["go", w(0.8, 9.0, -6.6), 2.0, 1.5], ["go", w(4.2, 19.0, -5.4), 2.0, 2.0], ["wait", func(): return step_t > 2.2, 3.0, func(): return w(9.0, 30.0, -4.6)], ["mark", "up"], ["leap", 14.0], ["mark", "end"], ["end"]]
var from_yaw := 0.0
func _pad(t: float):
	if tour_ != "1": tour_ = "1"      # (it begins where the first tour does)
	if placed and not done and i < plan.size() and plan[i][0] == "leap":
		if step_t == 0.0: var h: Vector3 = g.girl.velocity(); from_yaw = atan2(-h.x, -h.z) if Vector2(h.x, h.z).length() > 0.2 else g.cam.yaw
		step_t += 1.0 / 60.0; var k = Packet.new(); k.cam_yaw = from_yaw; var up: bool = not over_ and step_t < 6.0
		if g.girl.eye_point().y > g.services.water_y(g.girl.eye_point().x, g.girl.eye_point().z) + 0.05: over_ = true; fell_ = step_t
		if up: k.ascend = true; k.thrust = 1.0; k.move = Vector2(0, 0.6); k.cam_pitch = 0.5
		elif step_t < fell_ + 2.0: k.cam_pitch = -0.6; k.move = Vector2(0, 0.8); k.descend_amount = 0.6
		if step_t > plan[i][1]: _next(); return Packet.new()
		return k
	return super._pad(t)
var over_ := false; var fell_ := 0.0
