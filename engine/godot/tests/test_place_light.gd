## A place with its own light (adapters/godot/place_light.gd, look/reef_light.gdshaderinc, look/place_glow.gdshaderinc): 12 m down, no sun; the left half of the grid lies in the light, the right half
## in a dark hall with a fiftieth of it. A pale board, a coral with glowing pigment and a silver fish stand in both halves.
##   P1 the board in the dark is dark
##   P2 so is the coral: its pigment has nothing to give back (it took the open sea's light and shone in the cave, 24 Dec 2026); so is the fish of a school (white 20 m down)
##   P3 the water in the dark half is darker than in the light half
##   P4 "deep" opens the eye: what is dark gets lighter and stays below what is lit
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tests/test_place_light.gd [-- --fault=pigment|glow]
##   --fault=pigment: the grid says it is a live one, so pigments see open water (P2 must fail); =glow: every spot's water glows as open water (P3 must fail)
extends SceneTree
const N := [40, 8, 40]; const S := 2.5; const DARK := 0.02
var wr: WorldRoot; var cam: Camera3D; var fault := ""; var n := 0; var bad := 0; var a := {}

func _grid(values: Callable, layers: int) -> PackedByteArray:
	var f := PackedFloat32Array()
	for j in layers: for z in N[2]: for x in N[0]: var v: float = values.call(x); f.append_array([v, v, v, 1.0])
	var im := Image.create_from_data(N[0] * N[2], layers, false, Image.FORMAT_RGBAF, f.to_byte_array()); im.convert(Image.FORMAT_RGBAH); return im.get_data()

func _box(at: Vector3, kind: String) -> void:
	var b := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(0.9, 0.9, 0.1) if kind in ["board", "coral"] else Vector3(0.3, 0.3, 0.1); b.mesh = m; b.position = at; root.add_child(b); var p := ShaderMaterial.new(); b.material_override = p
	p.shader = load({"coral": "res://look/seabed_surface.gdshader", "board": "res://look/body_surface.gdshader", "fish": "res://fish/school_fish.gdshader", "animal": "res://blockout/blockout_animal.gdshader"}[kind])
	if kind != "board":
		var s := SurfaceTool.new(); s.create_from(m, 0); var r := s.commit_to_arrays(); var c := PackedColorArray(); c.resize((r[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()); c.fill(Color(0.6, 0.3, 0.4) if kind == "coral" else Color(0, 0, 0) if kind == "fish" else Color.WHITE); r[Mesh.ARRAY_COLOR] = c
		r[Mesh.ARRAY_TEX_UV] = null; r[Mesh.ARRAY_TANGENT] = null; var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, r); b.mesh = am; if kind == "coral": p.set_shader_parameter("fluor_k", 6.0)
	else: p.set_shader_parameter("masks_in_color", false); p.set_shader_parameter("tint", Vector3(0.6, 0.6, 0.6)); p.set_shader_parameter("roughness_base", 0.9)

func _initialize() -> void:
	for q: String in OS.get_cmdline_user_args(): if q.begins_with("--fault="): fault = q.trim_prefix("--fault=")
	root.size = Vector2i(640, 360); wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 60.0; wr.attach_camera(cam); root.add_child(wr.make_surface())
	var y := wr.water.level - 12.0; cam.position = Vector3(0, y, 4); var half := N[0] / 2
	var g := Resource.new(); g.set_meta("n", N); g.set_meta("org", [-0.5 * S * (N[0] - 1), y - 0.5 * S * (N[1] - 1), -0.5 * S * (N[2] - 1)]); g.set_meta("across", S); g.set_meta("up", S); g.set_meta("sand_nits", [1.0, 1.0, 1.0])
	g.set_meta("facings", _grid(func(x: int) -> float: return 0.5 if x < half else 0.5 * DARK, N[1] * 6)); g.set_meta("glow", _grid(func(x: int) -> float: return 1.0 if x < half or fault == "glow" else DARK, N[1]))
	var p := PlaceLight.new(); p.grid = g; wr.place_light = p
	for x: float in [-1.7, 1.7]: _box(Vector3(x, y + 0.6, 0), "board"); _box(Vector3(x, y - 0.6, 0), "coral"); _box(Vector3(x * 0.5, y + 0.6, 0), "fish"); _box(Vector3(x * 0.5, y - 0.6, 0), "animal")

func _at(im: Image, p: Vector3) -> float:   # mean light round a spot, 0 to 255
	var c := cam.unproject_position(p) * Vector2(im.get_size()) / Vector2(root.size); var s := 0.0
	for q in 81: s += im.get_pixel(int(c.x) + q % 9 - 4, int(c.y) + q / 9 - 4).get_luminance() * 255.0 / 81.0
	return s

func _look() -> Dictionary:
	var im := root.get_texture().get_image(); var y := cam.position.y; var o := {}
	if OS.get_environment("OUT") != "": im.save_png(OS.get_environment("OUT").path_join("pl_%d.png" % n))
	for s: Array in [["lit", -1.7], ["dark", 1.7]]: o[s[0]] = [_at(im, Vector3(s[1], y + 0.6, 0)), _at(im, Vector3(s[1], y - 0.6, 0)), _at(im, Vector3(s[1] * 0.6, y, 0)), _at(im, Vector3(s[1] * 0.5, y + 0.6, 0)), _at(im, Vector3(s[1] * 0.6, y + 1.1, 0)), _at(im, Vector3(s[1] * 0.5, y - 0.6, 0))]
	return o

func _say(id: String, yes: bool, what: String) -> void: print("PASS " if yes else "FAIL ", id, " ", what); if not yes: bad += 1

func _process(_d: float) -> bool:
	n += 1; wr.light.visible = false
	if n == 2: wr.apply(cam.position.y)
	if fault == "pigment" and n < 40: wr.place_light.deep = -1.0
	if n == 40: a = _look(); wr.place_light.deep = 0.5
	if n < 80: return false
	var b := _look()
	_say("P1", a.dark[0] < 0.35 * a.lit[0], "the board: %.0f in the light, %.0f in the dark (of 255)" % [a.lit[0], a.dark[0]])
	_say("P2", a.dark[1] < 0.35 * a.lit[1] and a.dark[3] < 0.5 * a.lit[3] and a.dark[5] < 0.5 * a.lit[5], "the coral: %.0f in the light, %.0f in the dark; a silver fish %.0f and %.0f, a plain animal %.0f and %.0f" % [a.lit[1], a.dark[1], a.lit[3], a.dark[3], a.lit[5], a.dark[5]])
	_say("P3", a.dark[2] < 0.75 * a.lit[2] and a.dark[4] < 0.75 * a.lit[4], "the water ahead: %.0f in the light, %.0f in the dark; up to the surface %.0f and %.0f" % [a.lit[2], a.dark[2], a.lit[4], a.dark[4]])
	_say("P4", b.dark[0] > a.dark[0] + 5.0 and b.dark[0] < b.lit[0], "the eye opens: the board in the dark %.0f, was %.0f; in the light %.0f" % [b.dark[0], a.dark[0], b.lit[0]])
	print("place light: ", "PASS" if bad == 0 else "FAIL (%d)" % bad); quit(1 if bad else 0); return true
