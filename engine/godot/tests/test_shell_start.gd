## Shell start test 0.1.0 (28 Dec 2026, speed thread): everything the card must build for an animal with a shell is built while it stands far off, nothing when she comes near.
## Pass check (written first): ST1 from the picture after its making to the one in which it stands on the floor before the eye with its shade under it, no program is built for a mesh or a surface that comes in, or for
## something drawn before its program was there. (Specialised versions, built behind the play, don't count: they stop nothing.) ST2 its shade is really drawn by then.
## Before 28 Dec the shade's net was made at the first step near her: 1.5 to 2.9 s of standing picture on the Mac, at 61 m of the garden's way in.
## Run: godot --path . --rendering-driver vulkan --script res://tests/test_shell_start.gd      (-- --fault: the net is thrown away again after the making, must FAIL)
extends SceneTree
const WHO := ["cleaner_shrimp", "boxer_crab", "banded_shrimp"]
const KINDS := [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW]
func _built() -> Array: return KINDS.map(func(k): return RenderingServer.get_rendering_info(k))
func _initialize() -> void: _run.call_deferred()
func _floor(p: Vector3, _up: Vector3) -> Vector3: return Vector3(p.x, 0, p.z)
func _run() -> void:
	var bad := 0; var cam := Camera3D.new(); root.add_child(cam); cam.current = true; var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-60, 20, 0); sun.shadow_enabled = true; root.add_child(sun)
	var floor_ := MeshInstance3D.new(); floor_.mesh = PlaneMesh.new(); (floor_.mesh as PlaneMesh).size = Vector2(30, 30); root.add_child(floor_)
	for who: String in WHO:
		if not ResourceLoader.exists("res://assets/creatures/%s/body.glb" % who): print("FAIL %s: asset missing, tools/fetch_assets.py" % who); bad += 1; continue
		cam.position = Vector3(0, 1.0, 12); cam.look_at(Vector3.ZERO)
		var a: ShellAnimal = load("res://fish/%s.gd" % who).new(); root.add_child(a); a.dress("", 1); a.ground = _floor; a.eye_at = func(): return cam.global_position
		if "--fault" in OS.get_cmdline_user_args(): a._net.free(); a._net = null
		for i in 8: a.pose(Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.02); await process_frame
		var was := _built(); cam.position = Vector3(0.1, 0.16, 0.42); cam.look_at(Vector3.ZERO)
		for i in 12: a.pose(Vector3.ZERO, Vector3.FORWARD, Vector3.UP, 0.02); await process_frame
		var now := _built(); var new := range(3).map(func(k): return now[k] - was[k]); var ok: bool = new.max() == 0; bad += int(not ok)
		print("%s ST1 %s: programs built as she comes near: %s for a mesh, a surface, a thing drawn (0 each)" % ["PASS" if ok else "FAIL", who, new])
		var shade: bool = a._net != null and a._net.visible and a._net.mesh.get_faces().size() > 300; bad += int(not shade); print("%s ST2 %s: its shade is drawn" % ["PASS" if shade else "FAIL", who]); a.queue_free(); await process_frame
	print("%d failed" % bad); quit(int(bad > 0))
