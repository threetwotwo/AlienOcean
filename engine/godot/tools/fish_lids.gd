## Fish lids and brows, looked at and measured (faces thread, 24 Dec 2026). The game's own mesh and the vertex half of fish/creature_school.gdshader, alone before the lens and painted plainly, so it
## takes seconds where the world takes minutes. Per species, on both eyes, how much of the open eye still shows as the lids come down: it must only ever fall, and be gone when they are shut
## (skin that sinks into the eye lets it show through). Planted: the same with the lids' lift off the eye taken out must fail.
##   xvfb-run godot --path engine/godot --rendering-driver vulkan --resolution 640x640 --script res://tools/fish_lids.gd -- OUT [species ...]
## Out: OUT/<species>_<state>.png (rest, half, sleepy, shut, angry, sad, surprised), OUT/lids.json; exit 1 = a lid lets the eye through.
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const FACES := {"rest": Vector2(0.1, 0), "half": Vector2(0.5, 0), "sleepy": Vector2(0.5, -0.6), "shut": Vector2(1, 0), "angry": Vector2(0.32, 1), "sad": Vector2(0.32, -1), "surprised": Vector2(-0.35, -0.3)}
const STEPS := [0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.0]
const LEFT := 0.03        # DEFAULT: what may still show of a shut eye (the corners), share of the open one
const RISE := 0.01        # DEFAULT: how much more of the eye may show a step later (the grain of the picture)

var out := ""; var jobs := []; var at := -1; var wait := 0; var shown: MultiMeshInstance3D; var cam: Camera3D; var hm; var eye := Vector4(); var species := ""; var res := {}; var plain: Shader; var mask: Shader; var bare: Shader

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; DirAccess.make_dir_recursive_absolute(out)
	var who: Array = Array(a.slice(1)) if a.size() > 1 else ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo"]
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); code = code.substr(0, code.find("\nvoid fragment()")).replace("instance uniform int head_row", "uniform int head_row").replace("render_mode ", "render_mode unshaded, ")
	var lit := "\nvoid fragment() { vec3 n = normalize(NORMAL), l = normalize(vec3(-0.35, 0.8, 0.5)); ALBEDO = texture(albedo_tex, UV).rgb * (0.35 + 0.75 * max(dot(n, l), 0.0)) + 0.35 * pow(max(dot(n, normalize(l + VIEW)), 0.0), 50.0); }\n"
	plain = Shader.new(); plain.code = code + lit; mask = Shader.new(); mask.code = code + "\nvoid fragment() { ALBEDO = eye_dome.y > 0.0 ? vec3(1.0) : vec3(0.0); }\n"
	assert("+ mix(d - lid_dome(e), g, skin)" in code); bare = Shader.new(); bare.code = mask.code.replace("+ mix(d - lid_dome(e), g, skin)", "")
	for id in who:
		for side in [1.0, -1.0]:
			for l in STEPS: jobs.append([id, side, mask, "mask%s" % l, Vector2(l, 0)])
		jobs.append([id, 1.0, bare, "planted", Vector2(0.6, 0)])
		for f in FACES: jobs.append([id, 1.0, plain, f, FACES[f]])
	cam = Camera3D.new(); cam.fov = 30.0; cam.near = 0.01; root.add_child.call_deferred(cam); _next.call_deferred()

func _next() -> void:
	at += 1; wait = 0
	if at >= jobs.size(): _done(); return
	var j: Array = jobs[at]
	if j[0] != species:
		species = j[0]; res[species] = {"left": {1.0: [], -1.0: []}}; var s: Dictionary = CreatureMesh.load_species(species); hm = HeadMotion.new(s.swim, 1, 1)
		if shown != null: shown.queue_free()
		shown = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = s.meshes[-1]; mm.instance_count = 1; mm.set_instance_transform(0, Transform3D()); mm.set_instance_custom_data(0, Color(0, 0, 0, 0)); shown.multimesh = mm; root.add_child(shown)
		for k in mm.mesh.get_surface_count():
			var m: ShaderMaterial = mm.mesh.surface_get_material(k); m.set_shader_parameter("head_tex", hm.tex); var e = m.get_shader_parameter("lid_eye"); if e != null: eye = e
	for k in shown.multimesh.mesh.get_surface_count(): shown.multimesh.mesh.surface_get_material(k).shader = j[2]
	var c := Vector3(eye.x, eye.y, eye.z * j[1]); cam.look_at_from_position(c + Vector3(0.42, 0.12, 0.9 * j[1]) * eye.w * (9.0 if j[2] == plain else 6.0), c)
	hm.put_light(0, 0, 1.0, 0, 0.0, HeadMotion.lids_packed(j[4])); hm.flush()

func _process(_d: float) -> bool:
	if at < 0 or at >= jobs.size(): return false
	wait += 1
	if wait < (12 if at == 0 else 4): return false
	var j: Array = jobs[at]; var im := root.get_texture().get_image()
	if j[2] == plain: im.save_png(out.path_join("%s_%s.png" % [species, j[3]]))
	else:
		im.convert(Image.FORMAT_L8); var n := 0
		for b in im.get_data(): n += int(b > 127)
		if j[2] == mask: res[species].left[j[1]].append(float(n))
		else: res[species].planted = float(n)
	_next(); return false

func _done() -> void:
	var bad := []
	for id in res:
		var r: Dictionary = res[id]; r.planted = snappedf(r.planted / maxf(r.left[1.0][0], 1.0), 0.001); var fair: float = 0.0
		for side in r.left:
			var l: Array = r.left[side]; var all := maxf(l[0], 1.0); l = l.map(func(x): return snappedf(x / all, 0.001)); r.left[side] = l
			if all < 2000.0 or l[-1] > LEFT: bad.append("%s side %s: %.3f of the shut eye shows" % [id, side, l[-1]])
			for k in range(1, l.size()): if l[k] > l[k - 1] + RISE: bad.append("%s side %s: more eye at %s than at %s" % [id, side, STEPS[k], STEPS[k - 1]])
		fair = r.left[1.0][STEPS.find(0.6)]
		if r.planted < fair + 0.05: bad.append("%s: the planted sunk lid was not seen (%.3f, %.3f)" % [id, r.planted, fair])
	print(JSON.stringify(res)); for b in bad: print("FAIL ", b)
	FileAccess.open(out.path_join("lids.json"), FileAccess.WRITE).store_string(JSON.stringify({"species": res, "bad": bad}, " ")); print("LIDS ", "PASS" if bad.is_empty() else "FAIL"); quit(int(not bad.is_empty()))
