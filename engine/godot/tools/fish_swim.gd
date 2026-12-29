## Fish in motion, looked at in seconds (close fish thread, 25 Dec 2026; Gary: "we need motion to be 10/10 too"). The game's own mesh and the vertex half of a school shader, painted
## plainly, without the world. One fish swims a set course and is seen at once from above, from the side and from ahead, so a bend can be judged as a bend; near=... fills the picture with one of the three, wide=0.9 gives a deep fish room (0.72).
##   xvfb-run godot --path engine/godot --rendering-driver vulkan --resolution 960x540 --script res://tools/fish_swim.gd -- OUT SPECIES COURSE [SHADER.gdshader] [wave=FILE.json] [set=NAME:VALUE ...] [near=top|side|ahead] [wide=0.72]
##   COURSE: cruise (a steady swim), turn (a routine turn to one side and back), dart (a fright: it folds up and is gone), hang (it hovers and rows), life (all of it in nine seconds)
##   SHADER: another copy of fish/creature_school.gdshader, to set an old one beside the new; without it the one in the project
## Out: OUT/f0000.jpg ... at 24 pictures a second, OUT/done
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const Course := preload("res://tools/fish_course.gd")
const DT := 1.0 / 24.0

var out := ""; var hm; var c; var fish: Array = []; var cam: Camera3D; var f := -8; var plain: Shader; var near := -1; var wide := 0.72

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; DirAccess.make_dir_recursive_absolute(out); DirAccess.remove_absolute(out.path_join("done"))
	var file: String = a[3] if a.size() > 3 and a[3].ends_with(".gdshader") else "res://fish/creature_school.gdshader"
	var code := FileAccess.get_file_as_string(file); code = code.substr(0, code.find("\nvoid fragment()")).replace("instance uniform int head_row", "uniform int head_row").replace("render_mode ", "render_mode unshaded, ")
	plain = Shader.new(); plain.code = code + "\nvoid fragment() { vec3 n = normalize(NORMAL), l = normalize(vec3(-0.25, 0.8, 0.55)); ALBEDO = texture(albedo_tex, UV).rgb * (0.30 + 0.85 * max(dot(n, l), 0.0)) + 0.18 * pow(max(dot(n, normalize(l + VIEW)), 0.0), 40.0); }\n"
	var s: Dictionary = CreatureMesh.load_species(a[1]); hm = HeadMotion.new(s.swim, 1, 1); c = Course.new(a[2], s.swim)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.20, 0.42, 0.56); env.background_intensity = 1.0      # (nits: the project keeps real units, and the 30,000 it starts from made the water white)
	for q in a: if q.begins_with("wide="): wide = float(q.substr(5))
	for q in a: if q.begins_with("near="): near = ["top", "side", "ahead"].find(q.substr(5))
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.62; cam.near = 0.01; cam.far = 20.0; cam.environment = env; root.add_child.call_deferred(cam)
	for k in 3:
		var one := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = s.meshes[-1]; mm.instance_count = 1; one.multimesh = mm; one.custom_aabb = AABB(Vector3.ONE * -9.0, Vector3.ONE * 18.0); root.add_child.call_deferred(one); fish.append(one)
	for k in fish[0].multimesh.mesh.get_surface_count():
		var m: ShaderMaterial = fish[0].multimesh.mesh.surface_get_material(k); m.shader = plain; m.next_pass = null; m.set_shader_parameter("head_tex", hm.tex); m.set_shader_parameter("who_on", 0.0)      # (the species as built: no table of single fishes here, and an empty one reads as a tail of twice the height)
		for q in a: if q.begins_with("wave="):      # another swim to try: a JSON {"rows": [[station, half swing, lag] ...]}
			var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(q.substr(5)))
			for n in 3: m.set_shader_parameter("wave_p%d" % n, CreatureMesh.wave_points(w.rows))
		for q in a: if q.begins_with("set="): m.set_shader_parameter(q.substr(4).get_slice(":", 0), str_to_var(q.substr(4).get_slice(":", 1)))

func _process(_d: float) -> bool:
	if cam == null or not cam.is_inside_tree(): return false
	if f > 0: root.get_texture().get_image().save_jpg(out.path_join("f%04d.jpg" % (f - 1)), 0.93)
	f += 1
	if c.over(): FileAccess.open(out.path_join("done"), FileAccess.WRITE).store_string("ok"); quit(); return true
	var dt := DT if f > 0 else 0.0; c.step(dt); hm.advance(dt, PackedFloat64Array([0.0]))
	hm.put(0, 0, hm.now(0)); hm.put_light(0, 0, 1.0, 0); hm.put_gaze(0, 0, hm.gaze(0), hm.skin(0)); hm.put_fins(0, 0, hm.fins(0, c.v, c.ph, c.bend), hm.curl(0)); hm.put_unpaired(0, 0, hm.unpaired_now(0, c.v, c.bend)); hm.put_spine(0, 0, c.rear - c.bend, hm.fan_lean(0)); hm.flush()
	var turned: Basis = c.basis(); var seen := [Transform3D(Basis(Vector3.RIGHT, 0.5 * PI) * turned, Vector3(-0.72, 0.0, 0)), Transform3D(turned, Vector3(0.70, 0.42, 0)), Transform3D(Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.UP, -0.30 * PI) * turned, Vector3(0.70, -0.40, 0))]
	if near >= 0: cam.size = wide; for k in 3: seen[k].origin = Vector3(0.06, 0, 0) if k == near else Vector3(0, 0, 50)
	for k in 3: fish[k].multimesh.set_instance_transform(0, seen[k]); fish[k].multimesh.set_instance_custom_data(0, c.custom())
	cam.position = Vector3(0, 0, 8); return false
