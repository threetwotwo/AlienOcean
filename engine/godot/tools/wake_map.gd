## The touched water from straight above, without a sea, in seconds (white water, 2 Jan 2027): what a swimmer of 14 parts leaves in the pool's two smaller squares at each SPEED. White = foam, green = air under the surface, grey = how far the boil lifts it.
##   RAFT=1 a bed of foam lies before her.   OUT=/tmp/w.png SPEEDS=0.8,1.6,3.4,5 SECS=3.5 TURN=degrees a second STEP=30 (pictures a second).   xvfb-run godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/wake_map.gd
extends SceneTree
const LIE := [[0.10, 0.0], [-0.14, 0.0], [-0.34, 0.0], [-0.55, 0.0], [-0.72, 0.08], [-0.95, 0.08], [-1.20, 0.08], [-0.72, -0.08], [-0.95, -0.08], [-1.20, -0.08], [-0.05, 0.28], [0.12, 0.40], [-0.05, -0.28], [0.12, -0.40]]      # of each part: ahead of her neck, to her side
const DEEP := [0.02, -0.12, -0.18, -0.20, -0.20, -0.22, -0.18, -0.20, -0.22, -0.18, -0.08, -0.08, -0.08, -0.08]
## her 14 parts as she lies along the top, kicking: x = where her neck is, w = her way (island), v her speed
static func lie(x: Vector2, w: Vector2, v: float, t: float) -> PackedVector3Array:
	var s := Vector2(-w.y, w.x); var p := PackedVector3Array()
	for i in LIE.size():
		var k := 0.10 * sin(TAU * 1.9 * t + (PI if i > 7 else 0.0)) * clampf(v, 0.0, 1.0) if i in [5, 6, 8, 9] else 0.0; var q := x + w * float(LIE[i][0]) + s * float(LIE[i][1]); p.append(Vector3(q.x, float(DEEP[i]) + k, -q.y))
	return p
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var touch: SeaTouch; var speeds: PackedFloat64Array; var run := -1; var t := 0.0; var wait := 3; var pics: Array = []; var x := Vector2.ZERO; var yaw := 0.0
func _initialize() -> void:
	WhiteWater.declare_globals(); for n in ["sea_here", "sea_here_tilt"]: RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	speeds = _env("SPEEDS", "0.8,1.6,3.4,5").split_floats(","); var c := Camera3D.new(); root.add_child(c); c.current = true; root.size = Vector2i(64, 64); touch = SeaTouch.new(); root.add_child(touch); touch.set_process(false)
	var l := _env("LAW", ""); if l != "": var q := l.split_floats(","); touch.pool.law = Vector4(q[0], q[1], q[2], q[3])
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; touch.set_process(false); return false
	if run < 0 or t > float(_env("SECS", "3.5")):
		if run >= 0: _shot()
		run += 1; if run >= speeds.size(): _save(); quit(); return true
		t = 0.0; x = Vector2.ZERO; yaw = 0.0; touch._bodies.clear(); touch.pool.fresh = true; touch.until = -INF
	var hz := float(_env("STEP", "30")); var dt := 1.0 / hz; var v: float = speeds[run] * smoothstep(0.3, 1.0, t); yaw += deg_to_rad(float(_env("TURN", "0"))) * dt; var w := Vector2(cos(yaw), sin(yaw)); x += w * v * dt; var p := lie(x, w, v, t)
	if _env("RAFT", "") != "" and t < 0.25: for k in 40: touch.pool.whiten(Vector3(1.2 + 0.3 * (k % 8), 0, 0.3 * (k / 8 - 2)), 0.16, 0.25)      # RAFT=1: a bed of foam lies in her way: does it part?
	root.get_camera_3d().position = Vector3(x.x, 2.0, -x.y)
	touch.move("girl", p, PackedFloat32Array(SeaTouch.HER_R), PackedFloat32Array(SeaTouch.HER_V), dt, t, func(_a: float, _b: float) -> float: return 0.0); touch.tick(dt, t); touch.flush(); t += dt
	return false
func _shot() -> void:
	for l in 3:
		var f := touch.pool.read("white", l); var h := touch.pool.read("top", l); var im := Image.create(256, 256, false, Image.FORMAT_RGB8); var L: float = TouchPool.SIZE[l]; var m: Vector2 = touch.pool.middle[l]; var most := 0.0; var sum := 0.0; var up := Vector2.ZERO; var mid := Vector2(x.x, x.y)
		for j in 256:
			for i in 256:
				var q := Vector2i(posmod(floori((m.x / L + (i + 0.5) / 256.0 - 0.5) * 256.0), 256), posmod(floori((m.y / L + (j + 0.5) / 256.0 - 0.5) * 256.0), 256)); var o: int = (q.y * 256 + q.x) * 4; var c := clampf(f[o], 0.0, 1.0); var a := clampf(h[o + 3], 0.0, 1.0) * (1.0 - c); var g := 0.25 + 3.0 * h[o]; sum += f[o] / 65536.0; most = maxf(most, f[o]); var side := absf(m.y + ((j + 0.5) / 256.0 - 0.5) * L - mid.y); if side > 0.6 and side < 1.6: up = Vector2(minf(up.x, h[o]), maxf(up.y, h[o]))
				im.set_pixel(i, 255 - j, Color(maxf(c, 0.05 + 0.25 * g * (1.0 - c)), maxf(c, 0.10 + 0.25 * g + 0.55 * a), maxf(c, 0.28 + 0.25 * g + 0.25 * a)))
		print("WAKE MAP %.1f m/s, square %d: foam %.1f %% of it, the thickest %.2f, beside her the water stands from %.1f to %.1f cm" % [speeds[run], l, 100.0 * sum, most, 100.0 * up.x, 100.0 * up.y]); if l > 1: continue
		im.resize(512, 512, Image.INTERPOLATE_NEAREST); pics.append(im)
func _save() -> void:
	var all := Image.create(512 * speeds.size(), 1024, false, Image.FORMAT_RGB8); for i in pics.size(): all.blit_rect(pics[i], Rect2i(0, 0, 512, 512), Vector2i(512 * (i / 2), 512 * (i % 2)))
	all.save_png(_env("OUT", "/tmp/w.png"))
