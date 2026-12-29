extends "res://tools/perf_runner/place_time.gd"
## Stills of a place after a few frames each, for a slow machine without a graphics card: no clock, no questions, nothing that waits for a worker (29 Dec 2026).
##   godot --path . --script res://tools/blockout/quick_stills.gd -- --record <profile.json> --views views.json --out DIR --windowed
## Where she stood for each picture is written to DIR/stands.json; Env AO_STANDS = such a file: the next version is drawn from exactly there, without searching (before and after from one place)
## views.json as in place_time.gd: [[name, [x, y, z], [look x, y, z], "eyes" or "her"], ...]; Env AO_FRAMES = frames a picture (14)
func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	m.ui.visible = false; var n := int(OS.get_environment("AO_FRAMES")) if OS.get_environment("AO_FRAMES") != "" else 14
	var known: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("AO_STANDS"))) if OS.get_environment("AO_STANDS") != "" else {}; var stood := {}
	for view in JSON.parse_string(FileAccess.get_file_as_string(a["--views"])):
		at_ = _v(view[1]); to_ = _v(view[2]); g.clock.paused = false; var b = g.girl.body; b.global_position = at_; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
		_aim(); b.motor.swimmer.yaw = g.cam.yaw; b.motor.swimmer.target_yaw = g.cam.yaw; g.cam.core = g.cam.core.get_script().new(); var eyes: bool = view.size() > 3 and view[3] == "eyes"; g.cam.shot = "first_person" if eyes else "explore"
		var share := root.scaling_3d_scale; root.scaling_3d_scale = share * 0.25      # on the way only the place counts, not the picture: a slow machine draws these frames in a fraction
		stand_ = _v(known[view[0]]) if known.has(view[0]) else at_; hold = true
		if eyes and not known.has(view[0]):      # her head stands before her middle and the lens follows a few frames late: she is moved a quarter of what is missing each frame until the lens has stood in its place for four frames
			var good := 0; var i := 0; var was := INF
			while good < 4 and i < 40:      # (near the ground she cannot go as low as asked: where nothing gets better any more, that is the place)
				i += 1; await _wait(0.0, 1); var miss := at_ - g.cam.global_position; good = good + 1 if miss.length() < 0.05 or (i > 14 and absf(miss.length() - was) < 0.01) else 0; was = miss.length()
				if i > 6: stand_ += miss * 0.25
		await _wait(0.0, maxi(n, 24) if eyes and known.has(view[0]) else n); root.scaling_3d_scale = share; await _wait(0.0, 4)
		stood[view[0]] = [stand_.x, -stand_.z, stand_.y - LagoonWaterField.SURFACE_Y]; var keep := FileAccess.open(a["--out"].path_join("stands.json"), FileAccess.WRITE); keep.store_string(JSON.stringify(stood)); keep.close()
		await _shot(view[0] + ".jpg"); print("STILL %s, %d s, the lens is %.2f m off" % [view[0], Time.get_ticks_msec() / 1000, g.cam.global_position.distance_to(at_) if eyes else 0.0])
	print("STILLS done, %d s" % (Time.get_ticks_msec() / 1000)); quit()
