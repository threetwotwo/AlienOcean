## Far life without the game (sandboxes/grey_far/PASS.md L1 to L7): the level's ground and solid shapes, the groups, and an eye that swims the lane. 24 Dec 2026.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_grey_far_alone.gd [-- --record FILE]
extends SceneTree

const Level := preload("res://blockout/blockout_level.gd")
const Far := preload("res://adapters/godot/far_life.gd")
const Levers := preload("res://adapters/godot/test_level/shadow_levers.gd")
const Y0 := 2.4
class Her:
	extends RefCounted
	var pos := Vector3(0, 1e4, 0); var vel := Vector3.ZERO
class Actors:
	extends RefCounted
	var her := Her.new()
	func player(): return her
class World:
	extends RefCounted
	var state := {"total": 60000.0}
class Services:
	extends RefCounted
	var actors := Actors.new(); var world_root := World.new()

var far; var sv := Services.new(); var cam: Camera3D; var bad := 0; var rec: Dictionary; var lvl: Dictionary; var world: Node3D
func ok(id: String, good: bool, what: String) -> void: print(("PASS " if good else "FAIL ") + id + "  " + what); bad += int(not good)
func w(p) -> Vector3: return Vector3(float(p[0]), float(p[2]) + Y0, -float(p[1]))

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); rec = Level.load_record(a[a.find("--record") + 1] if "--record" in a else "res://sandboxes/grey_far/profile.json")
	var bare := rec.duplicate(); for k in ["visitors", "colonies", "schools", "items"]: bare.erase(k)
	world = Node3D.new(); root.add_child(world); lvl = Level.build(world, bare, Y0); cam = Camera3D.new(); cam.fov = 70.0; world.add_child(cam); cam.current = true; root.size = Vector2i(1920, 1080)
	far = lvl.plugs.filter(func(n): return n.get_script() == Far)[0]
	await physics_frame; await physics_frame; _run()

var _t := 0.0
func step(dt := 1.0 / 60.0) -> void: far.plug_tick(dt, sv); far._process(dt); _t += dt
func fish(g) -> Array:
	return range(g.n).map(func(i): return far.place(g, i)[0])
func hidden(from: Vector3, to: Vector3) -> bool: return not world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()

func _run() -> void:
	for i in far.groups.size() + 2: var t0 := Time.get_ticks_usec(); step(); if i < far.groups.size(): print("  round %d: %s, %.0f m, felt in %.1f ms" % [i, far.groups[i].rec.species, far.groups[i].length, (Time.get_ticks_usec() - t0) / 1000.0])
	# L1, L2, L3: along the lane at 0.9 m/s, looking ahead, a little left and right as she goes
	var lane := PackedVector3Array(); for p in [[-84, -2, -11.6], [-70, -5, -11], [-54, -9, -10.8], [-40, -11, -10.8], [-29, -9.6, -8.6], [-14, -3.1, -7], [4, 0, -6], [13, 1.5, -6]]: lane.append(w(p))      # her way in tests/test_grey_far.gd
	var win := []; var got := false; var at := 0.0; var k := 0; var most := 0; var most_t := 0; var ms := []; var n := 0; var nearest := 1e6; var empty := []
	var shut := 0; var asked := 0; var slots := []
	while k < lane.size() - 1:
		var d := lane[k].distance_to(lane[k + 1]); var p := lane[k].lerp(lane[k + 1], at / d); var f := (lane[k + 1] - lane[k]).normalized(); f.y = 0.4 * f.y + 0.08; f = f.rotated(Vector3.UP, 0.5 * sin(_t * 0.35))
		sv.actors.her.pos = p; sv.actors.her.vel = f * 0.9; cam.global_position = p; cam.look_at(p + f); step(); ms.append(far.ms)
		if n % 15 == 0:
			asked += 12
			for j in 12: var r := cam.global_basis * Vector3(tan(deg_to_rad(-40.0 + 16.0 * (j % 6))), 0.12 + 0.25 * (j / 6), -1.0).normalized() * 14.0; shut += int(hidden(p, p + r))
			for g in far.groups:
				if not g.node.visible: continue
				var c := 0; var see: float = minf(25.0, g.bl * 771.0 / 6.0)
				for i in range(0, g.n, 5): var to: Vector3 = far.place(g, i)[0]; var dist := to.distance_to(p); nearest = minf(nearest, dist); if dist > 5.0 and dist < see and cam.is_position_in_frustum(to) and not hidden(p, to): c += 1
				if c >= 3: got = true
		n += 1; at += 0.9 / 60.0
		if at >= d: at = 0.0; k += 1
		if n % 300 == 0:
			if shut > 0.5 * asked: slots.append(roundi(p.x))
			else:
				win.append(got)
				if not got: empty.append(roundi(p.x))
			got = false; shut = 0; asked = 0
	ok("L1", win.size() >= 12 and win.count(true) >= 0.95 * win.size(), "something moves in %d of %d windows of 5 s; empty at x %s; between walls (not counted) at x %s; nearest far fish on the way %.1f m; lengths %s m" % [win.count(true), win.size(), empty, slots, nearest, far.groups.map(func(g): return snappedf(g.bl, 0.01))])
	for j in range(0, lane.size(), 2):
		for a in 12: cam.global_position = lane[j]; cam.rotation = Vector3(0, TAU * a / 12, 0); far._process(0.0); most = maxi(most, far.drawn); most_t = maxi(most_t, far.drawn_tris)
	ok("L2", most <= 2000 and most_t <= 60000, "at most %d fish and %d triangles in view (%s a fish)" % [most, most_t, far.groups.map(func(g): return g.tris)])
	ms.sort(); ok("L3", ms[int(0.95 * ms.size())] <= 0.5, "on the lane %.3f ms a frame, 95 of 100 under %.3f, worst %.2f; %d fish in %d groups in the level" % [ms[ms.size() / 2], ms[int(0.95 * ms.size())], ms[-1], far.groups.reduce(func(a, g): return a + g.n, 0), far.groups.size()])
	# L4, L6
	sv.actors.her.pos = Vector3(0, 1e4, 0); cam.global_position = Vector3(0, 40, 60); cam.look_at(Vector3(-10, -5, -5)); cam.fov = 120.0
	var sp := world.get_world_3d().direct_space_state; var q := PhysicsPointQueryParameters3D.new(); q.collision_mask = 1; var hits := 0; var seen := 0; var off := 0; var all_h := 0; var hit_where := {}
	for i in 1200:
		far.plug_tick(0.25, sv)
		far._t += 0.25
		if i % 6 != 0: continue
		for g in far.groups:
			for p: Vector3 in fish(g):
				seen += 1; q.position = p; var h: float = lvl.height.call(p.x, p.z)
				if p.y < h or not sp.intersect_point(q, 1).is_empty(): hits += 1; var hk := "%s %s %d" % [g.rec.species, Vector3i(roundi(p.x), roundi(p.y - Y0), roundi(-p.z)), int(p.y < h)]; hit_where[hk] = hit_where.get(hk, 0) + 1
	ok("L4", hits == 0, "%d of %d places are in the ground or a coral %s" % [hits, seen, hit_where if hits else ""])
	var was: Array = far.groups.map(fish)
	for i in 400:
		far.plug_tick(1.0 / 60.0, sv); far._t += 1.0 / 60.0
		for j in far.groups.size():
			var g = far.groups[j]
			for m in range(0, g.n, 9): var q_: Array = far.place(g, m); var v: Vector3 = q_[0] - was[j][m]; all_h += 1; off += int(q_[2] and v.length() > 1e-4 and v.angle_to(q_[1]) > deg_to_rad(25.0)); was[j][m] = q_[0]
	ok("L6", off < 0.01 * all_h, "nose off its way by more than 25 degrees %.2f %% of the time" % (100.0 * off / all_h))
	# L5: she swims at each group in turn at 2 m/s for 60 s
	var least := []; cam.fov = 70.0
	for g in far.groups:
		var her: Vector3 = g.mid + Vector3(22, 0, 9); var near := 1e6; var ways := 0; var way0: float = g.way
		for i in 1800:
			var to: Vector3 = g.mid - her; sv.actors.her.vel = to.normalized() * 2.0; her += sv.actors.her.vel / 30.0; her.y = maxf(her.y, lvl.height.call(her.x, her.z) + 0.5); sv.actors.her.pos = her; cam.global_position = her; if to.length() > 0.5: cam.look_at(g.mid)
			step(1.0 / 30.0); if g.way != way0: ways += 1; way0 = g.way
			if i % 6 == 0: for m in range(0, g.n, 4): near = minf(near, far.place(g, m)[0].distance_to(her))
		least.append([snappedf(near, 0.1), ways])
	ok("L5", least.all(func(x): return x[0] >= 5.0), "nearest fish while she chases a group for 60 s, and how often it turned about: %s" % [least])
	# L7
	var nodes: int = far.get_child_count(); Levers.set_lever({"game": {"world_root": null}}, "far_life", false); far._process(0.016); var dark: bool = far.groups.all(func(g): return not g.node.visible); var free: bool = far.ms == 0.0
	Levers.set_lever({"game": {"world_root": null}}, "far_life", true); step(); ok("L7", dark and free and far.get_child_count() == nodes and far.groups.any(func(g): return g.node.visible) and "far_life" in Levers.names(), "off: none drawn, no time; on again: the same %d nodes" % nodes)
	sv.world_root.state.total = 0.2; for i in 5: step()
	ok("night", far.groups.all(func(g): return not g.node.visible), "by night the day's fish are in the reef")
	var out := []; var odd := false
	for g in far.groups:
		var b: AABB = g.node.multimesh.mesh.get_aabb(); var a: AABB = g.src; if out.any(func(q): return q[0] == g.rec.species): continue
		out.append([g.rec.species, snappedf(b.size.x / a.size.x, 0.01), snappedf(b.size.y / a.size.y, 0.01), snappedf(b.size.z / a.size.z, 0.01)]); odd = odd or b.size.x < 0.85 * a.size.x or b.size.y < 0.6 * a.size.y or b.size.y > a.size.y * 1.001 or b.size.x > a.size.x * 1.001 or b.size.z < 0.5 * a.size.z or b.size.z > a.size.z * 1.001
	ok("L8", not odd, "the simple body against the game's own: length, height, width %s" % [out])
	# L9: painted by hand here, a second way: every visible corner of the game's own fish, counted by the faces round it; the dark lining (one point of the map) left out
	var kinds := {}; var dull := false
	for g in far.groups:
		var id: String = Far.CreatureMesh.styled_id(String(g.rec.species)); if kinds.has(id): continue
		var src: Mesh = Far.CreatureMesh.load_species(id).meshes[2]; var big := 0; for f2 in src.get_surface_count(): if src.surface_get_array_index_len(f2) > src.surface_get_array_index_len(big): big = f2
		var ar := src.surface_get_arrays(big); var im: Image = src.surface_get_material(big).get_shader_parameter("albedo_tex").get_image(); if im.is_compressed(): im.decompress()
		var light := 0.0; var strong := 0.0; var sum := 0.0; var t: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
		for i in range(0, t.size(), 3):
			var p := [0, 1, 2].map(func(j): return ar[Mesh.ARRAY_VERTEX][t[i + j]]); var u := [0, 1, 2].map(func(j): return ar[Mesh.ARRAY_TEX_UV][t[i + j]]); if absf((u[1] - u[0]).cross(u[2] - u[0])) < 1e-7: continue
			var area: float = (p[1] - p[0]).cross(p[2] - p[0]).length()
			for j in 3: var uv: Vector2 = u[j].lerp((u[0] + u[1] + u[2]) / 3.0, 0.4); var c := im.get_pixelv(Vector2i(uv.clamp(Vector2.ZERO, Vector2.ONE * 0.999) * Vector2(im.get_size()))).srgb_to_linear(); var v := Vector3(c.r, c.g, c.b); light += Far._light(v) * area; strong += Far._strength(v) * area; sum += area
		var l2 := 0.0; var s2 := 0.0; var col: PackedColorArray = g.node.multimesh.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		for i in range(1, 17): var v := Vector3(col[i].r, col[i].g, col[i].b); l2 += Far._light(v) / 16.0; s2 += Far._strength(v) / 16.0
		kinds[id] = [snappedf(l2 / (light / sum), 0.01), snappedf(s2 / (strong / sum), 0.01)]; dull = dull or kinds[id][0] < 0.7 or kinds[id][0] > 1.4 or kinds[id][1] < 0.7
	ok("L9", not dull, "the simple body's paint against the game's own fish: brightness, strength of colour %s" % [kinds])
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(bad)
