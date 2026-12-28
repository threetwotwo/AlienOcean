## Fish faces in motion 0.1.0 (faces thread, 23 Dec 2026): one fish at arm's length in the game's own water, breathing, biting, yawning, as the school draws it
## (creature_school_mesh.gd, head_motion.gd, suction.gd), filmed frame by frame.
## Run (GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=...): xvfb-run -a godot --path . --fixed-fps 48 --rendering-driver vulkan --script res://tools/fish_bite.gd -- ORDER.json [W H]
##   ORDER.json {"out", "id" (a folder of assets/creatures), "view" (a name of VIEWS), "s" (seconds), "acts": "bite=1.0,yawn=3" (bite = a morsel is there and it takes it; any clip of the export; feel.her=1, feel.rival, feel.fright ... = a reason of fish/acting.gd, toward the lens),
##   "speed" (body lengths a second, 0.25), "slow" (1; 0.5 = half speed), "from" (first second kept), "every" (keep each nth frame), "sand": true (it feeds off the floor), "set": {a shader value: number or list}, "follow": "head" (the lens stays on it as it turns; "eyes" = on the middle between its eyes), "course": it swims a set course of tools/fish_course.gd (turn, dart, hang, life) and the lens goes with it}
##   The world takes minutes to stand, so it stays open and takes the next ORDER.json when that file appears; "quit": true ends it. OUT/done is written when an order is finished.
## Out: OUT/f0000.jpg ...
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const Suction := preload("res://fish/suction.gd")
const Course := preload("res://tools/fish_course.gd")
const VIEWS := {        # direction from the fish to the eye (x = ahead of it), distance in body lengths, aim along the body (0 = snout)
	"side": [Vector3(0.12, 0.03, 1), 0.5, 0.09], "other": [Vector3(0.12, 0.03, -1), 0.5, 0.09], "q": [Vector3(0.8, 0.08, 0.75), 0.5, 0.07], "front": [Vector3(1, 0.04, 0.16), 0.5, 0.06], "low": [Vector3(0.6, -0.35, 0.8), 0.5, 0.1],
	"tail": [Vector3(-0.3, 0.1, 1), 1.0, 0.88], "wake": [Vector3(-1, 0.22, 0.3), 1.1, 0.86],      # (the tail from the side, and from behind)
	"back": [Vector3(-0.35, 0.1, 1), 0.5, 0.2], "over": [Vector3(0.25, 0.75, 0.8), 1.4, 0.45], "whole": [Vector3(0.2, 0.1, 1), 1.5, 0.5], "half": [Vector3(0.45, 0.12, 0.9), 1.3, 0.4]}

var file := ""; var o := {}; var g: GameRoot; var cam: Camera3D; var idle := true; var t := 0.0; var f := 0; var shown: MultiMeshInstance3D; var shade: MultiMeshInstance3D; var hm; var su; var bl := 1.0; var at := Vector3.ZERO
var course; var acts := []; var crumb: MeshInstance3D; var eaten := -1.0; var settle := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); file = a[0]
	root.size = Vector2i(int(a[1]) if a.size() > 1 else 960, int(a[2]) if a.size() > 2 else 540); root.use_taa = true
	g = GameRoot.new(); g.blockout = true; g.use_sea = true; g.blockout_station = "lagoon pool 2.4 m"; root.add_child.call_deferred(g)
	g.ready.connect(func(): g.girl.visible = false; cam = Camera3D.new(); cam.far = 400.0; cam.near = 0.02; g.add_child(cam); g.world_root.attach_camera(cam); cam.current = true; g.cam.current = false; g.mounts.set_mount("camera", false))      # (else her own camera rig sets its wide lens again every tick)

func _begin() -> void:
	DirAccess.make_dir_recursive_absolute(o.out); DirAccess.remove_absolute(String(o.out).path_join("done"))
	for p in ["res://fish/creature_school.gdshader", "res://fish/suction.gdshader"]:
		var sh: Shader = load(p); var inc := FileAccess.get_file_as_string(p); if sh.code != inc: sh.code = inc
	var s: Dictionary = CreatureMesh.load_species(o.id); bl = s.bl_m; hm = HeadMotion.new(s.swim, 1, int(o.get("seed", 1))); hm.hold_acts()
	for n in [shown, su, crumb]: if n != null: n.queue_free()
	var w: Vector3 = g.girl.body.global_position; at = Vector3(w.x + 3.0, g.world_root.water.level - 1.1, w.z + 3.0)
	shown = MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = s.meshes[s.meshes.size() - 1]; mm.instance_count = 1; shown.multimesh = mm
	shown.custom_aabb = AABB(at - Vector3.ONE * 5.0, Vector3.ONE * 10.0); g.add_child(shown)
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; shade = MultiMeshInstance3D.new(); var sm: MultiMesh = mm.duplicate(); sm.instance_count = 0; sm.mesh = s.meshes[mini(2, s.meshes.size() - 1)]; sm.instance_count = 1; shade.multimesh = sm      # (its shadow as the game throws it, by the school's light copy: tools/fish_close.gd)
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; shade.custom_aabb = shown.custom_aabb; shown.add_child(shade)
	var wt: ImageTexture = CreatureMesh.who_table(PackedInt64Array([0]), {}, 0.0)
	for k in mm.mesh.get_surface_count(): mm.mesh.surface_get_material(k).set_shader_parameter("head_tex", hm.tex); mm.mesh.surface_get_material(k).set_shader_parameter("who_tex", wt)
	for k in mm.mesh.get_surface_count(): for u in o.get("set", {}):      # (a look tried without a new shader)
		var v = o.set[u]; mm.mesh.surface_get_material(k).set_shader_parameter(u, Vector2(v[0], v[1]) if v is Array and v.size() == 2 else (Vector4(v[0], v[1], v[2], v[3]) if v is Array else v))
	for k in mm.mesh.get_surface_count(): var q = mm.mesh.surface_get_material(k).get_shader_parameter("seat_eye"); if q != null: between = Vector3(q.x, q.y, 0.0)
	su = Suction.new(); g.add_child(su); su.swallowed.connect(func(_i, _id, when): eaten = when; print("SWALLOWED ", when))
	crumb = MeshInstance3D.new(); var c := SphereMesh.new(); c.radius = 0.5; c.height = 1.0; c.radial_segments = 16; c.rings = 8; crumb.mesh = c; var cm := StandardMaterial3D.new(); cm.albedo_color = Color(0.86, 0.42, 0.25); cm.roughness = 0.6; crumb.material_override = cm; g.add_child(crumb); crumb.visible = false
	acts = []
	for a in String(o.get("acts", "")).split(",", false): acts.append([float(a.get_slice("=", 1)), a.get_slice("=", 0), a.get_slice("=", 2)])
	course = Course.new(o.course, s.swim) if o.has("course") else null
	t = 0.0; f = 0; eaten = -1.0; settle = 30; went = 0.0; ph = 0.0; dash = 0.0; lag = 0.0; stroke = 1.0; fast = float(o.get("speed", 0.25)); idle = false; print("BITE ORDER ", o)

var went := 0.0; var ph := 0.0; var fast := 0.0; var dash := 0.0; var lag := 0.0; var eyed := Vector3.INF; var between := Vector3.ZERO; var coil := 0.0; var stroke := 1.0      # how far it swam (lengths), its tail's phase, its speed, what a fright adds, how far the lens trails behind

func _swim(dt: float) -> void:      # (as the school does it: a mood slows or drives it, a fright bolts)
	var sw: Vector3 = hm.mood.swims(0) if hm.mood.feels(0) != "" else Vector3.ONE; dash *= exp(-2.2 * dt)
	if coil > 0.0: coil -= dt; dash = 3.0 if coil <= 0.0 else dash
	stroke += (sw.z + 0.5 * dash - stroke) * (1.0 - exp(-9.0 * dt))
	fast += (float(o.get("speed", 0.25)) * sw.x - fast) * (1.0 - exp(-3.0 * dt)); went += (fast + dash) * dt; ph += TAU * 1.3 * (sw.y + 1.4 * dash) * dt; lag = (lag + dash * dt) * exp(-1.8 * dt)

func _place() -> Transform3D:
	var p := at + Vector3.RIGHT * went * bl + Vector3.UP * 0.006 * bl * sin(1.7 * t); return Transform3D(Basis(Vector3.BACK, 0.02 * sin(1.1 * t)).scaled(Vector3.ONE * bl), p)

func _process(_d: float) -> bool:
	if g == null or not g.ready_done or cam == null: return false
	if idle:
		if FileAccess.file_exists(file):
			var q = JSON.parse_string(FileAccess.get_file_as_string(file)); DirAccess.remove_absolute(file)
			if q is Dictionary:
				if q.get("quit", false): quit(0); return true
				o = q; _begin()
		return false
	if settle > 0: settle -= 1
	elif f >= 0:
		if f > 0 and t >= float(o.get("from", 0.0)) and f % int(o.get("every", 1)) == 0: root.get_texture().get_image().save_jpg(String(o.out).path_join("f%04d.jpg" % f), 0.93)
		f += 1
		if t >= float(o.s): idle = true; FileAccess.open(String(o.out).path_join("done"), FileAccess.WRITE).store_string("ok"); print("BITE DONE"); return false
	var dt := float(o.get("slow", 1.0)) / float(o.get("fps", 24.0)) if settle == 0 else 0.0
	t += dt
	for a in acts:
		if a[0] >= 0.0 and t >= a[0]:
			a[0] = -1.0
			if a[1] == "bite":
				var x := _place(); var r := Suction.new(); var m: Array = r._mouth(hm, 0, x); var aimed: Vector3 = r.aim(hm, x); r.free(); var v: float = float(o.get("speed", 0.25)) * bl
				var where := aimed + Vector3(v * (HeadMotion.SEE_IT + 0.11), 0, 0) + Vector3(0.75, float(o.get("food_y", -0.15)), 0.1) * float(m[1])
				crumb.scale = Vector3(1.5, 0.8, 0.8) * bl * 0.012; crumb.visible = true; eaten = -1.0; crumb.set_meta("at", where)
				su.offer(1, func(): return where, bl * 0.012); su.take(hm, 0, 1, float(a[2]) if a[2] != "" else 1.0)
			elif String(a[1]).begins_with("feel."):
				if a[1] == "feel.fright": coil = 0.14      # (the dash comes with the kick, not with the coil)
				hm.show(0, String(a[1]).substr(5), float(a[2]) if a[2] != "" else 1.0, (VIEWS[o.get("view", "side")][0] as Vector3).normalized())      # (toward the lens)
			else: hm.play(0, a[1], float(a[2]) if a[2] != "" else 1.0)
	if course != null: hm.turned(0, -course.turn, -course.bank)
	hm.advance(dt, PackedFloat64Array([1.0 if dash > 1.2 else 0.0])); _swim(dt); var xf := _place(); var mm := shown.multimesh; mm.set_instance_transform(0, xf); mm.set_instance_custom_data(0, Color(ph, 0.6 * stroke * hm.wave_left(fast + dash), hm.mood.bend(0), 0.35))
	if course != null: course.step(dt); xf = Transform3D(course.basis().scaled(Vector3.ONE * bl), at + Vector3(course.pos.x, 0.006 * sin(1.7 * t), course.pos.y) * bl); mm.set_instance_transform(0, xf); mm.set_instance_custom_data(0, course.custom()); fast = course.v; dash = 0.0; ph = course.ph; hm.put_spine(0, 0, course.rear - course.bend, hm.fan_lean(0))
	var v := Vector3.RIGHT * float(o.get("speed", 0.25)) * bl
	if hm.mood.feels(0) != "":
		var tn: Vector3 = hm.mood.body(0) * (PI / 180.0); xf.basis = xf.basis * Basis(Vector3.UP, -tn.x) * Basis(Vector3.BACK, tn.y) * Basis(Vector3.RIGHT, tn.z); mm.set_instance_transform(0, xf)
	shade.multimesh.set_instance_transform(0, mm.get_instance_transform(0)); shade.multimesh.set_instance_custom_data(0, mm.get_instance_custom_data(0))
	su.follow(hm, 0, xf, v); su.step(hm, dt); hm.put(0, 0, hm.now(0)); hm.put_gaze(0, 0, hm.gaze(0), hm.skin(0)); hm.put_light(0, 0, 1.0, 0, hm.pull(0), HeadMotion.seat(hm.stand(0)), hm.corner(0)); hm.put_fins(0, 0, hm.fins(0, fast + dash, ph, course.bend if course != null else 0.0), hm.curl(0)); hm.put_unpaired(0, 0, hm.unpaired_now(0, fast, course.bend if course != null else 0.0)); hm.flush()
	if crumb.visible: var p: Vector3 = su.drawn(1); crumb.global_position = p if p != Vector3.INF else crumb.get_meta("at"); crumb.visible = eaten < 0.0
	var e: Array = VIEWS[o.get("view", "side")]; var aim := xf.origin + Vector3((0.5 - e[2] - minf(lag, 0.45)) * bl * (0.0 if course != null else 1.0), (float(o.get("high", 0.0)) - 0.02) * bl, 0)
	if o.has("follow"): var to := xf * (Vector3(0.5 - e[2], 0.0, 0.0) if str(o.follow) != "eyes" else between); eyed = to if settle > 0 or eyed == Vector3.INF else eyed.lerp(to, 1.0 - exp(-5.0 * dt)); aim = eyed
	g.world_root.cam_attr.frustum_near = minf(0.02, 0.1 * float(e[1]) * bl); g.world_root.set_fov(50.0); cam.look_at_from_position(aim + (e[0] as Vector3).normalized() * float(e[1]) * float(o.get("wide", 1.0)) * bl, aim, Vector3.UP); g.world_root.apply(cam.global_position.y)
	return false
