## Mixes a kept track (tools/sound/track_girl.gd, or the game with AO_SOUND_TRACK=file) with today's recipes: the game's own sound, without the game. A minute of sound takes seconds.
##   ONLY="reef body,gulp"  only these beds and cues, to listen to one layer alone     WITHOUT="..."  all but these     MUSIC=1  as if music played: what goes on makes room
## Run: TRACK=/tmp/a.track xvfb-run -a godot --path . --rendering-driver vulkan --windowed --resolution 64x36 --fixed-fps 60 --write-movie /tmp/a.avi --script res://tools/sound/play_track.gd
extends SceneTree
var snd: GameSound; var T: Array; var i := -200; var said_ := {}
func _initialize() -> void:
	RenderingServer.render_loop_enabled = false; Engine.physics_ticks_per_second = 60; root.size = Vector2i(64, 36); T = FileAccess.open(OS.get_environment("TRACK"), FileAccess.READ).get_var(); var c := Camera3D.new(); root.add_child(c); snd = GameSound.new(); root.add_child(snd)
func _physics_process(_d: float) -> bool:
	i += 1
	if i == -190:
		snd.mind.logs = OS.get_environment("EVENTS") != ""
		var only := Array(OS.get_environment("ONLY").split(",", false)); var no := Array(OS.get_environment("WITHOUT").split(",", false)); var B: Dictionary = snd.mind.book
		if not only.is_empty() or not no.is_empty():
			for b: String in B.beds: if (not only.is_empty() and not b in only) or b in no: B.beds[b].db = -90
			for r: String in B.rains.keys(): if (not only.is_empty() and not r in only) or r in no: B.rains.erase(r)
			for q: String in B.cues.keys(): if (not only.is_empty() and not q in only) or q in no: B.cues.erase(q)
	if i < -180: return false
	if i < 0 and music > 0.0: T[0][1].music = music
	if i < 0: _picture(T[0]) if not T[0][1].has("her_big") else null; snd.play(1.0 / 60.0, T[0][0] + i / 60.0, T[0][1], [], T[0][3], T[0][4]); return false      # three seconds of the place first, to be cut off: the beds are up when the story begins
	if i >= T.size() and OS.get_environment("EVENTS") != "": var f := FileAccess.open(OS.get_environment("EVENTS"), FileAccess.WRITE); f.store_string(JSON.stringify(snd.mind.log)); f.close()
	if i >= T.size(): print("PLAYED ", snd.mind.played, " voices ", snd.stats, " worst tick ", worst, " us, usual ", sum / T.size()); quit(); return true
	var q: Array = T[i]; root.get_camera_3d().global_transform = q[3];
	if music > 0.0: q[1].music = music
	if not q[1].has("her_big"): _picture(q)
	var told := snd.mind.log.size(); snd.play(1.0 / 60.0, q[0], q[1], q[2], q[3], q[4])
	for k in range(told, snd.mind.log.size()): var L: Array = snd.mind.log[k]; L[3] = -1.0 if L[3] == Vector3.INF else snappedf(SoundEar.inside(q[3], L[3], 74.0), 0.01)      # how far it is in the picture (-1: it has no place)
	if i > 5: worst = maxi(worst, snd.us); sum += snd.us
	return false
## (a track from before the ear looked at the picture)
var _eye := SoundEar.new(); var _seen := {}
func _picture(q: Array) -> void:
	_eye.eye = q[3]; _eye.her = q[4]; _eye.numbers = q[1]; q[1].merge(_seen); _eye.look(1.0 / 60.0)
	for k in ["her_big", "atlas_seen", "atlas_leads"]: _seen[k] = q[1][k]
var music := float(OS.get_environment("MUSIC")); var worst := 0; var sum := 0
