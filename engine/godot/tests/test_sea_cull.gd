## The sea is skipped only when the picture cannot hold it (SeaSurface.out_of_view), checked against rays through the whole frame.
##   SO1 over many eyes, turns and lenses: wherever out_of_view says "skip", no ray of the picture meets the slab of waves
##   SO2 it does skip: looking straight down from 1 m under, and up at the sky from 5 m over
##   SO3 it never skips with the eye among the waves
## Run: godot --headless --path . --script res://tests/test_sea_cull.gd [-- --fault narrow]   (narrow: the frame taken too small; SO1 must fail)
extends SceneTree

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var a := OS.get_cmdline_user_args(); var narrow := "narrow" in a
	var cam := Camera3D.new(); root.add_child(cam); cam.far = 4000.0; cam.near = 0.05; await process_frame
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var half := 0.45; var still := 2.0; var bad := 0; var skipped := 0; var among := 0
	var size := root.get_visible_rect().size
	for n in 4000:
		var fov := rng.randf_range(20.0, 100.0)
		cam.global_position = Vector3(rng.randf_range(-50, 50), still + rng.randf_range(-6.0, 6.0), rng.randf_range(-50, 50))
		cam.rotation = Vector3(rng.randf_range(-PI / 2, PI / 2), rng.randf_range(-PI, PI), rng.randf_range(-0.6, 0.6))
		cam.fov = fov * (0.5 if narrow else 1.0)
		var skip := SeaSurface.out_of_view(cam, still, half)
		cam.fov = fov
		var e := cam.global_position.y - still
		if absf(e) <= half and skip: among += 1
		if not skip: continue
		skipped += 1
		var hit := false
		for i in 9:
			for j in 9:
				var y := cam.project_position(Vector2(i / 8.0, j / 8.0) * size, cam.far).y - still
				if (e < 0.0 and y > -half) or (e > 0.0 and y < half): hit = true
		if hit: bad += 1
	cam.fov = 60.0
	cam.global_position = Vector3(0, still - 1.0, 0); cam.rotation = Vector3(-PI / 2, 0, 0); var down := SeaSurface.out_of_view(cam, still, half)
	cam.global_position = Vector3(0, still + 5.0, 0); cam.rotation = Vector3(PI / 2, 0, 0); var up := SeaSurface.out_of_view(cam, still, half)
	var ok := true
	for r in [["SO1 %d skipped of 4000, %d of them could see a wave" % [skipped, bad], bad == 0 and skipped > 200], ["SO2 down %s, up %s" % [down, up], down and up], ["SO3 %d skipped among the waves" % among, among == 0]]:
		print("PASS " if r[1] else "FAIL ", r[0]); ok = ok and r[1]
	print("RESULT ", "PASS" if ok else "FAIL"); quit(0 if ok else 1)
