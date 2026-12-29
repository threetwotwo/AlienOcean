## Kelp bench 0.1.0 (thread "Grow a forest of kelp", 29 Dec 2026): kelp in the game's own water and light over plain sand, no rocks, no girl (a body of her size swims instead). Loads in a minute, so form,
## colour and movement are judged here before the whole place. For her and the rocks: tools/kelp/kelp_film.gd.
## xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/kelp/kelp_bench.gd -- orders.json      WATCH=file: more orders when these are done ("quit" ends)
## orders: [{"out": folder, "at": [x, y, z], "to": [x, y, z] (record coordinates), "fov": 60, "frames": how many are saved, "warm": 10, "every": 1, "body": [[x, y, z], [x, y, z], m/s], "reload": 1, "mat": {uniform: value}, "hour": 13.5, "board": [x, y, z, wide, high]}]
extends SceneTree
class Body: 
	var p := Vector3(0, -99, 0); var d := Vector3(0, 0, -1)
	func centre() -> Vector3: return p
	func parts() -> Array: return [[p + d * 0.75, p + d * 0.55, 0.11], [p + d * 0.45, p - d * 0.1, 0.14], [p - d * 0.1, p - d * 0.8, 0.09]]
class Clock: 
	var t := 100.0
class Stand:
	var world_root; var actors = null; var school_nodes := []; var girl := Body.new(); var cam = null; var clock := Clock.new(); var ready_done := true
var wr: WorldRoot; var cam: Camera3D; var g := Stand.new(); var kf; var orders := []; var o := {}; var n := -1; var saved := 0; var wait := 4; var seen := ""
static func w3(p: Array) -> Vector3: return Vector3(p[0], p[2] + LagoonWaterField.SURFACE_Y, -p[1])
func _initialize() -> void:
	orders = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); root.size = Vector2i(960, 540); root.use_taa = true
	var rec: Dictionary = preload("res://blockout/blockout_level.gd").load_record("res://sandboxes/kelp_forest/profile.json")
	WorldRoot.declare_globals(); wr = WorldRoot.new(); wr.hours = 24.0 * SkyClock.START_DAY + float(OS.get_environment("HOURS") if OS.get_environment("HOURS") != "" else "13.5"); root.add_child(wr); wr.tide_on = false; wr.floor_y = LagoonWaterField.SURFACE_Y - 17.6
	var hold := Node3D.new(); root.add_child(hold); WorldRoot.set_light(rec, Transform3D(Basis.IDENTITY, Vector3(0, LagoonWaterField.SURFACE_Y, 0)), hold); wr.take_level({"even": true})
	cam = Camera3D.new(); cam.near = 0.05; cam.far = 400.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); g.world_root = wr; g.cam = cam
	var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); var m := ShaderMaterial.new(); m.shader = load("res://look/seabed_surface.gdshader"); m.set_shader_parameter("sand_lock", 1.0)
	var s := MeshInstance3D.new(); s.mesh = pl; s.material_override = m; s.position.y = LagoonWaterField.SURFACE_Y - 17.6; root.add_child(s)
	var ws := WaterSway.new(); ws.flow = wr.water.flow; ws.flow.depth = 17.6; ws.time_fn = func(): return g.clock.t; root.add_child(ws)
	kf = load("res://adapters/godot/kelp_forest.gd").new(); kf.setup(JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("KELP") if OS.get_environment("KELP") != "" else "res://sandboxes/kelp_forest/kelp.json")), LagoonWaterField.SURFACE_Y); root.add_child(kf); print("F ready ", Time.get_ticks_msec() / 1000, " ", kf.stats)
func _save() -> void: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [o.out, saved], 0.93); saved += 1
func _process(dt: float) -> bool:
	g.clock.t += dt
	if wait > 0:
		wait -= 1; if wait == 0: kf.join(g)
		return false
	if n < 0:
		if orders.is_empty():
			var f := OS.get_environment("WATCH"); if f == "": return true
			var t := FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else ""
			if "quit" in t: return true
			if t == seen or t == "": RenderingServer.render_loop_enabled = false; OS.delay_msec(200); return false
			var js = JSON.parse_string(t); if js == null: return false
			seen = t; orders = js; if orders.is_empty(): return false
		RenderingServer.render_loop_enabled = true; o = orders.pop_front(); n = 0; saved = 0; DirAccess.make_dir_recursive_absolute(o.out)
		var z: Array = o.get("size", [960, 540]); root.size = Vector2i(z[0], z[1])
		if o.has("reload"): kf.reload()
		for q in o.get("mat", {}): var v = o.mat[q]; kf.look(q, Vector3(v[0], v[1], v[2]) if v is Array else v)
		cam.look_at_from_position(w3(o.at), w3(o.to), Vector3.UP); wr.set_fov(float(o.get("fov", 60)))
		if o.has("board"): var bo := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(o.board[3], o.board[4]); bo.mesh = qm; var bm := StandardMaterial3D.new(); bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; bm.albedo_color = Color(1, 0, 1); bm.disable_fog = true; bo.material_override = bm; bo.position = w3(o.board); root.add_child(bo)      # (a pink board behind a row of kelp: what is seen of it is what a maze wall lets through)
		if o.has("hour"): wr.hours = 24.0 * SkyClock.START_DAY + float(o.hour)
	wr.apply(cam.global_position.y); var fw := -cam.global_transform.basis.z; wr.view_adapt(fw.y, 1.0 if n < 6 else dt, wr.water.level - cam.global_position.y, 17.6, fw); n += 1; var warm := int(o.get("warm", 10)); var s := maxf(n - warm, 0) / 30.0
	if o.has("body"): var a := w3(o.body[0]); var b := w3(o.body[1]); g.girl.d = (b - a).normalized(); g.girl.p = a + g.girl.d * minf(float(o.body[2]) * s, a.distance_to(b))
	else: g.girl.p = Vector3(0, -99, 0)
	if n > warm and (n - warm) % int(o.get("every", 1)) == 0: RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
	if n >= warm + int(o.get("frames", 1)) * int(o.get("every", 1)): print("X exp ", wr.exposure, " adapt ", wr._adapt, " bias ", wr._bias0, " sunny ", wr._sunny, " film ", wr.agx_fx.film, " floor ", wr.floor_eye_stops(), " deepeye ", wr.deep_eye_stops(6.0), " tm ", wr.env.tonemap_exposure, " mode ", wr.env.tonemap_mode, " ev ", wr.of_level("ev", 9.0), " neutral ", wr.light_neutral_z, " key ", wr.key, " comp ", wr.agx_fx.enabled, " lux ", wr.state.total); print("F still ", o.out, " ", Time.get_ticks_msec() / 1000, " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)); n = -1
	return false
