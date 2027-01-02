## Bubbles on the girl 1.0.0 (bubble thread, 27 Dec 2026): tools/girl_film.gd with the game's bubbles: her breath, kicks and jets over plain sand, a picture in about a minute.
## ROOF=1.2: a rough roof of rock so many m over her head, to see what her air does under it (adapters/godot/roof_air.gd); CAM=roof looks up along it, CAM=pool stands under its fullest pool. CAM=air: from over the water.
## Env as tools/girl_film.gd (OUT W HH FROM TO EVERY HOURS CAM), and AT="4.0,4.4" saves only these seconds; HANG=1 she hangs still; DIVE=1 she comes up for air and dives again at DOWN (6 s), LEAP=1 with a leap out of the water; JET=1 she swims, then jets from 1.5 s to OFF (4). Needs --fixed-fps 60.
extends "res://tools/girl_film.gd"
const Lab := preload("res://tools/bubble_lab.gd")
class Air extends Lab.Services:
	func water_y(_x: float, _z: float) -> float: return 0.0      # this film's sea lies at 0
var touch: SeaTouch = null; var bub: Bubbles; var sv := Air.new(); var at: Array = []
func _initialize() -> void:
	super._initialize(); wr.water.level = 0.0      # (the drawn sea stood 2.4 m over the one she swims in until 28 Dec 2026)
	bub = Bubbles.new(); root.add_child(bub); sv.water = sv; bub.services = sv; bub.girl = rig; rig.body._env_dict["on_splash"] = bub._on_splash
	if SeaTouch.ON: touch = SeaTouch.new(); root.add_child(touch)
	if SeaTouch.CLOUD: wr._surface.add_child(SprayParcels.new(wr._surface.fft))      # AO_SPLASH_CLOUD=1: the storm's cloud foam and flown spray for her too
	for s in _env("AT", "").split(",", false): at.append(float(s))
	if not at.is_empty(): to_ = 1e9
## a slab as rough as cave rock: 0.10 m of relief to the metre, growing as length^0.8 (arXiv 2611.12895)
var roof_y := 0.0; var air_at := Vector3.INF
func _roof_over(h: float) -> void:
	roof_y = h; var no := FastNoiseLite.new(); no.seed = 5; no.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; no.fractal_octaves = 5; no.fractal_gain = 0.5; no.frequency = 0.35
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var c := rig.centre(); var k := 110; var w := 9.0
	for i in k + 1:
		for j in k + 1: var x := (float(i) / k - 0.5) * w; var z := (float(j) / k - 0.5) * w; st.add_vertex(Vector3(c.x + x, h + 0.55 * no.get_noise_2d(x * 1.6, z * 1.6) + 0.02 * x, c.z + z))
	for i in k:
		for j in k: var a := i * (k + 1) + j; for q in [a, a + 1, a + k + 1, a + 1, a + k + 2, a + k + 1]: st.add_index(q)
	st.generate_normals(); var m := st.commit(); var mi := MeshInstance3D.new(); mi.mesh = m; var mat := StandardMaterial3D.new(); mat.albedo_color = Color(0.42, 0.36, 0.30); mat.roughness = 0.95; var nt := NoiseTexture2D.new(); nt.seamless = true; nt.noise = FastNoiseLite.new(); nt.noise.frequency = 0.02; var gr := Gradient.new(); gr.set_color(0, Color(0.45, 0.42, 0.40)); gr.set_color(1, Color(1.6, 1.5, 1.4)); nt.color_ramp = gr; mat.albedo_texture = nt; mat.uv1_triplanar = true; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mi.material_override = mat; root.add_child(mi)
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var sh := m.create_trimesh_shape(); sh.backface_collision = true; cs.shape = sh; b.add_child(cs); root.add_child(b); var li := OmniLight3D.new(); li.position = Vector3(c.x + 1.2, h - 1.6, c.z + 1.0); li.omni_range = 7.0; li.light_energy = float(_env("LAMP", "2")); root.add_child(li); sv.world = preload("res://adapters/godot/world_query.gd").new(root.get_world_3d())
func _input_at(s: float):
	if _env("JET", "") == "1": var j = Packet.new(); j.cam_yaw = yaw; j.move = Vector2(0, 1.0 if s > 0.3 else 0.0); j.thrust = 1.0 if s > 1.5 and s < float(_env("OFF", "4")) else 0.0; return j
	if _env("DIVE", "") == "1":      # up to the surface, a breath with her head in the air, then down again from DOWN (6 s)
		var v = Packet.new(); v.cam_yaw = yaw; var down := float(_env("DOWN", "6")); v.ascend = s > 0.2 and s < down; v.thrust = float(_env("HARD", "1")) if s < down and _env("LEAP", "") == "1" else 0.0; v.cam_pitch = -0.7 if s > down else 0.0; v.move = Vector2(0, 1.0 if s > down else 0.0); v.descend_amount = 0.6 if s > down else 0.0; return v
	if _env("HANG", "") != "1": return super._input_at(s)
	var k = Packet.new(); k.cam_yaw = yaw; return k
func _physics_process(dt: float) -> bool:
	if wait > 0: return false
	super._physics_process(dt); sv.clock.t = t
	if roof_y == 0.0 and _env("ROOF", "") != "" and not rig.pose.is_empty(): _roof_over(rig.pose.headMat.origin.y + float(_env("ROOF", "")))
	if touch != null and not rig.pose.is_empty(): touch.her(rig.pose, dt, t, sv.water_y); touch.tick(dt, t)
	bub.plug_tick(dt, sv)
	if _env("HEIGHTS", "") != "" and not rig.pose.is_empty():      # when does she break the surface, and how fast
		var o: Vector3 = rig.pose.headMat.origin
		if int(t * 60.0) % 6 == 0: print("BUBBLE LAB t %.2f head %.2f over the water, %.2f m/s, rows %d" % [t, o.y - sv.water_y(o.x, o.z), (o.y - was_y) / dt, touch.thrown if touch != null else 0])
		was_y = o.y
	return false
var was_y := 0.0
func _process(d: float) -> bool:
	if wait > 0: root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "720"))); return super._process(d)
	if at.is_empty(): return super._process(d)
	if rig.pose.is_empty(): return false
	if t >= at[0] + 0.5 / 60.0:
		root.get_texture().get_image().save_png("%s/g%04d.png" % [_env("OUT", "/tmp/girl"), n]); if _env("WHERE", "") != "": print("BUBBLE LAB where head ", rig.pose.headMat.origin, " jets ", bub.girl.mq.skin_body.pack.nozzles(), " lens ", cam.global_position, " newest ", bub.newest(700).filter(func(r): return r[3].g > 1.5).map(func(r): var tau := 0.28; var a: float = t - r[2]; var q: Vector3 = r[0] + r[1] * tau * (1.0 - exp(-a / tau)); return [Vector2i(cam.unproject_position(q)), snappedf(a, 0.01), snappedf(cam.global_position.distance_to(q), 0.01), snappedf(r[4], 0.001), snappedf(r[3].a, 0.01), snappedf(r[3].b, 0.01)]))
		print("BUBBLE LAB pools ", bub.roof.pools.map(func(q): return [q.top.snappedf(0.01), snappedf(q.deep, 0.001), snappedf(q.area, 0.001), q.lip]), " under way ", bub.roof.due.size()); print("BUBBLE LAB girl t ", snappedf(t, 0.01), " head ", snappedf(rig.pose.headMat.origin.y, 0.01), " holds ", bub.held.held, "/", bub.held.n, " exhales ", rig.brig.underwater_exhales, " ", bub.births); n += 1; at.pop_front()
		if at.is_empty(): quit(); return true
	rig.draw(1.0); _drawn(t >= at[0] - float(_env("LEAD", "1.6")) / 60.0)      # what is not saved is not drawn
	var c := rig.centre()
	if _env("CAM", "") in ["roof", "pool"]:
		var aim := Vector3(c.x, roof_y, c.z)
		for q in bub.roof.pools: if q.deep > 0.012 and _env("CAM", "") == "pool": aim = q.top; break
		cam.look_at_from_position(aim + (Vector3(1.9, -1.0, 1.6) if _env("CAM", "") == "roof" else Vector3(0.7, -0.75, 0.5)), aim, Vector3.UP); wr.set_fov(62.0); wr.apply(cam.global_position.y)
	elif _env("CAM", "") == "air":      # a lens that stays over the water, behind the place where she comes up, looking down at it (EYE=m over the level)
		if air_at == Vector3.INF: air_at = Vector3(c.x, 0, c.z)
		var over := float(_env("EYE", "1.3")); var back := Basis(Vector3.UP, yaw + deg_to_rad(float(_env("SWING", "0")))) * Vector3(0.5, 0, float(_env("BACK", str(over * 1.25))));      # (SWING degrees round her, BACK m away)
		cam.look_at_from_position(air_at + back + Vector3(0, over, 0), air_at + Vector3(0, float(_env("LOOK", "-0.25")), 0), Vector3.UP); wr.set_fov(50.0); wr.apply(cam.global_position.y)
	elif _env("CAM", "q").begins_with("head"):
		var h: Transform3D = rig.pose.headMat; var o: Vector3 = {"headq": Vector3(-0.5, 0.1, -0.95), "headside": Vector3(1.15, 0.1, 0), "headback": Vector3(-0.5, 0.35, 1.0), "headfront": Vector3(0, 0.05, -1.1)}[_env("CAM", "q")]
		var a := h * Vector3(0, 0.12, 0); cam.look_at_from_position(a + h.basis.orthonormalized() * o, a, h.basis.y); wr.set_fov(34.0); wr.apply(cam.global_position.y)
	elif gcam != null: cam.global_transform = gcam.global_transform; wr.set_fov(gcam.fov); wr.apply(cam.global_position.y)
	else: _aim(_env("CAM", "q"), c - Vector3(0, 0.82, 0), rig.body.motor.facing_yaw)
	return false
