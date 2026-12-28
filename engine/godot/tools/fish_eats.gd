## How each fish eats, filmed (feeding thread, 28 Dec 2026): fish of the game's own school code on the small stage (tools/stage.gd: the game's water, light and sand), from the moment one goes to its food.
## `rest` for the last number: a fish at rest, breathing.
## Nothing is drawn until then, so a film costs only its own pictures. All stage.gd settings hold (STAGE=key R=13 REEF=1 for the lagoon's corner; STAGE=sand = bare rolling sand, up in a minute).
##   EATS="snapper:1@0,0,0.5~0.6|whole|6;wrasse:..."   one film each: species:how many@place~how far they roam | camera | seconds | begin when its middle is so many lengths over its food (else: as it sets out); 0 = just as it bites. Camera: whole (3 lengths wide), face (its head), mouth, wide (12 lengths)
##   DRY=1        no pictures (runs --headless): says of each one how the fish stands, how high, how fast, what it bites
##   MARK=1       a red dot where the food is
##                (@w1,2,3 = the engine's own metres instead of the layout's)
##   FRAMES=dir   dir/N_species_camera/f0000.jpg at 24 a second, and `done`. SEED=1. AO_EATS=0 = as to 28 Dec (then it films from the first moment)
## Run: GALLIVM_PERF=no_aos_sampling STAGE=sand EATS=... FRAMES=/tmp/x xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 24 -s res://tools/fish_eats.gd
extends "res://tools/stage.gd"

const DT := 1.0 / 24.0
const ROUND_M := 2.5      # DEFAULT: corals this near to a place that is filmed have their drawn shape
const CAMS := {"whole": [3.0, Vector3(0.18, 0.16, 1.0), 0.0], "face": [0.95, Vector3(0.35, 0.02, 1.0), 0.33], "mouth": [0.4, Vector3(0.05, 0.02, 1.0), 0.45], "wide": [11.0, Vector3(0.3, 0.22, 1.0), 0.0]}      # how many lengths wide, from where (x = ahead), what it looks at (lengths before the middle)

func _run() -> void:
	root.size = Vector2i(int(_env("W", "960")), int(_env("HH", "540"))); RenderingServer.render_loop_enabled = false      # (needs --fixed-fps; no GPU particles here)
	if _env("STAGE") == "sand": _sand()
	else:
		await _place(_env("STAGE", "key")); _as_drawn(root); var spots: Array[Vector3] = []
		for q in _env("EATS").split(";", false): spots.append(_spot(q.get_slice("|", 0)))
		_reef(spots)
	await physics_frame; await physics_frame
	var k := 0
	for q in _env("EATS").split(";", false): await _film(k, q.split("|")); k += 1
	if _env("DRY") != "1": OS.kill(OS.get_process_id())      # (all is written; quit() at times never came back after a film, all threads waiting for each other)
	quit()

## The lagoon's corals carry a few rough hulls, too coarse for a fish: heads went in where no hull was. Here they get the shape that is drawn, as the garden's corals have.
func _as_drawn(at: Node) -> void:
	for b in at.find_children("Body", "StaticBody3D", true, false):
		if b.get_children().all(func(q): return not (q is CollisionShape3D)): continue
		var own: Array = []      # [mesh, where it stands]
		for m in b.get_parent().find_children("*", "GeometryInstance3D", true, false):
			if m is MeshInstance3D and m.mesh != null: own.append([m.mesh, m.global_transform])
			elif m is MultiMeshInstance3D and m.multimesh != null and m.multimesh.mesh != null: for k in m.multimesh.instance_count: own.append([m.multimesh.mesh, m.global_transform * m.multimesh.get_instance_transform(k)])
		if own.is_empty(): print("EATS %s keeps its rough hulls" % b.get_parent().get_path()); continue
		for q in b.get_children(): if q is CollisionShape3D: q.disabled = true
		for o: Array in own:
			var c := CollisionShape3D.new(); c.shape = o[0].create_trimesh_shape(); (c.shape as ConcavePolygonShape3D).backface_collision = true; c.transform = b.global_transform.affine_inverse() * o[1]; b.add_child(c)

## The grown reef's corals put their hulls in a few a frame, nearest first: until then a fish swam through them, and a film was never twice the same. Here all are in before a fish is, and near a place that is filmed they
## too have the shape that is drawn.
func _reef(spots: Array[Vector3]) -> void:
	var ps := PhysicsServer3D; var body := StaticBody3D.new(); body.name = "Reef"; root.add_child(body); var made := 0
	for cell in root.find_children("*", "", true, false).filter(func(n): return n is ReefCell):
		cell.fill(-1.0); var by := {}      # colony -> [detail level, mesh, where]
		for b: RID in cell._bodies:
			if ps.body_get_space(b) != cell.get_world_3d().space: continue      # (an area: soft, swum through)
			for k in ps.body_get_shape_count(b): if spots.any(func(q): return q.distance_to(ps.body_get_shape_transform(b, k).origin) < ROUND_M): ps.body_set_shape_disabled(b, k, true)
		for m in cell.draw_mm.size():
			var mm: MultiMesh = cell.draw_mm[m]; var ids: PackedInt32Array = cell.draw_ids[m]; var src: PackedFloat32Array = cell.draw_src[m]; var st := 20 if mm.use_colors else 16
			if mm.mesh == null: continue
			for r in ids.size():
				if by.has(ids[r]) and by[ids[r]][0] <= cell.draw_tier[m]: continue
				var o := r * st; var x: Transform3D = cell.global_transform * Transform3D(Basis(Vector3(src[o], src[o + 4], src[o + 8]), Vector3(src[o + 1], src[o + 5], src[o + 9]), Vector3(src[o + 2], src[o + 6], src[o + 10])), Vector3(src[o + 3], src[o + 7], src[o + 11]) + cell.centre)
				if spots.any(func(q): return q.distance_to(x.origin) < ROUND_M): by[ids[r]] = [cell.draw_tier[m], mm.mesh, x]
		for q in by.values(): var c := CollisionShape3D.new(); c.shape = (q[1] as Mesh).create_trimesh_shape(); (c.shape as ConcavePolygonShape3D).backface_collision = true; c.transform = q[2]; body.add_child(c); made += 1
	print("EATS %d corals of the grown reef as they are drawn" % made)

func _spot(w: String) -> Vector3:
	var at := w.get_slice("@", 1).get_slice("~", 0).trim_prefix("w").split_floats(",")
	return Vector3(at[0], at[1], at[2]) if "@w" in w else dress.to_world([at[0], at[1], at[2]]) if dress != null else Vector3(at[0], at[2], -at[1])

func _film(k: int, q: PackedStringArray) -> void:
	var w := q[0]; var s := FishSchool.new(); s.species_id = w.get_slice(":", 0); s.count = int(w.get_slice(":", 1).get_slice("@", 0)); s.seed_ = int(_env("SEED", "1")) * 17 + k
	s.home = _spot(w); s.home_radius_m = float(w.get_slice("~", 1)); s.curious = 0.0; s.water_y = wr.water.water_y; s.current = wr.water.current; s.threaded = false; s.near_px = 60.0; s.lod_px = Vector2(20, 10); s.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(s); SeaFloorMap.mark_mover(s); await physics_frame; await physics_frame
	var rest := q.size() > 3 and q[3] == "rest"      # at rest: it does the slowest thing it knows, over and over, and is filmed from then on (to see it breathe)
	if s.sim.go != null and rest:
		var slow: Object = s.sim.go.acts.filter(func(n): return n.nip == 0).reduce(func(m, n): return n if absf(n.v.x) + absf(n.v.y) < absf(m.v.x) + absf(m.v.y) else m)
		for a in s.sim.go.acts: a.w = float(a == slow); a.then = -1
		if s.head != null: s.head.hold_acts()
	elif s.sim.go != null: for a in s.sim.go.acts: if a.nip > 0: a.w *= 6.0
	var c: Array = CAMS[q[1]]; var bl: float = s.sim.bl; var fov := 30.0; var far: float = 0.5 * float(c[0]) * bl / (tan(deg_to_rad(fov * 0.5)) * 16.0 / 9.0); cam.near = 0.02
	var see := func(aim: Vector3, off: Vector3) -> void: cam.look_at_from_position(aim + off, aim, Vector3.UP); wr.cam_attr.frustum_near = 0.02; wr.set_fov(fov); wr.apply(cam.global_position.y)
	see.call(s.home, Vector3(0, 0.2, 1) * far); s.advance(DT); var hero := 0; var act := -1; var off := Vector3(0, 0.2, 1) * far
	for f in 24 * 240:      # on, unseen, until one goes to eat
		s.advance(DT); see.call(s.sim.origin + s.sim.x[0] * bl, Vector3(0, 0.2, 1) * far)
		if (s.eats == null or rest) and f > 24 * (6 if rest else 1): break
		if s.eats != null and f > 36:
			for i in s.sim.N: if s.sim.go.nip[i] > 0 and s.sim.go._t[i] <= 0.15 and s.sim.s[i] < 0.1 and (q.size() < 4 or s.sim.go.looked[i] == 1 and s.sim.go._on_way[i] >= 0.0 and s.sim.x[i].y - s.sim._floor_y[i] < float(q[3])) and (q.size() < 4 or float(q[3]) > 0.0): act = s.sim.go.act[i]; hero = i
			if q.size() > 3 and float(q[3]) == 0.0: for i in s.sim.N: if s.eats.busy(i) and s.eats._t[i] < 0.0: act = s.sim.go.act[i]; hero = i
			if act >= 0:      # nothing may stand between it and the lens, now or where it goes; from either side, else a little higher, else more from ahead. No free place: the next time it eats
				var x: Transform3D = s._xf[hero]; var fwd := x.basis.x.normalized(); fwd.y = 0.0; fwd = fwd.normalized(); var side := fwd.cross(Vector3.UP); var v: Vector3 = c[1]; var free := false
				for w_: Vector3 in [v, v * Vector3(1, 1, -1), v + Vector3(0, 0.3, 0), (v + Vector3(0, 0.3, 0)) * Vector3(1, 1, -1), v + Vector3(0.6, 0.15, 0), (v + Vector3(0.6, 0.15, 0)) * Vector3(1, 1, -1)]:
					off = (fwd * w_.x + Vector3.UP * w_.y + side * w_.z).normalized() * far; free = true
					for to: Vector3 in [Vector3.ZERO, x.basis.x * 0.45, -x.basis.x * 0.4 * float(q[1] != "face"), (fwd * 0.6 - Vector3.UP * 0.5) * bl * float(q.size() < 4 or float(q[3]) > 0.0)]:
						if s.segment_hit(x.origin + to + off, x.origin + to + off * 0.1): free = false
					if s.eats.at.has(hero) and s.eats.at[hero].solid:      # where the mouth meets its food must be seen too
						var meets: Vector3 = s.eats.at[hero].p + s.eats.at[hero].n * 0.03 * bl; if s.segment_hit(x.origin + x.basis.x * float(c[2]) + off, meets): free = false
					if free: break
				if free: break
				act = -1
	print("EATS stands at ", s._xf[hero].origin)
	print("EATS %s: %s goes to eat at %.0f s" % [w, "nobody" if act < 0 else "fish %d" % hero, Time.get_ticks_msec() / 1000.0])
	var x: Transform3D = s._xf[hero]
	var aim := x.origin; var name_ := "%d_%s_%s" % [k, s.species_id, q[1]]; var dir := _env("FRAMES").path_join(name_); DirAccess.make_dir_recursive_absolute(dir); RenderingServer.render_loop_enabled = _env("DRY") != "1"
	var mark: MeshInstance3D = null
	if _env("MARK") == "1": mark = MeshInstance3D.new(); var ball := SphereMesh.new(); ball.radius = 0.01 * bl; ball.height = 0.02 * bl; var red := StandardMaterial3D.new(); red.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; red.albedo_color = Color.RED; red.no_depth_test = true; mark.mesh = ball; mark.material_override = red; s.add_child(mark); mark.top_level = true
	var from := -20
	if _env("DRY") == "1":
		var was: Vector3 = s._xf[hero].basis.x; var hid := 0; var side := 0; var on := {}      # how often its head is hidden, seen from the side; what it bit
		for f in int(float(q[2]) * 24.0):
			s.advance(DT); see.call(s._xf[hero].origin, off); var e: Vector3 = s.sim.e[hero]; var go = s.sim.go; var g: float = s.sim.x[hero].y - s.sim._floor_y[hero]
			var eye: Vector3 = s._xf[hero] * Vector3(0.36, 0.05, 0.0); if not s.segment_hit(s._xf[hero] * Vector3(float(c[2]), 0.0, 0.0) + off, eye.lerp(s._xf[hero] * Vector3(float(c[2]), 0.0, 0.0) + off, 0.08)).is_empty(): hid += 1
			if absf(s._xf[hero].basis.x.normalized().dot(off.normalized())) < 0.5: side += 1
			if s.eats != null and s.eats.at.has(hero) and s.eats.at[hero].solid:
				var r := PhysicsRayQueryParameters3D.create(s.eats.at[hero].p + s.eats.at[hero].n * 0.01, s.eats.at[hero].p - s.eats.at[hero].n * 0.01); var hit := root.world_3d.direct_space_state.intersect_ray(r)
				if not hit.is_empty() and hit.collider != null: on[String(hit.collider.get_parent().name if hit.collider.name == "Body" else hit.collider.name)] = true
			print("DRY %3d  heads %4d up, tipped %4d, drawn %4d up; %.2f lengths/s, over the ground %.2f, way %.2f, further %.2f, before %.2f, wall %d, fear %.2f, met rock %d, act %s, bites %d; turned %.0f deg/s" % [f, roundi(rad_to_deg(asin(e.y))), roundi(rad_to_deg(go.pitch[hero])), roundi(rad_to_deg(asin(clampf(s._xf[hero].basis.x.normalized().y, -1, 1)))), s.sim.v[hero], g, go._on_way[hero], go.deeper[hero], go.before[hero], go.wall[hero], s.sim.s[hero], s.sim.hits, go.act[hero], s.eats.bites, rad_to_deg(was.angle_to(s._xf[hero].basis.x)) / DT]); was = s._xf[hero].basis.x
		print("DRY %s: of %d pictures its head is hidden in %d, seen from the side in %d; bites %d, on %s" % [name_, int(float(q[2]) * 24.0), hid, side, s.eats.bites if s.eats != null else 0, on.keys()])
		s.free(); return
	for f in range(from, int(float(q[2]) * 24.0)):      # (the light and the anti-aliasing settle on it as it stands)
		if f >= 0: s.advance(DT)
		x = s.eats.pose(hero, s._xf[hero]) if s.eats != null else s._xf[hero]; aim = aim.lerp(x.origin + x.basis.x * float(c[2]), 1.0 if f < 0 else 1.0 - exp(-DT * 14.0)); see.call(aim, off)
		if mark != null and s.eats != null: mark.visible = s.eats.at.has(hero); mark.position = s.eats.at[hero].p if mark.visible else mark.position
		await RenderingServer.frame_post_draw
		if f >= 0: root.get_texture().get_image().save_jpg(dir.path_join("f%04d.jpg" % f), 0.93)
		await process_frame
	RenderingServer.render_loop_enabled = false; FileAccess.open(dir.path_join("done"), FileAccess.WRITE).store_string("ok"); print("EATS done %s bites %s at %.0f s" % [name_, s.eats.bites if s.eats != null else -1, Time.get_ticks_msec() / 1000.0]); s.free()
