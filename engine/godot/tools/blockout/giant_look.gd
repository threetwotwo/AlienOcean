## The giant corals' workbench (27 Dec 2026): tools/blockout/place_keyframe.gd, kept open. The forest takes 8 minutes to load on a cloud machine, a new skin or a regrown giant only a few seconds: say them in a try (--live).
## a try's "giant": {"who": name, "shader": true = read look/giant_coral.gdshader again, "parts": folder/name of newly baked blocks (coral_trees_bake.gd), "set": {value of the skin: number or [r, g, b]}, "life": a level's record: its small corals instead}
## a try's "rocks": {value of the big rocks' skin (look/rock_surface.gdshader): number, or "rrggbb"; "crust": the line of tools/rock_cast/crust_map.py; "shader": true = read it again}
## a try's "tree": {value of the smaller trees' skin (look/coral_tree.gdshader): number}; "corals": {value of the small corals on their feet (look/seabed_surface.gdshader): number}
## a try's "path": {"keys": [[second, at, look, wide], ...], "fps": 30}: a swim instead of a picture, every step saved as <out>/<name>/0000.jpg; the sea runs on. A soft curve goes through the keys.
## a try's "follow": {"way": [[second, [x, y, z]], ...], "behind": seconds, "wide", "fps"}: the player's own girl swims along the way and the camera swims it after her (saved as a "path" is)
## a try's "swim": {"way": [[x, y, z], ...], "cams": [{"from": metres along the way, then "behind", "over", "side" (m: after her, above, to her right) or "eye": [x, y, z] (it stands and turns with her), "ahead": m, "lift": it looks so many m above her, "wide"}, ...], "every", "push": 0 to 1}: she swims it herself, with her own
##                strokes, steered as a player steers her; saved as a "path" is
## a try's "her": {"at": [x, y, z], "face": [x, y, z], "speed": m/s}: the player's own girl stands (or swims on) there, for the size of things. She stays until a try says "her": null
## a try's "meter": false = the light as before her eye adjusted to the shade (1 Jan 2027, WorldRoot.METER), true = as in play, settled at once
## a try's "kept": false = Godot's own sun shadows, true = the kept ones (adapters/godot/kept_shade.gd), and the picture waits until all of them are drawn: both from one load, all else alike
extends "res://tools/blockout/place_keyframe.gd"

var _t := 0.0
var _her = null
var _film := -1
var _held := 0

func _initialize() -> void: KeptShade.WORKERS = 12; super()      # (pictures stand still here: all tiles soon, not three a frame)

func _process(dt: float) -> bool:
	if g != null and g.ready_done and m.kit != null and shot < tries.size():
		var t: Dictionary = tries[shot]; var warm := int(a["--settle"] if shot == 0 else a["--again"])
		if t.has("follow") and not t.has("path"): _way_of(t)
		if t.has("meter") and n <= 1: WorldRoot.METER = t.meter; WorldRoot.METER_OPEN = 0.1; WorldRoot.METER_SHUT = 0.1
		if t.has("her") and n <= 1: _her = t.her; _t = 0.0
		if t.has("swim") and not t.has("path"): _swim_of(t)
		if t.has("path"):
			var ks: Array = t.path.keys; var last: float = ks[-1][0]
			if n <= 1: _film = -1; t.clock = S.get("clock")
			if n >= warm - 2 and _film < 0: _film = 0; t.clock = null; DirAccess.make_dir_recursive_absolute("%s/%s" % [a["--out"], t.name]); RenderingServer.frame_post_draw.connect(_frame)
			t.camera = _on_path(ks, maxf(_film, 0) / float(t.path.get("fps", 30)))
			if t.has("swim"): t.camera = _after_her(t.swim, dt); last = 1e9 if _gone < _long - 0.6 else 0.0
			if t.has("swim") and _film >= 0: _step += 1; RenderingServer.render_loop_enabled = _step % int(t.swim.get("every", 1)) == 0 or last < 1.0      # ("every": 8 draws only each 8th moment: to try a way quickly)
			if _film >= 0:
				if _film / float(t.path.get("fps", 30)) < last: n = warm - 3      # (held back until the swim is over)
				else: RenderingServer.frame_post_draw.disconnect(_frame); n = maxi(n, warm - 1); _film = 1 << 20
		if t.has("kept"):
			var ks: KeptShade = g.world_root.kept_shade; KeptShade.ON = t.kept; var full: bool = not t.kept or (ks.on and ks._next().is_empty())
			if n == warm - 4 and not full and _held < 300: n -= 1; _held += 1
			elif n == warm - 4: print("KEPT SHADE of ", t.name, ": ", "on" if ks.on else "off", ", all drawn: ", full, ", held ", _held, ", unknown ", ks.strangers.keys()); _held = 0
	var over: bool = super._process(dt)
	if n > 0 and shot < tries.size() and tries[shot].has("swim"): g.girl.visible = true
	elif _her != null and n > 0: _t += dt; _stand_her(_her)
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

## her own swim: the way as a curve, how far she has come on it, and the camera that films her
const Packet := preload("res://core/m01_input/input_packet.gd")
var _line: Curve3D = null
var _long := 0.0
var _gone := 0.0
var _eye := Vector3.INF
var _to := Vector3.INF
var _cam := -1
var _step := 0
func _swim_of(t: Dictionary) -> void:
	_line = Curve3D.new(); _gone = 0.0; _eye = Vector3.INF; _cam = -1; var q: Array = t.swim.way; var at := func(i: int) -> Vector3: return p(q[clampi(i, 0, q.size() - 1)])
	for i in q.size(): var h: Vector3 = (at.call(i + 1) - at.call(i - 1)) / 6.0; _line.add_point(at.call(i), -h, h)
	_long = _line.get_baked_length(); t.path = {"keys": [[0.0, q[0], q[1], 80.0], [1.0, q[0], q[1], 80.0]], "fps": t.swim.get("fps", 24)}; _her = null
	var b = g.girl.body; var s = b.motor.swimmer; var f := _line.sample_baked(0.5) - _line.sample_baked(0.0); b.global_position = p(q[0]); b.velocity = Vector3.ZERO; s.vel = Vector3.ZERO; g.cam.yaw = atan2(-f.x, -f.z); g.cam.pitch = 0.0; b.started = false; g.input_source = _steer
func _steer(_now: float):
	var k = Packet.new(); var s = g.girl.body.motor.swimmer; var dt := 1.0 / Engine.physics_ticks_per_second; var off := _line.get_closest_offset(s.pos); _gone = clampf(off, _gone, _gone + 0.4)      # (never by a leap: on the first tick she still is where the level put her)
	var to: Vector3 = _line.sample_baked(minf(_gone + 1.3, _long)) - s.pos; var yaw := atan2(-to.x, -to.z); var up := atan2(to.y, Vector2(to.x, to.z).length())
	if Vector2(to.x, to.z).length() > 0.35: g.cam.yaw += clampf(wrapf(yaw - g.cam.yaw, -PI, PI) * 3.0, -1.6, 1.6) * dt
	g.cam.pitch = clampf(g.cam.pitch + clampf((up - g.cam.pitch) * 3.0, -1.4, 1.4) * dt, -1.35, 1.35); if OS.has_environment("SAY") and Engine.get_physics_frames() % 15 == 0: print("SWIM film %d gone %.2f of %.1f at %s vel %.2f mode %s grounded %s act %s yaw %.2f" % [_film, _gone, _long, _back(s.pos), s.vel.length(), g.girl.body.motor.mode, s.shore_grounded, g.girl.body.motor.act.kind, g.cam.yaw])
	k.move = Vector2(0, float(tries[shot].swim.get("push", 1.0)) if _film >= 0 or shot >= tries.size() else 0.0); return k
func _after_her(q: Dictionary, dt: float) -> Dictionary:
	var c := 0
	while c < q.cams.size() - 1 and _gone >= float(q.cams[c + 1].from): c += 1
	var w: Dictionary = q.cams[c]; var her: Vector3 = g.girl.centre(); var eye: Vector3 = p(w.eye) if w.has("eye") else _line.sample_baked(maxf(_gone - float(w.behind), 0.0)) + Vector3.UP * float(w.get("over", 0.3)) + (_line.sample_baked(0.0) - _line.sample_baked(0.6)).normalized() * maxf(float(w.behind) - _gone, 0.0) if w.has("behind") else her
	if w.has("side"): var go := (_line.sample_baked(minf(_gone + 0.5, _long)) - _line.sample_baked(maxf(_gone - 0.5, 0.0))).normalized(); eye += go.cross(Vector3.UP).normalized() * float(w.side)
	var look := her.lerp(_line.sample_baked(minf(_gone + float(w.get("ahead", 1.0)), _long)), 0.5) + Vector3.UP * float(w.get("lift", 0.0))
	if c != _cam or _eye == Vector3.INF: _cam = c; _eye = eye; _to = look      # a cut
	_eye = _eye.lerp(eye, 1.0 - exp(-dt * 5.0)); _to = _to.lerp(look, 1.0 - exp(-dt * 6.0)); return {"at": _back(_eye), "look": _back(_to), "wide": w.get("wide", 80.0)}
func _back(v: Vector3) -> Array: var u: Vector3 = F.affine_inverse() * v; return [u.x, -u.z, u.y]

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
	super(t)
	if t.has("rocks"):
		if t.rocks.get("shader", false):      # "rocks": {"shader": true}: read look/rock_surface.gdshader and the crust on it again
			for f in ["coral_tree_noise", "crust", "giant_coral"]: load("res://look/%s.gdshaderinc" % f).code = FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % f)
			t.rocks.erase("shader"); _again(g, {})
			if g.level.get("forest") != null: var gs: Shader = g.level.forest._giant().shader; gs.code = FileAccess.get_file_as_string(gs.resource_path)
		if t.rocks.has("crust") and g.level.get("forest") != null: load("res://blockout/blockout_level.gd")._crust(g.level.forest._giant(), t.rocks.crust)
		_stone(g, t.rocks, {})
	var q: Dictionary = t.get("giant", {}); var fs: CoralForest = g.level.get("forest")
	if fs != null:
		for k: String in t.get("tree", {}): fs.mat.set_shader_parameter(k, t.tree[k])
		for k: String in t.get("corals", {}): for m: ShaderMaterial in [fs._life, fs._far, fs._skin]: if m != null: m.set_shader_parameter(k, t.corals[k])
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

func _again(at: Node, done: Dictionary) -> void:      # the stones that carry a crust read their shader's text again
	if at is MeshInstance3D and at.material_override is ShaderMaterial and "#define CRUST" in at.material_override.shader.code and not done.has(at.material_override.shader):
		done[at.material_override.shader] = true; at.material_override.shader.code = FileAccess.get_file_as_string("res://look/rock_surface.gdshader").replace("shader_type spatial;", "shader_type spatial;\n#define CRUST")
	for c in at.get_children(): _again(c, done)

func _stone(at: Node, set: Dictionary, done: Dictionary) -> void:
	if at is MeshInstance3D and at.mesh != null:
		for m in [at.material_override] + range(at.mesh.get_surface_count()).map(func(i: int): return at.get_active_material(i)):
			if m is ShaderMaterial and not done.has(m) and (m.shader.resource_path.ends_with("rock_surface.gdshader") or "#define CRUST" in m.shader.code) and float(m.get_shader_parameter("wide_k") if m.get_shader_parameter("wide_k") != null else 0.0) > 0.5:
				done[m] = true
				for k: String in set:
					if k == "crust": load("res://blockout/blockout_level.gd")._crust(m, set[k])
					else: m.set_shader_parameter(k, Color(set[k]) if set[k] is String else set[k])
	for c in at.get_children(): _stone(c, set, done)
