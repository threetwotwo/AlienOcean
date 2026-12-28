## Small stage 1.0.0 (water and light thread, 22 Dec 2026; trial rule T7): real pieces in the game's own water, light, sand and shaders, drawn in
## minutes, for daily work. The full lagoon stays the place to judge (tools/coherence_shots.gd): fish and the girl come only when asked for.
## Built from the game's own parts: WorldRoot, DressCell (materials, bakes, style pieces, shadow copies), the built floor, GrassField, ReefCell.
##   What stands on it, one of
##     STAGE=key            everything within R (8) m of what a layout camera looks at: key, gate, wide (or STAGE=24.5,17 = a place in the world)
##     STAGE=pieces         PIECES="kf_table_5+kf_cup_2;kf_table_5_new" pieces of the store side by side on bare sand; ";" parts the versions to compare
##     STAGE=glb            GLB="/tmp/new.glb;/tmp/old.glb" any GLB files, KIND=coral|rock|body: vertex paint in that shader, no bake
##   CAMS="1m,4m,15m,key"   how it reads from 1, 4 and 15 m (T3), 8 round views with CAMS=turn, any camera of the layout, or a place: name/x/y/z/to x/to y/to z/angle
##   BOX="new;before:BEFORE;clear:scat=1"   levers of the water and light (tools/water_levers.gd): each is drawn from every camera
##   HOURS=12  W=960 HH=540  OUT=dir  REEF=1 the grown reef too (STAGE=key...)  GRASS=1 the meadow too  FISH=1 its schools too  GIRL=x,y,z,yaw her too, at that place of the layout   CLIP=3 also this many seconds of film (frames; 15 a second)
##   SCHOOLS="wrasse:1@0.4,1.6,0.95~0.6;snapper:5@1.4,3.6,1.1"   your own fish instead of FISH=1's (28 Dec, the lagoon as test level): species:how many@place in the layout (x, y, height)~how far they
##                        roam (m, 1.2). FRAMES=/tmp/x (with CLIP) puts each film's frames there; FPS=15 (give Godot the same --fixed-fps)
##   LIVE=/tmp/order      stays up after the pictures and waits for orders written to that file: "key,gate|warm:warm=2;pale:sat=1" (cameras|levers), or quit.
##                        The scene and its shaders are built once (5 min), a picture more is about a minute
## Run: GALLIVM_PERF=no_aos_sampling OUT=/tmp/stage STAGE=key xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/stage.gd
extends SceneTree

const LAYOUT := "res://world_dress/lagoon_v8.json"
const PIECES := "res://assets/world/lagoon_keyframe"
const LEVEL := "res://assets/world/lagoon_base"
const REEF_DIR := "res://assets/world/reef/cells_lagoon_v8"
static var REEF_LIB: String = load("res://adapters/godot/test_level/test_level.gd").DEFAULT_REEF_LIB + "/reef.tres"   # the kit those cells were grown from, as the game names it

var wr: WorldRoot
var cam := Camera3D.new()
var levers := WaterLevers.new()
var ground: ShaderMaterial
var focus := Vector3.ZERO      # what the 1, 4, 15 m cameras look at
var size := 1.0                # m: how tall it is
var sets: Array[Node3D] = []   # the versions to compare: one is shown at a time
var names: Array[String] = []
var moment := -1.0             # s of the sea's clock at which every picture is taken (a key frame's own; the lever clock wins), -1 = as it comes
var dress: DressCell
var shots := []                # [file name, set, lever variant, from, to, field of view]
var variants: Array
var schools: Array[FishSchool] = []

static func _env(k: String, d := "") -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.use_taa = true
	variants = WaterLevers.parse(_env("BOX", "new"))
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = float(_env("HOURS", "12")); wr.tide_on = false
	root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); levers.wr = wr
	ground = WorldTextures.make_material(_env("AO_WORLDTEX", "res://assets/world/worldtex"))
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540")))   # here, not in _initialize: the window takes the project's own size after that
	var what := _env("STAGE", "key"); var t0 := Time.get_ticks_msec()
	match what:
		"pieces": await _pieces()
		"glb": await _glbs()
		_: await _place(what)
	print("STAGE built in %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	if not schools.is_empty() and float(_env("CLIP", "0")) == 0.0:   # the schools form for 2 s, then hold still: every version shows the same moment
		RenderingServer.render_loop_enabled = false
		for k in 30: await process_frame
		RenderingServer.render_loop_enabled = true
		for sc in schools: sc.paused = true
	_plan()
	if DisplayServer.get_name() == "headless": print("STAGE dry run, %d pictures: %s" % [shots.size(), ", ".join(shots.map(func(s): return s[0]))]); quit(); return
	for s in shots: await _shoot(s)
	while _env("LIVE") != "":     # more orders, each drawn at once in the scene that is already up
		await create_timer(0.5).timeout
		if not FileAccess.file_exists(_env("LIVE")): continue
		var o := FileAccess.get_file_as_string(_env("LIVE")).strip_edges(); DirAccess.remove_absolute(_env("LIVE"))
		if o == "quit": break
		if not "|" in o: continue
		OS.set_environment("CAMS", o.get_slice("|", 0)); variants = WaterLevers.parse(o.get_slice("|", 1)); shots = []; _plan()
		for s in shots: await _shoot(s)
		print("STAGE order done")
	quit()

## a round piece of the lagoon, as the game builds it
func _place(what: String) -> void:
	dress = DressCell.new(); dress.setup(_env("AO_DRESS", LAYOUT), _env("AO_DRESS_PIECES", PIECES)); dress.ground_material = ground
	var c := Vector3.ZERO; var r := float(_env("R", "8"))
	if dress.manifest.cams.has(what):
		var cm: Dictionary = dress.manifest.cams[what]; var a := dress.to_world(cm.at); var b := dress.to_world(cm.look); c = a + (b - a).normalized() * minf(a.distance_to(b), 4.0)
	else: var f := what.split_floats(","); c = Vector3(f[0], 0, f[1])
	var near := func(p: Vector3) -> bool: return Vector2(p.x - c.x, p.z - c.z).length() < r
	dress.manifest.items = dress.manifest.items.filter(func(it): return near.call(dress.to_world(it.at)) and (_env("GRASS") == "1" or not "seagrass" in String(it.p)))
	_tick("%d things within %.0f m" % [dress.manifest.items.size(), r])
	# the floor: the level's tiles carry the rocks while they are seated, the built floor is what is drawn (world_dress/layered_floor.gd)
	var lagoon := Node3D.new(); root.add_child(lagoon)
	for f in DirAccess.get_files_at(LEVEL):
		if f.ends_with(".glb") and "floor" in f.to_lower(): _solid(GlbLoader.load_scene(LEVEL.path_join(f)), lagoon, ground)
	var fl: LayeredFloor = LayeredFloor.lay(LayeredFloor.wanted(), lagoon, dress, ground) if LayeredFloor.wanted() != "" else null
	_tick("floor"); lagoon.add_child(dress); dress.build(); _tick("pieces")
	await physics_frame; await physics_frame
	dress.seat(root.world_3d.direct_space_state); _tick("seated")
	if fl: fl.release()
	_sand(-0.6)   # past the level's tiles: sand to the horizon (the game has its reef terrain there)
	if _env("REEF") == "1":
		ReefCell.MATS = [REEF_LIB]
		for f in DirAccess.get_files_at(REEF_DIR): if f.ends_with(".scn"): root.add_child((load(REEF_DIR.path_join(f)) as PackedScene).instantiate())
	if _env("GRASS") == "1": var g := GrassField.new(); root.add_child(g); g.adopt(lagoon)
	if _env("FISH") == "1":   # the layout's own schools, swimming (they are what a true mirror shows and a floor map can't)
		for cf in dress.school_configs():
			var s := FishSchool.new(); s.species_id = cf.species; s.count = int(cf.get("count", 0)); s.seed_ = cf.seed; s.home = cf.home
			s.path = PackedVector3Array(cf.get("path", [])); s.path_phase_m = float(cf.get("path_phase", 0.0)); s.lead_frac = float(cf.get("lead_frac", 0.1))
			s.home_radius_m = float(cf.get("home_r", -1.0)); s.curious = float(cf.get("curious", -1.0)); s.spawn_len_m = float(cf.get("spawn_len", -1.0))
			s.body_m = float(cf.get("body_m", -1.0)); s.overrides = cf.get("params", {}); s.water_y = wr.water.water_y; s.current = wr.water.current
			root.add_child(s); schools.append(s)
		_tick("fish")
	for q in _env("SCHOOLS").split(";", false):
		var at := q.get_slice("@", 1).get_slice("~", 0).split_floats(","); var s := FishSchool.new(); s.species_id = q.get_slice(":", 0); s.count = int(q.get_slice(":", 1).get_slice("@", 0)); s.seed_ = 11 + 7 * schools.size()
		s.home = dress.to_world([at[0], at[1], at[2]]); s.home_radius_m = float(q.get_slice("~", 1)) if "~" in q else 1.2; s.curious = 0.0; s.water_y = wr.water.water_y; s.current = wr.water.current
		root.add_child(s); schools.append(s)
	if not schools.is_empty(): _tick("%d schools" % schools.size())
	if _env("GIRL") != "":    # she swims 1.5 s on the spot's heading, then holds that pose so every version shows the same moment
		var v := _env("GIRL").split_floats(","); var girl := ActorRig.new(); root.add_child(girl); await physics_frame
		girl.spawn(dress.to_world([v[0], v[1], v[2]]), true)
		var inp = preload("res://core/m01_input/input_packet.gd").new(); inp.move = Vector2(0, 1); inp.cam_yaw = deg_to_rad(v[3])
		RenderingServer.render_loop_enabled = false      # nothing drawn while she swims there
		for k in 45: await physics_frame; girl.tick(1.0 / 30.0, inp, wr.water, k / 30.0); girl.draw(1.0)
		RenderingServer.render_loop_enabled = true; _tick("girl at %s" % girl.centre())
	focus = c; size = 1.4; sets = [lagoon]; names = [what]

func _tick(s: String) -> void: print("STAGE %5.0f s  %s" % [Time.get_ticks_msec() / 1000.0, s])

func _solid(sc: Node3D, under: Node3D, m: Material) -> void:
	under.add_child(sc)
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, m)
		mi.create_trimesh_collision()

## store pieces on bare sand; the versions stand on the same spot and take turns
func _pieces() -> void:
	_sand(); await physics_frame; await physics_frame
	for v in _env("PIECES").split(";", false):
		var d := DressCell.new(); d.setup(_env("AO_DRESS", LAYOUT), _env("AO_DRESS_PIECES", PIECES)); d.ground_material = ground
		d.anchor_xform = Transform3D.IDENTITY; d.manifest.cams = {}
		var row := v.split("+", false); d.manifest.items = []
		for p in row: d.manifest.items.append({"p": p, "at": [0, 0, 0]})
		root.add_child(d); d.build(); _row(d.items.map(func(e): return e.node)); await physics_frame; await physics_frame
		d.seat(root.world_3d.direct_space_state); _own(d, v)

func _glbs() -> void:
	_sand()
	for path in _env("GLB").split(";", false):
		var h := Node3D.new(); root.add_child(h); var sc := GlbLoader.load_scene(path)
		if sc == null: push_error("STAGE: no GLB " + path); continue
		var m := ShaderMaterial.new(); var kind := _env("KIND", "coral")
		m.shader = load({"rock": "res://look/rock_surface.gdshader", "body": "res://look/body_style_nemo.gdshader"}.get(kind, "res://look/seabed_surface.gdshader"))
		h.add_child(sc)
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			if "_COL_" in String(mi.name) or String(mi.name).ends_with("_TRI"): mi.visible = false; continue
			for s in mi.mesh.get_surface_count(): mi.set_surface_override_material(s, m)
		_own(h, path.get_file().get_basename())

func _own(n: Node3D, nm: String) -> void:   # one version: measured, then hidden until its turn
	var b := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.mesh == null: continue
		var q: AABB = mi.global_transform * mi.get_aabb(); b = q if first else b.merge(q); first = false
	if sets.is_empty(): focus = Vector3(b.get_center().x, b.position.y + 0.45 * b.size.y, b.get_center().z); size = maxf(b.size.y, 0.6 * maxf(b.size.x, b.size.z))
	print("STAGE %s: %.2f x %.2f x %.2f m" % [nm, b.size.x, b.size.y, b.size.z]); sets.append(n); names.append(nm.replace("+", "_")); n.visible = false

func _row(nodes: Array) -> void:   # side by side, a hand's breadth apart
	var x := 0.0
	for n: Node3D in nodes:
		var b := AABB(); var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false): var q: AABB = mi.transform * mi.get_aabb(); b = q if first else b.merge(q); first = false
		n.position = Vector3(x - b.position.x, 0, 0); x += b.size.x + 0.2
	for n: Node3D in nodes: n.position.x -= 0.5 * x

func _sand(y := 0.0) -> void:   # 400 m of low rolling sand in the game's own sand
	var pl := PlaneMesh.new(); pl.size = Vector2(400, 400); pl.subdivide_width = 400; pl.subdivide_depth = 400
	var st := SurfaceTool.new(); st.create_from(pl, 0); var am := st.commit(); var md := MeshDataTool.new(); md.create_from_surface(am, 0)
	for i in md.get_vertex_count():
		var v := md.get_vertex(i); v.y = 0.05 * sin(v.x * 0.9 + 1.3 * sin(v.z * 0.4)) + 0.04 * sin(v.z * 1.1 + v.x * 0.3); md.set_vertex(i, v)
	am.clear_surfaces(); md.commit_to_surface(am); st.create_from(am, 0); st.generate_normals()
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = ground; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = y; root.add_child(mi)
	if y == 0.0: mi.create_trimesh_collision()

func _plan() -> void:
	for cn in _env("CAMS", "key" if _env("STAGE", "key") == "key" else "1m,4m,15m").split(","):
		var from := []
		if dress != null and dress.manifest.cams.has(cn): from.append([cn] + dress.cam(cn))
		elif cn.count("/") >= 7:   # name/x/y/z/to x/to y/to z/view angle, in the layout's own metres (z up): any place, over the water too
			var c := cn.split("/"); var q := []; for k in range(1, 8): q.append(float(c[k]))
			from.append([c[0], dress.to_world(q.slice(0, 3)) if dress else Vector3(q[0], q[2], -q[1]), dress.to_world(q.slice(3, 6)) if dress else Vector3(q[3], q[5], -q[4]), q[6]])
		elif cn == "turn":
			var d := 1.6 * size + 0.6
			for k in 6: from.append(["turn%d" % k, focus + Vector3(sin(k * PI / 3), 0.15, cos(k * PI / 3)) * d, focus, 50.0])
			from.append(["above", focus + Vector3(0.5, 0.8, 0.5) * d, focus, 50.0]); from.append(["below", focus + Vector3(0.7, -0.25, 0.7) * d, focus, 50.0])
		elif cn.ends_with("m"):   # a swimmer's eye, 0.9 m over the sand, that far from the nearest side
			var d := float(cn.trim_suffix("m")); var a := deg_to_rad(float(_env("FROM", "20")))
			var p := focus + Vector3(sin(a), 0, cos(a)) * (d + 0.5 * size); p.y = maxf(focus.y + 0.2, minf(0.9, wr.water.level - 0.5)); from.append([cn, p, focus, 60.0])
		for f in from: for s in sets.size(): for v in variants.size(): shots.append(["%s__%s" % [f[0], names[s] if variants.size() == 1 else variants[v][0] if sets.size() == 1 else names[s] + "_" + variants[v][0]], s, v, f[1], f[2], f[3]])

var _at := ""
var _lit := -1   # the version the sand's own light was last drawn in
var _film0 := -1.0
func _shoot(s: Array) -> void:
	for k in sets.size(): sets[k].visible = k == s[1]
	var hdr := float(variants[s[2]][1].get("hdr", _env("HDR", "0"))) > 0.0
	if root.use_hdr_2d and not hdr: root.use_hdr_2d = false; wr.set_agx(false)   # back to the game's own finish
	if _at == "": wr.apply(cam.global_position.y)   # the world takes the level's own water first, or it would lay it over the first version's levers
	levers.use(variants, s[2])
	if _film0 < 0.0: _film0 = WorldRoot.of_level("film", WorldRoot.LOOK_FILM)
	if WorldRoot.level_water.has("film"): WorldRoot.level_water.film = 0.0 if hdr else _film0   # (light before film: the level's own film off)
	cam.look_at_from_position(s[3], s[4], Vector3.UP); wr.set_fov(s[5]); wr.apply(cam.global_position.y)
	if hdr: root.use_hdr_2d = true; wr.env.tonemap_mode = Environment.TONE_MAPPER_LINEAR; wr.env.tonemap_exposure = 1.0; wr.env.adjustment_enabled = false; wr.env.glow_enabled = false
	if sets.size() > 1 and wr._surface and wr._surface.floor_map: wr._surface.floor_map.touch(Rect2(-50, -50, 100, 100))   # another version: the light grid looks at it again
	var relit: bool = variants.size() > 1 and _lit != s[2]; _lit = int(s[2])
	if relit and wr._surface and wr._surface.floor_map:   # another version's light: the sand is drawn again in it, then the light it throws up is worked out from that
		var fm: SeaFloorMap = wr._surface.floor_map; var v0 := fm.version; fm.refresh()
		for k in 60: if fm.version == v0 or fm.changing(): await process_frame
		if wr.reef_light: wr.reef_light.again()
		print("STAGE the sand's light: map %d, seen %s, open sand %s nits" % [fm.version, fm.mean_nits, wr._rl_s.get("sand_nits")])
	var key := "%d %s" % [s[1], s[3]]; var wait := 48 if key != _at or relit else 24
	var at := float(variants[s[2]][1].get("clock", moment))   # so every picture is of that moment, however long it settles
	if at >= 0.0: wr._surface.fft.time_s = at - wait / 15.0
	for k in wait: await process_frame   # the light and the anti-aliasing settle
	if at >= 0.0: wr._surface.fft.time_s = at - 1.0 / 15.0   # to the frame (this one still adds its own 15th): a 15th of a second moves the light net on the sand by a hand's breadth
	_at = key; var out := _env("OUT", "user://"); await RenderingServer.frame_post_draw
	if is_instance_valid(wr._surface) and wr._surface.fft: print("STAGE %s: the sea's clock %.2f s" % [s[0], wr._surface.fft.time_s])
	if hdr:   # HDR=1, or the lever hdr=1 of one version: the light itself, before film and grade (tools/film_try.py tries grades on it in seconds): half floats, rgb, W x HH
		var im := root.get_texture().get_image(); FileAccess.open("%s/%s_%dx%d.f16" % [out, s[0], im.get_width(), im.get_height()], FileAccess.WRITE).store_buffer(im.get_data())
	else: root.get_texture().get_image().save_png("%s/%s.png" % [out, s[0]])
	print("STAGE ", s[0], " at %.0f s" % (Time.get_ticks_msec() / 1000.0))
	for k in int(float(_env("CLIP", "0")) * float(_env("FPS", "15"))):
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s/%s_f%03d.jpg" % [_env("FRAMES", out), s[0], k], .93); await process_frame
