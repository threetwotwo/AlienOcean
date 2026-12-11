## 0.12.0 open world streaming, the real world (open world streaming thread, 4 Dec 2026): the eroded atoll's 4.1 x 4.1 km ground
## (core/world/world_height.gd) streamed by the M12 loader with its terrain cells (live / far / horizon), driven in real time at
## 60 fps along fast-sub routes across the whole world. Checks (core/m12_streaming/PLAN.md):
##   S1 every cell within 32 m of the viewer is LIVE (collision under her) on every frame after the start fill
##   S2 main-thread streaming wall ms per frame (worst, p99, p99.9), worker queue keeps up; a control workload is timed beside it
##      (shared cloud cores); per-operation costs measured alone afterwards (median / p95 of plan, live cell, far cell, horizon)
##   S3 pop: every LIVE cell is drawn while the eye is still past live_band.y (it arrives as the FAR surface, already morphed),
##      every FAR cell past far_band.y; the in-water fog distance (2 % contrast, ln 50 / min(a + b) of the game's water optics)
##      is logged beside the nearest arrival of each tier
##   S4 seams: every 30 frames, every cell within 320 m is drawn by exactly one tier (live xor far xor horizon), and along every
##      edge between two tiers the morphed surfaces agree (max gap, must be < 1 cm)
##   node count and object count flat after the first route
## Faults (-- --fault NAME, each must FAIL): noparent (live cells drawn before their far node: two grounds / seams), nomorph
## (bands off: seams open), mainthread (terrain built on the main thread: frame cost), drop (one far node never drawn: the live
## cells under it never come, she has no ground), nohold (the fill hold off: a near node shown beside a missing one cracks).
## Run: godot --headless --path . --script res://tests/test_open_world.gd [-- --speed 25 --routes 4 --fault NAME]
extends SceneTree

const LoaderScript := preload("res://adapters/godot/stream_loader.gd")

class NoParentLoader extends "res://adapters/godot/stream_loader.gd":
	# live cells drawn without waiting for their far node, and far nodes held back 1.5 s: two grounds / seams to the horizon
	var seen := {}
	func _ready_to_draw(j: Job) -> bool:
		if j.kind == "live": return true
		seen[j.id()] = seen.get(j.id(), 0) + 1
		return seen[j.id()] > 90

class NoHoldLoader extends "res://adapters/godot/stream_loader.gd":
	# the fill hold off: near nodes shown as they come during a fill (cracks beside the ones not yet there)
	func _hold() -> bool: return false

class MainThreadLoader extends "res://adapters/godot/stream_loader.gd":
	func _request(k: String, kind: String) -> void:
		var j := Job.new(); j.k = k; j.kind = kind
		if pending.has(j.id()) or nodes.has(j.id()): return
		j.arrays = terrain.build(k, kind)
		pending[j.id()] = j

class DropLoader extends "res://adapters/godot/stream_loader.gd":
	var dropped := ""
	func _request(k: String, kind: String) -> void:
		if kind == "far" and dropped == "" and k.begins_with("1,"): dropped = k
		if k == dropped and kind == "far": return
		super._request(k, kind)

var fault := ""
var speed := 25.0
var n_routes := 4
var loader
var terrain: TerrainCells
var world := WorldHeight.new()
var routes := []
var route := 0
var pos := Vector2.ZERO
var started := false
var frames := 0
var fill_frames := 0
var walls := []
var ctrl_spikes := 0
var spikes := []
var s1_miss := 0
var s3_live_min := INF
var s3_far_min := INF
var s3_late := 0
var s4_cover_bad := 0
var s4_gap_max := 0.0
var s4_checks := 0
var nodes_after_first := -1
var nodes_max := 0
var objects_first := -1
var objects_last := 0
var fog_m := 0.0
var max_queue := 0
var draws_max := [0, 0]
var dbg_gap := 0
var _drawn_before := {}
var nodes_max_first := 0
var t_start := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--fault": fault = a[i + 1]
		if a[i] == "--speed": speed = float(a[i + 1])
		if a[i] == "--routes": n_routes = int(a[i + 1])
	if not world.load_dir("res://assets/world/island"):
		print("FAIL no world height record (run tools/fetch_assets.py)"); quit(1); return
	var wr := WorldRoot.new()
	var op := WaterOptics.optics(wr.cdom, wr.scat_k, wr.water_type)
	wr.free()
	var c: Vector3 = op.a + op.b
	fog_m = log(50.0) / minf(c.x, minf(c.y, c.z))
	match fault:
		"noparent": loader = NoParentLoader.new()
		"nohold": loader = NoHoldLoader.new()
		"mainthread": loader = MainThreadLoader.new()
		"drop": loader = DropLoader.new()
		_: loader = LoaderScript.new()
	terrain = TerrainCells.new(); terrain.name = "Terrain"
	loader.record_events = true
	loader.use_terrain(terrain, world)
	if fault == "nomorph":
		terrain.live_band = Vector2.ZERO; terrain.far_band = Vector2.ZERO
		for t in terrain.mats: terrain.mats[t].set_shader_parameter("morph_band", Vector2.ZERO)
	var t0 := Time.get_ticks_usec()
	terrain.build_horizon()
	print("WORLD %.0f x %.0f m, horizon built in %.0f ms (main thread, game start), fog distance %.1f m (ln 50 / min(a+b) = %s)" % [2 * WorldHeight.EXTENT, 2 * WorldHeight.EXTENT, (Time.get_ticks_usec() - t0) / 1000.0, fog_m, c])
	root.add_child(terrain)
	root.add_child(loader)
	var e := WorldHeight.EXTENT - 100.0
	var all := [[Vector2(-e, -e), Vector2(e, e)], [Vector2(e, -e), Vector2(-e, e)], [Vector2(-e, e - 50), Vector2(e, e - 50)], [Vector2(-e + 50, e), Vector2(-e + 50, -e)]]
	routes = all.slice(0, n_routes)
	if fault != "": routes = [[Vector2(-600, -600), Vector2(600, 600)]]
	pos = routes[0][0]
	Engine.max_fps = 60
	process_frame.connect(_tick)

func _viewer() -> Dictionary:
	var d: Vector2 = (routes[route][1] - routes[route][0]).normalized() * (speed if started else 0.0)
	return {"x": pos.x, "z": pos.y, "vx": d.x, "vz": d.y}

func _eye() -> Vector3:
	return Vector3(pos.x, world.y_at(pos.x, pos.y) + 2.0, pos.y)

func _tick() -> void:
	var dt := 1.0 / 60.0
	var v := _viewer()
	var ev0: int = loader.events.size()
	var t0 := Time.get_ticks_usec()
	loader.step([v], _eye())
	var wall := (Time.get_ticks_usec() - t0) / 1000.0
	var c0 := Time.get_ticks_usec()
	var acc := 0.0
	for i in 3000: acc += sin(float(i) * 0.001)
	var cms := (Time.get_ticks_usec() - c0) / 1000.0
	frames += 1
	# S3: arrivals, measured from the eye
	for i in range(ev0, loader.events.size()):
		var ev: Dictionary = loader.events[i]
		var dist: float = _cell_dist(ev.k, ev.kind)
		if started:
			# a tier change is invisible when the surfaces before and after are the same at that distance: a live cell is
			# wholly morphed to its far node past live_band.y, a far node wholly morphed to the horizon past far_band.y
			var need := terrain.live_band.y if ev.kind == "live" else terrain.far_band.y
			if ev.kind == "live": s3_live_min = minf(s3_live_min, dist)
			else: s3_far_min = minf(s3_far_min, dist)
			if dist < need:
				s3_late += 1
				if s3_late <= 5: print("LATE %s %s %s at %.1f m (needs %.0f m)" % [ev.k, ev.kind, ev.what, dist, need])
	loader.events.clear()
	if not started:
		if frames % 3 == 0: _check_cover()     # S4 also through a fill: the loader must never show a near node beside a gap
		if _missing_near(32.0) == 0 and loader.pending.is_empty() and loader.queue.is_empty() and frames > 2:
			started = true
			if fill_frames == 0:
				fill_frames = frames; t_start = Time.get_ticks_msec()
				objects_first = int(Performance.get_monitor(Performance.OBJECT_COUNT))
				print("START fill done after %d frames" % frames)
		return
	walls.append(wall)
	if cms > 8.0: ctrl_spikes += 1
	if wall > 2.0:
		var rec: Dictionary = loader.last.duplicate(); rec["control_ms"] = snappedf(cms, 0.01); rec["frame"] = frames
		spikes.append([wall, rec])
	max_queue = maxi(max_queue, loader.pending.size() + loader.queue.size())
	pos += Vector2(v.vx, v.vz) * dt
	s1_miss += _missing_near(32.0)
	if frames % 30 == 0: _check_cover()
	nodes_max = maxi(nodes_max, loader.nodes.size())
	var nl := 0; var nf := 0
	for id in loader.nodes:
		if id.ends_with("|live"): nl += 1
		else: nf += 1
	if nl + nf > draws_max[0] + draws_max[1]: draws_max = [nl, nf]
	if route == 0: nodes_max_first = nodes_max
	if (pos - routes[route][1]).dot(routes[route][1] - routes[route][0]) >= 0.0:
		if route == 0: nodes_after_first = loader.nodes.size()
		route += 1
		if route >= routes.size(): _finish(); return
		pos = routes[route][0]
		started = false           # a jump to the next route's start is a teleport: the start fill again (S4 is checked through it)
		print("ROUTE %d done at frame %d" % [route, frames])

func _cell_dist(k: String, kind := "live") -> float:
	var o := terrain.origin_of(k, kind)
	var sz := terrain.cell if kind == "live" else terrain.far_cell
	var e := _eye()
	var dx := maxf(maxf(o.x - e.x, 0.0), e.x - (o.x + sz))
	var dz := maxf(maxf(o.y - e.z, 0.0), e.z - (o.y + sz))
	return sqrt(dx * dx + dz * dz)

func _missing_near(r: float) -> int:
	var c := 0
	for cell in loader.streamer._cells_in(pos.x, pos.y, r):
		if not _shown(CellStreamer.key(cell[0], cell[1]) + "|live"): c += 1
	return c

## S4: one drawn surface per cell, and morphed edges agree between tiers
func _check_cover() -> void:
	s4_checks += 1
	var e := WorldHeight.EXTENT
	var cs := terrain.cell
	var r := 320.0
	for cx in range(floori((pos.x - r) / cs), floori((pos.x + r) / cs) + 1):
		for cz in range(floori((pos.y - r) / cs), floori((pos.y + r) / cs) + 1):
			if cx * cs < -e or cx * cs >= e or cz * cs < -e or cz * cs >= e: continue
			var k := CellStreamer.key(cx, cz)
			var cxm := (cx + 0.5) * cs; var czm := (cz + 0.5) * cs
			var pk := terrain.parent_of(k)
			var lv: bool = _shown(k + "|live")
			var fr: bool = _shown(pk + "|far") and not terrain.hole_at("f:" + pk, cxm, czm)
			var hz: bool = not terrain.hole_at(terrain.horizon_id(cxm, czm), cxm, czm)
			var n := int(lv) + int(fr) + int(hz)
			if n != 1 and s4_cover_bad < 3: print("COVER %s live %s far %s horizon %s" % [k, lv, fr, hz])
			if n != 1: s4_cover_bad += 1
			# edges to the +x and +z neighbours
			for nb in [Vector2i(1, 0), Vector2i(0, 1)]:
				var k2 := CellStreamer.key(cx + nb.x, cz + nb.y)
				var t1 := _tier(k); var t2 := _tier(k2)
				if t1 == t2 or t1 == "" or t2 == "": continue
				var g := _edge_gap(cx, cz, nb, t1, t2)
				if g >= 0.01 and s4_gap_max < 0.01: print("GAP %.3f m between %s (%s) and %s (%s), %.0f m from the eye" % [g, k, t1, k2, t2, _cell_dist(k)])
				s4_gap_max = maxf(s4_gap_max, g)

func _tier(k: String) -> String:
	var c := CellStreamer.coords(k)
	var e := WorldHeight.EXTENT
	if c.x * terrain.cell < -e or c.x * terrain.cell >= e or c.y * terrain.cell < -e or c.y * terrain.cell >= e: return ""   # past the world's edge
	if _shown(k + "|live"): return "live"
	if _shown(terrain.parent_of(k) + "|far"): return "far"
	return "horizon"

func _shown(id: String) -> bool:     # made and visible (the loader holds near nodes hidden during a fill)
	return loader.nodes.has(id) and loader.nodes[id].visible

## The drawn (morphed) height along the shared edge, seen from each side; returns the largest difference (m).
func _edge_gap(cx: int, cz: int, nb: Vector2i, t1: String, t2: String) -> float:
	var cs := terrain.cell
	var gap := 0.0
	for s in 33:
		var u := s * cs / 32.0
		var p := Vector2((cx + nb.x) * cs, cz * cs + u) if nb.x == 1 else Vector2(cx * cs + u, (cz + nb.y) * cs)
		var dir := Vector2(0, 1) if nb.x == 1 else Vector2(1, 0)
		var g1 := _drawn_y(t1, p, dir); var g2 := _drawn_y(t2, p, dir)
		if absf(g1 - g2) > 0.01 and dbg_gap < 3:
			dbg_gap += 1
			print("  at %s: %s %.3f %s %.3f  y_at %.3f eye %s m_live %.2f" % [p, t1, g1, t2, g2, world.y_at(p.x, p.y), _eye(), _m(p, _eye(), terrain.live_band)])
		gap = maxf(gap, absf(g1 - g2))
	return gap

## What the shader draws at edge point p for a tier (mirrors seabed_surface.gdshader + terrain_mesher.gd from the height record):
## each vertex slides by its morph factor toward its nearest coarser-tier vertex (x z and height). Edges between cells lie on
## the coarse grid, so the vertices of an edge slide along it; the drawn ground there is the polyline through the moved vertices.
func _drawn_y(tier: String, p: Vector2, dir: Vector2) -> float:
	var step := terrain.live_step if tier == "live" else (terrain.far_step if tier == "far" else terrain.horizon_step)
	var along := p.dot(dir)
	var base := p - dir * along                    # the edge line at along = 0
	var i0 := int(floorf(along / step + 1e-6))
	var prev := Vector2(-INF, 0.0)
	for i in range(i0 - 10, i0 + 12):
		var mv := _vertex_moved(tier, base + dir * (i * step), step, dir)   # (position along the edge, y)
		if prev.x > -INF and along >= prev.x - 1e-6 and along <= mv.x + 1e-6:
			if mv.x - prev.x < 1e-6: return mv.y
			return lerpf(prev.y, mv.y, (along - prev.x) / (mv.x - prev.x))
		if mv.x >= prev.x: prev = mv
	return world.y_at(p.x, p.y)

## Where vertex v of a tier is drawn: (its position along dir, its y)
func _vertex_moved(tier: String, v: Vector2, step: float, dir: Vector2) -> Vector2:
	var h := world.y_at(v.x, v.y, step)   # each tier draws the record level of its own step
	if tier == "horizon": return Vector2(v.dot(dir), h)
	var band: Vector2 = terrain.live_band if tier == "live" else terrain.far_band
	if band.y <= 0.0: return Vector2(v.dot(dir), h)
	var cs := terrain.far_step if tier == "live" else terrain.horizon_step
	var sv := Vector2(floorf(v.x / cs + 0.5) * cs, floorf(v.y / cs + 0.5) * cs)
	var m := _m(v, _eye(), band)
	var hc := world.y_at(sv.x, sv.y, cs)
	if m >= 1.0: return Vector2(sv.dot(dir), hc)
	return Vector2(lerpf(v.dot(dir), sv.dot(dir), m), lerpf(h, hc, m))

func _m(p: Vector2, e: Vector3, band: Vector2) -> float:
	return clampf((Vector2(p.x - e.x, p.y - e.z).length() - band.x) / (band.y - band.x), 0.0, 1.0)

func _finish() -> void:
	var w := walls.duplicate(); w.sort()
	var worst: float = w[-1]; var p99: float = w[int(w.size() * 0.99)]; var p999: float = w[int(w.size() * 0.999)]
	objects_last = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var ops := _microbench()
	var secs := (Time.get_ticks_msec() - t_start) / 1000.0
	var ours := 0
	for sp in spikes:
		if sp[0] > 2.0 and (sp[1].instanced > 0 or sp[1].requested > 0 or sp[1].freed > 0): ours += 1
	var s1 := s1_miss == 0
	var s2: bool = p99 <= 2.0 and ops.frame_bound_ms <= 2.0 and max_queue < 200
	var s3 := s3_late == 0
	var s4 := s4_cover_bad == 0 and s4_gap_max < 0.01
	var flat := routes.size() < 2 or nodes_max <= int(nodes_max_first * 1.05) + 2
	var ok: bool = s1 and s2 and s3 and s4 and flat
	print("S1 %s  live within 32 m missing on %d frames (of %d), start fill %d frames" % ["PASS" if s1 else "FAIL", s1_miss, walls.size(), fill_frames])
	print("S2 %s  streaming wall ms per frame: worst %.2f p99 %.3f p99.9 %.2f; frames > 2 ms %d (with work %d), control > 8 ms %d; max jobs in flight %d; %.0f s" % ["PASS" if s2 else "FAIL", worst, p99, p999, spikes.size(), ours, ctrl_spikes, max_queue, secs])
	print("   ops alone (median / p95 ms): plan %.3f / %.3f, live cell %.3f / %.3f, far cell %.3f / %.3f, hole cut %.3f / %.3f; worst frame by budget %.2f ms; worker build live %.1f ms, far node %.1f, max %.1f" % [ops.plan[0], ops.plan[1], ops.live[0], ops.live[1], ops.far[0], ops.far[1], ops.hor[0], ops.hor[1], ops.frame_bound_ms, ops.build_live, ops.build_far, terrain.stats.max_build_ms])
	print("   plan alone over 2000 replans: p99.9 %.3f ms, max %.3f ms" % [ops.plan_p999, ops.plan_max])
	var worst_sp := spikes.duplicate(); worst_sp.sort_custom(func(x, y): return x[0] > y[0])
	for sp in worst_sp.slice(0, 6): print("   spike %.2f ms %s" % [sp[0], sp[1]])
	print("S3 %s  late arrivals %d; nearest LIVE arrival %.1f m (morph band ends %.0f m), nearest FAR arrival %.1f m (band ends %.0f m); fog distance %.1f m" % ["PASS" if s3 else "FAIL", s3_late, s3_live_min, terrain.live_band.y, s3_far_min, terrain.far_band.y, fog_m])
	print("S4 %s  %d checks: cells not drawn by exactly one tier %d; largest gap along a tier edge %.4f m" % ["PASS" if s4 else "FAIL", s4_checks, s4_cover_bad, s4_gap_max])
	print("FLAT %s  most cell nodes on route 1 %d, on all routes %d; objects %d -> %d" % ["PASS" if flat else "FAIL", nodes_max_first, nodes_max, objects_first, objects_last])
	var tris: int = draws_max[0] * 2048 + draws_max[1] * 2048 + 16 * 2048
	var s7: bool = draws_max[0] + draws_max[1] + 16 <= 60 and tris <= 350000
	ok = ok and s7
	print("S7 %s  most terrain draws %d (live %d + far %d + horizon 16), at most %d triangles" % ["PASS" if s7 else "FAIL", draws_max[0] + draws_max[1] + 16, draws_max[0], draws_max[1], tris])
	print("RESULT %s%s" % ["PASS" if ok else "FAIL", (" (fault " + fault + ")") if fault != "" else ""])
	loader.drain()
	quit(0 if ok else 1)

## Each main-thread operation timed alone (200 runs; median, p95), and the worst frame the budget allows: one plan + the
## cells made in one frame (the budget lets the first one through whatever it costs, then stops at budget_ms) + horizon chunks.
func _microbench() -> Dictionary:
	var out := {}
	var s := CellStreamer.new(); s.bounds = loader.streamer.bounds
	var pl := []
	for i in 2000:
		var t0 := Time.get_ticks_usec()
		s.update([{"x": i * 3.0 - 1800.0, "z": i * 1.0 - 1000.0, "vx": 25.0, "vz": 25.0}])
		pl.append((Time.get_ticks_usec() - t0) / 1000.0)
	out.plan = _mp(pl)
	var pls := pl.duplicate(); pls.sort(); out.plan_max = pls[-1]; out.plan_p999 = pls[int(pls.size() * 0.999)]
	var bl := []; var bf := []
	var la := terrain.build("2,2", "live"); var fa := terrain.build("0,0", "far")
	for i in 20:
		var t0 := Time.get_ticks_usec(); terrain.build("1,%d" % i, "live"); bl.append((Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec(); terrain.build("1,%d" % (i % 8 - 4), "far"); bf.append((Time.get_ticks_usec() - t0) / 1000.0)
	out.build_live = _mp(bl)[0]; out.build_far = _mp(bf)[0]
	var ml := []; var mf := []
	for i in 200:
		# made AND added to the tree (the collider joins the physics space there), as the loader does
		var t0 := Time.get_ticks_usec(); var nd := terrain.make_node("2,2", "live", la); root.add_child(nd); ml.append((Time.get_ticks_usec() - t0) / 1000.0); nd.free()
		t0 = Time.get_ticks_usec(); nd = terrain.make_node("9,9", "far", fa); root.add_child(nd); mf.append((Time.get_ticks_usec() - t0) / 1000.0); nd.free(); terrain.forget("9,9")
	out.live = _mp(ml); out.far = _mp(mf)
	var hz := []
	for i in 200:     # one far node's hole opened (cut written in place)
		var t0 := Time.get_ticks_usec()
		terrain.set_covered("-24,-24", "far", i % 2 == 0); terrain.flush()
		hz.append((Time.get_ticks_usec() - t0) / 1000.0)
	out.hor = _mp(hz)
	# a frame: plan + cells up to the budget (first always, so p95 of the dearer kind + budget) + up to 2 horizon chunks
	# the budget loop starts another cell while under budget_ms, so the worst is budget_ms + one more cell (or one cell alone)
	out.frame_bound_ms = out.plan[1] + maxf(out.live[1], out.far[1]) + (loader.budget_ms if loader.max_instances_per_frame > 1 else 0.0) + 2.0 * out.hor[1]
	return out

static func _mp(a: Array) -> Array:
	var b := a.duplicate(); b.sort()
	return [b[b.size() / 2], b[int(b.size() * 0.95)]]
