extends "res://tools/coherence_shots.gd"
## Swim film 0.1.0 (22 Dec 2026, thread "Make the reef look good from anywhere"; trial rule T7: moving things are judged with a short clip).
## The camera swims a straight line through the lagoon while the world runs: fish, sea, grass and the reef's own detail picks all as in play.
##   AO_SWIM="x,y,z>x,y,z[>x,y,z...]" the line in world metres (views.json "at"), or "<view name>:<metres>" with AO_COH_ROAM="@<views.json>": straight ahead
##   from that view. AO_SWIM_SPEED 0.8 m/s, AO_SWIM_LOOK_AHEAD 4 m (the lens looks at the line that far on, so corners turn softly).
##   The frame rate is Godot's --fixed-fps (12 is enough for a swim). Frames go to <out>/swim_0000.png; ffmpeg makes the clip.
## Run as coherence_shots.gd (same arguments and settings), with --script res://tools/swim_film.gd --fixed-fps 12.

func _next_view() -> void:
	stage = ""; _swim_line()

func _line() -> PackedVector3Array:
	var a := OS.get_environment("AO_SWIM"); var p := PackedVector3Array()
	if a.contains(">"):
		for s in a.split(">"):
			var c := s.split_floats(","); p.append(Vector3(c[0], c[1], c[2]))
		return p
	var f := a.split(":")
	for v in views:
		if v[0] == f[0]:
			var d: Vector3 = (v[3] as Vector3) - (v[2] as Vector3); d.y = 0.0
			return PackedVector3Array([v[2], (v[2] as Vector3) + d.normalized() * float(f[1])])
	return p

func _swim_line() -> void:
	var p := _line()
	if p.size() < 2: push_error("swim_film: AO_SWIM names no line (%s)" % OS.get_environment("AO_SWIM")); quit(1); return
	var c := Curve3D.new(); c.bake_interval = 0.05
	for i in p.size():
		var t := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]) / 6.0 if i > 0 and i < p.size() - 1 else Vector3.ZERO
		c.add_point(p[i], -t, t)
	var speed := float(OS.get_environment("AO_SWIM_SPEED")) if OS.get_environment("AO_SWIM_SPEED") != "" else 0.8
	var ahead := float(OS.get_environment("AO_SWIM_LOOK_AHEAD")) if OS.get_environment("AO_SWIM_LOOK_AHEAD") != "" else 4.0
	# the world runs again (coherence_shots held it), but the game's camera rig does not drive the lens: this line does
	g.clock.paused = false; Engine.time_scale = 1.0
	if g.sea is SeaSurface and (g.sea as SeaSurface).fft: (g.sea as SeaSurface).fft.hold = false
	g.mounts.set_mount("camera", false); g.girl.visible = false
	var cam: Camera3D = g.cam; cam.fov = views[0][4] if not views.is_empty() else 74.0; g.world_root.set_fov(cam.fov)
	var L := c.get_baked_length(); var last := c.sample_baked(L); var end := (last - c.sample_baked(L - 0.1)).normalized()
	var dt := root.get_process_delta_time(); var n := int(L / speed / dt)
	for i in range(-settle, n + 1):   # the light settles at the start of the line first
		var s := clampf(i, 0, n) * speed * dt
		var look := c.sample_baked(s + ahead) if s + ahead <= L else last + end * (s + ahead - L)
		cam.global_position = c.sample_baked(s); cam.look_at(look, Vector3.UP)
		await process_frame
		if i < 0: continue
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out.path_join("swim_%04d.png" % i))
	print("SWIM FILM %d frames, %.1f m, %.2f s a frame -> %s" % [n + 1, L, dt, out])
	quit(0)
