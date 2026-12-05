## M12 World streaming, Godot adapter 0.2.0: turns CellStreamer plans into drawn cells without stalling the frame.
## A cell (key "x,z", kind "live" | "far") is made of up to two parts, both loaded off the main thread:
##   file     res://test_world/cells/<x>_<z>.tscn (live) / <x>_<z>_far.tscn (stand-in): authored content, threaded load.
##            A missing file is open water (nothing to load), never an error.
##   terrain  the ground from the world height record (adapters/godot/terrain_cells.gd), built on a WorkerThreadPool task.
## A cell is drawn only when all its parts are ready (it arrives whole), within budget_ms of main-thread work per frame.
## Two modes:
##   files only (no terrain): one streamer, 64 m cells, live ring + far ring of file stand-ins (0.1.0 behaviour).
##   terrain (use_terrain): the live streamer has no far ring; a second streamer (far_streamer) keeps 256 m FAR nodes of ground
##            around the viewers. A live cell is drawn only once its far node is (so every point has exactly one ground), and a
##            far node goes only once no live cell of it is drawn. File parts load with live cells.
## 0.2.1 (reef life thread, 5 Dec 2026): a cell's file part is instanced on a worker (only added on the main thread); .scn cells.
## 0.2.0 (open world streaming thread, 4 Dec 2026): terrain mode; the frame budget in ms (was 2 instances a frame); demote (files
## mode: a live cell leaving keeps drawing until its far stand-in is drawn); hole cutting under drawn cells in the same frame.
extends Node3D

@export var cells_dir := "res://test_world/cells"
@export var budget_ms := 0.8                 # main-thread time for making cells, per frame (at least one cell is made)
@export var max_instances_per_frame := 4
var streamer := CellStreamer.new()           # 64 m cells
var far_streamer: CellStreamer = null        # terrain mode: 256 m far nodes (its "live" set = the far nodes wanted)
var terrain: TerrainCells = null
var pending := {}    # id "key|kind" -> Job
var nodes := {}      # id -> Node3D
var queue := []      # Jobs ready to draw
var children := {}   # terrain mode: far key -> number of live cells of it drawn
var doomed := {}     # terrain mode: far keys no longer wanted but still under drawn live cells
var last := {}       # diagnostics of the last step: ms per phase, counts
var events: Array = []   # [{t, k, kind, what: "drawn"|"freed"}] since the caller last cleared it (tests log arrivals)
var record_events := false   # off in the game: nobody clears the list there, so it would grow for ever (S5 soak, 4 Dec)
var hidden := []     # terrain mode: ids made but held hidden until the near set is whole (fill after a teleport or spawn)
var _eye := Vector2(INF, INF)
## the ground under this square (x, z; m) was drawn or freed: what was captured of it (the water's floor map) is stale
## (water thread, 4 Dec: the floor map caught a cell's far stand-in, and the sea showed that coarser ground after the live cell came)
signal ground_changed(rect: Rect2)

class Job:
	extends RefCounted
	var k := ""
	var kind := ""
	var path := ""         # file part ("" = none)
	var file_done := true
	var scene: PackedScene = null
	var inst: Node = null      # the file part instanced on a worker (a scene not in the tree may be instanced off the main thread)
	var inst_task := -1
	var task := -1         # terrain part (WorkerThreadPool task id, -1 = none)
	var arrays := {}
	func id() -> String: return k + "|" + kind

## Terrain mode: ground from the world height record in 64 m live cells and 256 m far nodes (radii from far_radius_m).
func use_terrain(t: TerrainCells, w: WorldHeight, far_radius_m := 384.0) -> void:
	terrain = t
	streamer.far_radius = 0.0
	far_streamer = CellStreamer.new()
	far_streamer.cell_size = 256.0; far_streamer.live_radius = far_radius_m; far_streamer.far_radius = 0.0
	far_streamer.lookahead_s = streamer.lookahead_s; far_streamer.live_lookahead_max_m = 1e9
	far_streamer.hysteresis = streamer.hysteresis; far_streamer.replan_m = 8.0   # 256 m nodes: a coarser replan step is plenty
	t.setup(w, streamer, far_streamer)

func step(viewers: Array, eye = null) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	if terrain and eye != null:
		## One eye (critique 4 Dec): the morph is measured from one point, so the ground's rings follow that same point. Rings
		## round another viewer would sit inside its own detail but morph by the eye's distance, and crack. The eye takes the
		## velocity of the nearest viewer (the camera rides on the player), so look-ahead still works.
		_eye = Vector2(eye.x, eye.z)
		var near := {"x": eye.x, "z": eye.z, "vx": 0.0, "vz": 0.0}
		var best := INF
		for v in viewers:
			var d := Vector2(v.x - eye.x, v.z - eye.z).length()
			if d < best: best = d; near.vx = v.vx; near.vz = v.vz
		viewers = [near]
	var plan := streamer.update(viewers)
	var fplan := far_streamer.update(viewers) if far_streamer else {}
	var t1 := Time.get_ticks_usec()
	if far_streamer:
		for k in fplan.load_live: _request(k, "far")
	for k in plan.load_live: _request(k, "live")
	for k in plan.load_far: _request(k, "far")
	for k in plan.demote: _demote(k)
	var t2 := Time.get_ticks_usec()
	for k in plan.unload_live: _drop(k, "live")
	for k in plan.unload_far: _drop(k, "far")
	if far_streamer:
		for k in fplan.unload_live: doomed[k] = true
		for k in doomed.keys():
			if far_streamer.live.has(k): doomed.erase(k)          # wanted again
			elif children.get(k, 0) == 0: _free(k, "far"); doomed.erase(k)
	var t3 := Time.get_ticks_usec()
	var made := _poll()
	if terrain:
		terrain.flush()
		if eye != null: terrain.set_eye(eye)
	var t4 := Time.get_ticks_usec()
	last = {"plan_ms": (t1 - t0) / 1000.0, "request_ms": (t2 - t1) / 1000.0, "free_ms": (t3 - t2) / 1000.0, "poll_ms": (t4 - t3) / 1000.0,
		"requested": plan.load_live.size() + plan.load_far.size() + plan.demote.size() + (fplan.load_live.size() if far_streamer else 0),
		"freed": plan.unload_live.size() + plan.unload_far.size() + (fplan.unload_live.size() if far_streamer else 0),
		"instanced": made, "pending": pending.size(), "queued": queue.size()}
	return plan

func _path(k: String, kind: String) -> String:
	var p := "%s/%s%s" % [cells_dir, k.replace(",", "_"), "" if kind == "live" else "_far"]
	return p + ".scn" if ResourceLoader.exists(p + ".scn") else p + ".tscn"     # binary cells (reef life: instance buffers) or text

func _wanted(k: String, kind: String) -> bool:
	if kind == "live": return streamer.live.has(k)
	if far_streamer: return far_streamer.live.has(k) or doomed.has(k)
	return streamer.far.has(k)

func _request(k: String, kind: String) -> void:
	var j := Job.new(); j.k = k; j.kind = kind
	if pending.has(j.id()) or nodes.has(j.id()): return
	var path := _path(k, kind)
	if (kind == "live" or not far_streamer) and ResourceLoader.exists(path) and ResourceLoader.load_threaded_request(path) == OK:
		j.path = path; j.file_done = false
	if terrain:
		j.task = WorkerThreadPool.add_task(_build_terrain.bind(j), false, "terrain " + j.id())
	if j.path == "" and j.task < 0: return      # open water, nothing to draw
	pending[j.id()] = j

func _build_terrain(j: Job) -> void:
	j.arrays = terrain.build(j.k, j.kind)        # this job's own field; read by the main thread only after the task is done

func _demote(k: String) -> void:
	## files mode, live -> far: draw the far stand-in first; the live cell goes when it is drawn (or now, if there is none)
	if nodes.has(k + "|far"): _free(k, "live")
	else: _request(k, "far")
	if not nodes.has(k + "|far") and not pending.has(k + "|far"): _free(k, "live")   # nothing to draw there: open water

func _drop(k: String, kind: String) -> void:
	_free(k, kind)
	if kind == "live" and not far_streamer and not streamer.far.has(k): _free(k, "far")   # a far cell kept under a live one still loading

func _poll() -> int:
	for id in pending.keys():
		var j: Job = pending[id]
		if not j.file_done:
			var st := ResourceLoader.load_threaded_get_status(j.path)
			if st == ResourceLoader.THREAD_LOAD_LOADED:
				j.scene = ResourceLoader.load_threaded_get(j.path) as PackedScene; j.file_done = true
				if j.scene: j.inst_task = WorkerThreadPool.add_task(func(): j.inst = j.scene.instantiate(), false, "cell file " + j.id())
			elif st == ResourceLoader.THREAD_LOAD_FAILED or st == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				push_warning("cell load failed: " + j.path); j.file_done = true
		if j.task >= 0 and WorkerThreadPool.is_task_completed(j.task):
			WorkerThreadPool.wait_for_task_completion(j.task); j.task = -1
		if j.inst_task >= 0 and WorkerThreadPool.is_task_completed(j.inst_task):
			WorkerThreadPool.wait_for_task_completion(j.inst_task); j.inst_task = -1
		if j.file_done and j.task < 0 and j.inst_task < 0:
			pending.erase(id)
			if _wanted(j.k, j.kind): queue.append(j)
			elif j.inst: j.inst.free(); j.inst = null     # instanced on a worker but no longer wanted
	var n := 0
	var looked := 0
	var size := queue.size()
	var t0 := Time.get_ticks_usec()
	while looked < size and n < max_instances_per_frame and (n == 0 or (Time.get_ticks_usec() - t0) / 1000.0 < budget_ms):
		looked += 1
		var j: Job = queue.pop_front()
		if not _wanted(j.k, j.kind) or nodes.has(j.id()):
			if j.inst: j.inst.free(); j.inst = null
			continue
		if not _ready_to_draw(j): queue.append(j); continue
		var parent := terrain.parent_of(j.k) if far_streamer and j.kind == "live" else ""
		var node := Node3D.new(); node.name = "C_%s_%s" % [j.k.replace(",", "_"), j.kind]
		if terrain and not j.arrays.is_empty(): node.add_child(terrain.make_node(j.k, j.kind, j.arrays))
		if j.inst: node.add_child(j.inst); j.inst = null
		elif j.scene: node.add_child(j.scene.instantiate())
		add_child(node)
		nodes[j.id()] = node
		if far_streamer:
			if j.kind == "live": children[parent] = children.get(parent, 0) + 1
			if _near(j.k, j.kind) and _hold():
				node.visible = false; hidden.append(j.id())     # shown with the rest of the near set, in one frame
			else:
				_event({"t": Time.get_ticks_msec(), "k": j.k, "kind": j.kind, "what": "drawn"})
				terrain.set_covered(j.k, j.kind, true)
		else:
			_event({"t": Time.get_ticks_msec(), "k": j.k, "kind": j.kind, "what": "drawn"})
			if terrain: terrain.set_covered(j.k, j.kind, true)
			if j.kind == "live": _free(j.k, "far")    # the full cell replaces its stand-in
			else: _free(j.k, "live")                   # a demoted cell: its far stand-in is drawn now
		n += 1
	if not hidden.is_empty() and not _hold():
		for id in hidden:
			if not nodes.has(id): continue
			var p: PackedStringArray = id.split("|")
			nodes[id].visible = true; terrain.set_covered(p[0], p[1], true)
			_event({"t": Time.get_ticks_msec(), "k": p[0], "kind": p[1], "what": "drawn"})
		hidden.clear()
	return n

func _event(e: Dictionary) -> void:
	if record_events: events.append(e)
	if terrain:
		var size := terrain.cell if e.kind == "live" else terrain.far_cell
		ground_changed.emit(Rect2(terrain.origin_of(e.k, e.kind), Vector2(size, size)))

## Fill (spawn, teleport, a jump past the rings): a node arriving where the morph is not complete (nearer the eye than its
## tier's band end) would meet an undrawn neighbour's coarser ground with a different height: a crack. Such nodes are made
## hidden while any wanted node of that near set is still missing, then all shown in one frame (cheap: visibility + holes).
## In normal travel new nodes arrive beyond their band end (S3), so nothing is held.
func _near(k: String, kind: String) -> bool:
	if _eye.x == INF: return false
	var o := terrain.origin_of(k, kind)
	var size := terrain.cell if kind == "live" else terrain.far_cell
	var c := Vector2(clampf(_eye.x, o.x, o.x + size), clampf(_eye.y, o.y, o.y + size))
	return c.distance_to(_eye) < (terrain.live_band.y if kind == "live" else terrain.far_band.y)

func _hold() -> bool:
	for k in streamer.live:
		if _near(k, "live") and not nodes.has(k + "|live"): return true
	for k in far_streamer.live:
		if _near(k, "far") and not nodes.has(k + "|far"): return true
	return false

## Terrain mode: a live cell waits for its far node (one ground everywhere).
func _ready_to_draw(j: Job) -> bool:
	if not (far_streamer and j.kind == "live"): return true
	var pid := terrain.parent_of(j.k) + "|far"
	return nodes.has(pid) and (nodes[pid].visible or _near(j.k, "live"))   # a held parent only takes held children

func _free(k: String, kind: String) -> void:
	var id := k + "|" + kind
	if not nodes.has(id): return
	nodes[id].queue_free()
	nodes.erase(id)
	hidden.erase(id)
	_event({"t": Time.get_ticks_msec(), "k": k, "kind": kind, "what": "freed"})
	if far_streamer:
		terrain.set_covered(k, kind, false)
		if kind == "live":
			var p := terrain.parent_of(k)
			children[p] = children.get(p, 1) - 1
			if children[p] <= 0: children.erase(p)
		else:
			terrain.forget(k)
	elif terrain and not nodes.has(k + "|live") and not nodes.has(k + "|far"):
		terrain.set_covered(k, kind, false)

## Finish every job in flight (quit, tests): worker tasks must be waited on before the loader goes.
func drain() -> void:
	for id in pending:
		var j: Job = pending[id]
		if j.task >= 0: WorkerThreadPool.wait_for_task_completion(j.task); j.task = -1
	pending.clear()

func _exit_tree() -> void:
	drain()
