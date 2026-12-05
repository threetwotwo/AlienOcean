## Reef cell 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): the reef life of one streamed 64 m cell, as the stream loader
## loads it (assets/world/reef/cells/<x>_<z>.scn, built offline by tools/reef/build_cells.gd from colonies GROWN on the drawn ground by
## tools/reef/grow_cells.js). The scene holds everything already made: MultiMeshes per (chunk, mesh, detail tier, size band) and the
## collision as data, so instancing it costs the main thread little.
## - Draw: look/seabed_surface.gdshader (reef_tier path) picks each colony's detail by its size and distance and rides the ground's
##   CDLOD morph; this script keeps the three shared tier materials told where the eye is (the eye the ground morphs from).
## - Collision: hard colonies (convex hull of their own far mesh, scaled) on static bodies, soft ones (fans, whips, black coral
##   trees: swim through, as DressCell's grass) as spheres on areas, one of each per 8 m chunk, made straight on the physics server
##   (no nodes), one chunk a frame nearest the eye first, so a cell arriving costs no frame spike. Ray hits report this node.
class_name ReefCell
extends Node3D

const MATS := ["res://assets/world/reef/lib/reef_t0.tres", "res://assets/world/reef/lib/reef_t1.tres", "res://assets/world/reef/lib/reef_t2.tres"]
const BUDGET_MS := 0.3
@export var shapes: Array[Shape3D] = []            # shared hull shapes (mesh frame) + one unit sphere
@export var hard_xf: PackedFloat32Array            # 13 floats a hard colony: basis columns (9, scaled), origin (3), shape index
@export var soft_xf: PackedFloat32Array            # 5 floats a soft colony: centre (3), radius, shape index (the unit sphere)
@export var fill_chunks: PackedFloat32Array        # 4 floats an 8 m chunk: centre x z, end of its hard rows, end of its soft rows
@export var seat: PackedVector3Array               # every colony's seat (world) and radius: the worker picks what each tier draws
@export var radius: PackedFloat32Array
const K := [6.0, 25.0, 70.0]                       # = the tier materials' reef_k / reef_min / END / reef_t0_min
const END := 80.0
const T0_MIN := 0.75
const PICK_MARGIN := 1.5                           # the worker picks with this slack, so it reruns only every MOVE_M of eye travel
const MOVE_M := 1.0
static var _registered := false
static var _eye_owner := 0
static var _mats := []
var _chunk_order := PackedInt32Array()             # fill chunks, nearest the eye first
var _next := 0                                     # next chunk to fill
var _mmis := []                                    # [mmi, tier, ids, src]
var _last_eye := Vector3(1e9, 1e9, 1e9)
var _task := -1                                    # the picking job (WorkerThreadPool)
var _picked := []                                  # its result: per MultiMesh [buffer, count, aabb]
var picks := 0                                     # pick jobs applied (checks)
var pick_all := false                              # planted fault (tests/test_reef_cell.gd --fault no_pick): give the GPU every instance

func _ready() -> void:
	if _mats.is_empty():
		for p in MATS: _mats.append(load(p))
	var t := _terrain()
	if t != null:
		if not _registered:
			for m in _mats: t.add_morph_material(m)
			_registered = true
	elif _eye_owner == 0:
		_eye_owner = get_instance_id()     # no streamed ground (a test scene): one cell drives the eye from the camera
	for c in get_children():
		if c is MultiMeshInstance3D:
			var ids: PackedInt32Array = c.get_meta("ids")
			(c as MultiMeshInstance3D).multimesh.instance_count = ids.size()
			(c as MultiMeshInstance3D).multimesh.visible_instance_count = 0
			_mmis.append([c, int(c.get_meta("tier")), ids, c.get_meta("src")])
	_sort(_eye())
	_last_eye = _eye(); _task = WorkerThreadPool.add_task(_pick.bind(_last_eye), false, "reef pick")   # drawn when it is done (no main-thread spike)

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _eye_owner == get_instance_id(): _eye_owner = 0
	for r in _bodies: PhysicsServer3D.free_rid(r)
	_bodies.clear()

func _eye() -> Vector3:
	if not _mats.is_empty() and _mats[0]: return (_mats[0] as ShaderMaterial).get_shader_parameter("morph_eye")
	return Vector3.ZERO

func _sort(eye: Vector3) -> void:
	var d := []
	for i in fill_chunks.size() / 4: d.append([Vector2(fill_chunks[i * 4] - eye.x, fill_chunks[i * 4 + 1] - eye.z).length_squared(), i])
	d.sort_custom(func(a, b): return a[0] < b[0])
	_chunk_order.resize(d.size())
	for i in d.size(): _chunk_order[i] = d[i][1]

## The GPU is given only the colonies that can show at this eye (each tier's own size x distance window, with PICK_MARGIN slack):
## a worker copies their rows to the front of each MultiMesh's buffer; the shader then draws each one exactly in its window.
static func _end(t: int, r: float) -> float:
	return 0.0 if t < 0 else clampf(K[t] * r, 0.0, END)

func _pick(eye: Vector3) -> void:      # worker thread: reads only this cell's own arrays, writes _picked
	var n := seat.size()
	var d := PackedFloat32Array(); d.resize(n)
	for i in n: d[i] = seat[i].distance_to(eye)
	var out := []
	for e in _mmis:
		var t: int = e[1]; var ids: PackedInt32Array = e[2]; var src: PackedFloat32Array = e[3]
		var buf := PackedFloat32Array(); buf.resize(src.size())
		var k := 0
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for j in ids.size():
			var i := ids[j]; var r := radius[i]
			var a := _end(t - 1, r)
			if t == 1 and _end(0, r) < T0_MIN: a = 0.0
			if not pick_all and (d[i] < a - PICK_MARGIN or d[i] >= _end(t, r) + PICK_MARGIN): continue
			for q in 16: buf[k * 16 + q] = src[j * 16 + q]
			var o := Vector3(src[j * 16 + 3], src[j * 16 + 7], src[j * 16 + 11])
			lo = lo.min(o); hi = hi.max(o)
			k += 1
		out.append([buf, k, AABB(lo - Vector3.ONE * 2.0, hi - lo + Vector3.ONE * 4.0) if k > 0 else AABB()])
	_picked = out

## Picks for this eye now (blocking; tests and the first draw use it).
func pick_now(eye: Vector3) -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_pick(eye); _apply(); _last_eye = eye

func _apply() -> void:
	for i in _mmis.size():
		var mi: MultiMeshInstance3D = _mmis[i][0]; var res: Array = _picked[i]
		var mm := mi.multimesh
		if int(res[1]) > 0: RenderingServer.multimesh_set_buffer(mm.get_rid(), res[0])
		mm.visible_instance_count = int(res[1])
		mm.custom_aabb = res[2]
		mi.visible = int(res[1]) > 0
	picks += 1

func _process(_dt: float) -> void:
	if _eye_owner == get_instance_id():
		var cam := get_viewport().get_camera_3d()
		if cam: for m in _mats: (m as ShaderMaterial).set_shader_parameter("morph_eye", cam.global_position)
	var eye := _eye()
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()
	elif _task < 0 and eye.distance_to(_last_eye) > MOVE_M:
		_last_eye = eye; _task = WorkerThreadPool.add_task(_pick.bind(eye), false, "reef pick")
	if _next < _chunk_order.size(): fill(BUDGET_MS)

## Adds collision shapes for up to budget_ms (nearest the eye first); returns true when all are in. budget_ms < 0: all now.
## One static body and one area per 16 m chunk, its shapes added while it is out of the space and put in the space once (adding
## shapes one by one to a body in the space rebuilt its compound every time: 0.3 ms a shape).
var _bodies := []
func fill(budget_ms: float) -> bool:
	var t0 := Time.get_ticks_usec()
	var ps := PhysicsServer3D
	var space := get_world_3d().space
	while _next < _chunk_order.size():
		var c := _chunk_order[_next]; _next += 1
		var h0 := 0 if c == 0 else int(fill_chunks[c * 4 - 2]); var h1 := int(fill_chunks[c * 4 + 2])
		var s0 := 0 if c == 0 else int(fill_chunks[c * 4 - 1]); var s1 := int(fill_chunks[c * 4 + 3])
		if h1 > h0:
			var body := ps.body_create(); ps.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			ps.body_attach_object_instance_id(body, get_instance_id())
			for i in range(h0, h1):
				var o := i * 13
				var b := Basis(Vector3(hard_xf[o], hard_xf[o + 1], hard_xf[o + 2]), Vector3(hard_xf[o + 3], hard_xf[o + 4], hard_xf[o + 5]), Vector3(hard_xf[o + 6], hard_xf[o + 7], hard_xf[o + 8]))
				ps.body_add_shape(body, shapes[int(hard_xf[o + 12])].get_rid(), Transform3D(b, Vector3(hard_xf[o + 9], hard_xf[o + 10], hard_xf[o + 11])))
			ps.body_set_space(body, space); _bodies.append(body)
		if s1 > s0:
			var area := ps.area_create(); ps.area_attach_object_instance_id(area, get_instance_id()); ps.area_set_monitorable(area, true)
			for i in range(s0, s1):
				var o := i * 5
				ps.area_add_shape(area, shapes[int(soft_xf[o + 4])].get_rid(), Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * soft_xf[o + 3]), Vector3(soft_xf[o], soft_xf[o + 1], soft_xf[o + 2])))
			ps.area_set_space(area, space); _bodies.append(area)
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms: break
	return _next >= _chunk_order.size()

func _terrain() -> TerrainCells:
	var n := get_parent()
	while n != null:
		if "terrain" in n and n.get("terrain") is TerrainCells: return n.get("terrain")     # the stream loader (no class_name)
		n = n.get_parent()
	return null

## Stats for checks.
func stats() -> Dictionary:
	var s := {"mmi": 0, "instances": [0, 0, 0], "hard": hard_xf.size() / 13, "soft": soft_xf.size() / 5, "chunks_filled": _next}
	for mmi in find_children("*", "MultiMeshInstance3D", true, false):
		s.mmi += 1
		s.instances[int(mmi.get_meta("tier", 0))] += (mmi as MultiMeshInstance3D).multimesh.instance_count
	return s
