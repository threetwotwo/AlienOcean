## Bubble lab 1.0.0 (bubble thread, 27 Dec 2026): the game's bubbles (adapters/godot/bubbles.gd, look/bubble.gdshader) in the game's own water over plain sand, without the
## game round them: a picture in under a minute, so a change to their look or their motion can be judged at once.
##   SCENE=sizes   six bubbles, 1 to 14 mm, held still before the lens        SCENE=gulp    the air of one breath, from its valve to the surface
##   SCENE=top     bubbles that open at the surface, from under it              OVER=50 with FAR past the surface = the lens in the air
##   SCENE="sizes gulp plunge"  one after the other in one run (its own AT and distance each)
##   SCENE=plume   a steady seep, seen whole                                   SCENE=plunge  the air a dive drags down
##   FAR=m from the lens (sizes .35, others 1.6; 2.2 = the player's camera)   DEEP=m of water (6)   DOWN=m the scene lies under the surface (half of it)
##   AT="0.3,0.6"  the seconds to save    OUT W HH HOURS FOV PITCH (degrees, the lens looks up)   FROM TO EVERY  a film instead of AT
## Run: GALLIVM_PERF=no_aos_sampling SCENE=gulp OUT=/tmp/b xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/bubble_lab.gd
extends SceneTree

const S := LagoonWaterField.SURFACE_Y      # the sea stands here (WorldRoot)

class Clock:
	var t := 0.0; var dt := 1.0 / 60.0; var paused := false
class Services:
	var clock := Clock.new(); var water = null; var world = null; var world_root = null
	func water_y(_x: float, _z: float) -> float: return S

var wr: WorldRoot; var cam: Camera3D; var bub: Bubbles; var sv := Services.new()
var deep := 6.0; var down := 3.0; var far_ := 1.6; var scene := "gulp"; var at: Array = []; var every := 0; var to_ := 0.0; var from_ := 0.0
var scenes: PackedStringArray; var start := 0.0; var wait := 24; var n := 0; var step_ := 0; var told := 0; var acc := 0.0; var shown := -1.0
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	scenes = _env("SCENE", "gulp").split(" ", false); deep = float(_env("DEEP", "6")); every = int(_env("EVERY", "0")); from_ = float(_env("FROM", "0")); to_ = float(_env("TO", "4")); _open()
	DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/bub"))
	wr = WorldRoot.new(); wr.floor_y = S - deep; root.add_child(wr); wr.hours = float(_env("HOURS", "11")); wr.tide_on = false
	cam = Camera3D.new(); cam.near = 0.03; root.add_child(cam); wr.attach_camera(cam); root.add_child(wr.make_surface())
	var sand := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(300, 300); pl.subdivide_width = 120; pl.subdivide_depth = 120; sand.mesh = pl; sand.position.y = S - deep
	var m := ShaderMaterial.new(); m.shader = load("res://look/body_surface.gdshader"); m.set_shader_parameter("masks_in_color", false); m.set_shader_parameter("tint", Vector3(0.50, 0.44, 0.33)); m.set_shader_parameter("roughness_base", 0.9)
	sand.material_override = m; root.add_child(sand)
	sv.water = sv; bub = Bubbles.new(); root.add_child(bub); bub.services = sv
	_aim()

func _open() -> void:
	scene = scenes[0]; down = float(_env("DOWN", str({"plunge": 0.9, "sizes": 1.5, "top": 1.1}.get(scene, deep * 0.5)))); far_ = float(_env("FAR", str({"sizes": 0.35, "plunge": 2.2}.get(scene, 1.6)))); told = 0; at.clear(); start = sv.clock.t
	for s in _env("AT", {"sizes": "0.15,0.45", "plunge": "0.3,0.9,1.6", "plume": "4", "top": "0.9,1.3,1.7"}.get(scene, "0.3,1.0,2.0,3.0")).split(","): at.append(float(s))

func _aim() -> void:
	var c := Vector3(0, S - down, 0); var up := deg_to_rad(float(_env("PITCH", {"sizes": "0", "top": "42"}.get(scene, "8"))))
	if _env("OVER", "") != "": var o := deg_to_rad(float(_env("OVER", "60"))); cam.look_at_from_position(c + Vector3(0, sin(o), cos(o)) * far_, c, Vector3.UP); wr.set_fov(float(_env("FOV", "30"))); wr.apply(cam.global_position.y); return      # from above, as the player sees her breath
	cam.look_at_from_position(c + Vector3(0, 0, far_), c + Vector3(0, tan(up) * far_, 0), Vector3.UP); wr.set_fov(float(_env("FOV", "30" if scene == "sizes" else "50"))); wr.apply(cam.global_position.y)

func _feed(t: float, dt: float) -> void:
	var c := Vector3(0, S - down, 0)
	match scene:
		"sizes":
			if told == 0:
				var a := [1.0, 2.0, 3.5, 6.0, 9.0, 14.0]; var x := -0.115
				for k in a.size(): bub.emit(c + Vector3(x, -0.03 - 0.012 * (k % 2), 0), Vector3(0, bub.BM.rise(a[k]), 0), a[k], t, S, 0, "lab"); x += 0.030 + 0.0052 * k
		"gulp":
			if told == 0: bub.breath_out(c + Vector3(-0.1, -0.35, 0), Vector3(0.12, 0.05, 0.0), 1.0, t) if bub.has_method("breath_out") else _old_breath(c + Vector3(-0.1, -0.35, 0), t)
		"plume":
			acc += dt * float(_env("RATE", "40"))
			while acc >= 1.0: acc -= 1.0; bub.emit(c + Vector3(bub.rng.randfn() * 0.03, -0.7, bub.rng.randfn() * 0.03), Vector3(0, 0.15, 0), bub._exhale_size(1.0), t - dt * bub.rng.randf(), S, 0, "lab")
		"top":
			if told == 0: for k in 7: bub.emit(Vector3(-0.35 + 0.12 * k, S - 0.25 - 0.06 * (k % 3), 0.1 * (k % 2)), Vector3(0, 0.3, 0), [10.0, 4.0, 7.0, 11.0, 3.5, 9.0, 5.0][k], t, S, 0, "lab")
		"plunge":
			if told == 0: bub._splash_burst(Vector3(0, S, 0), 2.2, true, t)
	told += 1; bub._ring_step(t)
func _old_breath(p: Vector3, t: float) -> void:      # today's exhale: its own count and sizes over its own 1.6 s
	for k in 26: bub.emit(p + Vector3(bub.rng.randfn(), 0, 0) * 0.01, Vector3(0.2, -0.2, 0) + Vector3(bub.rng.randfn(), bub.rng.randfn(), bub.rng.randfn()) * 0.05, bub._exhale_size(0.0), t + 1.6 * (k + 0.5) / 26.0, S, 0, "lab")

func _drawn(on: bool) -> void:      # (the sea works out its waves on the CPU here, .8 s a step: only for the pictures asked for, as tools/girl_film.gd)
	RenderingServer.render_loop_enabled = on; wr.set_process(on); var sea: FftSea = wr._surface.fft if is_instance_valid(wr._surface) else null
	if sea == null: return
	sea.set_process(on)
	if not on: sea.time_s = fmod(sea.time_s + 1.0 / 60.0, SeaSpectrum.T_REPEAT)

func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); _aim(); return false      # (the game's start sets its own window size)
	if shown >= 0.0:
		root.get_texture().get_image().save_png("%s/%s_%04d.png" % [_env("OUT", "/tmp/bub"), scene, n]); n += 1; print("BUBBLE LAB ", scene, " rings ", bub.rings, " t ", snappedf(shown - start, 0.01), " after ", Time.get_ticks_msec() / 1000, " s"); shown = -1.0
		if every == 0: at.pop_front()
		if (every == 0 and at.is_empty()) or (every > 0 and sv.clock.t - start > to_):
			scenes.remove_at(0)
			if scenes.is_empty(): quit(); return true
			for i in Bubbles.SLOTS: bub.multimesh.set_instance_transform(i, Transform3D(Basis(), Vector3.ZERO))
			_open(); _aim(); n = 0
	# between the pictures asked for nothing is drawn (software renderer). Needs --fixed-fps; two frames are drawn for each picture
	var ahead: float = (at[0] if every == 0 else from_ + n * every / 60.0) - (sv.clock.t - start)
	_drawn(ahead < 1.5 / 60.0)
	_feed(sv.clock.t, sv.clock.dt); sv.clock.t += sv.clock.dt; step_ += 1
	var mat := bub.material_override as ShaderMaterial; mat.set_shader_parameter("now", sv.clock.t - bub.epoch); mat.set_shader_parameter("drift_now", Vector3.ZERO)
	if ahead < 0.5 / 60.0: shown = sv.clock.t
	return false
