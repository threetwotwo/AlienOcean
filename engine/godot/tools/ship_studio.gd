## The ship in a picture that waits for orders (thread "Design and build the ships", 1 Jan 2027): one start, then about five seconds a picture, each with its own view, hour, settings and shaders. tools/ship_look.gd starts anew for every try (two minutes).
## ORD=dir holds 0.json, 1.json ...; they are carried out in turn, the picture goes to OUT/<out>.png. {"quit":1} ends it, and so does half an hour without orders.
##   {"out": name, "view": a view of ship_look.gd, or "cam": [[x,y,z],[x,y,z]] = eye and aim in the ship's own axes, "fov": degrees, "scars": knocks as in SCARS of ship_look.gd (a new coat first), "wait": pictures drawn before it is kept (5; after a new hour 14), "hour": 18.2, "lamps": true,
##    "set": {"hull"|"shell"|"glass"|"within"|a name in VesselRig.mats: {setting: number or list}}, "reload": ["res://look/x.gdshader"] = read again what you just changed, "code": {"res://look/x.gdshader": "/tmp/old.gdshader"} = this text instead,
##    "skin": dir = the paint sheets small_sub_{0,1}_{n,m}.png from there (tools/small_sub/repaint.py), "glob": {global setting: value}, "do": an expression with v (the ship) and g (the game)}
## Two of them side by side, one in a copy of the main version, give before and after from the same places. SETTLE=2 s of play before the first. ROCKS, PLACE, SUB, HOUR, W, HH as in ship_look.gd.
## Run: ORD=/tmp/o OUT=/tmp/p AT=9999:q34 SEAT=0 HOUR=11 GALLIVM_PERF=no_aos_sampling AO_GIRL_BODY=girl xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 10 -s res://tools/ship_studio.gd
extends "res://tools/ship_look.gd"
var ord := _env("ORD", "/tmp/studio/ord"); var k_ := 0; var now_ := {}; var left := -1; var born := Time.get_ticks_msec(); var v_view := "q34"; var v_cam := []; var v_fov := 0.0; var settled := false; var idle := 0
func _see() -> void:
	if v == null: return
	var e: bool = v_view == "eyes" and v_cam.is_empty()
	if (own == "eyes") != e: own = v_view; g.cam.request("first_person" if e else "swim")
	_aim(v_view)
	if not v_cam.is_empty(): var f: Transform3D = eye.sub(v); cam.look_at_from_position(f * Vector3(v_cam[0][0], v_cam[0][1], v_cam[0][2]), f * Vector3(v_cam[1][0], v_cam[1][1], v_cam[1][2]))
	if v_fov > 0.0: g.world_root.set_fov(v_fov)
func _mats(k: String) -> Array:
	match k:
		"hull": return [v.mats.hull, v.mats.hull1, v.mats.hull2]
		"shell": return [v.mats.shell, v.mats.way]
		"glass": return [v.mats.glass]
		"within": return [v.mats.glass.next_pass]
		_: return [v.mats[k]] if v.mats.has(k) else []
func _val(x): return Vector4(x[0], x[1], x[2], x[3]) if x is Array and x.size() == 4 else Vector3(x[0], x[1], x[2]) if x is Array and x.size() == 3 else Vector2(x[0], x[1]) if x is Array else x
func _process(_d: float) -> bool:
	frame += 1
	if not ready_ or t < float(_env("SETTLE", "2.0")): RenderingServer.render_loop_enabled = false; return false
	if not settled: settled = true; print("STUDIO ready after %d s" % ((Time.get_ticks_msec() - born) / 1000))
	if left > 0:
		left -= 1
		if left == 0: root.get_texture().get_image().save_png("%s/%s.png" % [out, now_.out]); print("STUDIO made %s, %d s" % [now_.out, (Time.get_ticks_msec() - born) / 1000]); left = -1
		return false
	var p := "%s/%d.json" % [ord, k_]
	if not FileAccess.file_exists(p):
		RenderingServer.render_loop_enabled = false; OS.delay_msec(200); idle += 1
		if idle > 9000: print("STUDIO: no orders for half an hour"); quit(); return true
		return false
	idle = 0; var o = JSON.parse_string(FileAccess.get_file_as_string(p))
	if o == null: OS.delay_msec(100); return false
	k_ += 1; now_ = o
	if o.has("quit"): print("STUDIO ends"); quit(); return true
	for r in o.get("reload", []):
		if r.ends_with("inc"): ResourceLoader.load(r, "", ResourceLoader.CACHE_MODE_REPLACE); continue
		var s: Shader = load(r); s.code = ""; s.code = FileAccess.get_file_as_string(r)
	for r in o.get("code", {}): var s2: Shader = load(r); s2.code = ""; s2.code = FileAccess.get_file_as_string(o.code[r])
	for k in o.get("set", {}): for m in _mats(k): for q in o.set[k]: m.set_shader_parameter(q, _val(o.set[k][q]))
	if o.has("skin"):
		for lod in 2:
			for q in [["tex_skin", "n"], ["tex_mark", "m"]]:
				var f_ := "%s/small_sub_%d_%s.png" % [o.skin, lod, q[1]]
				if not FileAccess.file_exists(f_): continue
				var im := Image.load_from_file(f_); im.generate_mipmaps(); [v.mats.hull, v.mats.hull1][lod].set_shader_parameter(q[0], ImageTexture.create_from_image(im))
	if o.has("do"): var ex_ := Expression.new(); ex_.parse(o.do, ["s", "v", "g"]); print("DID ", ex_.execute([self, v, g], self))
	for q in o.get("glob", {}): RenderingServer.global_shader_parameter_set(q, _val(o.glob[q]))
	if o.has("lamps"): v.lamps_on = o.lamps
	if o.has("scars"): _knock(o.scars)
	if o.has("hour"): g.world_root.hours = floorf(g.world_root.hours / 24.0) * 24.0 + float(o.hour); g.clock.set_hours(g.world_root.hours); g._applied_hours = -99.0
	v_view = o.get("view", v_view); v_cam = o.get("cam", []); v_fov = float(o.get("fov", 0.0))
	RenderingServer.render_loop_enabled = true; left = int(o.get("wait", 5)); return false
