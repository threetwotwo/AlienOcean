## Motes lab 0.1.0 (2 Jan 2027, thread "Make the water's motes 10/10"): what drifts in the water, in any sky mood, over the sky lab's open water. Loading takes minutes, so it stays open and takes lists:
## OUT/next.json = {"shots": [[name, view of sky_lab.CAMS, mood, {the mood's "motes" numbers to try}, {"wait": frames before (12), "film": pictures, "move": [right, up, ahead m/s], "turn": degrees right of the view, "water": {the place's own numbers}, "motes": false, "up": degrees}]], "fresh": true = read the shaders again from disk}
## It writes OUT/name.png (films: name_000.png ...), then OUT/done. {"quit": true} ends it.
## Run: OUT=dir xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/motes_lab.gd
extends "res://tools/sky_lab.gd"
var list := []; var n_ := -1; var left := 0; var shot := {}; var right_ := Vector3.ZERO
func _initialize() -> void: super(); root.use_taa = OS.get_environment("TAA") != "0"
func _fresh() -> void:      # (the three included files are written into the program: an include changed in place breaks the programs that still hold its old half)
	for p in [["Motes", "marine_snow_quads"], ["SnowFar", "snow_far"]]:
		var o := wr.get_node_or_null(p[0]) as GeometryInstance3D
		if o == null: continue
		var t := FileAccess.get_file_as_string("res://look/%s.gdshader" % p[1])
		for f in ["sun_speck.gdshaderinc", "marine_snow_mote.gdshaderinc", "mote_light.gdshaderinc"]: t = t.replace('#include "res://look/%s"' % f, FileAccess.get_file_as_string("res://look/" + f))
		var s := Shader.new(); s.code = t; (o.material_override as ShaderMaterial).shader = s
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
		if got.get("fresh", true): _fresh()
		list = got.shots; n_ = 0
	var s: Array = list[n_]; shot = s[4] if s.size() > 4 else {}; left = int(shot.get("wait", 12)); var same := _now == str(s[2])
	_mood(s[2]); wr.sky_mood = SkyMap.named(s[2]).duplicate(true); if s.size() > 3: (wr.sky_mood.get_or_add("motes", {}) as Dictionary).merge(s[3], true)
	WorldRoot.level_water = shot.get("water", {}).duplicate(); WorldRoot.level_water["id"] = n_ + 1 + Time.get_ticks_msec() if shot.has("water") else 0
	wr.apply(1.8); wr._set_motes(); for k in ["Motes", "SnowFar"]: var o := wr.get_node_or_null(k); if o: o.visible = shot.get("motes", true) and o.visible or k == "Motes" and shot.get("motes", true)
	var sun: Vector3 = WorldRoot.to_godot(wr.state.sun.dir); if wr.state.sun.elev < -14.0: sun = WorldRoot.to_godot(wr.state.B.dir if wr.state.B.elev > wr.state.A.elev else wr.state.A.dir)
	var c: Array = CAMS[s[1]]; var a := atan2(sun.z, sun.x) + deg_to_rad((c[0] if c[0] != 0.0 else float(wr.sky_mood.get("view", 60.0))) + float(shot.get("turn", 0.0))); var e := deg_to_rad(float(shot.get("up", c[2])))
	var from := Vector3(0, wr.water.level + c[1], 0); stand.rotation.y = -a - PI / 2; cam.look_at_from_position(from, from + Vector3(cos(a) * cos(e), sin(e), sin(a) * cos(e)), Vector3.UP); right_ = cam.global_basis.x; wr.set_fov(c[3]); wr.apply(from.y)
	var see := -cam.global_basis.z; wr.view_adapt(see.y, 9.0, wr.water.level - from.y, -1.0, see); if not same: left += 18
	return false
