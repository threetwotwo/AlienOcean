## Does a turning fish keep its length and its skull? (close fish thread, 25 Dec 2026; a sibling of fish_lids.gd: the game's own mesh and the vertex half of its shader, painted by station and
## looked at from above, in seconds.) Each species is bent as hard as the school ever bends one, front and rear together and one ahead of the other. The middle of each slice is found on the
## picture; the line through them must be as long as the straight fish's, and the head's part of it must stay straight. Planted: the sideways slide it was until 25 Dec must fail both.
##   xvfb-run godot --path engine/godot --rendering-driver vulkan --resolution 1000x1000 --script res://tools/fish_spine_check.gd -- OUT.json [species ...]
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const LONGER := 0.02      # pass: the bent line's length is within this share of the straight one's
const SKULL := 0.004      # pass: the middle of the head's slices lies this near the straight line through its ends (body lengths)
const POSES := [[0.0, 0.0], [2.5, 0.0], [-2.5, 0.0], [2.5, -1.2], [-1.0, -1.5]]      # front bend (1 / body length), and how much more the rear bends
const SLID := "vec3 spine_line(float s, vec2 k) { float d = s - spine_at.x; return vec3(d, 0.5 * k.x * d * d, atan(k.x * d)); }\nvec3 spine_line_was(float s, vec2 k) {"

var out := ""; var jobs := []; var at := -1; var wait := 0; var one: MultiMeshInstance3D; var cam: Camera3D; var hm; var now := ""; var res := {}; var shaders := []; var straight := {}; var skin := {}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); out = a[0]; var who: Array = Array(a.slice(1)) if a.size() > 1 else ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo"]
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); code = code.substr(0, code.find("\nvoid fragment()")).replace("instance uniform int head_row", "uniform int head_row").replace("render_mode ", "render_mode unshaded, ")
	code = code.replace("	cl_wpos = (MODEL_MATRIX", "	cl_gaze.x = s; cl_wpos = (MODEL_MATRIX") + "\nvoid fragment() { float n = floor(cl_gaze.x * 50.0); ALBEDO = vec3((n + 0.5) / 64.0, 1.0, 0.0); }\n"
	assert("cl_gaze.x = s; cl_wpos" in code and "vec3 spine_line(float s, vec2 k) {" in code)
	for c in [code, code.replace("vec3 spine_line(float s, vec2 k) {", SLID)]: var sh := Shader.new(); sh.code = c; shaders.append(sh)
	for id in who: for p in POSES.size(): jobs.append([id, p, 0])
	for id in who.slice(0, 1): for p in [0, 1]: jobs.append([id, p, 1])
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color.BLACK
	cam = Camera3D.new(); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = 1.7; cam.near = 0.01; cam.far = 20.0; cam.environment = env; root.add_child.call_deferred(cam); _next.call_deferred()

func _next() -> void:
	at += 1; wait = 0
	if at >= jobs.size(): _done(); return
	var j: Array = jobs[at]
	if j[0] != now:
		now = j[0]; var s: Dictionary = CreatureMesh.load_species(now); hm = HeadMotion.new(s.swim, 1, 1); skin = {}; if one != null: one.queue_free()
		one = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = s.meshes[-1]; mm.instance_count = 1; one.multimesh = mm; one.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0); root.add_child(one)
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.RIGHT, 0.5 * PI), Vector3.ZERO))
	for k in one.multimesh.mesh.get_surface_count():
		var m: ShaderMaterial = one.multimesh.mesh.surface_get_material(k); var tex = m.get_shader_parameter("albedo_tex"); if j[1] == 0 and tex is Texture2D: var what := (String(tex.resource_path) + String(tex.resource_name)).get_file(); skin[k] = not ("fin" in what or "eye" in what or "cornea" in what or "interior" in what)
		if not skin.get(k, false): m.shader = _gone(); continue
		m.shader = shaders[j[2]]; m.set_shader_parameter("head_tex", hm.tex)
	one.multimesh.set_instance_custom_data(0, Color(0.0, 1.5, POSES[j[1]][0], 0.0)); hm.put_spine(0, 0, POSES[j[1]][1]); hm.flush(); cam.position = Vector3(0, 0, 5)

func _gone() -> Shader: var s := Shader.new(); s.code = "shader_type spatial; void vertex() { VERTEX = vec3(0.0); }"; return s

## the middle of each slice in the picture, in body lengths
func _line(im: Image) -> PackedVector2Array:
	im.convert(Image.FORMAT_RGB8); var w := im.get_width(); var h := im.get_height(); var d := im.get_data(); var n := PackedInt32Array(); var x := PackedFloat64Array(); var y := PackedFloat64Array(); n.resize(64); x.resize(64); y.resize(64)
	for i in w * h:
		if d[3 * i + 1] < 128: continue
		var r := d[3 * i] / 255.0; r = r / 12.92 if r <= 0.04045 else pow((r + 0.055) / 1.055, 2.4)
		var b := int(r * 64.0); n[b] += 1; x[b] += i % w; y[b] += i / w
	var o := PackedVector2Array(); for b in 46: if n[b] > 20: o.append(Vector2(x[b], y[b]) / n[b] * cam.size / h)
	return o

func _process(_d: float) -> bool:
	if at < 0 or at >= jobs.size(): return false
	wait += 1
	if wait < (12 if at == 0 else 5): return false
	var j: Array = jobs[at]; var p := _line(root.get_texture().get_image()); var l := 0.0
	if p.size() < 20: root.get_texture().get_image().save_png(out + ".png"); print("FAIL  fish spine: no fish in the picture (%s)" % [j]); quit(1); return true
	for i in range(5, p.size()): l += p[i].distance_to(p[i - 1])      # (from the eye back: the snout's few slices are points)
	var key: String = "%s%s" % [j[0], " planted" if j[2] == 1 else ""]; if j[1] == 0: straight[key] = l
	var e := 0.0; for i in range(5, 15): e = maxf(e, Geometry2D.get_closest_point_to_segment_uncapped(p[i], p[4], p[15]).distance_to(p[i]))
	res.get_or_add(key, []).append([snappedf(l / straight[key] - 1.0, 0.0001), snappedf(e, 0.0001)]); _next(); return false

func _done() -> void:
	var bad := []; for k in res: for r in res[k]: if not k.ends_with("planted") and (absf(r[0]) > LONGER or r[1] > SKULL): bad.append(k)
	var seen := false; for k in res: if k.ends_with("planted"): seen = res[k][1][0] > LONGER and res[k][1][1] > SKULL
	FileAccess.open(out, FileAccess.WRITE).store_string(JSON.stringify({"longer_by, skull_bent_by": res, "bad": bad, "planted_caught": seen}, " "))
	print("%s  fish spine: a fish bent as hard as the school bends one keeps its length within %d %% and its skull straight within %.1f %% of its length; planted: the sideways slide is caught  %s" % ["PASS" if bad.is_empty() and seen else "FAIL", int(100.0 * LONGER), 100.0 * SKULL, JSON.stringify(res)])
	quit(0 if bad.is_empty() and seen else 1)
