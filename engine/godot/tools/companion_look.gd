## Companion look 0.1.0 (25 Dec 2026, companions thread): a companion's body beside the girl in the calm garden, for choosing a look. No game logic: the body is placed
## by hand beside her each frame. Same visit, camera and switches as tools/girl_garden_film.gd (TOUR, SPIN, SIDE, --cut, --every).
##   BODIES="/dir/pebble.glb,/dir/ribbon.glb"   drawn in turn, one a saved frame    AT="0.62/0.12/-0.35,..."  its place in her frame (right / up / behind, m), one a body
##   TURN="-35,..."  degrees it turns toward her (0 = looks where she goes)   PITCH="0,..."
##   HOLD=9.5 LIVE=/tmp/shots.txt   the game stands still from second 9.5 and every line added to the file is drawn (the garden loads for minutes, a picture takes seconds):
##       name body camera_degrees/height/metres/lens right/up/behind turn pitch [frames]     body -1 = none; camera degrees round her as in SIDE; "reload" reads the bodies again; "quit" ends it
extends "res://tools/girl_garden_film.gd"
const Rig := preload("res://adapters/godot/atlas_rig.gd")
const LIN := {"cream": [.86, .80, .68], "yellow": [.95, .52, .03], "teal": [.02, .13, .17], "red": [.70, .03, .05], "orange": [.90, .25, .03], "fin": [1.0, .42, .10], "lens": [.006, .010, .016], "petal": [1.0, .50, .08], "shine": [1.0, 1.0, 1.0]}
var kin: Array = []
var turn_ := 0

static func surface(n: String, own := Color(0, 0, 0, 0)) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/%s.gdshader" % ("girl_light_glass" if n == "glass" else "girl_light"))
	if n == "glass": return m
	var c := Color(LIN[n][0], LIN[n][1], LIN[n][2]).linear_to_srgb() if LIN.has(n) else own; var t := []
	for q in [c, Color(0.5, 0.5, 1.0)]: var im := Image.create(4, 4, false, Image.FORMAT_RGB8); im.fill(q); t.append(ImageTexture.create_from_image(im))
	m.set_shader_parameter("tex_color", t[0]); m.set_shader_parameter("tex_relief", t[1]); return m

## a finished game body carries its paint in its points: the ships' and robots' one painted shell (read anew each time, so "reload" also takes a changed shader)
static func painted() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = FileAccess.get_file_as_string("res://look/painted_shell.gdshader"); m.set_shader_parameter("lamp_k", 1.0); m.set_shader_parameter("turn_k", 1.0); return m

## the painted skin that lies beside a body's file (name_n.png, name_m.png), if there is one
static func skinned(path: String) -> ShaderMaterial:
	var m := painted(); var p := path.get_basename()
	if not FileAccess.file_exists(p + "_n.png"): return m
	for q in [["tex_skin", "_n.png"], ["tex_mark", "_m.png"]]: var im := Image.load_from_file(p + q[1]); im.generate_mipmaps(); m.set_shader_parameter(q[0], ImageTexture.create_from_image(im))
	m.set_shader_parameter("baked", 1.0); m.set_shader_parameter("window_k", 1.0); m.set_shader_parameter("sun_k", 5.0); m.set_shader_parameter("shade_k", 0.35)
	for q in OS.get_environment("SKIN").split(",", false): m.set_shader_parameter(q.get_slice("=", 0), float(q.get_slice("=", 1)))      # e.g. SKIN=window_k=1,sun_k=2
	return m

static func body(path: String) -> Node3D:
	if path.begins_with("game:"):      # one of the game's own three Atlas bodies, loaded and painted as the game does it
		var A := load("res://adapters/godot/atlas.gd"); var f: String = A.FILES % int(path.trim_prefix("game:")); var a: Node3D = (load(f) as PackedScene).instantiate(); var m: ShaderMaterial = A.paint(f.get_basename())
		for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false): mi.material_override = m
		return a
	var d := GLTFDocument.new(); var s := GLTFState.new()
	if d.append_from_file(path, s) != OK: push_error("no body at " + path); return null
	var n: Node3D = d.generate_scene(s); var sk := skinned(path)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, sk if mi.mesh.surface_get_format(k) & Mesh.ARRAY_FORMAT_COLOR and String(mi.mesh.surface_get_material(k).resource_name) == "shell" else surface(String(mi.mesh.surface_get_material(k).resource_name), mi.mesh.surface_get_material(k).albedo_color))
	return n

func _nums(k: String, i_: int, d: String) -> PackedFloat64Array:
	var l := OS.get_environment(k).split(",", false); return (l[mini(i_, l.size() - 1)] if not l.is_empty() else d).split_floats("/")

func _process(d: float) -> bool:
	if held: return _live_shots()
	var r := super._process(d)
	if g == null or not g.ready_done or m.kit == null: return r
	if kin.is_empty():
		for p in OS.get_environment("BODIES").split(",", false): var b := body(p); g.add_child(b); kin.append(b)
	if kin.is_empty(): return r
	if OS.get_environment("HOLD") != "" and g.clock.t >= float(OS.get_environment("HOLD")): held = true; root.disable_3d = false; g.process_mode = Node.PROCESS_MODE_DISABLED; print("HELD at ", g.clock.t); return false
	turn_ += 1; var on := turn_ % kin.size()
	for k in kin.size():
		var a := _nums("AT", k, "0.62/0.12/-0.35"); var f := Basis(Vector3.UP, head_)
		kin[k].visible = k == on; kin[k].global_position = g.girl.centre() + f * Vector3(a[0], a[1], a[2])
		kin[k].global_basis = f * Basis(Vector3.UP, deg_to_rad(_nums("TURN", k, "-20")[0])) * Basis(Vector3.RIGHT, deg_to_rad(_nums("PITCH", k, "0")[0]))
	return r

var held := false; var line_n := 0; var shot: PackedStringArray = []; var left := 0
func _live_shots() -> bool:
	if left > 0:
		left -= 1
		if left == 0: root.get_texture().get_image().save_png("%s/%s.png" % [film, shot[0]]); print("SHOT ", shot[0]); shot = []
		return false
	var l := FileAccess.get_file_as_string(OS.get_environment("LIVE")).split("\n", false)
	if l.size() <= line_n: OS.delay_msec(200); return false
	shot = l[line_n].split(" ", false); line_n += 1
	if shot[0] == "quit": return true
	if shot[0] == "reload":      # the bodies' files again, without loading the garden again
		for k in kin: k.free()
		kin.clear(); shot = []
		for p in OS.get_environment("BODIES").split(",", false): var b := body(p); g.add_child(b); kin.append(b)
		return false
	# words at the end: "solo" (the camera goes round the body itself), "blades=up/back" (degrees), "arms=t" (0 folded, 1 out), "arms=work" (one hand reaches, one holds up)
	for w in shot:
		for b in kin:
			if b.find_child("blade_l", true, false) == null: continue
			var rig = b.get_meta("rig") if b.has_meta("rig") else Rig.new(b); b.set_meta("rig", rig)
			if w.begins_with("blades="): var q := w.trim_prefix("blades=").split_floats("/"); rig.blades(q[0], q[1])
			if w.begins_with("mood="): rig.mood(w.trim_prefix("mood="))
			if w == "arms=work": rig.arms(1.0, Rig.REACH_OUT, Rig.HOLD_UP)
			elif w.begins_with("arms="): rig.arms(float(w.trim_prefix("arms=")))
	var c := shot[2].split_floats("/"); var a := shot[3].split_floats("/"); var f := Basis(Vector3.UP, head_); var at: Vector3 = g.girl.centre()
	for k in kin.size(): kin[k].visible = k == int(shot[1]); kin[k].global_position = at + f * Vector3(a[0], a[1], a[2]); kin[k].global_basis = f * Basis(Vector3.UP, deg_to_rad(float(shot[4]))) * Basis(Vector3.RIGHT, deg_to_rad(float(shot[5])))
	var q := head_ + deg_to_rad(c[0]); var o := at + Vector3(-sin(q) * c[2], c[1], -cos(q) * c[2]); var aim := at + f * Vector3(a[0], a[1], a[2]) * 0.4
	if "solo" in shot: aim = at + f * Vector3(a[0], a[1], a[2]); o = aim + Vector3(-sin(q) * c[2], c[1], -cos(q) * c[2])      # the camera goes round him, not round her
	g.cam.global_position = o; g.cam.look_at(aim + Vector3(0, 0.04, 0), Vector3.UP); g.cam.fov = c[3]; g.world_root.set_fov(c[3])
	left = int(shot[6]) if shot.size() > 6 else 4
	return false
