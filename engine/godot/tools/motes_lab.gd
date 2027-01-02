## Motes lab 0.1.0 (2 Jan 2027, thread "Make the water's motes 10/10"): what drifts in the water, in any sky mood, over the sky lab's open water. Loading takes minutes, so it stays open and takes lists:
## OUT/next.json = {"shots": [[name, view of sky_lab.CAMS, mood, {the mood's "motes" numbers to try}, {"wait": frames before (12), "film": pictures, "move": [right, up, ahead m/s], "turn": degrees right of the view, "water": {the place's own numbers}, "haze": {the mood's "haze" numbers}, "under": {some of its "under" numbers}, "motes": false, "up": degrees}]], "fresh": true = read the shaders again from disk}
## It writes OUT/name.png (films: name_000.png ...), then OUT/done. {"quit": true} ends it.
## Run: OUT=dir xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/motes_lab.gd
extends "res://tools/sky_lab.gd"
var list := []; var n_ := -1; var left := 0; var shot := {}; var right_ := Vector3.ZERO
const ROCKS := [[-3.2, 5.0, 1.3, 2.2], [3.6, 9.0, 1.9, 3.4], [-6.0, 14.0, 2.6, 4.6], [6.5, 20.0, 3.4, 5.4], [-9.0, 28.0, 4.5, 6.0], [13.0, 38.0, 6.0, 6.6]]      # right, metres away, half width, height: what the haze takes of things near and far (ROCKS=1)
func _initialize() -> void:
	super(); _rocks()
	root.use_taa = OS.get_environment("TAA") != "0"
func _rocks() -> void:
	if not OS.has_environment("ROCKS"): return
	for c in stand.get_children(): c.queue_free()
	var ball := SphereMesh.new(); ball.radial_segments = 48; ball.rings = 24
	for r: Array in ROCKS: for k in 4: _add(stand, ball, Vector3(r[0] + [0.0, 0.7, -0.6, 0.2][k] * r[2], wr.floor_y + [0.3, 0.25, 0.4, 0.75][k] * r[3], -r[1] + [0.0, 0.3, -0.4, 0.2][k] * r[2]), [Color(0.33, 0.30, 0.28), Color(0.45, 0.24, 0.16), Color(0.40, 0.33, 0.45)][k % 3], Vector3([1.0, 0.6, 0.7, 0.5][k] * r[2], [0.5, 0.4, 0.5, 0.3][k] * r[3], [0.9, 0.6, 0.6, 0.5][k] * r[2]) * 2.0)
func _process(d: float) -> bool:
	if wait > 0: wait -= 1; return false
	var out := _env("OUT", "/tmp/motes")
	if n_ >= 0:
		if shot.has("move"): cam.global_position += (right_ * float(shot.move[0]) + Vector3.UP * float(shot.move[1]) - cam.global_basis.z * float(shot.move[2])) * d
		if left > 0: left -= 1; return false
		var films := int(shot.get("film", 0)); root.get_texture().get_image().save_png("%s/%s%s.png" % [out, list[n_][0], "_%03d" % plays if films > 0 else ""]); plays += 1
		if plays < films: return false
		plays = 0; n_ += 1
	if n_ < 0 or n_ >= list.size():
		if n_ >= 0: FileAccess.open(out + "/done", FileAccess.WRITE).store_string("%d" % list.size()); n_ = -1
		if not FileAccess.file_exists(out + "/next.json"): OS.delay_msec(150); RenderingServer.render_loop_enabled = false; return false
		RenderingServer.render_loop_enabled = true; OS.delay_msec(100); var got: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out + "/next.json")); DirAccess.remove_absolute(out + "/next.json")
		if got.get("quit", false): quit(); return true
		if got.get("fresh", true): preload("res://tools/motes_fresh.gd").fresh(wr)
		list = got.shots; n_ = 0
	var s: Array = list[n_]; shot = s[4] if s.size() > 4 else {}; left = int(shot.get("wait", 12)); var same := _now == str(s[2])
	_mood(s[2]); wr.sky_mood = SkyMap.named(s[2]).duplicate(true); if s.size() > 3: (wr.sky_mood.get_or_add("motes", {}) as Dictionary).merge(s[3], true)
	if s.size() > 4 and s[4].has("haze"): wr.sky_mood["haze"] = s[4].haze
	if s.size() > 4 and s[4].has("under"): (wr.sky_mood.get_or_add("under", {}) as Dictionary).merge(s[4].under, true)
	WorldRoot.level_water = shot.get("water", {}).duplicate(); WorldRoot.level_water["id"] = n_ + 1 + Time.get_ticks_msec() if shot.has("water") else 0
	wr.apply(1.8); wr._set_motes(); for k in ["Motes", "SnowFar"]: var o := wr.get_node_or_null(k); if o: o.visible = shot.get("motes", true) and o.visible or k == "Motes" and shot.get("motes", true)
	var sun: Vector3 = WorldRoot.to_godot(wr.state.sun.dir); if wr.state.sun.elev < -14.0: sun = WorldRoot.to_godot(wr.state.B.dir if wr.state.B.elev > wr.state.A.elev else wr.state.A.dir)
	var c: Array = CAMS[s[1]]; var a := atan2(sun.z, sun.x) + deg_to_rad((c[0] if c[0] != 0.0 else float(wr.sky_mood.get("view", 60.0))) + float(shot.get("turn", 0.0))); var e := deg_to_rad(float(shot.get("up", c[2])))
	var from := Vector3(0, wr.water.level + c[1], 0); stand.rotation.y = -a - PI / 2; cam.look_at_from_position(from, from + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)), Vector3.UP); right_ = cam.global_basis.x; wr.set_fov(c[3]); wr.apply(from.y)
	var see := -cam.global_basis.z; wr.view_adapt(see.y, 9.0, wr.water.level - from.y, -1.0, see); if not same: left += 18
	return false
