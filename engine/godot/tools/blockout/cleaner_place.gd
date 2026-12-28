## Cleaner place 0.1.0 (ecosystem thread, 28 Dec 2026): in a shade that shade_place.gd has found, the ledge of a cleaner shrimp and the open water beside it where its guest hangs. For blockout/blockout_dwell.gd (mind "clean").
## Reads a file of shade_place.gd ("spots", "way", "at", "r"); adds
##   perch   {p, up, face, relief}: a small level place on the skin one sees, that she sees from her way
##   hold    {p, face, before, side}: where the guest's middle hangs, which way it looks (never straight at her nor away), the open water it slides up from, and which flank it turns to the ledge
## Run again when stones or corals there move:  godot --headless --path . --script res://tools/blockout/cleaner_place.gd -- PROFILE.json FILE.json
extends SceneTree
const Drawn := preload("res://blockout/drawn_skin.gd"); const Rig := preload("res://adapters/godot/camera_rig.gd")
const GRID := 0.05; const LONG := 0.31; const BIT := 512      # m between places tried; the largest guest; the layer the drawn skin stands on while it is searched
const OUT := Vector3(0.26, 0.30, 0.25)      # where the ledge lies from the guest's middle, in its lengths: ahead, below, aside: under its cheek
const THICK := 0.080                        # m: half of what must be free all along it: its back and belly fins half laid
func _initialize() -> void: go.call_deferred()
static func _a(v: Vector3) -> Array: return [snappedf(v.x, 0.0005), snappedf(v.y, 0.0005), snappedf(v.z, 0.0005)]
func go() -> void:
	var a := OS.get_cmdline_user_args(); var kp := KitPlay.new(); kp.g = KitPlay.make_game(a[0]); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	var y0 := LagoonWaterField.SURFACE_Y; var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1])); var c := Vector3(d.at[0], d.at[2] + y0, -float(d.at[1])); var rad := float(d.r) + 0.7      # (a guest comes out a little way from the dark)
	var skin := Drawn.new(root, c, rad + 0.8); print("drawn triangles ", skin.solid(root, BIT)); await physics_frame; await physics_frame
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state; var sun: Vector3 = kp.g.world_root._sun_w.normalized()
	var ray := PhysicsRayQueryParameters3D.new(); ray.collision_mask = BIT | 1; var free := func(p: Vector3, q: Vector3) -> bool: ray.from = p; ray.to = q; return space.intersect_ray(ray).is_empty()
	var hit := func(p: Vector3, q: Vector3) -> Dictionary: ray.from = p; ray.to = q; return space.intersect_ray(ray)
	var ball := SphereShape3D.new(); var room := PhysicsShapeQueryParameters3D.new(); room.shape = ball; room.collision_mask = BIT | 1
	var fits := func(p: Vector3, r: float) -> bool: ball.radius = r; room.transform.origin = p; room.motion = Vector3.ZERO; return space.intersect_shape(room, 1).is_empty()
	var slides := func(p: Vector3, q: Vector3, r: float) -> bool: ball.radius = r; room.transform.origin = p; room.motion = q - p; return space.cast_motion(room)[0] >= 1.0
	var w: Array = d.way.map(func(k): return Vector3(k[0], k[2] + y0, -k[1])); var on: Vector3 = (w[1] - w[0]).normalized(); var eyes := []
	for i in int(w[0].distance_to(w[1]) / 0.5): eyes.append(w[0] + on * (i * 0.5 - float(Rig.OVER_BACK.dist) + 0.70) + Vector3.UP * (float(Rig.OVER_BACK.shoulder_y) + 0.20))
	for k in d.get("stands", []): eyes.append(Vector3(k[0], k[2] + y0, -k[1]))
	var spots: Array = d.spots.filter(func(k): return k[6] == 1).map(func(k): return Vector3(k[0], k[1], k[2])); var got := []; var n := int(rad / GRID); var level := 0
	for i in range(-n, n + 1): for j in range(-n, n + 1):
		var top := c.y + rad; var x := c.x + i * GRID; var z := c.z + j * GRID
		for layer in 5:
			var h: Dictionary = hit.call(Vector3(x, top, z), Vector3(x, c.y - rad, z)); if h.is_empty(): break
			var p: Vector3 = h.position; top = p.y - 0.06; if h.normal.y < 0.6 or not fits.call(p + h.normal * 0.045, 0.035): continue
			var rough := 0.0; var up := Vector3.ZERO; var ring := []
			for k in 6: var o := Vector3(cos(TAU * k / 6), 0, sin(TAU * k / 6)) * 0.022; var g: Dictionary = hit.call(p + o + Vector3.UP * 0.05, p + o - Vector3.UP * 0.05); if g: ring.append(g.position)
			if ring.size() < 6: continue
			for k in 6: up += (ring[(k + 1) % 6] - p).cross(ring[k] - p)
			up = up.normalized() * signf(up.y)
			for k in 6: rough = maxf(rough, absf((ring[k] - p).dot(up)))
			if up.y < 0.7 or rough > 0.008: continue
			level += 1; var see := eyes.filter(func(e): return e.distance_to(p) < 4.5 and on.angle_to(p - e) < 0.8 and free.call(e, p + up * 0.03)); if see.is_empty(): continue
			for k in 24:
				var f := Vector3(cos(TAU * k / 24), 0, sin(TAU * k / 24)); var right := f.cross(Vector3.UP)
				for sd: float in [-1.0, 1.0]:
					var m := p - (f * OUT.x - Vector3.UP * OUT.y + right * sd * OUT.z) * LONG; var nose := (f + Vector3.UP * 0.10).normalized()
					if not range(-3, 4).all(func(u): return fits.call(m + nose * LONG * 0.5 * u / 3.0, THICK * (1.0 if absi(u) < 2 else 0.7))): continue
					var eyed := see.filter(func(e): return [nose * 0.14, nose * -0.14, Vector3.UP * 0.055, Vector3.UP * -0.05].all(func(o): return free.call(e, m + o))); if eyed.is_empty(): continue
					var turn := 0.0; var near := INF; for e: Vector3 in eyed: var to: Vector3 = (e - m); near = minf(near, to.length()); turn += to.normalized().dot(right * sd) / eyed.size()      # 1 = she looks at the flank with the shrimp on it
					var behind := 0.0; for e: Vector3 in eyed: var beyond: Vector3 = (m - e).normalized(); var wall: Dictionary = hit.call(m + beyond * 0.12, m + beyond * 3.0); behind += (minf(wall.position.distance_to(m), 1.5) if wall else 1.5) / eyed.size()      # open water or a wall well behind it, or it is lost among the corals
					var ahead := 0.0; for e: Vector3 in eyed: ahead += (e - m).normalized().dot(f) / eyed.size()
					if turn < 0.35 or ahead < -0.35: continue
					var e0: Vector3 = eyed[eyed.size() / 2]; var clear := 0.0; var dark := 0.0; var rt := (m - e0).cross(Vector3.UP).normalized()      # nothing before it or close about it, and shade behind: a red fish among lit corals is lost (her view, 28 Dec)
					for u in 14:
						var o := m + (rt * cos(TAU * u / 14.0) * 1.3 + Vector3.UP * sin(TAU * u / 14.0)) * 0.17; if not free.call(e0, o): continue
						clear += 1.0 / 14.0; var bk: Dictionary = hit.call(o, o + (o - e0).normalized() * 6.0); if bk and not free.call(bk.position + bk.normal * 0.02, bk.position + bk.normal * 0.02 + sun * 8.0): dark += 1.0 / 14.0
					got.append({"p": p, "up": up, "m": m, "f": f, "side": sd, "nose": nose, "seen": eyed.size(), "from": eyed.map(func(e): return [snappedf(e.x, .1), snappedf(-e.z, .1), snappedf(e.y - y0, .1)]), "near": near, "turn": turn, "ahead": ahead, "behind": behind, "clear": clear, "dark": dark, "v": 0.12 * mini(eyed.size(), 10) + 1.0 * turn - 1.2 * absf(ahead - 0.3) - 0.5 * near + 0.4 * behind + 1.6 * clear + 1.6 * dark - 20.0 * rough + 1.5 * up.y - (0.8 if free.call(m, m + sun * 12.0) else 0.0)})
	got.sort_custom(func(u, v): return u.v > v.v); print("level places %d, with room for a guest that she sees %d, eyes %d" % [level, got.size(), eyes.size()])
	var top: Array = []
	for g in got: if top.size() < 7 and top.all(func(o): return o.distance_to(g.m) > 0.25): top.append(g.m); print("  %.2f  guest at %s, seen from %d, nearest %.1f, flank %.2f face %.2f, behind it %.1f, ledge up %.2f, clear %.2f dark %.2f" % [g.v, g.m, g.seen, g.near, g.turn, g.ahead, g.behind, g.up.y, g.clear, g.dark])
	for g in got:
		for lift in [0.10, 0.2, 0.0]: for back in [0.30, 0.42]: for aside in [0.0, -0.15, 0.15]:
			var b: Vector3 = g.m - g.f * back + Vector3.UP * lift + g.f.cross(Vector3.UP) * aside
			if not slides.call(b, g.m, 0.07) or not fits.call(b, 0.12): continue
			var from := spots.filter(func(q): return q.distance_to(g.m) > 1.3 * 0.3 and slides.call(q, b, 0.12)); if from.size() < 3: continue
			var fc: Vector3 = g.m - g.p; var rel := _relief(hit, g.p, g.up, fc)
			d.perch = {"p": _a(g.p), "up": _a(g.up), "face": _a(fc.normalized()), "relief": rel}; d.hold = {"p": _a(g.m), "face": _a(g.f), "before": _a(b), "side": g.side}
			FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(d) + "\n"); print("ledge %s up %s, guest at %s looking %s side %d, from %s, seen from %d of %d, nearest %.1f m, its flank to her %.2f, its face %.2f, %d places in the shade lead to it, gaps %d" % [g.p, g.up, g.m, g.f, g.side, b, g.seen, eyes.size(), g.near, g.turn, g.ahead, from.size(), rel.gaps]); print("  the wall behind it %.2f m; " % g.behind); print("  she sees it from (level) ", g.from); quit(); return
	print("no place"); quit(1)

## As drawn_skin.gd relief(), asked of the body made of the drawn skin: 14 cm wide, a height every 5 mm. (TriangleMesh takes triangles of a few millimetres for none.)
func _relief(hit: Callable, p: Vector3, up: Vector3, u: Vector3) -> Dictionary:
	u = (u - up * u.dot(up)).normalized(); var w := up.cross(u); var hs := []; var miss := 0; var last := 0.0
	for j in 29: for i in 29:
		var q := p + u * (i - 14) * 0.005 + w * (j - 14) * 0.005; var h: Dictionary = hit.call(q + up * 0.05, q - up * 0.06); if h: last = snappedf((h.position - p).dot(up), 0.0005)
		else: miss += 1
		hs.append(last)
	return {"p": _a(p), "up": Drawn._a(up), "u": Drawn._a(u), "step": 0.005, "nu": 29, "h": hs, "gaps": miss}
