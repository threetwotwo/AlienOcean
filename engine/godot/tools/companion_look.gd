## Companion look 0.1.0 (25 Dec 2026, companions thread): a companion's body beside the girl in the calm garden, for choosing a look. No game logic: the body is placed
## by hand beside her each frame. Same visit, camera and switches as tools/girl_garden_film.gd (TOUR, SPIN, SIDE, --cut, --every).
##   BODIES="/dir/pebble.glb,/dir/ribbon.glb"   drawn in turn, one a saved frame    AT="0.62/0.12/-0.35,..."  its place in her frame (right / up / behind, m), one a body
##   TURN="-35,..."  degrees it turns toward her (0 = looks where she goes)   PITCH="0,..."
extends "res://tools/girl_garden_film.gd"
const LIN := {"cream": [.86, .80, .68], "yellow": [.95, .52, .03], "teal": [.02, .13, .17], "red": [.70, .03, .05], "orange": [.90, .25, .03], "fin": [1.0, .42, .10], "lens": [.006, .010, .016], "petal": [1.0, .50, .08], "shine": [1.0, 1.0, 1.0]}
var kin: Array = []
var turn_ := 0

static func surface(n: String) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://look/%s.gdshader" % ("girl_light_glass" if n == "glass" else "girl_light"))
	if n == "glass": return m
	var c := Color(LIN[n][0], LIN[n][1], LIN[n][2]).linear_to_srgb(); var t := []
	for q in [c, Color(0.5, 0.5, 1.0)]: var im := Image.create(4, 4, false, Image.FORMAT_RGB8); im.fill(q); t.append(ImageTexture.create_from_image(im))
	m.set_shader_parameter("tex_color", t[0]); m.set_shader_parameter("tex_relief", t[1]); return m

static func body(path: String) -> Node3D:
	var d := GLTFDocument.new(); var s := GLTFState.new()
	if d.append_from_file(path, s) != OK: push_error("no body at " + path); return null
	var n: Node3D = d.generate_scene(s)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, surface(String(mi.mesh.surface_get_material(k).resource_name)))
	return n

func _nums(k: String, i_: int, d: String) -> PackedFloat64Array:
	var l := OS.get_environment(k).split(",", false); return (l[mini(i_, l.size() - 1)] if not l.is_empty() else d).split_floats("/")

func _process(d: float) -> bool:
	var r := super._process(d)
	if g == null or not g.ready_done or m.kit == null: return r
	if kin.is_empty():
		for p in OS.get_environment("BODIES").split(",", false): var b := body(p); g.add_child(b); kin.append(b)
	if kin.is_empty(): return r
	turn_ += 1; var on := turn_ % kin.size()
	for k in kin.size():
		var a := _nums("AT", k, "0.62/0.12/-0.35"); var f := Basis(Vector3.UP, head_)
		kin[k].visible = k == on; kin[k].global_position = g.girl.centre() + f * Vector3(a[0], a[1], a[2])
		kin[k].global_basis = f * Basis(Vector3.UP, deg_to_rad(_nums("TURN", k, "-20")[0])) * Basis(Vector3.RIGHT, deg_to_rad(_nums("PITCH", k, "0")[0]))
	return r
