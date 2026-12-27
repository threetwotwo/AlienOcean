## Homes studio 0.1.0 (ecosystem thread, 27 Dec 2026): the small homes of the leaning trees (sandboxes/grey_tree_homes/PASS.md) on a grey branch and a grey shoulder, in the game's own water (blockout pool, noon; as tools/fish_close.gd), with the game's own fish and plug (blockout/blockout_dwell.gd):
## to see a sitting fish and a father at his eggs move, in a minute instead of the hour the game's own picture takes here. A stand-in for the wood; never shown as finished.
## Run: xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 30 --resolution 1280x720 --script res://tools/homes_studio.gd -- --who perch|nest|duo|couple|round [--body surgeonfish: who swims the round, past a slanting trunk with a rubbed cheek] --out DIR [--secs 12] [--from 0] [--every 2] [--eye x,y,z] [--to x,y,z] [--fov 30] [--her far|calm|rush] [--stills]
extends SceneTree
const RoundPlug := preload("res://blockout/blockout_round.gd")
const DuoPlug := preload("res://blockout/blockout_duo.gd")
const Dwell := preload("res://blockout/blockout_dwell.gd")
class Her:
	var pos := Vector3(0, 0, 99); var vel := Vector3.ZERO
class Actors:
	var her := Her.new()
	func player(): return her
class Services:
	var actors := Actors.new()
var g: GameRoot; var at := Vector3.ZERO; var sv := Services.new(); var plug; var t := 0.0; var n := 0; var cam: Camera3D; var a := OS.get_cmdline_user_args(); var stranger: Node3D
func arg(k: String, d: String) -> String: return a[a.find("--" + k) + 1] if "--" + k in a else d
func v3(s: String) -> Vector3: var q := s.split_floats(","); return Vector3(q[0], q[1], q[2])
func solid(m: Mesh, xf: Transform3D, col := Color(0.42, 0.40, 0.45)) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = m; mi.transform = Transform3D(Basis.IDENTITY, at) * xf; var mat := StandardMaterial3D.new(); mat.albedo_color = col; mat.roughness = 0.9; mi.material_override = mat; root.add_child(mi); mi.create_trimesh_collision()
## A limb: a bent tube whose thickness swells and thins, with knobs.
func limb() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var no := FastNoiseLite.new(); no.seed = 4; no.frequency = 2.2; var L := 60; var K := 28
	for i in L + 1: for k in K:
		var x := lerpf(-1.0, 0.95, float(i) / L); var c := TAU * k / K; var e := sqrt(maxf(1.0 - pow(maxf(x - 0.75, 0.0) / 0.2, 2.0), 0.0)); var mid := Vector3(x, 0.10 * sin(2.0 * x), 0.06 * x); var d := Vector3(0, cos(c), sin(c)); var r := (0.15 + 0.045 * no.get_noise_3dv(mid + d * 0.3) + 0.03 * exp(-pow((x + 0.5) / 0.08, 2.0)) + 0.035 * exp(-pow((x - 0.35) / 0.09, 2.0))) * e; st.add_vertex(mid + d * r)
	for i in L: for k in K: var p := i * K + k; var q := i * K + (k + 1) % K; for w in [p, p + K, q, q, p + K, q + K]: st.add_index(w)
	st.generate_normals(); return st.commit()
## A rock face 5 m long that bulges, with hollows where sponges grow.
func face_() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var no := FastNoiseLite.new(); no.seed = 3; no.frequency = 0.9; var N := 180; var K := 70
	for j in K + 1: for i in N + 1: var x := lerpf(-2.6, 2.6, float(i) / N); var y := lerpf(-1.0, 0.55, float(j) / K); st.add_vertex(Vector3(x, y, 0.32 * no.get_noise_2d(x, y) + 0.05 * no.get_noise_2d(x * 6.0, y * 6.0) - 0.55 * maxf(y - 0.1, 0.0) - 0.16 * x * x * 0.3))
	for j in K: for i in N: var p := j * (N + 1) + i; for w in [p, p + N + 1, p + 1, p + 1, p + N + 1, p + N + 2]: st.add_index(w)
	st.generate_normals(); return st.commit()
## A hollow in the wood: a bowl that slants toward her, with a rim and a roof behind.
func bowl() -> Mesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var no := FastNoiseLite.new(); no.seed = 7; no.frequency = 9.0; var N := 90
	for j in N + 1: for i in N + 1: var x := lerpf(-0.6, 0.6, float(i) / N); var z := lerpf(-0.55, 0.55, float(j) / N); var r := Vector2(x, z * 0.8).length(); st.add_vertex(Vector3(x, -0.22 * z + 0.9 * minf(r * r, 0.09) - 0.25 * maxf(z - 0.3, 0.0) + 0.9 * maxf(-z - 0.22, 0.0) + 0.006 * no.get_noise_2d(x, z), z))
	for j in N: for i in N: var p := j * (N + 1) + i; for w in [p, p + 1, p + N + 1, p + 1, p + N + 2, p + N + 1]: st.add_index(w)
	st.generate_normals(); return st.commit()
func _initialize() -> void: go.call_deferred()
func go() -> void:
	root.size = Vector2i(int(arg("w", "1280")), int(arg("w", "1280")) * 9 / 16); root.use_taa = true; g = GameRoot.new(); g.blockout = true; g.use_sea = true; g.blockout_station = "lagoon pool 2.4 m"; root.add_child.call_deferred(g); await g.ready
	cam = Camera3D.new(); cam.far = 400.0; cam.near = 0.02; g.add_child(cam); g.world_root.attach_camera(cam); cam.current = true; g.cam.current = false; g.mounts.set_mount("camera", false); g.girl.visible = false; RenderingServer.render_loop_enabled = false
	for r in g.find_children("*", "AnimatableBody3D", true, false): if "species" in r: r.visible = false
	at = Vector3(g.girl.body.global_position.x, LagoonWaterField.SURFACE_Y - float(arg("deep", "1.4")), g.girl.body.global_position.z); print("at ", at, " girl ", g.girl.body.global_position)
	var who := arg("who", "perch"); var d := {}
	if who == "perch": solid(limb(), Transform3D.IDENTITY)
	elif who == "round": var c := CylinderMesh.new(); c.top_radius = 0.32; c.bottom_radius = 0.42; c.height = 3.6; c.radial_segments = 48; solid(c, Transform3D(Basis(Vector3.RIGHT, -0.35), Vector3(0, -0.3, -0.55)))
	elif who == "duo": solid(bowl(), Transform3D.IDENTITY)
	elif who == "couple": solid(face_(), Transform3D.IDENTITY)
	else: var b := SphereMesh.new(); b.radius = 1.0; b.height = 2.0; b.radial_segments = 64; b.rings = 32; solid(b, Transform3D(Basis(Vector3(0, 0, 1), 0.12).scaled(Vector3(0.75, 0.30, 0.6)), Vector3(0, -0.30, 0)))
	for i in 3: await physics_frame
	var sp := root.get_world_3d().direct_space_state; var q := PhysicsRayQueryParameters3D.new()
	var hit := func(from: Vector3, to: Vector3) -> Dictionary: q.from = at + from; q.to = at + to; return sp.intersect_ray(q)
	if who == "perch":
		d.seats = []
		for s in [[-0.5, 0.15, false], [-0.12, -0.1, false], [0.35, 0.1, false], [0.68, 0.0, false], [0.1, -1.15, true]]:
			var c := Vector3(s[0], 0.10 * sin(2.0 * s[0]), 0.06 * s[0]); var h: Dictionary = hit.call(c + Vector3(0, cos(s[1]), sin(s[1])) * 0.5, c); var up: Vector3 = (h.normal as Vector3).lerp(Vector3.UP, 0.75 if s[2] else 0.0).normalized(); d.seats.append({"p": [h.position.x, h.position.y, h.position.z], "up": [up.x, up.y, up.z], "out": [0.4 * s[0], 0, 1], "hide": s[2]})
	elif who == "duo":
		for k in {"table": Vector3(0, 0, 0), "door": Vector3(0.02, 0, 0.22), "deep": Vector3(-0.02, 0, -0.17)}.keys(): var c: Vector3 = {"table": Vector3(0, 0, 0), "door": Vector3(0.02, 0, 0.22), "deep": Vector3(-0.02, 0, -0.17)}[k]; var h: Dictionary = hit.call(c + Vector3(0, 0.14, 0), c - Vector3(0, 0.2, 0)); d[k] = {"p": [h.position.x, h.position.y, h.position.z], "up": [h.normal.x, h.normal.y, h.normal.z]}
	elif who == "couple":
		d.spots = []; d.back = [at.x - 3.2, at.y, at.z - 1.0]
		for w in [[-1.7, 0.0], [-1.15, -0.25], [-0.65, 0.08], [-0.1, -0.2], [0.45, 0.02], [0.95, -0.28], [1.5, 0.05]]: var h: Dictionary = hit.call(Vector3(w[0], w[1], 2), Vector3(w[0], w[1], -2)); d.spots.append({"p": [h.position.x, h.position.y, h.position.z], "n": [h.normal.x, h.normal.y, h.normal.z]})
	elif who == "nest": var h: Dictionary = hit.call(Vector3(0, 1, 0.12), Vector3(0, -1, 0.12)); d.nest = {"p": [h.position.x, h.position.y, h.position.z], "up": [h.normal.x, h.normal.y, h.normal.z], "out": [0, 0, 1]}
	var file := "/tmp/homes_%s.json" % who; var fa := FileAccess.open(file, FileAccess.WRITE); fa.store_string(JSON.stringify(d)); fa.close()
	if who == "round":                       # an oval way past the trunk's near side; levels: x, -z, height over the sea (surface_y 0 here)
		var h: Dictionary = hit.call(Vector3(0, 0, 2), Vector3(0, 0, -2)); var way := []
		for k in 12: var c := TAU * k / 12.0; var w: Vector3 = at + Vector3(3.2 * sin(c), 0.0, 1.55 - 1.15 * cos(c)); way.append([w.x, -w.z, w.y])
		plug = RoundPlug.new(); plug.setup({"seed": int(arg("seed", "2")), "species": "platax_teira", "label": "Longfin batfish", "body": arg("body", "surgeonfish"), "way": way, "gate": 6, "rubs": [{"p": [h.position.x, -h.position.z, h.position.y], "n": [h.normal.x, -h.normal.z, h.normal.y]}]}, 0.0)
	elif who == "duo": plug = DuoPlug.new(); plug.setup({"body": "harlequin_shrimp", "species": "hymenocera_picta", "label": "Harlequin shrimp", "seed": int(arg("seed", "2")), "file": file}, 0.0)
	else: plug = Dwell.new(); plug.setup({"mind": who, "species": {"perch": "hawkfish", "couple": "moorish_idol"}.get(who, "damsel"), "count": 2 if who == "couple" else 1, "seed": int(arg("seed", "2")), "file": file}, 0.0)
	root.add_child(plug)
	cam.fov = float(arg("fov", "30")); cam.look_at_from_position(at + v3(arg("eye", "0.5,0.45,2.2")), at + v3(arg("to", "0,0.12,0")))
	DirAccess.make_dir_recursive_absolute(arg("out", "/tmp/homes")); var from := float(arg("from", "0")); var secs := float(arg("secs", "12")); var every := int(arg("every", "2")); sv.actors.her.pos = at + Vector3(0, 0, 4.0 if who == "duo" else 12.0)
	for k in 60: await process_frame; if plug.get("school") == null or plug.school.sim != null: break
	if who == "nest": stranger = MeshInstance3D.new(); var b := SphereMesh.new(); b.radius = 0.5; b.height = 1.0; stranger.mesh = b; stranger.scale = Vector3(0.42, 0.40, 0.08); root.add_child(stranger)
	if who == "round":                       # their mind alone goes on to two seconds before one of them turns for the wood
		plug.feel(); var due := 0; var away := Vector3(0, 1e6, 0); while due < 9000 and not plug.round_.fish.any(func(f): return f.rub.has("a")): plug.round_.step(1.0 / 30, away, 0.0); due += 1
		plug.round_ = RoundPlug.Round.new(); plug.feel(); for k in maxi(due - 60, 0): plug.round_.step(1.0 / 30, away, 0.0)
		print("rub at ", due / 30.0)
	while t < from + secs:
		await physics_frame; tick(1.0 / 30)
		if t < from - 0.7: continue
		var ahead := (every - int(round((t - from) * 30)) % every) % every      # between two pictures nothing is drawn, but for the last eight before each (the smoothing over time needs them)
		RenderingServer.render_loop_enabled = ahead < 8; if plug.has_method("_process"): plug._process(1.0 / 30)
		if ahead >= 8: continue
		await RenderingServer.frame_post_draw
		if t >= from and "--stills" in a:                # it holds its breath: from its side, half ahead, from ahead and from behind above
			var f = plug.mind.fish[0]; var side: Vector3 = f.face.cross(Vector3.UP).normalized(); cam.fov = 22.0
			for dir in {"side": side + Vector3.UP * 0.12, "half": side * 0.8 + f.face * 0.8 + Vector3.UP * 0.15, "ahead": f.face + Vector3.UP * 0.2, "above": side * 0.5 - f.face * 0.6 + Vector3.UP * 0.7}.values():
				cam.look_at_from_position(f.pos + dir.normalized() * 0.75, f.pos)
				for k in 14: await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_jpg("%s/s_%d.jpg" % [arg("out", "/tmp/homes"), n], 0.92); n += 1
			break
		if t >= from:
			if int(round((t - from) * 30)) % every == 0: root.get_texture().get_image().save_jpg("%s/f_%04d.jpg" % [arg("out", "/tmp/homes"), n], 0.92); n += 1
	print("EV ", (plug.round_ if who == "round" else plug.duo if who == "duo" else plug.mind).events.slice(-60)); if plug.get("ticks"): print("tick ", plug.tick_ms / plug.ticks, " ms"); quit()
func tick(dt: float) -> void:
	t += dt; var her: Her = sv.actors.her; var was := her.pos - at; var f := float(arg("from", "0")) + 1.0
	match arg("her", "far"):
		"calm": her.pos = Vector3(0.3, 0.3, maxf(7.0 - 0.6 * maxf(t - f, 0.0), 1.6))
		"rush": her.pos = Vector3(0.1, 0.35, maxf(6.0 - 3.0 * maxf(t - f, 0.0), 0.9))
	if arg("who", "perch") == "duo" and arg("her", "far") != "far": her.pos = Vector3(0.1, 0.25, maxf(3.0 - (0.5 if arg("her", "far") == "calm" else 3.5) * maxf(t - f, 0.0), 0.65))
	her.vel = (her.pos - was) / dt if arg("her", "far") != "far" else Vector3.ZERO; if arg("her", "far") != "far": her.pos += at
	if stranger != null: var p := Vector3(-2.6 + 0.45 * (t - f), 0.55, 0.15) + at; stranger.position = p; plug.mind.others = [{"id": 1, "pos": p, "vel": Vector3(0.45, 0, 0)}]
	plug.plug_tick(dt, sv)
