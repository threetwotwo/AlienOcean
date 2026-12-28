## Sand film 0.1.0 (28 Dec 2026, sand thread): someone touches the sand on the calm lagoon's own floor (a copy: tools/stage.gd), filmed the same twice: AO_SAND_MARKS=1 the new sand, 0 today's.
##   SHOT=hands   the girl sinks to the sand, rests on her hands, swims off   SHOT=skim she jets low over it   SHOT=crab  a boxer crab walks to and fro, close   SHOT=ray  the grey ray lands, buries itself, lies still, bursts off
##   GENTLE=1 a gentle bank of sand under her, CALM=1 no swell, STAGE=x,z where, FROM= TO= seconds, EVERY=2 ticks (of 60 a second) to a picture, CAM="from x,y,z,to x,y,z,angle" round the spot, SAY=1 tells where her hands are
## Run: AO_GIRL_BODY=girl, as tools/stage.gd, --fixed-fps 60
extends "res://tools/sand_in_place.gd"
const Packet := preload("res://core/m01_input/input_packet.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
class Services:
	var clock := {"t": 0.0, "dt": 1.0 / 60.0, "paused": false}; var water = null; var world = null; var world_root = null
	func water_y(x: float, z: float) -> float: return water.water_y(x, z, clock.t)
class Calm:      # the same water without its swell: in the swell she never lies slowly enough for a hand to come down (limb_reflex TOUCH_V_ON)
	var of = null; var level: float:
		get: return of.level
	func water_y(x: float, z: float, t: float) -> float: return of.water_y(x, z, t)
	func current(_p: Vector3, _t: float) -> Vector3: return Vector3.ZERO
var her_water = null
var ray: BlockoutRay; var fall: SandFall; var _spent := 0; var _ticks := 0
var rig: ActorRig; var crab: ShellAnimal; var bub: Bubbles; var sv := Services.new(); var touch: SandTouch
func _run() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); root.use_taa = false; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; Engine.physics_ticks_per_second = 60
	var what := _env("STAGE", "21,10"); await _place(what); marks = SandMarks.new(); root.add_child(marks); await physics_frame; _join_all()
	var o := _open_sand(what.split_floats(","), float(_env("FREE", "0.7"))); print("SAND floor ", o)
	if o == Vector3.INF: quit(1); return
	if _env("GENTLE") != "": await _gentle(o)
	var shot := _env("SHOT", "hands"); sv.water = wr.water; her_water = wr.water
	if _env("CALM") != "": her_water = Calm.new(); her_water.of = wr.water
	sv.world = WorldQuery.new(root.world_3d, 1); bub = Bubbles.new(); root.add_child(bub); bub.services = sv; touch = SandTouch.new(marks, bub)
	if shot == "ray":
		fall = SandFall.new(); root.add_child(fall); fall.floor_y(o.y); ray = BlockoutRay.new(marks, fall, bub); root.add_child(ray)
	elif shot == "crab":
		cam.near = 0.02; crab = load("res://fish/boxer_crab.gd").new(); root.add_child(crab); crab.dress("", 1, 1.0); crab.ground = func(p: Vector3, _up): var f := marks.floor_at(p.x, p.z, p.y + 0.2); return Vector3(p.x, f[0], p.z) if not f.is_empty() else p
	else:
		rig = ActorRig.new(); root.add_child(rig); await physics_frame
		if _env("GENTLE") != "": o.y = marks.floor_at(o.x, o.z, o.y + 2.0, 6.0)[0]
		rig.spawn(o + Vector3(0, float(_env("HIGH", "0.5")), 0), true); bub.girl = rig; sv.world.exclude.append(rig.body.get_rid())
	var c := _env("CAM", "-1.3,0.75,-1.5,0,0.25,-0.1,42" if rig else "-0.12,0.62,1.15,-0.34,0.08,0,46" if ray else "0.1,0.16,0.30,0.02,0.01,0,34").split_floats(",")
	cam.look_at_from_position(o + Vector3(c[0], c[1], c[2]), o + Vector3(c[3], c[4], c[5]), Vector3.UP); wr.set_fov(c[6]); wr.apply(cam.global_position.y)
	var a := float(_env("FROM", "0")); var b := float(_env("TO", "6")); var every := int(_env("EVERY", "2")); var n := 0; var k := 0; var t := 0.0; var dt := 1.0 / 60.0
	while t < b:
		t = k * dt; k += 1; sv.clock.t = t
		if rig: rig.tick(dt, _pad(t), her_water, t); rig.draw(1.0); if SandMarks.ON: touch.girl(rig, dt, t)
		if crab: _walk(o, t, dt); if SandMarks.ON: touch.animal(crab, dt, t)
		if ray: _ray(o, t, dt); fall.tick(dt)
		bub.plug_tick(dt, sv); var us := Time.get_ticks_usec(); marks.tick(dt); marks._step(); _spent += Time.get_ticks_usec() - us; _ticks += 1
		if rig and _env("SAY") == "1" and k % 15 == 0: _say(o, t)
		if rig and _env("SAY") == "low" and k % 6 == 0: _low(o, t)
		var show := t >= a and k % every == 0; var seen := (t >= a - 0.1 and (every < 5 or k % every == 0 or k % every > every - 3)); root.disable_3d = not seen; wr.set_process(seen); var sea: FftSea = wr._surface.fft if is_instance_valid(wr._surface) else null
		if sea: sea.set_process(seen); if not seen: sea.time_s = fmod(sea.time_s + dt, SeaSpectrum.T_REPEAT)
		await process_frame
		if show and DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s/f%04d.jpg" % [_env("OUT"), n], 0.94); n += 1
	for key in marks.tiles: var im := marks.read(key); var lo := 0.0; var hi := 0.0; if im: for q in 65536: var v := im.get_pixel(q % 256, q / 256).r; lo = minf(lo, v); hi = maxf(hi, v); if q == 65535: print("SAND tile ", key, " low %.1f high %.1f" % [lo, hi], " touches ", marks.touches, " blocks ", marks.tiles[key].blocks.keys())
	print("SAND the game's side: %.3f ms a tick here" % (_spent / 1000.0 / maxi(_ticks, 1)))
	print("SAND film %d pictures, %.0f s, steps %d" % [n, Time.get_ticks_msec() / 1000.0, marks.steps]); quit()
## a gentle bank of the same sand laid over the lagoon's, 6 m wide with its edges under the floor: over steeper ground her hands do not come down
func _gentle(o: Vector3) -> void:
	var c := o + Vector3(0, 0, -2.0); var top := -INF
	for i in 25: for j in 25: var f := marks.floor_at(c.x + (i - 12) * 0.25, c.z + (j - 12) * 0.25, o.y + 2.0, 6.0); if not f.is_empty(): top = maxf(top, f[0])
	var mi := Lab.floor_piece(10.0, 0.14, 0.0); var a := mi.mesh.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size(): v[i].y = v[i].y * float(_env("GENTLE", "0.6")) - 0.9 * smoothstep(3.2, 5.0, Vector2(v[i].x, v[i].z).length())
	var st := SurfaceTool.new(); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = null; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); st.create_from(m, 0); st.generate_normals(); mi.mesh = st.commit()
	mi.position = Vector3(c.x, top + 0.04, c.z); mi.material_override = ground; root.add_child(mi); mi.create_trimesh_collision(); marks.join(mi, ground); await physics_frame; await physics_frame
	print("SAND gentle bank at ", mi.position, " over the floor by ", top + 0.04 - o.y)
func _say(o: Vector3, t: float) -> void:      # how far over the sand her palms, fingertips, toes and knees are, cm
	var g = rig.mq.skin_body; var xf: Transform3D = g.skel.global_transform; var out := []
	for b in ["hand_l", "middle_03_l", "hand_r", "middle_03_r", "ball_l", "ball_r", "calf_l", "calf_r"]: var h: Vector3 = (xf * g._pose(b)).origin; var f := marks.floor_at(h.x, h.z, h.y + 0.3); out.append("%s %.0f" % [b, (h.y - f[0]) * 100.0] if not f.is_empty() else b + " -")
	print("SAND t %.2f  at %s  %s" % [t, (rig.centre() - o).snappedf(0.01), " ".join(out)])
func _low(o: Vector3, t: float) -> void:      # what lies on the sand now, and how deep
	if marks.touching.size() > 0: print("LOW %.2f touches %d " % [t, marks.touches], marks.tiles.keys().map(func(k): return "%s%s%s" % [k, "T" if marks.tiles[k].touched else "", marks.tiles[k].seat.size()]), marks.touching.keys().map(func(w): return "%s %.1f mm" % [w, 1000.0 * (0.03 - marks.touching[w].mid)]))
func _pad(s: float):
	var k = Packet.new(); var off := float(_env("OFF", "9"))
	if _env("SHOT") == "skim": k.move = Vector2(0, 1.0 if s > 0.2 else 0.0); k.descend_amount = 0.6; k.cam_pitch = -0.12; k.thrust = 1.0 if s > 0.6 else 0.0; return k
	k.cam_pitch = lerpf(-0.3, 0.0, smoothstep(off, off + 1.0, s)); k.descend_amount = float(_env("DIVE", "0.2")) if s < off else 0.0; k.move = Vector2(0, 0.6) if s > off else Vector2.ZERO; k.thrust = 1.0 if s > off + 0.6 and _env("JET") != "" else 0.0; return k
func _walk(o: Vector3, t: float, dt: float) -> void:      # a crab goes sideways
	var x := -0.10 + 0.20 * (0.5 - 0.5 * cos(minf(t, 7.0) * 0.9)); crab.pose(crab.ground.call(o + Vector3(x, 0, 0.03 * sin(t * 0.5)), Vector3.UP), Vector3(0.12 * sin(t * 0.6), 0, 1), Vector3.UP, dt)
var _bang := false
func _ray(o: Vector3, t: float, dt: float) -> void:      # in low, down, a shake or two and it is under; still; and off
	var f := Vector3(-0.90, 0, 0.42).normalized(); var ground_y := func(p: Vector3) -> float: var q := marks.floor_at(p.x, p.z, o.y + 0.5, 1.5); return q[0] if not q.is_empty() else o.y
	var p := o; var pitch := 0.0; var roll := 0.0; var up := 0.0; var beat := 0.012; var pace := 1.0; var shake := 0.0
	if t < 1.8: var u := t / 1.8; p = o - f * 1.15 * pow(1.0 - u, 2.0); up = 0.22 * pow(1.0 - u, 1.5) + 0.004; pitch = -0.10 * sin(PI * u); beat = 0.030 * (1.0 - 0.6 * u); pace = 1.5
	elif t < 4.3: var u := (t - 1.8) / 2.5; shake = smoothstep(0.0, 0.1, u) * (1.0 - smoothstep(0.8, 1.0, u)); up = 0.004 - 0.013 * smoothstep(0.05, 0.85, u) + 0.003 * shake * sin(t * 21.0); beat = 0.004 + 0.026 * shake; pace = 4.5; roll = 0.05 * shake * sin(t * 17.0)
	elif t < 7.0: up = -0.009 + 0.0006 * sin(t * 3.0); beat = 0.0
	else: var u := t - 7.0; var go := 0.40 * u * u if u < 0.8 else 0.256 + 0.64 * (u - 0.8); p = o + f * go; up = -0.009 + 0.26 * (1.0 - exp(-1.6 * u * u)); pitch = 0.42 * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.7, 1.5, u)); roll = 0.38 * smoothstep(0.7, 1.2, u) * (1.0 - smoothstep(1.7, 2.4, u)); beat = 0.055; pace = 2.4; shake = 0.5 * exp(-4.0 * u)
	var y: float = ground_y.call(p); p.y = y + up; var b := Basis.looking_at(f, Vector3.UP); b = b * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll); ray.pose(Transform3D(b, p), beat, pace, shake, dt)
	if not SandMarks.ON: return
	if t > 1.7 and t < 7.05: ray.lie(y, clampf(0.55 * (0.004 - up), 0.0, 0.01))
	else: ray.rise()
	if shake > 0.05 and t < 5.0: ray.bury(dt, shake, y, t)
	if t >= 7.0: ray.haze(t)
	if t >= 7.05 and not _bang: _bang = true; ray.burst(y, t)
