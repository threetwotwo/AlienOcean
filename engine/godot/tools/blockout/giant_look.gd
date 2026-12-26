## The giant corals' workbench (27 Dec 2026): tools/blockout/place_keyframe.gd, kept open. The forest takes 8 minutes to load on a cloud machine, a new skin or a regrown giant only a few seconds: say them in a try (--live).
## a try's "giant": {"who": name, "shader": true = read look/giant_coral.gdshader again, "parts": folder/name of newly baked blocks (coral_trees_bake.gd), "set": {value of the skin: number or [r, g, b]}, "life": a level's record: its small corals instead}
## a try's "path": {"keys": [[second, at, look, wide], ...], "fps": 30}: a swim instead of a picture, every step saved as <out>/<name>/0000.jpg; the sea runs on. A soft curve goes through the keys.
## a try's "follow": {"way": [[second, [x, y, z]], ...], "behind": seconds, "wide", "fps"}: the player's own girl swims along the way and the camera swims it after her (saved as a "path" is)
## a try's "her": {"at": [x, y, z], "face": [x, y, z], "speed": m/s}: the player's own girl stands (or swims on) there, for the size of things. She stays until a try says "her": null
extends "res://tools/blockout/place_keyframe.gd"

var _t := 0.0
var _her = null
var _film := -1

func _process(dt: float) -> bool:
	if g != null and g.ready_done and m.kit != null and shot < tries.size():
		var t: Dictionary = tries[shot]; var warm := int(a["--settle"] if shot == 0 else a["--again"])
		if t.has("her") and n <= 1: _her = t.her; _t = 0.0
		if t.has("follow") and not t.has("path"): _way_of(t)
		if t.has("path"):
			var ks: Array = t.path.keys; var last: float = ks[-1][0]
			if n <= 1: _film = -1; t.clock = S.get("clock")
			if n >= warm - 2 and _film < 0: _film = 0; t.clock = null; DirAccess.make_dir_recursive_absolute("%s/%s" % [a["--out"], t.name]); RenderingServer.frame_post_draw.connect(_frame)
			t.camera = _on_path(ks, maxf(_film, 0) / float(t.path.get("fps", 30)))
			if _film >= 0:
				if _film / float(t.path.get("fps", 30)) < last: n = warm - 3      # (held back until the swim is over)
				else: RenderingServer.frame_post_draw.disconnect(_frame); n = maxi(n, warm - 1); _film = 1 << 20
	var over: bool = super._process(dt)
	if _her != null and n > 0: _t += dt; _stand_her(_her)
	elif g != null and g.ready_done and n > 0: g.girl.visible = false
	return over

## the way of a "follow", as keys of a "path" every quarter second; where she is at each moment stays in _way
var _way: Array = []
func _way_of(t: Dictionary) -> void:
	var q: Dictionary = t.follow; var ks: Array = []; var late := float(q.get("behind", 1.4)); _way = []
	for k: Array in q.way: ks.append([k[0], k[1], k[1], 0.0])
	_way = ks; var last := float(ks[-1][0]) - late; var o := []; var u := 0.0
	while u <= last + 1e-4: var eye: Array = _on_path(ks, u).at; o.append([u, [eye[0], eye[1], eye[2] + float(q.get("over", 0.3))], _on_path(ks, u + late * 0.95).at, float(q.get("wide", 82.0))]); u += 0.25
	t.path = {"keys": o, "fps": q.get("fps", 24)}; t.her = {"late": late, "fps": q.get("fps", 24)}

func _frame() -> void:
	if _film >= 0 and _film < 1 << 20: root.get_texture().get_image().save_jpg("%s/%s/%04d.jpg" % [a["--out"], tries[shot].name, _film], 0.94); _film += 1

func _on_path(ks: Array, t: float) -> Dictionary:
	var i := 0
	while i < ks.size() - 2 and t > float(ks[i + 1][0]): i += 1
	var k := clampf((t - float(ks[i][0])) / (float(ks[i + 1][0]) - float(ks[i][0])), 0.0, 1.0); var o := []
	for part in [1, 2]:
		var v := []
		for c in 3: v.append(cubic_interpolate_in_time(ks[i][part][c], ks[i + 1][part][c], ks[maxi(i - 1, 0)][part][c], ks[mini(i + 2, ks.size() - 1)][part][c], k, float(ks[i + 1][0]) - float(ks[i][0]), float(ks[maxi(i - 1, 0)][0]) - float(ks[i][0]), float(ks[mini(i + 2, ks.size() - 1)][0]) - float(ks[i][0])))
		o.append(v)
	return {"at": o[0], "look": o[1], "wide": lerpf(ks[i][3], ks[i + 1][3], smoothstep(0.0, 1.0, k))}

func _stand_her(q: Dictionary) -> void:
	if q.has("late"):      # on her way, so far ahead of the camera
		var u := maxf(float(_film if _film < 1 << 20 else 0), 0.0) / float(q.fps) + float(q.late); var a0: Array = _on_path(_way, u - 0.1).at; var a1: Array = _on_path(_way, u + 0.1).at
		var go := (p(a1) - p(a0)) / 0.2; q.at = _on_path(_way, u).at; q.face = [a1[0] - a0[0], a1[1] - a0[1], a1[2] - a0[2]]; q.speed = go.length(); _t = 0.0
	var b = g.girl.body; var f := d(q.face); var v: Vector3 = f * float(q.get("speed", 0.0)); var s = b.motor.swimmer; g.girl.visible = true; b.started = false
	b.global_position = p(q.at) + v * _t; b.velocity = v; s.vel = v; s.yaw = atan2(-f.x, -f.z); s.target_yaw = s.yaw; s.pitch = asin(clampf(f.y, -1.0, 1.0)); s.target_pitch = s.pitch

func _coral(t: Dictionary) -> void:
	super(t); var q: Dictionary = t.get("giant", {}); var fs: CoralForest = g.level.get("forest")
	if q.is_empty() or fs == null: return
	var mat := fs._giant(); var tree: MeshInstance3D = fs.named[q.get("who", "grandmother")]
	var skins: Array[ShaderMaterial] = [mat]; for k in fs.polyps: skins.append(fs.polyps[k].material_override)
	if q.get("shader", false):
		load("res://look/giant_coral.gdshaderinc").code = FileAccess.get_file_as_string("res://look/giant_coral.gdshaderinc")
		for m in skins: m.shader.code = FileAccess.get_file_as_string(m.shader.resource_path)
	for k: String in q.get("set", {}): for m in skins: m.set_shader_parameter(k, Vector3(q.set[k][0], q.set[k][1], q.set[k][2]) if q.set[k] is Array else q.set[k])
	if q.has("parts"):
		for c in tree.get_children(): c.queue_free()
		for m: Mesh in ResourceLoader.load(q.parts + "_parts.res", "", ResourceLoader.CACHE_MODE_IGNORE).get_meta("parts"): var one := MeshInstance3D.new(); one.mesh = m; one.material_override = mat; one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; tree.add_child(one)
		var i := tree.get_index(); (tree.get_parent().get_child(i + (2 if fs.polyps.has(tree) else 1)) as MeshInstance3D).mesh = ResourceLoader.load(q.parts + "_shade.res", "", ResourceLoader.CACHE_MODE_IGNORE)      # (its shadow is made right after it)
		if fs.polyps.has(tree): fs.polyps[tree].cells = ResourceLoader.load(q.parts + "_polyps.res", "", ResourceLoader.CACHE_MODE_IGNORE).get_meta("cells"); fs.polyps[tree]._had = []; fs.polyps[tree]._seen = Vector3.INF
	if q.has("life"):
		for b in fs._beds: for mi in b.draw: mi.queue_free()
		fs._beds.clear(); fs._bed = 0; var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(q.life)).forest; fs._plant(rec.life, String(rec.dir).path_join("life.res"), LagoonWaterField.SURFACE_Y, float(rec.get("skin", 0.0)))
