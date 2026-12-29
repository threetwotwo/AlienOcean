## Night look 0.1.0 (sky thread, 29 Dec 2026): the night sky alone, no sea and no ground, so a picture takes seconds instead of minutes: stars, figures, Milky Way, moons, clouds, through the game's own eye and film.
## MOODS=moon_night,"at:87.0"   a mood, or the plain sky at an hour of the clock (days of 24 h)     VIEWS="frame,moon,high,milky,back,az:elev:fov"   az = degrees from the brighter moon
## EYE=-3 = from that many metres over (under) the water   OUT=dir  W=1600 HH=900   FILM=60 = so many pictures of the first view, 15 a second (twinkle)   STARS="milky=2" FILMSET="photo_sky=1" = the mood's stars and the night's film tried   PUSH="star_colour=0.8,milky_way=3" = numbers of the sky's program tried without touching it
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/sky/night_look.gd
extends SceneTree
const VIEWS := {"frame": [0.0, 12.0, 70.0], "moon": [0.01, 0.0, 14.0], "high": [40.0, 62.0, 85.0], "back": [180.0, 25.0, 75.0]}
var w: WorldRoot; var cam := Camera3D.new(); var shots := []; var at := -1; var wait := 3; var pics := 0
static func _e(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; root.size = Vector2i(int(_e("W", "1920")), int(_e("HH", "1080"))); root.use_taa = true
	w = WorldRoot.new(); w.tide_on = false; root.add_child(w); root.add_child(cam); w.attach_camera(cam)
	for m in _e("MOODS", "moon_night").split(","): for v in _e("VIEWS", "frame,moon,high,milky").split(","): shots.append([m, v])
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if at >= 0:
		root.get_texture().get_image().save_png("%s/%s_%s%s.png" % [_e("OUT", "/tmp"), shots[at][0].replace(":", ""), shots[at][1].replace(":", "_"), "" if _e("FILM", "") == "" else "_%03d" % pics]); pics += 1
		if pics < int(_e("FILM", "0")): return false
		pics = 0
	at += 1
	if at >= shots.size(): quit(); return true
	var m: String = shots[at][0]; var v: String = shots[at][1]
	if at == 0 or shots[at - 1][0] != m:
		if m.begins_with("at:"): w.set_sky_mood("", false); w.hours = float(m.trim_prefix("at:"))
		else: w.hours = 24.0 * SkyClock.START_DAY; w.set_sky_mood(m)      # (its own night: "day" in moods.json)
	w.apply(w.water.level + 1.8)
	var st := w.state; var moon := WorldRoot.to_godot(st.sun.dir if st.sun.elev > -14.0 else st.B.dir if st.B.elev > st.A.elev else st.A.dir);      # (by day the sun)
	var c: Array = VIEWS.get(v, [0.0, 0.0, 70.0]).duplicate(); if v == "frame": c[1] = float(w.sky_mood.get("look_up", c[1])); c[2] = float(w.sky_mood.get("lens", c[2]))
	var az := atan2(moon.z, moon.x); var el: float = c[1]
	if v == "frame": az += deg_to_rad(float(w.sky_mood.get("view", 28.0)))
	elif v == "moon": el = rad_to_deg(asin(moon.y))
	elif v == "milky":      # where the band stands highest over the sea
		var best := -2.0; var n: Vector3 = st.frame[1]; var turn := -deg_to_rad(fmod(rad_to_deg(TAU * (float(st.days) - 0.5)), 360.0)); var pole := Vector3(0.46, -0.30, 0.83).normalized(); var core := (Vector3(1, .4, 0) - pole * Vector3(1, .4, 0).dot(pole)).normalized()
		for i in 72:
			var g := core.rotated(pole, TAU * i / 72.0).rotated(n, turn); var gg := WorldRoot.to_godot(g); var score := (1.0 if i < 8 or i > 64 else 0.4) * smoothstep(0.0, 0.5, gg.y)
			if score > best: best = score; az = atan2(gg.z, gg.x); el = clampf(rad_to_deg(asin(gg.y)), 12.0, 60.0)
		print("MILKY best ", best, " az ", rad_to_deg(az - atan2(moon.z, moon.x)), " elev ", el)
	elif ":" in v: var q := v.split(":"); az += deg_to_rad(float(q[0])); el = float(q[1]); c = [0, 0, float(q[2])]
	else: az += deg_to_rad(c[0])
	el = deg_to_rad(el); var from := Vector3(0, w.water.level + float(_e("EYE", "1.8")), 0); var to := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
	cam.look_at_from_position(from, from + to, Vector3.UP); w.set_fov(c[2]); w.apply(from.y); w.view_adapt(to.y, 9.0, w.water.level - from.y, -1.0, to)
	for kv in _e("PUSH", "").split(",", false): var q := kv.split("="); w.sky_mat.set_shader_parameter(q[0], float(q[1]))
	for kv in _e("FILMSET", "").split(",", false): var q := kv.split("="); w.agx_fx.set(q[0], float(q[1]))
	for kv in _e("STARS", "").split(",", false): var q := kv.split("="); w.sky_mood.stars[q[0]] = float(q[1])
	if _e("STARS", "") + _e("FILMSET", "") != "": w.apply(from.y)
	for a in _e("ASK", "").split(",", false):      # where in the sky's own axes a place of this picture lies: "az:elev" from the brighter moon, for figures.json
		var q := a.split(":"); var z := atan2(moon.z, moon.x) + deg_to_rad(float(q[0])); var e := deg_to_rad(float(q[1])); var ax: Basis = st.sky
		var d := ax.inverse() * Vector3(cos(z) * cos(e), sin(e), sin(z) * cos(e)); var up := ax.inverse() * Vector3.UP; print("ASK ", a, " at [%.3f, %.3f, %.3f] up [%.3f, %.3f, %.3f]" % [d.x, d.y, d.z, up.x, up.y, up.z])
	print("NIGHT ", shots[at], " sun ", snappedf(st.sun.elev, .1), " A ", snappedf(st.A.elev, .1), " B ", snappedf(st.B.elev, .1), " site ", snappedf(st.total, .0001), " lux, eye ", w.exposure, " ", Time.get_ticks_msec() / 1000, " s")
	wait = 12
	return false
