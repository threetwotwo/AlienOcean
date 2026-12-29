## White lab 0.1.0 (29 Dec 2026): recorded white water (adapters/godot/white_water.gd) on the game's own storm sea, held open and asked for pictures. It loads once (2 to 4 minutes on the cloud's processor), then a picture is seconds.
##   DIR=folder: a line of JSON in folder/go is one order: {"name": "a", "play": [["a", x, y, heading deg, scale, seconds in]], "eye": [x, up, y], "to": [x, up, y], "fov": 40, "from": 0, "n": 1, "dt": 0.0333, "spray": 1, "shaders": 1, "ride": 1.2}
##   (island metres: x, y north). Its pictures: folder/a_0000.png on. {"quit": 1} ends it. SEA=11 WIND=40 HOURS=14 MOOD=storm DIM=2.5 W=960 HH=540
extends SceneTree
const S := LagoonWaterField.SURFACE_Y
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var wr: WorldRoot; var cam: Camera3D; var fft: FftSea; var ww: WhiteWater; var wait := 26; var dir := _env("DIR", "/tmp/white"); var job := {}; var keep := 0; var names := []; var eye2 := Vector2.ZERO; var i := 0; var hold := 0; var top: ShaderMaterial; var base0: Shader; var t0 := 0.0
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(dir); root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	wr = WorldRoot.new(); wr.floor_y = S - 4000.0; root.add_child(wr); wr.lagoon_radius = 0.0; wr.water_type = 1.0; wr.hours = float(_env("HOURS", "14")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.1; cam.far = 4000.0; root.add_child(cam); wr.attach_camera(cam); WhiteWater.declare_globals(); root.add_child(wr.make_surface()); fft = wr._surface.fft; fft.readback_frames = 1
	var p := SeaSpectrum.young_storm(int(_env("SEA", "11")), float(_env("WIND", "40"))) if int(_env("SEA", "11")) > 7 else SeaSpectrum.beaufort(int(_env("SEA", "11"))); fft.set_params(p); fft.time_s = 60.0
	if _env("MOOD", "storm") != "none": wr.call("set_sky_mood", _env("MOOD", "storm"))
	wr.storm_dim = float(_env("DIM", "2.5")); ww = WhiteWater.new(); ww.fft = fft; wr._surface.add_child(ww); parcels = SprayParcels.new(fft); wr._surface.add_child(parcels); top = wr._surface.top_mat; ww.like = top; _look([0, 8, 0], [40, 0, 0], 42.0)
func _g(a: Array) -> Vector3: return Vector3(a[0], S + a[1], -a[2])
func _look(e: Array, to: Array, fov: float) -> void: cam.look_at_from_position(_g(e), _g(to), Vector3.UP); wr.set_fov(fov); wr.apply(S + float(job.ride) if job.has("ride") else cam.global_position.y)      # (over the water where it is, not over the still sea: in a trough it was lit as if it had dived)
var sky := _env("MOOD", "storm"); var parcels: SprayParcels; var hull: MeshInstance3D; var hull_e := {}
func _hull(e: Dictionary) -> void:      # a grey stand-in with the lines of the fore body that tools/white_water/flip.cpp drove through the water (event bow)
	hull_e = e; if hull: hull.visible = not e.is_empty()
	if e.is_empty() or hull: return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var P := func(i: int, j: int, s: float) -> Vector3:
		var X := -1.0 + i / 32.0; var h := j / 12.0; var lx := 1.0 - 0.10 * (1.0 - h) * float(X > 0.0); return Vector3(X * lx * 13.0, h * 8.4 - 4.0, s * (4.0 * maxf(0.0, 1.0 - pow(absf(X), 2.2)) * (0.38 + 0.62 * sqrt(h)) + 0.02))
	for s in [-1.0, 1.0]: for i in 64: for j in 12: for v in ([[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]] if s > 0.0 else [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]): st.add_vertex(P.call(i + v[0], j + v[1], s))
	for i in 64: for v in [[0, -1.0], [1, -1.0], [0, 1.0], [1, -1.0], [1, 1.0], [0, 1.0]]: st.add_vertex(P.call(i + v[0], 12, v[1]) - Vector3(0, 0.9, 0))
	st.generate_normals(); hull = MeshInstance3D.new(); hull.mesh = st.commit(); var m := StandardMaterial3D.new(); m.albedo_color = Color(0.16, 0.18, 0.20); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = 0.6; hull.material_override = m; root.add_child(hull)
func _hull_step() -> void:
	if hull_e.is_empty(): return
	var e := hull_e; var t: float = e.f / e.rec.fps; var d := Vector2(cos(e.head), sin(e.head)); var X: Vector2 = e.at - d * 3.84 * e.k; var y := 0.0; for q in 5: y += 0.2 * fft.height_at(e.at.x + d.x * (q - 2) * 8.0 * e.k, -(e.at.y + d.y * (q - 2) * 8.0 * e.k))
	hull.transform = Transform3D(Basis(Vector3.UP, e.head).scaled(Vector3.ONE * e.k), Vector3(X.x, S + y + (1.0 + 3.0 * cos(TAU * t / 5.0)) * e.k, -X.y))
var up_ := NAN      # (a steep front goes by in a sixth of a second: an eye that followed at once was thrown up by it. A deck takes most of a second)
func _bob(dt := 0.0) -> void:      # "ride": the eye floats that high over the sea where it is, as a swimmer's does
	if job.has("ride"): var e: Array = job.eye; var h := fft.height_at(e[0], -e[2]); up_ = h if is_nan(up_) else lerpf(up_, h, 1.0 - exp(-dt / 0.7)) if job.has("calm") else h; wr.set_eye_wave(h); var up := up_ * float(job.get("calm", 1.0)); _look([e[0], up + float(job.ride), e[2]], [job.to[0], job.to[1] + 0.5 * up, job.to[2]], job.get("fov", 42.0))      # ("calm": what part of the wave the eye goes along with: a deck, not a cork)
func _shaders() -> void:
	for f in ["sea_waves.gdshaderinc", "white_water.gdshaderinc", "sea_foam_shade.gdshaderinc", "spray_haze_air.gdshaderinc", "sea_foam_lace.gdshaderinc", "spray_shreds.gdshaderinc", "sea_top.gdshader", "white_spray.gdshader", "spray_parcels.gdshader"]: load("res://look/" + f).code = FileAccess.get_file_as_string("res://look/" + f)
	ww._top.code = WhiteWater.coat("WHITE_WATER").code; base0.code = WhiteWater.coat("WHITE_HOLE").code
func _process(_d: float) -> bool:
	if wait > 0:
		wait -= 1; root.scaling_3d_scale = 0.15; wr.apply(cam.global_position.y)
		if wait == 14: fft.set_process(false); fft.preroll(float(_env("PRE", "10")), 1.0 / 8.0); fft.step_now()
		if wait == 0: base0 = ww.join(wr._surface); for q in wr._surface.get_children(): if q is SeaSpray: q.haze_amount = float(_env("HAZE", "1")); q.amount = 1.0; q.mesh_instance.material_override.set_shader_parameter("spray", Vector4.ZERO)
		if wait == 0: print("WHITE ready after ", Time.get_ticks_msec() / 1000, " s")
		return false
	if job.is_empty():
		RenderingServer.render_loop_enabled = false; OS.delay_msec(200); if not FileAccess.file_exists(dir + "/go"): return false
		var o: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir + "/go")); DirAccess.remove_absolute(dir + "/go"); if not o is Dictionary: print("WHITE cannot read that"); return false
		if o.has("quit"): quit(); return true
		if o.has("shaders"): _shaders()
		if o.has("mood") and o.mood != sky: sky = o.mood; wr.set_sky_mood(sky)      # another sky over the same sea; "moodx" = its own numbers changed, "hours", "dim" (how dark a storm makes it)
		if o.has("moodx"): wr.sky_mood = wr.sky_mood.duplicate(true); wr.sky_mood.merge(o.moodx, true); wr.sky_overcast = float(wr.sky_mood.get("cover", 0.0))
		if o.has("hours"): wr.hours = float(o.hours)
		if o.has("dim"): wr.storm_dim = float(o.dim)
		if o.has("heap") or o.has("hs"): var p := SeaSpectrum.young_storm(int(_env("SEA", "11")), float(_env("WIND", "40"))); p.heap = float(o.get("heap", p.heap)); p.swell_hs *= float(o.get("hs", 1.0)); fft.set_params(p); fft.preroll(10.0, 1.0 / 8.0)
		if o.has("sp"): var p := SeaSpectrum.young_storm(int(_env("SEA", "11")), float(_env("WIND", "40"))); p.merge(o.sp, true); fft.set_params(p); fft.preroll(10.0, 1.0 / 8.0)      # any of the sea's own numbers
		if o.has("parcels"): parcels.much = float(o.parcels); parcels.visible = parcels.much > 0.0
		if o.has("tau"): fft.foam.tau = float(o.tau)
		if o.has("jt"): fft.foam.jt2 += float(o.jt); fft.foam.jt += float(o.jt); RenderingServer.global_shader_parameter_set("sea_foam_k", Vector4(fft.foam.jt, fft.foam.soft, fft.foam.da, 1.0))
		if o.has("white"):      # how much of the sea is white (R16: against Monahan's 3.84e-6 U^3.41)
			fft.preroll(6.0, 1.0 / 24.0); var f_ := fft.read_foam(); var a_ := 0.0; var b_ := 0.0; var c_ := 0.0; var n_ := 0; for q in range(0, f_.size(), 4 * 7): n_ += 1; a_ += f_[q]; b_ += float(f_[q + 1] > 0.3); c_ += f_[q + 3] if f_[q + 1] > 0.3 else 0.0
			print(parcels.count())
			print("COVER foam %.3f roller %.4f its speed %.1f m/s" % [a_ / n_, b_ / n_, c_ / maxf(b_, 1.0)])
		if o.has("tile"): WhiteWater.draw_with(wr._surface, o.tile)
		if o.has("glob"): for q: String in o.glob: RenderingServer.global_shader_parameter_set(q, o.glob[q])
		if o.has("gusts"): for q in wr._surface.get_children(): if q is SeaSpray: q.mesh_instance.layers = 1 if float(o.gusts) > 0.0 else 0
		if o.has("haze"): for q in wr._surface.get_children(): if q is SeaSpray: q.haze_amount = float(o.haze)
		for e in ww.events: e.sheet.queue_free(); e.spray.queue_free()
		if o.has("records"): WhiteWater._skin.clear(); WhiteWater._recs.clear(); ww._told.clear()
		hull_e = {}; if hull: hull.visible = false
		ww.events.clear(); keep = int(o.get("keep", 0)); ww._rng.seed = int(o.get("seed", 5)); ww.spray_on = float(o.get("spray", 1)) > 0.0
		for q in o.get("play", []): var e := ww.play(q[0], Vector2(q[1], q[2]), deg_to_rad(q[3]), q[4]); e.f = float(q[5]) * e.rec.fps / sqrt(e.k); e.v = float(q[6]) if q.size() > 6 else e.rec.c; e.at += Vector2(cos(e.head), sin(e.head)) * e.v * sqrt(e.k) * float(q[5]); _hull(e if q[0] == "bow" else {})
		fft.time_s = 70.0 + float(o.get("sea", 0.0)); fft.preroll(float(o.get("pre", 0.0)), 1.0 / 8.0); fft.preroll(4.0, 1.0 / 24.0); fft.step_now(); 
		var ey := Vector2(o.eye[0], o.eye[2]); names = o.get("recs", ["a", "b"]); eye2 = ey; for q in keep: ww.keep(keep, ey, deg_to_rad(float(_env("WIND", "40"))), names, 0.0, float(o.get("reach", 190)), true)
		_hull_step(); ww.show_(); job = o; i = 0; up_ = NAN; hold = 7 if o.has("ride") else 3; _look(o.eye, o.to, o.get("fov", 42.0)); _bob(); root.scaling_3d_scale = 1.0; RenderingServer.render_loop_enabled = true; return false
	hold -= 1; if hold > 0: _bob(); return false
	root.get_texture().get_image().save_png("%s/%s_%04d.png" % [dir, job.name, i]); i += 1
	if i >= int(job.get("n", 1)): print("WHITE done ", job.name, " ", Time.get_ticks_msec() / 1000); job = {}; return false
	var dt := float(job.get("dt", 1.0 / 30.0)); fft.time_s += dt; fft.step_now(); if keep > 0: ww.keep(keep, eye2, deg_to_rad(float(_env("WIND", "40"))), names, dt, float(job.get("reach", 190)))
	ww.step(dt); _hull_step(); _bob(dt); hold = 2 if job.has("ride") else 1; return false
