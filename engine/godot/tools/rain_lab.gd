## Rain lab 0.1.0 (1 Jan 2027, thread "Make rain and wet surfaces real"): rain and wet things over the game's own sea and sky, one world held open while the shaders are being written.
## LIVE=folder: put a line of JSON in folder/go: {"name": "a", "cams": ["sea", "ship"], "mm": 50, "all": 1} -> folder/a_sea.png. Shaders whose text has changed are read anew. {"quit": 1} ends it. Without LIVE: NAME, CAMS, then it ends.
##   MOOD=storm (a sky mood)   CALM=1 = that sky over a sea of 4 m/s   MM=50 mm an hour   THINGS=ship,atlas what stands there   FILM=90 pictures at 30 a second of the first view
## Run: GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 -s res://tools/rain_lab.gd
extends SceneTree
const S := 2.4
## from (right, up, back from the thing at 0, 0, 0 on the water), to, width of view
const CAMS := {"window": [Vector3(6, -1.3, 14), Vector3(7.5, 0.6, 15.5), 70.0], "open": [Vector3(9, 1.7, 14), Vector3(13, 1.0, 40), 62.0], "near": [Vector3(6.4, 1.5, -6.5), Vector3(0.3, 0.55, 0), 24.0], "her": [Vector3(-2.35, 0.75, -1.1), Vector3(-2.6, 0.45, 0.6), 34.0], "face": [Vector3(-2.35, 0.7, -0.15), Vector3(-2.6, 0.62, 0.6), 26.0], "back": [Vector3(-2.2, 0.85, 1.8), Vector3(-2.6, 0.45, 0.6), 34.0], "burst": [Vector3(2.9, 0.75, 1.5), Vector3(1.8, 0.35, 0.3), 30.0], "belly": [Vector3(3.3, 0.45, 2.2), Vector3(2.0, 0.15, 0.6), 34.0], "seat": [Vector3(0, 0.85, 0.25), Vector3(0, 0.95, -3.0), 65.0], "pane": [Vector3(0.9, 1.6, -2.1), Vector3(0.3, 1.1, -0.8), 38.0], "bead": [Vector3(1.25, 1.95, 1.35), Vector3(0.75, 1.5, 0.75), 30.0], "side": [Vector3(3.2, 0.9, 1.6), Vector3(1.6, 0.35, 0.9), 34.0], "suit": [Vector3(3.75, 0.95, 0.75), Vector3(3.4, 0.78, 1.15), 34.0], "sea": [Vector3(0, 1.7, 0), Vector3(0, -1.2, -12), 62.0], "feet": [Vector3(0, 1.5, 0), Vector3(0, -0.6, -2.6), 55.0], "close": [Vector3(0, 0.55, 0), Vector3(0, -0.05, -1.2), 45.0], "up": [Vector3(0, 1.7, 0), Vector3(0, 6.0, -12), 70.0],
	"ship": [Vector3(4.2, 1.9, -4.6), Vector3(0.6, 0.55, 0), 50.0], "hull": [Vector3(1.7, 1.9, 1.9), Vector3(0.2, 1.1, 0.5), 42.0], "glass": [Vector3(0.8, 1.2, -2.6), Vector3(0, 0.8, -0.6), 40.0], "atlas": [Vector3(4.1, 1.05, 0.5), Vector3(3.4, 0.75, 1.2), 42.0], "below": [Vector3(0, -1.6, 0), Vector3(0, 0.4, -3.0), 75.0]}
var extra := {}; var film_n := 0; var cam_now := ""; var wr: WorldRoot; var cam: Camera3D; var things := {}; var t := 0.0; var wait := 0; var jobs := []; var job := {}; var seen_ := {}; var film := int(_env("FILM", "0")); var shot := 0; var run := 0.0; var her: Node3D = null
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _initialize() -> void:
	SkyMap.DRAFTS = true; root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	var m: Dictionary = SkyMap.moods()[_env("MOOD", "storm")].duplicate(true); m.rain = float(_env("MM", "50")); if _env("CALM", "1") == "1": m.erase("open_sea"); m.sea = {"U10": float(_env("SEA", "4")), "swell_hs": float(_env("SWELL", "0.12"))}; m.wind.m_s = float(_env("WIND", "5"))
	if _env("SIGHT", "2.2") != "": m.air.sight_km = float(_env("SIGHT", "2.2"))
	SkyMap.moods()["lab"] = m
	wr = WorldRoot.new(); wr.floor_y = S - float(_env("DEEP", "40")); root.add_child(wr); wr.tide_on = false; cam = Camera3D.new(); cam.near = 0.05; cam.far = 4000.0; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface()); wr.hours = 24.0 * SkyClock.START_DAY; wr.set_sky_mood("lab"); wr.apply(S + 1.7)
	wr.rain.set_now(m.rain); _things(); _scan(true); jobs = _env("CAMS", "sea").split(",") as Array if _env("LIVE", "") == "" else []; wait = 50; _aim(CAMS.sea)
func _things() -> void:
	var what := _env("THINGS", "ship,atlas,girl").split(",", false)
	if "ship" in what:      # the small sub afloat, its lid well out of the water: the drawn body alone, without the game round it
		var b := Node3D.new(); root.add_child(b); things.ship = b; var n := VesselRig._scene(0); b.add_child(n); var hull := ShaderMaterial.new(); hull.shader = load("res://look/painted_shell.gdshader"); VesselRig._skin(hull, 0); var inner_ := ShaderMaterial.new(); inner_.shader = hull.shader; inner_.set_shader_parameter("dry_r", 1.13)
		var ball := ShaderMaterial.new(); ball.shader = load("res://look/ship_ball.gdshader"); ball.render_priority = 2; ball.set_shader_parameter("inner", 1.0 - VesselRig.WALL * VesselRig.SHOWN / VesselRig.WINDOW); ball.set_shader_parameter("ball_r", VesselRig.WINDOW); var within := ShaderMaterial.new(); within.shader = load("res://look/ship_ball_within.gdshader"); within.render_priority = 2; ball.next_pass = within; var lamp := ShaderMaterial.new(); lamp.shader = load("res://look/ship_lamp.gdshader")
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			mi.layers = 1 << (SeaFloorMap.HERS_LAYER - 1); mi.set_instance_shader_parameter("part_at", mi.position)
			for k in mi.mesh.get_surface_count(): var nm := String(mi.mesh.surface_get_material(k).resource_name); mi.set_surface_override_material(k, {"hull": hull, "glass": ball, "lamp": lamp}.get(nm, inner_)); if nm in ["bubble", "pool", "halo", "line", "pulse"] or nm.begins_with("on_"): mi.visible = mi.mesh.get_surface_count() > 1
		b.position = Vector3(0, S + float(_env("FLOAT", "-0.15")), 0); things.hull = hull; things.ball = ball; (WetBody.of(b, [hull, inner_], 0.11).drops()); (WetBody.ball(b, [ball, within], 0.10, VesselRig.WINDOW)); RenderingServer.global_shader_parameter_set("ship_lens", Vector4(b.position.x, b.position.y, b.position.z, VesselRig.WINDOW))
		
	if "girl" in what:      # as she was made, chest deep
		her = load("res://adapters/godot/girl_model.gd").new(); root.add_child(her); her.position = Vector3(-2.6, S - float(_env("HER", "0.75")), 0.6)
		for mi: GeometryInstance3D in her.find_children("*", "GeometryInstance3D", true, false): mi.layers = 1 << (SeaFloorMap.HERS_LAYER - 1)
	if "rock" in what:      # one of the game's own rocks, made small, half out of the sea
		var rocks := DressCell.new(); rocks.setup(ScenePlace.LAYOUT, ScenePlace.PIECES); var pc := _env("ROCK", "v8_head_tall_c"); var skin := rocks._baked_material(pc, "shell") as ShaderMaterial; var g := (load(rocks._bake_dir(pc).path_join(pc + ".glb")) as PackedScene).instantiate(); var src: MeshInstance3D = g.find_children("*", "MeshInstance3D", true, false)[0]
		var r := MeshInstance3D.new(); r.mesh = src.mesh; r.material_override = skin; r.layers = 1 << (SeaFloorMap.HERS_LAYER - 1); root.add_child(r); var k := float(_env("ROCK_K", "0.2")); var mid := r.mesh.get_aabb().get_center(); r.transform = Transform3D(Basis.from_euler(Vector3(0, 0.6, 0)).scaled(Vector3.ONE * k), Vector3.ZERO); r.position = Vector3(-6.0, S + float(_env("ROCK_UP", "-0.1")), -3.0) - r.basis * mid; things.rock = r; (WetBody.of(r, [skin], 0.09)); g.free(); rocks.free()
	if "atlas" in what:
		var a := Node3D.new(); root.add_child(a); things.atlas = a; var n := (load("res://assets/atlas/atlas_0.glb") as PackedScene).instantiate(); a.add_child(n); var m: ShaderMaterial = preload("res://adapters/godot/atlas.gd").paint("res://assets/atlas/atlas_0"); AtlasRig.new(n); things.skin = m
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): mi.material_override = m; mi.layers = 1 << (SeaFloorMap.HERS_LAYER - 1)
		a.position = Vector3(3.4, S + float(_env("ATLAS", "0.75")), 1.2); a.rotation.y = 0.9; (WetBody.of(a, [m], 0.025).drops(50, 10))
func _scan(first := false) -> void:
	for f in DirAccess.get_files_at("res://look"):
		if not (f.ends_with(".gdshader") or f.ends_with(".gdshaderinc")) or not (f.begins_with("rain") or f.begins_with("wet") or f.begins_with("spray") or f.begins_with("foam_grains") or f in ["sea_touch_white.gdshaderinc", "sea_top.gdshader", "sea_under.gdshader", "painted_shell.gdshader", "ship_ball.gdshader", "ship_ball_within.gdshader", "girl_light.gdshader", "girl_hair.gdshader", "rock_surface.gdshader"]): continue
		var c := FileAccess.get_file_as_string("res://look/" + f); if seen_.get(f, "") == c: continue
		seen_[f] = c; if not first: load("res://look/" + f).code = c; for q in WetBody._coats: WetBody._coats[q].code = q.code.replace("shader_type spatial;", "shader_type spatial;\n" + WetBody.DEFINE)
		if not first: print("LAB read ", f)
func _aim(c: Array) -> void:
	var b := Basis(Vector3.UP, deg_to_rad(float(_env("TURN", "60")))) if c[0].x == 0.0 else Basis.IDENTITY; var y := Vector3(0, S, 0); cam.look_at_from_position(y + b * (c[0] as Vector3), y + b * (c[1] as Vector3), Vector3.UP); wr.set_fov(c[2]); wr.apply(cam.global_position.y); var see := -cam.global_basis.z; wr.view_adapt(see.y, 40.0, S - cam.global_position.y, -1.0, see)
func _process(d: float) -> bool:
	t += d; _play(d)
	if _env("HEIGHTS", "") != "" and wr != null and is_instance_valid(wr._surface): var f_: FftSea = wr._surface.fft; print("LAB h %.4f age %.3f" % [f_.height_at(-6, -3), f_.time_s - f_._hb_t])      # (how smoothly the sea's height runs)
	if wait > 0: wait -= 1; RenderingServer.render_loop_enabled = wait < 12 or wait % 3 == 0; root.scaling_3d_scale = 1.0 if wait < 8 or Engine.get_frames_drawn() < 50 else 0.12; return false      # (what runs before the picture is drawn small: the sea's height is read back from the card, so it must be drawn)
	if not job.is_empty():
		root.get_texture().get_image().save_png(job.file); print("LAB saved ", job.file, " ", Time.get_ticks_msec() / 1000); var q := Vector3(-6, 0, -3); print("LAB level %.3f still %.3f at rock %.3f (fft %.3f) eye_wave %.3f" % [wr.water.level, S, wr._wet_level(q.x, q.z), wr._surface.fft.height_at(q.x, q.z), wr._eye_wave]); job = {}
		if film > 0: film -= 1; shot += 1; job = {"file": "%s/f_%s_%04d.png" % [_env("OUT", _env("LIVE", "/tmp")), cam_now, shot]}; return false
		film = film_n; shot = 0
	if jobs.is_empty():
		if _env("LIVE", "") == "": quit(); return true
		var go := _env("LIVE", "") + "/go"; RenderingServer.render_loop_enabled = false; while not FileAccess.file_exists(go): OS.delay_msec(200)
		OS.delay_msec(50); var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(go)); DirAccess.remove_absolute(go); RenderingServer.render_loop_enabled = true
		if not o is Dictionary: print("LAB cannot read that"); return false
		if o.has("quit"): quit(); return true
		if o.has("grains") and RockWash.now != null and RockWash.now.grains != null:      # (the grains anew, by look/foam_grains.glsl as it stands now and with these numbers)
			var g_ := FoamGrains.new(); RockWash.now.grains.leave(); RockWash.now.grains = g_
			for k_: String in o.grains: g_.set(k_, str_to_var(str(o.grains[k_])) if o.grains[k_] is String else o.grains[k_])
		_scan(); if o.has("mm"): wr.rain.set_now(float(o.mm))
		_told(o); film = int(o.get("film", 0)); film_n = film; shot = 0; run = float(o.get("run", 0.0))
		for c in o.get("at", {}): var a_: Array = o.at[c]; extra[c] = [Vector3(a_[0], a_[1], a_[2]), Vector3(a_[3], a_[4], a_[5]), float(a_[6])]; jobs.append("%s:%s" % [c, o.get("name", "a")])
		for c in o.get("cams", [] if o.has("at") else ["sea"]): jobs.append("%s:%s" % [c, o.get("name", "a")])
	var q: PackedStringArray = (jobs.pop_front() as String).split(":"); cam_now = q[0]; _aim(extra.get(q[0], CAMS.get(q[0], CAMS.sea))); wait = 4 + int(run * 30.0); run = 0.0; job = {"file": "%s/%s_%s.png" % [_env("OUT", _env("LIVE", "/tmp")), q[1] if q.size() > 1 else _env("NAME", "a"), q[0]]}
	return false
## what floats rides the sea: it follows the water under it, slowly as a heavy thing does, and leans with it (RIDE=0: it hangs where it was put). So each wave runs up its side and falls off again
var heave := 0.0; var heave_v := 0.0; var leans := Vector3.UP
func _ride(d: float) -> void:
	var b: Node3D = things.get("ship"); if b == null or _env("RIDE", "1") == "0": return
	var p := b.position; var h: Array = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1.6), Vector2(0, -1.6)].map(func(q: Vector2) -> float: return wr._wet_level(p.x + q.x, p.z + q.y)); var to: float = (h[0] + h[1] + h[2] + h[3]) * 0.25
	if heave == 0.0 or absf(to - heave) > 3.0: heave = to
	heave_v += ((to - heave) * 14.0 - heave_v * 3.2) * d; heave += heave_v * d; leans = leans.lerp(Vector3(float(h[1]) - float(h[0]), 2.0, (float(h[3]) - float(h[2])) * 0.62).normalized(), minf(d * 1.6, 1.0)).normalized()
	b.transform = Transform3D(Basis(Quaternion(Vector3.UP, leans)), Vector3(p.x, heave + float(_env("FLOAT", "-0.15")), p.z)); HazeProgram.ball = Vector4(p.x, b.position.y, p.z, VesselRig.WINDOW); RenderingServer.global_shader_parameter_set("ship_lens", HazeProgram.ball)
## the sea's own answer to what floats in it: foam where it stands, rings, wake (adapters/godot/sea_touch.gd; TOUCH=0: none)
class Water extends RefCounted:
	var wr: WorldRoot; var water := true
	func water_y(x: float, z: float, _t := 0.0) -> float: var f = wr._surface.fft if is_instance_valid(wr._surface) else null; return wr.water.level + (f.height_at(x, z) if f != null and f.has_height() else 0.0)
var touch: SeaTouch; var sv: Water; var balls: Array = []
func _touch(d: float) -> void:
	if _env("TOUCH", "1") == "0": return
	if touch == null: sv = Water.new(); sv.wr = wr; touch = SeaTouch.new(); root.add_child(touch); touch.services = sv; balls = JSON.parse_string(FileAccess.get_file_as_string("res://core/m09_vessel/small_sub.json")).hull_balls; if "_drawn" in wr._surface: wr._surface._drawn = 1000
	if not touch.has_method("hull"): return
	if things.has("ship"): touch.call("hull", "ship", (things.ship as Node3D).global_transform, balls, d, t, sv.water_y); touch.deck("ship", things.ship, Vector3.ZERO, sv.water_y, balls, (things.ship as Node3D).global_transform)
	if things.has("atlas"): touch.move("atlas", PackedVector3Array([things.atlas.global_position]), PackedFloat32Array([0.28]), PackedFloat32Array([0.05]), d, t, sv.water_y)
	if things.has("rock") and touch.has_method("stone"): touch.call("stone", "rock", things.rock, d, t, sv.water_y)
	if things.has("girl"): var w_: Vector3 = (things.girl as Node3D).global_position; touch.move("girl", PackedVector3Array([Vector3(w_.x, S - 0.05, w_.z), Vector3(w_.x, S - 0.25, w_.z)]), PackedFloat32Array([0.13, 0.12]), PackedFloat32Array([0.012, 0.010]), d, t, sv.water_y)
	if things.has("rock") and not touch.has_method("stone"): touch.call("hull", "rock", Transform3D(Basis.IDENTITY, Vector3(-6.0, S, -3.0)), [[0.9, -0.2, 0.0, 0.9], [-0.7, -0.2, 0.3, 0.9]], d, t, sv.water_y)
	touch.tick(d, t)
func _play(d: float) -> void:
	_ride(d); _touch(d)
	if her != null and wait > 0:
		var o := {}; for k in her.rest: o[k] = Transform3D(Basis(Vector3.UP, 0.0), her.position) * (her.rest[k] as Transform3D)
		her.apply(o); if touch != null: touch.her(o, d, t, sv.water_y)
func _told(_o: Dictionary) -> void: pass
