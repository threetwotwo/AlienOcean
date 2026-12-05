## Reef cell 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): the reef life of one streamed 64 m cell, as the stream loader
## loads it (assets/world/reef/cells/<x>_<z>.scn, built offline by tools/reef/build_cells.gd from colonies GROWN on the drawn ground by
## tools/reef/grow_cells.js). The scene holds everything already made: MultiMeshes per (chunk, mesh, detail tier, size band) and the
## collision as data, so instancing it costs the main thread little.
## - Draw: look/seabed_surface.gdshader (reef_tier path) picks each colony's detail by its size and distance and rides the ground's
##   CDLOD morph; this script keeps the shared material told where the eye is (the eye the ground morphs from).
## - Collision: hard colonies (convex hull of their own far mesh, scaled) on static bodies, soft ones (fans, whips, black coral
##   trees: swim through, as DressCell's grass) as spheres on areas, one of each per 8 m chunk, made straight on the physics server
##   (no nodes), one chunk a frame nearest the eye first, so a cell arriving costs no frame spike. Ray hits report this node.
class_name ReefCell
extends Node3D

const MATS := ["res://assets/world/reef/lib/reef.tres"]   # one material: each MultiMesh carries its own detail window (instance uniform reef_win)
const BUDGET_MS := 0.3
@export var shapes: Array[Shape3D] = []            # shared hull shapes (mesh frame) + one unit sphere
@export var hard_xf: PackedFloat32Array            # 13 floats a hard colony: basis columns (9, scaled), origin (3), shape index
@export var soft_xf: PackedFloat32Array            # 5 floats a soft colony: centre (3), radius, shape index (the unit sphere)
@export var fill_chunks: PackedFloat32Array        # 4 floats an 8 m chunk: centre x z, end of its hard rows, end of its soft rows
@export var seat: PackedVector3Array               # every colony's seat (world) and radius: the worker picks what each tier draws
@export var radius: PackedFloat32Array
const END := 80.0
const PICK_MARGIN := 1.5                           # the worker picks with this slack, so it reruns only every MOVE_M of eye travel
const MOVE_M := 1.0
const TURN_DEG := 12.0                             # ... or every TURN_DEG/2 of view turn: the pick keeps a frustum this much wider than the camera's on every side
const NEAR_KEEP := 4.0                             # colonies nearer than this are kept whatever the view (a fast turn never shows a hole)
static var _registered := false
static var _eye_owner := 0
static var _mats := []
var _chunk_order := PackedInt32Array()             # fill chunks, nearest the eye first
var _next := 0                                     # next chunk to fill
var _mmis := []                                    # [mmi, level, ids, src, win]
var _last_eye := Vector3(1e9, 1e9, 1e9)
var _last_fwd := Vector3.ZERO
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
			_mmis.append([c, int(c.get_meta("tier")), ids, c.get_meta("src"), c.get_meta("win")])
	_sort(_eye())
	var v0 := _view()
	_last_eye = _eye(); _last_fwd = v0[2] if v0.size() == 5 else Vector3.ZERO
	_task = WorkerThreadPool.add_task(_pick.bind(_last_eye, v0), false, "reef pick")   # drawn when it is done (no main-thread spike)

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _eye_owner == get_instance_id(): _eye_owner = 0
	for r in _bodies: PhysicsServer3D.free_rid(r)
	_bodies.clear()

func _eye() -> Vector3:
	if not _mats.is_empty() and _mats[0]: return (_mats[0] as ShaderMaterial).get_shader_parameter("morph_eye")
	return Vector3.ZERO

## The pick view: the camera's frustum widened by margin_deg on every side, as [right, up, forward, tan half-width, tan half-height]
## ([] = everything round the eye). A frustum, not a cone: a cone round the screen's diagonal gave the GPU 2x what it drew.
static func view_of(cam: Camera3D, margin_deg: float, shrink := 1.0) -> Array:
	if cam == null: return []
	var vp := cam.get_viewport().get_visible_rect().size
	var hv := deg_to_rad(cam.fov * 0.5) * shrink
	var hh := atan(tan(hv) * vp.x / maxf(1.0, vp.y))
	var m := deg_to_rad(margin_deg)
	var b := cam.global_transform.basis
	return [b.x, b.y, -b.z, tan(minf(hh + m, 1.5)), tan(minf(hv + m, 1.5))]

func _view() -> Array:
	return view_of(get_viewport().get_camera_3d() if is_inside_tree() else null, TURN_DEG)

func _sort(eye: Vector3) -> void:
	var d := []
	for i in fill_chunks.size() / 4: d.append([Vector2(fill_chunks[i * 4] - eye.x, fill_chunks[i * 4 + 1] - eye.z).length_squared(), i])
	d.sort_custom(func(a, b): return a[0] < b[0])
	_chunk_order.resize(d.size())
	for i in d.size(): _chunk_order[i] = d[i][1]

## The GPU is given only the colonies that can show at this eye (each tier's own size x distance window, with PICK_MARGIN slack,
## inside the widened view frustum, view_of): a worker copies their rows to the front of each MultiMesh's buffer; the shader then draws each one exactly in its window.
## A detail level's distance window for a colony of radius r: win = its MultiMesh's window per metre of radius (meta "win",
## = the shader's reef_win, from the kind's measured Horizon LOD chain).
static func window(win: Vector3, r: float) -> Vector2:
	return Vector2(minf(win.x * r, END), minf(win.y * r, END))

func _pick(eye: Vector3, view := []) -> void:      # worker thread: reads only this cell's own arrays, writes _picked
	var n := seat.size()
	var d := PackedFloat32Array(); d.resize(n)
	var cull := view.size() == 5
	var rx: Vector3 = view[0] if cull else Vector3.ZERO; var uy: Vector3 = view[1] if cull else Vector3.ZERO; var fz: Vector3 = view[2] if cull else Vector3.ZERO
	var th: float = view[3] if cull else 0.0; var tv: float = view[4] if cull else 0.0
	for i in n:
		var v := seat[i] - eye; var l := v.length(); d[i] = l
		if not cull or l <= NEAR_KEEP: continue
		# outside the widened frustum (each side moved out by the colony's own drawn size): never given (d = 1e9 drops it from every level)
		var z := v.dot(fz); var g := 2.4 * radius[i]
		if z <= -g or absf(v.dot(rx)) > th * maxf(z, 0.0) + g * sqrt(1.0 + th * th) or absf(v.dot(uy)) > tv * maxf(z, 0.0) + g * sqrt(1.0 + tv * tv): d[i] = 1e9
	var out := []
	for e in _mmis:
		var ids: PackedInt32Array = e[2]; var src: PackedFloat32Array = e[3]; var win: Vector3 = e[4]
		var buf := PackedFloat32Array(); buf.resize(src.size())
		var k := 0
		var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
		for j in ids.size():
			var i := ids[j]; var r := radius[i]
			var wd := window(win, r)
			if not pick_all and (d[i] < wd.x - PICK_MARGIN or d[i] >= wd.y + PICK_MARGIN): continue
			for q in 16: buf[k * 16 + q] = src[j * 16 + q]
			var o := Vector3(src[j * 16 + 3], src[j * 16 + 7], src[j * 16 + 11])
			lo = lo.min(o); hi = hi.max(o)
			k += 1
		out.append([buf, k, AABB(lo - Vector3.ONE * 2.0, hi - lo + Vector3.ONE * 4.0) if k > 0 else AABB()])
	_picked = out

## Picks for this eye now (blocking; tests and the first draw use it).
func pick_now(eye: Vector3, view := []) -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_pick(eye, view); _apply(); _last_eye = eye; _last_fwd = view[2] if view.size() == 5 else Vector3.ZERO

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
	elif _task < 0:
		var v := _view()
		var f: Vector3 = v[2] if v.size() == 5 else Vector3.ZERO
		if eye.distance_to(_last_eye) > MOVE_M or f.dot(_last_fwd) < cos(deg_to_rad(TURN_DEG * 0.5)):
			_last_eye = eye; _last_fwd = f
			_task = WorkerThreadPool.add_task(_pick.bind(eye, v), false, "reef pick")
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
	var s := {"mmi": 0, "instances": [0, 0, 0, 0, 0], "hard": hard_xf.size() / 13, "soft": soft_xf.size() / 5, "chunks_filled": _next}
	for mmi in find_children("*", "MultiMeshInstance3D", true, false):
		s.mmi += 1
		s.instances[int(mmi.get_meta("tier", 0))] += (mmi as MultiMeshInstance3D).multimesh.instance_count
	return s
