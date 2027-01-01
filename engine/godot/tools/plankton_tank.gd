## Swirl tank (29 Dec 2026): one tail in black water, in 15 seconds: for shaping the plankton's swirls without the whole game. Picture: /tmp/swirl.png
## Run: xvfb-run -a -s '-screen 0 1280x1024x24' godot --path . --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 -s res://tools/plankton_tank.gd
extends SceneTree
var FILM := OS.get_environment("FILM"); var k := 0      # FILM=dir: two seconds, 60 pictures
var p; var cam: Camera3D; var t := 0.0; var n := 0
func _initialize() -> void:
	Engine.physics_ticks_per_second = 60; root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(1280, 720)
	SeaTouch.declare_globals()
	Plankton.CELL = 0.2; p = Plankton.new(); p.water_y = 50.0; root.add_child(p); p.parts_fn["one"] = _parts; p.lux = func() -> float: return 0.0
	cam = Camera3D.new(); root.add_child(cam); cam.global_position = Vector3(0, 0, 6.5); cam.fov = 55; cam.make_current()
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color(0.0, 0.005, 0.02); e.background_intensity = 0.0; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR; e.tonemap_exposure = 1.0; cam.environment = e; cam.compositor = Compositor.new();
func _at(k: float) -> Vector3: var x := (-6.0 + 6.0 * t if FILM == "" else -4.5 + 3.6 * t) - k * 2.6; return Vector3(x, 0.26 * k * k * sin(TAU * 2.2 * t - 4.0 * k), 0)
func _parts() -> Array:
	var o := []
	for i in 6: o.append([_at(i / 6.0), _at((i + 1) / 6.0), [0.12, 0.25, 0.27, 0.2, 0.12, 0.07][i]])
	return o
func _physics_process(dt: float) -> bool: t += dt; return false
func _process(_d: float) -> bool:
	root.size = Vector2i(1280, 720); p.join(cam.compositor)
	if FILM != "": 
		k += 1; if t > 0.5 and k % 2 == 0 and n < 60: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [FILM, n], 0.95); n += 1
		return n >= 60
	if t > 1.65: n += 1
	if n == 3: root.get_texture().get_image().save_png("/tmp/swirl.png"); print("size ", root.size, " rings ", p._rings.size(), " ", p._rings.map(func(q): return [q[0].snapped(Vector3.ONE*.1), "%.2f" % q[2]]).slice(0, 5))
	return n >= 3
