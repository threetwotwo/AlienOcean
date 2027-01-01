## The crust box (28 Dec 2026): a level's own rock ("ledges") and its giant corals in the game's water and light, and nothing else, to try how the one grows over the other (look/crust.gdshaderinc). Loads in two minutes and takes under half a minute a picture,
## where the whole place takes ten minutes and two. The last word has the place itself (tools/blockout/giant_look.gd): the shade of the crowns further off, sand and small corals are missing here.
## xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 --script res://tools/blockout/crust_box.gd -- --level <record> --views <file: {name: {"at", "look", "wide"}}, metres from "from"> --from 12,-9,-22.12 --only b,hold --out <folder> [--size 640 360] [--trees 2] [--still 6: frames before a picture] [--ev -2.3: stops, for without the other crowns it is too light here] [--live S]
## --live S: then it waits up to S seconds for <out>/go.json: {"tag": "x2", "only": ["b"], "crust": the line of crust_map.py, "set": {value of the skins: number}, "hour": h}; it reads the shaders and the views again each time
extends SceneTree

var a := {"--level": "res://sandboxes/coral_trees/profile.json", "--views": "", "--from": "0,0,0", "--only": "", "--out": "/tmp", "--trees": "2", "--live": "0", "--ev": "-2.3", "--still": "6"}
var wr: WorldRoot; var cam: Camera3D; var forest: CoralForest; var skins: Array[ShaderMaterial] = []; var views := {}; var todo := []; var tag := ""; var wait := 2; var now := ""; var o := Vector3.ZERO

func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var size_ := Vector2i(640, 360)
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	root.size = size_; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(a["--out"]); views = JSON.parse_string(FileAccess.get_file_as_string(a["--views"])); todo = a["--only"].split(",", false) if a["--only"] != "" else views.keys(); todo = Array(todo)
	var f: PackedStringArray = a["--from"].split(","); o = Vector3(float(f[0]), float(f[1]), float(f[2])); var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a["--level"])); var y := LagoonWaterField.SURFACE_Y
	wr = WorldRoot.new(); wr.floor_y = o.z + y; root.add_child(wr); wr.hours = float(rec.get("hour", 14.0)); wr.tide_on = false; cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	rec.water = rec.get("water", {}); rec.water.ev = float(a["--ev"]); WorldRoot.set_light(rec, load("res://blockout/blockout_level.gd").light_frame(y), self)
	var level = load("res://blockout/blockout_level.gd"); var rock := Node3D.new(); root.add_child(rock); skins = level._ledges(rock, rec.ledges, y)
	forest = CoralForest.new(); var fr: Dictionary = rec.forest.duplicate(); fr.trees = fr.trees.slice(0, int(a["--trees"])); fr.life = []; fr.crowns = fr.get("crowns", []).slice(0, int(a["--trees"])); forest.setup(fr, y); root.add_child(forest)
	if rec.ledges.has("crust"): level._crust(forest._giant(), rec.ledges.crust)
	forest.crusted = skins

func _at(q: Array) -> Vector3: return Vector3(o.x + q[0], o.z + q[2] + LagoonWaterField.SURFACE_Y, -(o.y + q[1]))

func _next() -> void:
	if todo.is_empty(): now = ""; return
	now = todo.pop_front(); var c: Dictionary = views[now]; cam.look_at_from_position(_at(c.at), _at(c.look), Vector3.UP); wr.set_fov(rad_to_deg(2.0 * atan(tan(deg_to_rad(c.wide) / 2.0) * root.size.y / root.size.x))); wr.apply(cam.global_position.y)

func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if now != "": root.get_texture().get_image().save_png("%s/%s%s.png" % [a["--out"], now, tag]); print("CRUST BOX ", now, tag, "  ", Time.get_ticks_msec() / 1000, " s"); _next(); wait = int(a["--still"]); return false
	if not todo.is_empty(): _next(); wait = int(a["--still"]); return false
	var t0 := Time.get_ticks_msec(); var go: String = a["--out"] + "/go.json"
	while not FileAccess.file_exists(go):
		if Time.get_ticks_msec() - t0 > 1000 * int(a["--live"]): OS.kill(OS.get_process_id()); return true
		OS.delay_msec(300)
	var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(go)); DirAccess.remove_absolute(go); views = JSON.parse_string(FileAccess.get_file_as_string(a["--views"])); tag = "_" + String(q.get("tag", "")); todo = q.get("only", views.keys())
	for f in ["coral_tree_noise", "crust", "giant_coral"]: load("res://look/%s.gdshaderinc" % f).code = FileAccess.get_file_as_string("res://look/%s.gdshaderinc" % f)
	for m: ShaderMaterial in skins + [forest._giant()]:
		m.shader.code = FileAccess.get_file_as_string("res://look/rock_surface.gdshader").replace("shader_type spatial;", "shader_type spatial;\n#define CRUST") if "#define CRUST" in m.shader.code else FileAccess.get_file_as_string(m.shader.resource_path)
		if q.has("crust"): load("res://blockout/blockout_level.gd")._crust(m, q.crust)
		for k: String in q.get("set", {}): m.set_shader_parameter(k, q.set[k])
	if q.has("hour"): wr.hours = float(q.hour)
	return false
