## Couple place 0.1.0 (ecosystem thread, 27 Dec 2026): the cracks that two fish visit along a rock or coral face (core/m35_lives/couple.gd, blockout_dwell.gd mind "couple"), on the skin one sees, in a level as it stands.
## Its file: {"len": the fish, m (0.23); "under": how far a crack may face down (-0.35; 0 = none under a ledge); "from", "to": [x, y, z over the sea] the two ends of the face, a metre before it; "eyes": [[x, y, z], ...] where she passes; "n": how many cracks (7); "reach": m up and down from that line (0.5); "hidden": [[x, y, z], ...] where she passes and must see none of them yet (their cracks, that is); "camera": true = a crack counts only if the player, who looks from behind and above her, sees it too}. It adds
##   "spots": [{p, n}] in their order, {p} on the skin and {n} the way it faces there; "back": a place she cannot see, for both to hide in, and "rounds": the bends on the way there from each crack, last from the blue; "blue": {p, side, from}: where they hang with open water behind them as she sees it, the way they face there (side-on to her), and the cracks with free water to it
## A crack counts when a whole fish fits before it, she sees that fish against no matter what, and the water is free from it to the next.
## Run again when corals or stones there move:  godot --headless --path . --script res://tools/blockout/couple_place.gd -- PROFILE.json FILE.json
extends SceneTree
const Drawn := preload("res://blockout/drawn_skin.gd")
const SKIN := 1 << 20                      # the layer of the drawn skin's own bodies
const OFF := 0.24                          # m before the face (couple.gd "off")
const FIT := 0.13                          # m: half of what a fish of 20 cm with tall fins needs round its middle
var sp: PhysicsDirectSpaceState3D; var _r := PhysicsRayQueryParameters3D.new(); var _b := PhysicsShapeQueryParameters3D.new(); var _s := SphereShape3D.new()
func hit(a: Vector3, b: Vector3) -> Dictionary: _r.from = a; _r.to = b; return sp.intersect_ray(_r)
func fits(p: Vector3, k: float) -> bool: _s.radius = k; _b.motion = Vector3.ZERO; _b.transform.origin = p; return sp.intersect_shape(_b, 1).is_empty()
func free_way(a: Vector3, b: Vector3, k: float) -> bool: _s.radius = k; _b.transform.origin = a; _b.motion = b - a; return sp.cast_motion(_b)[0] >= 1.0
static func _a(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var u := OS.get_cmdline_user_args(); var kp := KitPlay.new(); kp.g = KitPlay.make_game(u[0]); root.add_child(kp)
	while not kp.g.ready_done: await process_frame
	for i in 40: await physics_frame
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(u[1])); var w := func(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -float(q[1]))
	var a: Vector3 = w.call(d.from); var b: Vector3 = w.call(d.to); var eyes: Array = d.eyes.map(w); var unseen: Array = d.get("hidden", []).map(w); var mid := (a + b) * 0.5; var skin := Drawn.new(root, mid, 4.0); print("skin: ", skin._of.size(), " meshes, ", skin.solid(root, SKIN), " triangles")
	for i in 3: await physics_frame
	sp = root.get_world_3d().direct_space_state; _r.collision_mask = SKIN | 1; _b.collision_mask = SKIN | 1; _b.shape = _s
	var eye: Vector3 = eyes[0]; for e in eyes: if e.distance_to(mid) < eye.distance_to(mid): eye = e
	var along := (b - a).normalized(); var out := eye - mid; out.y = 0.0; out = (out - along * out.dot(along)).normalized(); var reach := float(d.get("reach", 0.5)); var got := []; var L := a.distance_to(b); var tried := 0
	var x := 0.0
	while x <= L:
		var h := -reach
		while h <= reach:
			tried += 1; var q := a + along * x + Vector3.UP * h; var g := hit(q + out * 1.0, q - out * 2.5); h += 0.07
			if g.is_empty(): continue
			var n := Vector3.ZERO; var side := along.cross(out).normalized()
			for k in 6: var o := (along * cos(TAU * k / 6) + side * sin(TAU * k / 6)) * 0.05; var f := hit(g.position + o + out * 0.25, g.position + o - out * 0.25); if not f.is_empty(): n += f.normal
			n = n.normalized()
			if n.dot(out) < 0.45 or n.y > 0.75 or n.y < float(d.get("under", -0.35)): continue
			var at: Vector3 = g.position + n * OFF
			if not fits(at, FIT) or not fits(at + n * 0.12, 0.17): continue
			var room := true      # room for its body as it picks, whichever way it came (couple.gd PICK)
			for k: float in [1.1, -1.1]: var look := -n + (along - n * along.dot(n)).normalized() * k; look.y = 0.0; look = look.normalized(); room = room and fits(g.position - Vector3(look.x * 0.913, -0.408, look.z * 0.913) * 0.17, 0.075) and fits(g.position - Vector3(look.x * 0.913, -0.408, look.z * 0.913) * (float(d.get("len", 0.23)) * 0.5 + 0.004), 0.065)      # ... and with its mouth in the crack; it overshoots by up to 2 cm
			if not room: continue
			var sees := eyes.filter(func(e): return hit(e, at).is_empty() and hit(e, at + Vector3.UP * 0.07).is_empty()).size()
			if d.get("camera", false): sees = mini(sees, eyes.filter(func(e: Vector3): var v := e - mid; v.y = 0.0; var c: Vector3 = e + v.normalized() * 2.6 + Vector3.UP * 0.7; return hit(c, at).is_empty() and hit(c, at + Vector3.UP * 0.07).is_empty()).size())      # an overhang hid them all from the player, who looks from behind her (foxfaces, 29 Dec)
			if sees * 2 < eyes.size() or unseen.any(func(e): return hit(e, at).is_empty()): continue
			got.append({"p": g.position, "n": n, "at": at, "x": x, "v": float(sees) / eyes.size() + 0.4 * n.dot(out)})
		x += 0.07
	if OS.has_environment("SAY"): for c in got: print("crack ", _a(c.at), " faces ", _a(c.n), " x ", snappedf(c.x, 0.01), " v ", snappedf(c.v, 0.01))
	print("cracks: ", got.size(), " of ", tried); var N := int(d.get("n", 7)); var gap := L / maxf(N - 1, 1)
	# the best row of N: each about one step farther than the last, up and down by turns, free water between
	got.sort_custom(func(p, q): return p.x < q.x); var best := []
	for i in got.size():
		var c: Dictionary = got[i]; c.sum = [c.v]; c.from = [-1]
		for k in range(1, N): c.sum.append(-1e9); c.from.append(-1)
		for j in i:
			var o: Dictionary = got[j]; var step: float = c.at.distance_to(o.at); var on: float = c.x - o.x
			if on < gap * 0.6 or step > gap * 1.9 or step < 0.3: continue
			var ok := -1
			for k in range(1, N):
				var s: float = o.sum[k - 1] + c.v - 2.0 * absf(on - gap) + minf(absf(c.at.y - o.at.y), 0.3)
				if o.sum[k - 1] < -1e8 or s <= c.sum[k]: continue
				if ok < 0: ok = int(free_way(o.at + o.n * 0.08, c.at + c.n * 0.08, 0.10))
				if ok == 1: c.sum[k] = s; c.from[k] = j
	var last := -1; var row := N - 1
	while row > 2 and last < 0:
		for i in got.size(): if got[i].sum[row] > -1e8 and (last < 0 or got[i].sum[row] > got[last].sum[row]): last = i
		if last < 0: row -= 1
	if last < 0: print("no row of cracks here"); quit(1); return
	while last >= 0: best.push_front(got[last]); last = got[last].from[row]; row -= 1
	# behind the shoulder: unseen, near an end, water to it round the corner
	var G := 0.25; var o0 := mid; var dist := {}; var from := {}; var todo := []; var home := Vector3i.MAX
	for e: Dictionary in [best[0], best[-1]]: var c := Vector3i(((e.at + e.n * 0.35 - o0) / G).round()); dist[c] = 0.0; todo.append(c)
	while not todo.is_empty():
		var c: Vector3i = todo.pop_front(); var q := o0 + Vector3(c) * G
		if not eyes.any(func(e): return hit(e, q).is_empty() or hit(e, q + Vector3.UP * 0.2).is_empty() or hit(e, q - Vector3.UP * 0.2).is_empty()) and fits(q, 0.52): home = c; break
		for s: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
			var to := c + s
			if dist.has(to) or Vector3(to).length() * G > 4.5 or not free_way(q, o0 + Vector3(to) * G, 0.16): continue
			dist[to] = dist[c] + 1; from[to] = c; todo.append(to)
	if home == Vector3i.MAX: print("no hiding place within 4.5 m (", dist.size(), " looked at)")
	else:
		d.back = _a(o0 + Vector3(home) * G); print("hiding place ", dist[home] * G, " m from an end: ", d.back)
	# the blue: near the row, where she sees the whole fish and nothing but open water behind it
	var cams: Array = eyes.map(func(e: Vector3): var v := e - mid; v.y = 0.0; return e + v.normalized() * 2.6 + Vector3.UP * 0.7)      # the player looks from behind her, not from her eyes
	var sky := {}; var free := func(e: Vector3, q: Vector3) -> float:
		for up in [0.0, 0.2, -0.16]: if not hit(e, q + Vector3.UP * up).is_empty(): return 0.0
		var v := (q - e).normalized(); var side := v.cross(Vector3.UP).normalized() * 0.3; var far := 25.0
		for o: Vector3 in [Vector3.ZERO, side, -side, Vector3.DOWN * 0.18, Vector3.UP * 0.25]: var g := hit(q + o, q + o + v * 25.0); if not g.is_empty(): far = minf(far, g.position.distance_to(q))
		return smoothstep(4.0, 14.0, far)
	for ix in range(-10, 11): for iy in range(-6, 11): for iz in range(-10, 11):
		var q := mid + Vector3(ix, iy, iz) * 0.25; var near := 1e9; for c in best: near = minf(near, q.distance_to(c.at))
		if near > 1.9 or not fits(q, 0.36): continue
		var v := 0.0; for e in cams: v += free.call(e, q) / cams.size() * clampf(6.0 / e.distance_to(q), 0.3, 1.2)      # and near her, so that they are large
		v -= 0.12 * near
		if v <= 0.2 or not sky.is_empty() and v <= sky.v: continue
		var ways := range(best.size()).filter(func(i): return free_way(best[i].at + best[i].n * 0.1, q, 0.13))
		if ways.size() < 2: continue
		if OS.has_environment("SAY"): print("blue? ", _a(q), " ", snappedf(v, 0.01), " ", ways, " ", cams.map(func(e): return snappedf(free.call(e, q), 0.1)))
		sky = {"v": v, "p": q, "from": ways}
	if sky.is_empty(): print("no place against the blue: they hang before the face"); d.erase("blue")
	else:
		var see := cams.filter(func(e): return free.call(e, sky.p) > 0.5); var look := Vector3.ZERO; for e in see: look += (sky.p - e).normalized()
		var side := look.cross(Vector3.UP).normalized(); d.blue = {"p": _a(sky.p), "side": _a(side), "from": sky.from}; print("blue: ", d.blue, ", open water behind from ", see.size(), " of ", eyes.size(), " places of hers")
	# the way round to the hiding place, for every crack and for the blue: the shortest, with as few bends as the rock allows
	d.erase("round"); d.erase("rounds")
	if home != Vector3i.MAX:
		var next := {home: home}; var line := [home]; var ends: Array = best.map(func(c): return c.at + c.n * 0.1); if d.has("blue"): ends.append(sky.p)
		while not line.is_empty():
			var c: Vector3i = line.pop_front()
			for s: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				var to := c + s
				if not next.has(to) and Vector3(to).length() * G <= 4.5 and free_way(o0 + Vector3(c) * G, o0 + Vector3(to) * G, 0.22): next[to] = c; line.append(to)
		d.rounds = ends.map(func(at: Vector3):
			var c := Vector3i.MAX; var o := Vector3i(((at - o0) / G).round()); var least := 1e9
			for dx in range(-3, 4): for dy in range(-3, 4): for dz in range(-3, 4):
				var k := o + Vector3i(dx, dy, dz); var far := at.distance_to(o0 + Vector3(k) * G)
				if next.has(k) and far < least and free_way(at, o0 + Vector3(k) * G, 0.10): least = far; c = k
			if c == Vector3i.MAX: print("  no way from ", at); return []
			var pts := [at]
			while c != home: pts.append(o0 + Vector3(c) * G); c = next[c]
			pts.append(o0 + Vector3(home) * G); var bends := []; var i := 0
			while i < pts.size() - 1:
				var j := pts.size() - 1
				while j > i + 1 and not free_way(pts[i], pts[j], 0.20 if i > 0 else 0.12): j -= 1
				i = j; bends.append(pts[i])
			return bends.slice(0, -1).map(_a))
		print("bends on the ways round: ", d.rounds)
	d.spots = best.map(func(c): return {"p": _a(c.p), "n": _a(c.n)})
	for c in best: print("  at ", _a(c.at), " faces ", _a(c.n), " seen ", snappedf(c.v, 0.01))
	FileAccess.open(u[1], FileAccess.WRITE).store_string(JSON.stringify(d) + "\n"); quit(int(home == Vector3i.MAX))
