## Does a fish in a hard shell stay hard? (fish movement thread, 28 Dec 2026; the boxfish and the cowfish: "nothing before the tail stalk may bend".) The game's own school draws one fish of each species
## that has a `box` in its movement record (core/m31_school/gaits.json), with the vertex half of its own shader; each point of the skin, the horns and the fins is painted by how far the swim, the turn
## and the bite have moved it: green = less than STILL, red = more. The tail beats as wide as it ever does, the rudder lies over as far as it goes, the mouth stands open and the fish feels something.
## Seen from the side and from above. Pass: not one point of the shell has moved, and the tail has. Planted: the same fish without its record's box (it bends as every other fish does).
##   xvfb-run godot --path engine/godot --rendering-driver vulkan --resolution 1000x600 --script res://tools/fish_box_check.gd -- OUT.json [species ...]
extends SceneTree

const School := preload("res://adapters/godot/school_node.gd")
const Journey := preload("res://core/m31_school/journey.gd")
const STILL := 0.002      # pass: body lengths (a boxfish of 3 cm: a sixteenth of a millimetre)
const POSES := [["tail to one side", 1.5708, 1.0, 0.0], ["tail to the other", -1.5708, 1.0, 0.0], ["rudder hard over", 0.0, 0.0, 1.0], ["rudder over, tail beating", 1.0, 1.0, -1.0]]      # phase, how wide, rudder

var out := ""; var jobs := []; var at := -1; var wait := 0; var school = null; var cam: Camera3D; var res := {}; var bad := []; var paint: Shader; var had := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; Journey.record("x"); var who: Array = Array(a.slice(1))
	if who.is_empty(): var all: Dictionary = School.Species.records().species; who = all.keys().filter(func(k): return Journey.record(String(all[k].get("asset", ""))).get("body", {}).has("box"))
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); code = code.substr(0, code.find("\nvoid fragment()")).replace("render_mode ", "render_mode unshaded, ")
	var from := "	float ph = INSTANCE_CUSTOM.r;\n"; var to := "	cl_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; CREATURE_PLACE"; assert(code.count(from) == 1 and code.count(to) == 1)
	code = code.replace(from, from + "	vec3 before = VERTEX;\n").replace(to, "	bool tail_ = fold_on > 0.5 && CUSTOM3.w > 2.5; bool stalk_ = fold_on < 0.5 && rest.x < 0.5 - BOX && length(rest.yz - vec2(LINE, 0.0)) < 0.1; cl_gaze = vec4(distance(VERTEX, before), tail_ || stalk_ ? 1.0 : 0.0, 0.0, 0.0);\n" + to)
	code += "\nvoid fragment() { bool far_ = cl_gaze.x > %f; ALBEDO = vec3(far_ ? 1.0 : 0.0, far_ ? 0.0 : 1.0, cl_gaze.y > 0.5 ? 1.0 : 0.0); }\n" % STILL
	paint = Shader.new(); paint.set_meta("code", code)
	for w in who: for planted in ([0, 1] if w == who[0] else [0]): for p in POSES.size(): for view in 2: jobs.append([w, p, view, planted])
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.near = 0.001; cam.far = 20.0; cam.environment = env; root.add_child.call_deferred(cam); _next.call_deferred()

func _next() -> void:
	at += 1; wait = 0
	if at >= jobs.size(): _done(); return
	var j: Array = jobs[at]; var key := "%s %d" % [j[0], j[3]]
	if not had.has(key):
		had = {key: 1}; if school != null: school.free()
		var id := String(School.Species.records().species[j[0]].asset); var rec: Dictionary = Journey._all[id]; var whole: Dictionary = rec.body
		if j[3] == 1: rec.body = whole.duplicate(); rec.body.erase("box")
		school = School.new(); school.species_id = j[0]; school.count = 1; school.threaded = false; school.vary_look = false; school.process_mode = Node.PROCESS_MODE_DISABLED; root.add_child(school); rec.body = whole
		var ends := float(whole.box.ends); var line := float(school.asset.swim.fin_fold.caudal.middle_m) / float(school.asset.swim.body_length_m)
		var sh := Shader.new(); sh.code = String(paint.get_meta("code")).replace("BOX", "%f" % ends).replace("LINE", "%f" % line)
		for c in school.get_children(): if c is MultiMeshInstance3D: c.visible = false
		var mi := MultiMeshInstance3D.new(); mi.name = "Shown"; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = school.asset.meshes[-1]; mm.instance_count = 1; mi.multimesh = mm; mi.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0); school.add_child(mi)
		mm.set_instance_transform(0, Transform3D()); mi.set_instance_shader_parameter("head_row", 3)
		for k in mm.mesh.get_surface_count(): var m: ShaderMaterial = mm.mesh.surface_get_material(k); m.shader = sh; m.set_shader_parameter("who_on", 0.0); m.set_shader_parameter("head_tex", school.head.tex)
	var p: Array = POSES[j[1]]; var h = school.head; var bend: float = p[3] * (school.gait._rud.y / school.Gait.JOINT if school.gait.box > 0.0 else 1.5)
	school.get_node("Shown").multimesh.set_instance_custom_data(0, Color(p[1], 3.0, 0.3 * p[3], p[2])); h.put(3, 0, Color(1, 1, 1, 1)); h.put_fins(3, 0, Color(0, 0, 0, 0)); h.put_unpaired(3, 0, Color(0, 0, 0, 0)); h.put_spine(3, 0, bend); h.flush()
	cam.size = 1.0; cam.position = Vector3(0, 0, 5) if j[2] == 0 else Vector3(0, 5, 0); cam.rotation = Vector3.ZERO if j[2] == 0 else Vector3(-0.5 * PI, 0, 0)

func _process(_d: float) -> bool:
	if at < 0 or at >= jobs.size(): return false
	wait += 1
	if wait < (12 if at == 0 else 5): return false
	var j: Array = jobs[at]; var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); var d := im.get_data(); var shell := 0; var slid := 0; var tail := 0; var beat := 0
	for i in range(0, d.size(), 3):
		if d[i] < 128 and d[i + 1] < 128: continue
		var moved := d[i] > 128
		if d[i + 2] > 128: tail += 1; beat += int(moved)
		else: shell += 1; slid += int(moved)
	var name_: String = "%s%s" % [j[0], " without its box" if j[3] == 1 else ""]; res.get_or_add(name_, []).append({"pose": POSES[j[1]][0], "view": ["side", "above"][j[2]], "shell_px": shell, "moved": slid, "tail_px": tail, "tail_moved": beat})
	if at == 0 or (j[1] == 3 and j[2] == 1): im.save_png(out.get_basename() + "_%s_%d.png" % [j[0], j[3]])
	if j[3] == 0 and (slid > 0 or shell < 5000 or beat < 200): bad.append([name_, POSES[j[1]][0]])
	_next(); return false

func _done() -> void:
	var caught := true; var worst := 0; var least := 1 << 30
	for k in res: for r in res[k]: if k.ends_with("box"): caught = caught and r.moved > 1000 if r.pose != "rudder hard over" else caught
	for k in res: for r in res[k]: if not k.ends_with("box"): worst = maxi(worst, r.moved); least = mini(least, r.tail_moved)
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"res": res, "bad": bad, "planted_caught": caught}, " "))
	print("%s  fish in a box: no point of the shell moves by %.3f body lengths while the tail beats, steers and the mouth stands open: %d pixels moved, 0 allowed; of the tail at least %d did; without the box it bends: %s  %s" % ["PASS" if bad.is_empty() and caught else "FAIL", STILL, worst, least, "caught" if caught else "NOT caught", bad if not bad.is_empty() else ""])
	quit(0 if bad.is_empty() and caught else 1)
