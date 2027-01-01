## Meadow film 0.1.0 (thread "Make the grass react to her", 29 Dec 2026): the lagoon's garden meadow on open sand with the real girl, water and light, and nothing else, so a picture
## takes a second or two and three gigabytes where the whole lagoon takes thirteen. For how the grass moves; the last look is in the lagoon itself.
## xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 60 -s res://tools/lagoon_dress/meadow_film.gd -- orders.json     (AO_GIRL_BODY=girl)
## orders: [{"out": folder, "way": [[x, z], ...], "along": "with" | "against" | "across" (instead of way: over the middle of the bed, by how the leaves lie), "pace": 0.45, "skim": 0.42 (m, her middle over the
##   tops), "stir": 1 (0 = as until 29 Dec), "push": [WIDE, LEAD_M, WASH, spread] of the water she moves, "take": [[from s, to s], ...], "every": 2 (ticks a picture), "eye": "hers" | [side, front, up, look up] (from beside her) | {"at": [x, y, z], "to": [x, y, z]}, "fov": 45, "size": [960, 540]}]
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
var g: GameRoot; var orders := []; var o := {}; var n := -1; var k := 0; var eye: Camera3D; var saved := 0; var way := PackedVector2Array(); var turn_ := Vector2.ZERO; var hgt := 0.0; var at_ := Vector3.ZERO; var hd := 0.0; var wait := 0
const MID := Vector2(-2.6, 6.8)
func _initialize() -> void:
	Engine.physics_ticks_per_second = 60; orders = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0])); root.size = Vector2i(960, 540); _start.call_deferred()
func _start() -> void:
	g = GameRoot.new(); g.schools = []; g.spawn_swim = true; g.spawn_feet = Vector3(-2.6, 0.9, 13.0); g.input_source = _pad; root.add_child(g)
	for nm: String in (JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/seagrass_meadow.json")).tiles as Dictionary):
		if not nm.begins_with("LG_seagrass_m2"): continue
		var m := MeshInstance3D.new(); m.name = nm; var b := BoxMesh.new(); b.size = Vector3.ONE * 0.01; m.mesh = b; g.lagoon.add_child(m)
	eye = Camera3D.new(); eye.near = 0.05; eye.far = 400.0; root.add_child(eye)
	for i in 4: await physics_frame
	g.adopt_grass(); _kinds(); _far(); eye.attributes = g.cam.attributes; eye.environment = g.cam.environment; eye.cull_mask = g.cam.cull_mask; print("F ready ", Time.get_ticks_msec() / 1000, " comb ", g.grass.comb, " ", g.grass.stats); wait = 20
func _far() -> void:      # AO_FILM_BEDS = a file of grow_meadow.py --ground: the thickest of the outer meadows (39, 1) laid at (0, -12)
	var p := OS.get_environment("AO_FILM_BEDS")
	if p != "": OS.set_environment("AO_MEADOW_BEDS", "1"); print("F beds ", g.grass.open_beds(Transform3D(Basis(), Vector3(-39, 0, -13)), "", p))
func _kinds() -> void:      # AO_FILM_KINDS = a file of grow_kinds.py: patches of the other kinds of grass beside the meadow
	var f := OS.get_environment("AO_FILM_KINDS"); if f == "": return
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(f)).patches: g.grass.plant(p.kind, p.name, p.leaves, Transform3D(Basis(), Vector3(p.at[0], 0.0, p.at[1])))
	g.grass.set_stir(true)
func _pad(_t: float):
	var inp = Packet.new(); if n < 20 or k >= way.size(): return inp
	var c: Vector3 = g.girl.centre(); var q := Vector2(c.x, c.z)
	while k < way.size() - 1 and q.distance_to(way[k]) < 1.0: k += 1
	var to := way[k] - q; var d := Vector3(to.x, 0, to.y).limit_length(3.0); var flo := 0.45
	for p: Vector3 in [c, c + d.normalized() * 0.8]: var top: Dictionary = g.grass.grass_top(p, 0.4); if not top.is_empty() and top.share > 0.12: flo = maxf(flo, top.y)
	hgt = lerpf(hgt, flo, 0.05) if hgt != 0.0 else flo; d.y = clampf(hgt + float(o.get("skim", 0.42)) - c.y, -1.2, 1.2)
	var e := Vector2(wrapf(atan2(-d.x, -d.z) - g.cam.yaw, -PI, PI), atan2(d.y, Vector2(d.x, d.z).length()) - g.cam.pitch)
	turn_ = turn_.lerp((e * 2.0).limit_length(1.2), 0.08); inp.look = turn_ * Vector2(-1, 1); inp.move = Vector2(0, float(o.get("pace", 0.45))); return inp
func _save() -> void: root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [o.out, saved], 0.93); saved += 1
func _in(s: float, early := 0.0) -> bool:
	for w: Array in o.take: if s >= w[0] - early and s < w[1]: return true
	return false
func _process(_d: float) -> bool:
	if wait > 0: wait -= 1; return false
	if g == null or g.grass == null: return false
	if n < 0:
		if orders.is_empty(): print("F all done ", Time.get_ticks_msec() / 1000); return true
		o = orders.pop_front(); n = 0; k = 1; saved = 0; hgt = 0.0; turn_ = Vector2.ZERO; DirAccess.make_dir_recursive_absolute(o.out); g.grass.set_stir(float(o.get("stir", 1)) > 0.0); for pk: String in o.get("par", {}): var pv = o.par[pk]; g.grass.material.set_shader_parameter(pk, Color(pv[0], pv[1], pv[2]) if pv is Array else pv)
		if o.has("push"): var u: Array = o.push; GrassField.WIDE = u[0]; GrassField.LEAD_M = u[1]; GrassField.WASH = u[2]; g.grass.sheet.spread = u[3]
		var c := g.grass.comb.normalized()
		if o.has("along"): var d := c if o.along == "with" else -c if o.along == "against" else Vector2(-c.y, c.x); o.way = [[MID.x - d.x * float(o.get("run", 5.5)), MID.y - d.y * float(o.get("run", 5.5))], [MID.x + d.x * 6.0, MID.y + d.y * 6.0]]
		way = PackedVector2Array(); for w: Array in o.way: way.append(Vector2(w[0], w[1]))
		eye.fov = float(o.get("fov", 45)); var z: Array = o.get("size", [960, 540]); root.size = Vector2i(z[0], z[1]); var b = g.girl.body; var to := way[1] - way[0]; b.global_position = Vector3(way[0].x, float(o.get("y0", 0.9)), way[0].y); b.velocity = Vector3.ZERO
		b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false; b.motor.swimmer.yaw = atan2(-to.x, -to.y); b.motor.swimmer.target_yaw = b.motor.swimmer.yaw; g.cam.core = g.cam.core.get_script().new(); g.cam.yaw = b.motor.swimmer.yaw; g.cam.pitch = 0.0
	n += 1; var s := n / 60.0; var c0: Vector3 = g.girl.centre(); var y0: float = g.girl.body.motor.swimmer.yaw; at_ = c0 if n < 3 else at_.lerp(c0, 0.12); hd = y0 if n < 3 else lerp_angle(hd, y0, 0.03); var fw := Vector3(-sin(hd), 0, -cos(hd)); var rt := Vector3(cos(hd), 0, -sin(hd)); var v: Variant = o.get("eye", "hers"); var mid := c0 * 0.6 + at_ * 0.4
	if v is Array: eye.global_position = mid + rt * v[0] + fw * v[1] + Vector3.UP * v[2]; eye.look_at(mid + fw * 0.25 + Vector3.UP * v[3]); eye.current = true
	elif v is Dictionary: eye.global_position = Vector3(v.at[0], v.at[1], v.at[2]); eye.look_at(Vector3(v.to[0], v.to[1], v.to[2])); eye.current = true
	else: g.cam.current = true
	RenderingServer.render_loop_enabled = _in(s, 0.4)
	if _in(s) and n % int(o.get("every", 2)) == 0: RenderingServer.frame_post_draw.connect(_save, CONNECT_ONE_SHOT)
	var end := 0.0; for w: Array in o.take: end = maxf(end, w[1])
	if n % 60 == 0: print("F %.0f s at %s, %.2f m/s, %.2f over the tops" % [s, c0.snapped(Vector3.ONE * 0.1), g.girl.body.motor.swimmer.vel.length(), c0.y - hgt])
	if s > end: print("F done ", o.out, " pictures ", saved, " at ", Time.get_ticks_msec() / 1000); n = -1
	return false
