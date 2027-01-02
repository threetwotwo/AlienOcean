## Far fish lab 0.1.0 (small fish thread, 30 Dec 2026): the far groups of a place (adapters/godot/far_life.gd) from where she comes in, one moment held still, drawn as often as asked: as they are,
## left out, in one flat colour (tools/far_fish_measure.py finds the fish by those two), another species in their place, or by an older far_life.gd, so that nothing but the fish changes between two pictures.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/far_fish_lab.gd -- --record <profile.json> --looks looks.json --out DIR [--size W H]
##        --record studio = no place at all but sunny sand 9 m down, ready in seconds: one group ("rec" of the list or of a look), seen from "eye" m off; "slab": true puts it in a stone's shade
## looks.json: {"settle": frames before the first look (24), "at": [x, y, z], "yaw": deg (left out = the place's own start), "t": s of the groups' clock (12), "live": s to wait for DIR/next.json, another list,
##   "looks": [{"name": "new", "script": "res://adapters/godot/far_life.gd", "set": {"OWN": true}, "species": "id" (in every group), "only": 3 (that group alone), "paint": "ff00ff" (all one colour), "mat": {"cl_small_thing": 1.0} (numbers of their skins; they stay for the next look: say them in each), "none": true, "fresh": true (scripts and shaders read from disk again)}]}
## Writes DIR/<name>.png and DIR/<name>.json: the camera, and each fish's place, nose, size and level.
extends SceneTree

var a := {"--record": "", "--looks": "", "--out": "/tmp/far_fish"}; var size_ := Vector2i(1920, 1080)
var g: GameRoot; var m: KitPlay; var S: Dictionary; var n := 0; var j := 0; var far: Node3D; var held := false; var _was_mat := false; var _was_skins := false; var recs: Array = []

func _initialize() -> void:
	var u := OS.get_cmdline_user_args()
	for k in u.size():
		if a.has(u[k]): a[u[k]] = u[k + 1]
		if u[k] == "--size": size_ = Vector2i(int(u[k + 1]), int(u[k + 2]))
	DisplayServer.window_set_size(size_); root.content_scale_size = size_; root.size = size_; DirAccess.make_dir_recursive_absolute(a["--out"])
	S = JSON.parse_string(FileAccess.get_file_as_string(a["--looks"]))
	if a["--record"] == "studio": _studio(); return
	m = KitPlay.new(); m.g = KitPlay.make_game(a["--record"]); g = m.g; root.add_child.call_deferred(m)

var wr: WorldRoot; var cam: Camera3D; var slab: MeshInstance3D
func _studio() -> void:
	if S.has("like"):      # a place's own light and water, without the place
		var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(S.like)); var sun: Dictionary = p.get("sun", {}).duplicate(); for k in ["places", "cloud_at", "cloud_t"]: sun.erase(k)
		sun.merge(S.get("sun", {}), true)
		WorldRoot.set_light({"light": S.get("light", p.get("light", "")), "sun": sun, "water": S.get("water", p.get("water", {}))}, Transform3D(Basis.IDENTITY, Vector3(0.0, LagoonWaterField.SURFACE_Y, 0.0)), root); S["hour"] = p.get("hour", 12.0); S["turn"] = float(sun.get("turn", 0.0))
	wr = WorldRoot.new(); wr.floor_y = -float(S.get("floor", 9.0)); root.add_child(wr); wr.hours = float(S.get("hour", 12.0)); wr.tide_on = false
	if S.get("fault_beyond", false):      # (tests/run_fish_in_water.sh: in a place with its own grid a fish fades again into what its spot gets from that side, opened for a wall's dark, as until 2 Jan 2027)
		var t: ShaderInclude = load("res://look/creature_light.gdshaderinc"); var was := t.code; t.code = was.replace("vec3(cl_wpos_own.ww, blue)", "creature_place(d) / creature_fill_open(max(water_y - cl_wpos.y, 0.0), 0.5 + 0.5 * max(d.y, 0.0), 1.0)"); print("LAB fault beyond ", t.code != was)
	if S.get("grid", false):      # the place's own light too (its "light_grid"), which holds the shade of rock and trees that are not drawn here; "x" and "eye" say where in the place she looks from
		var p: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(S.like)); wr.place_light = PlaceLight.from(p.light_grid); wr.place_light.deep = float(p.get("deep", 0.0))
	if S.has("mood"): wr.set_sky_mood(S.mood)      # a mood of the sky by name (world_dress/sky/moods.json), with its hour
	if S.get("fault_lagoon", false):      # (tests/run_fish_in_water.sh: every creature's water is the lagoon's again, without the level's haze)
		var t: Shader = WaterLightTable._keep[0]; t.code = t.code.replace("float sea = block > 4.5 ? 1.0 : L < 0.0 ? none : w_sea_depth(r, z, L, none);", "float sea = 0.0;").replace("wd_floor_dist(r, z, 0.0)", "w_floor_dist(r, z)").replace("c /= lost;", "if (block != 1.0) c -= wd_haze(z, r.y, L < 0.0 ? 1e4 : L); c /= lost;")
	cam = Camera3D.new(); root.add_child(cam); cam.fov = float(S.get("fov", 60.0)); cam.position = Vector3(float(S.get("x", 0.0)), wr.water.level - float(S.get("down", 5.3)), 0); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var stone := ShaderMaterial.new(); stone.shader = load("res://look/body_surface.gdshader"); stone.set_shader_parameter("masks_in_color", false); stone.set_shader_parameter("tint", Vector3(0.5, 0.44, 0.33))
	var sand := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(120, 120); sand.mesh = pm; sand.position.y = wr.floor_y; sand.material_override = stone; root.add_child(sand)
	slab = MeshInstance3D.new(); var b := BoxMesh.new(); b.size = Vector3(16.0, 0.3, 12.0); slab.mesh = b; slab.material_override = stone; slab.position = Vector3(0, -60.0, 0); root.add_child(slab); wr.apply(cam.position.y)
	recs = [{"species": "lutjanus_kasmira", "n": 24, "body_m": 0.4, "long": 3.4, "wide": 0.9, "speed": 0.1, "seed": 31, "start": 0.12, "way": [[-1.9, 0, -4.8], [1.9, 0, -4.8], [5, 5, -4.8], [0, 9, -4.8], [-5, 5, -4.8]]}]

func _studio_step() -> bool:
	wr.apply(cam.position.y)
	if j >= S.looks.size():
		if not _more(): return true
	var L: Dictionary = S.looks[j]
	if n == 0: cam.position.z = float(L.get("eye", S.get("eye", 7.0))); _schools(L.get("schools", S.get("schools", []))); _lay(L); slab.position.y = wr.water.level - 3.0 if L.get("slab", false) else -60.0
	Engine.time_scale = 1.0 if n < int(L.get("wait", 6)) - 3 else 1e-6
	if far != null: far._process(0.0)
	for s in schools: s.draw_now(0.0, 1e-6)
	n += 1
	if n == int(L.get("wait", 6)): RenderingServer.frame_post_draw.connect(_save.bind(String(L.name)), CONNECT_ONE_SHOT)
	if n > int(L.get("wait", 6)): n = 0; j += 1
	return false

## Real schools before the eye (FishSchool): [{"species": "trevally", "n": 160, "secs": 30 (swum before the picture), "path": [[x, y, z], ...] and "at": [x, y, z] from the eye (x right, y up, z back),
## "set": {"body_m": 0.5} (the node's own settings), "over": {"d0": 1.2} (its record's)}]. She stands at the eye ("her": false = nobody does). The same list = the same schools, not swum anew.
var schools: Array = []; var _schools_are := ""
func _schools(list: Array) -> void:
	if JSON.stringify(list) != _schools_are:
		_schools_are = JSON.stringify(list); for s in schools: s.free()
		schools = []; var here := cam.global_position
		for q in list:
			var s := FishSchool.new(); s.species_id = q.species; s.count = int(q.n); s.seed_ = int(q.get("seed", 1)); s.threaded = false; s.overrides = q.get("over", {}); var v: Array = q.get("at", [0, 0, -4]); s.home = here + Vector3(v[0], v[1], v[2])
			if q.has("path"): var way := PackedVector3Array(); for w in q.path: way.append(here + Vector3(w[0], w[1], w[2])); s.path = way
			for k in q.get("set", {}): s.set(k, q.set[k])
			s.set_process(false); root.add_child(s); schools.append(s); if q.get("her", true): s.actors = [{"pos": here, "vel": Vector3.ZERO, "radius": 0.3, "kind": "player"}]
			var t0 := Time.get_ticks_msec(); for k in int(30.0 * float(q.get("secs", 30.0))): s.advance(1.0 / 30.0, false)
			print("LAB school ", q.species, " ", s.sim.N, "  %.1f ms a step" % (float(Time.get_ticks_msec() - t0) / maxf(30.0 * float(q.get("secs", 30.0)), 1.0)), "  ", s.metrics())
	for s in schools: s.paused = false; s.advance(1.0 / 30.0, true); s.paused = true

static func _vec(v: Variant) -> Variant: return v if not v is Array else Vector2(v[0], v[1]) if v.size() == 2 else Vector3(v[0], v[1], v[2]) if v.size() == 3 else Vector4(v[0], v[1], v[2], v[3])
func _skins(L: Dictionary) -> void:
	for q in root.find_children("*", "MultiMeshInstance3D", true, false) if L.has("skins") or _was_skins else []:      # {"skins": {"cl_small_thing": 0.0}}: numbers of every fish's skin that has them, the schools' too; null puts them back
		if q.multimesh == null or q.multimesh.mesh == null or (q.get_parent() == far and not L.get("far_skins", false)): continue
		for i in q.multimesh.mesh.get_surface_count():
			var sm = q.multimesh.mesh.surface_get_material(i); if sm is ShaderMaterial and sm.shader.code.contains("creature_light"): for k in L.get("skins", {"cl_small_thing": 1.0}): if sm.get_shader_parameter("cl_own_fill") == 1.0: sm.set_shader_parameter(k, _vec(L.get("skins", {"cl_small_thing": 1.0})[k]))
	_was_skins = L.has("skins")

func _more() -> bool:
	var f: String = a["--out"] + "/next.json"; var t0 := Time.get_ticks_msec()
	while not FileAccess.file_exists(f):
		if Time.get_ticks_msec() - t0 >= 1000 * int(S.get("live", 0)): return false
		OS.delay_msec(300)
	OS.delay_msec(200); var got = JSON.parse_string(FileAccess.get_file_as_string(f)); DirAccess.remove_absolute(f)
	if not got is Dictionary: print("LAB: not a list"); return true
	if not got.has("live"): got["live"] = S.get("live", 0)
	S = got; j = 0; n = 0; held = not (S.has("at") or S.has("yaw") or S.has("settle")); return true

func _process(_d: float) -> bool:
	if wr != null: return _studio_step()
	if g == null or not g.ready_done or m.kit == null: return false
	if j >= S.looks.size(): return not _more()
	var b = g.girl.body
	if not held:
		Engine.time_scale = 1.0
		if n == 0:
			var old = root.find_child("FarLife", true, false)
			if old != null and old != far: recs = old.groups.map(func(q): return q.rec); old.process_mode = Node.PROCESS_MODE_DISABLED; for c in old.get_children(): c.visible = false
			var at: Array = S.get("at", g.kit_level.spawn.at); var yaw := deg_to_rad(float(S.get("yaw", g.kit_level.spawn.yaw)))
			b.global_position = Vector3(at[0], at[2] + LagoonWaterField.SURFACE_Y, -at[1]); b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM
			if S.has("yaw"): b.motor.swimmer.yaw = -yaw; b.motor.swimmer.target_yaw = -yaw; g.cam.yaw = -yaw; g.cam.pitch = deg_to_rad(float(S.get("pitch", -4.6)))
		n += 1
		if n < int(S.get("settle", 24)): return false
		held = true; n = 0; Engine.time_scale = 1e-6
	var L: Dictionary = S.looks[j]
	if n == 0: _lay(L)
	if far != null: far._process(0.0)
	n += 1
	if n == int(L.get("wait", 3)): RenderingServer.frame_post_draw.connect(_save.bind(String(L.name)), CONNECT_ONE_SHOT)
	if n > int(L.get("wait", 3)): n = 0; j += 1
	return false

func _lay(L: Dictionary) -> void:
	if far != null: far.free(); far = null
	if L.get("none", false): _skins(L); return
	var path := String(L.get("script", "res://adapters/godot/far_life.gd"))
	if L.get("fresh", false):
		for p in ["res://look/creature_light.gdshaderinc", "res://fish/far_fish.gdshader", "res://fish/creature_school.gdshader"]: var r = load(p); r.code = FileAccess.get_file_as_string(p)
	var sc: GDScript = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE if L.get("fresh", false) else ResourceLoader.CACHE_MODE_REUSE)
	for k in L.get("set", {}): sc.set(k, L.set[k])
	for k in L.get("ladder", {}): (sc if k == "FINE" else load("res://adapters/godot/school_node.gd")).set(k, Vector2(L.ladder[k][0], L.ladder[k][1]))      # {"FINE": [120, 70], "FAR_PX": [45, 24]}: which level for which length
	var mine := recs.duplicate(true)
	if L.has("only"): mine = [mine[int(L.only)]]
	if L.has("species"): for r in mine: r.species = L.species
	for r in mine: for k in L.get("rec", {}): r[k] = L.rec[k]
	far = sc.new(); far.setup(mine, LagoonWaterField.SURFACE_Y if wr == null else wr.water.level, func(_x, _z): return NAN); root.add_child(far); far.set_process(false)
	for k in far.groups.size() + 1: far.plug_tick(0.0, null)
	far._t = float(S.get("t", 12.0)); for q in far.groups: q.since = 9.0
	for q in far.find_children("*", "MultiMeshInstance3D", true, false) if L.has("mat") or _was_mat else []:      # numbers of their skins, for this look alone
		for i in q.multimesh.mesh.get_surface_count(): for k in L.get("mat", {}): q.multimesh.mesh.surface_get_material(i).set_shader_parameter(k, L.mat[k])
	_was_mat = L.has("mat")
	_skins(L)
	if L.has("paint"):
		var c := Color(String(L.paint)); var put := "void fragment() { ALBEDO = vec3(%f, %f, %f); }" % [c.r * 3.0, c.g * 3.0, c.b * 3.0]
		for q in far.find_children("*", "MultiMeshInstance3D", true, false):
			if q.multimesh == null: continue
			var s := Shader.new(); var flat := ShaderMaterial.new(); var own: ShaderMaterial = q.multimesh.mesh.surface_get_material(0); var code: String = own.shader.code
			if code.contains("uniform sampler2D rounds"):      # (its shader puts each fish in its place: that part stays)
				code = code.substr(0, code.find("void fragment()")) + put
				if not code.contains(", unshaded;"): code = code.replace("skip_vertex_transform;", "skip_vertex_transform, unshaded;")
			else: code = "shader_type spatial;\nrender_mode unshaded, cull_disabled;\n" + put
			s.code = code; flat.shader = s; flat.set_shader_parameter("rounds", own.get_shader_parameter("rounds")); q.material_override = flat

func _save(name_: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [a["--out"], name_]); var c := root.get_camera_3d(); var t := c.global_transform; var fish := []; var tris := 0
	if far != null:
		for q in far.groups:
			if not (q.node.visible or ("is_own" in q and q.is_own)): continue
			for i in q.n:
				var w: Array = far.place(q, i); var size: float = q.size[i] if "size" in q else q.node.multimesh.get_instance_transform(i).basis.x.length()
				fish.append([w[0].x, w[0].y, w[0].z, w[1].x, w[1].y, w[1].z, size, q.shown[i] if "shown" in q else -1, q.row])
		tris = far.drawn_tris
	var o := t.origin; FileAccess.open("%s/%s.json" % [a["--out"], name_], FileAccess.WRITE).store_string(JSON.stringify({"eye": [o.x, o.y, o.z], "x": [t.basis.x.x, t.basis.x.y, t.basis.x.z], "y": [t.basis.y.x, t.basis.y.y, t.basis.y.z], "z": [t.basis.z.x, t.basis.z.y, t.basis.z.z],
		"fov": c.fov, "size": [size_.x, size_.y], "fish": fish, "tris": tris, "ms": far.ms if far != null else 0.0}))
	var w: WorldRoot = wr if wr != null else g.world_root; var op: Dictionary = w._water_optics()
	if name_ == "none": print("LAB water: hour %.1f, floor %.1f m, lagoon %.2f, red %.2f, glow %.2f, exposure %.6f, a %s, b %s" % [fposmod(w.hours, 24.0), w._eye_floor_d, w.lagoon_share(w.water.level), w.view_red(w.water.level), w.live_glow, w.exposure, op.a, op.b])
	print("LAB ", name_, "  fish ", fish.size(), "  triangles ", tris, "  script %.2f ms" % (far.ms if far != null else 0.0))
