## StillRows: hands a list of things that STAND STILL to the graphics chip (28 Dec 2026, thread "Speed up the game before Mac runs"). Ticket 0.1.0.
## Corals, cups and the like are drawn from lists (MultiMesh). As she swims, the ones near enough and in view are packed to the front of their list again and again, though nothing moves. Godot takes a
## list that was handed over (multimesh_set_buffer) for one that MOVED (mesh_storage.cpp _multimesh_uses_motion_vectors), and when the picture is drawn small and enlarged, as on every preset, all that
## moved is drawn in a pass of its own that works out every corner twice, where it is and where it was (render_forward_clustered.cpp, RENDER_LIST_MOTION). The cure of 23 Dec for smeared
## corals (ReefCell.still) made two new stores in the chip's memory for every change besides, and Godot worked out anew what it keeps for the list. In the cloud a list handed over in every picture cost 7 %
## more than one left alone.
## Here the rows go straight into the list's own store: no new store, only the part that is used, and Godot never hears of a change, so the list stands still, as what it holds does.
## Only for things that do not move: what does has to tell where it was. AO_STILL_ROWS=0 = a new store for every change, as before. Check: tests/test_still_corals.gd.
class_name StillRows
static var ON := OS.get_environment("AO_STILL_ROWS") != "0"
const MARK := &"still_rows"

static func _width(mm: MultiMesh) -> int: return 12 + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)      # floats a row

## The first `count` of `rows` are what the list shows from now on. Its box has to be given by the caller (custom_aabb): Godot reads none out of the rows here.
static func hand(mm: MultiMesh, rows: PackedFloat32Array, count: int) -> void:
	var rs := RenderingServer; var id := mm.get_rid(); var w := _width(mm); var rd := rs.get_rendering_device() if ON else null
	if count > mm.instance_count: mm.instance_count = count + count / 4 + 4
	if rd == null:
		rows = rows.duplicate(); rows.resize(mm.instance_count * w)
		rs.multimesh_allocate_data(id, 0, rs.MULTIMESH_TRANSFORM_3D, mm.use_colors, mm.use_custom_data); rs.multimesh_allocate_data(id, mm.instance_count, rs.MULTIMESH_TRANSFORM_3D, mm.use_colors, mm.use_custom_data)
		if mm.instance_count > 0: rs.multimesh_set_buffer(id, rows)
	elif count > 0:
		if not mm.has_meta(MARK):      # a store Godot itself has never written to: it holds one list, not this one and the last
			mm.set_meta(MARK, true)
			rs.multimesh_allocate_data(id, 0, rs.MULTIMESH_TRANSFORM_3D, mm.use_colors, mm.use_custom_data); rs.multimesh_allocate_data(id, mm.instance_count, rs.MULTIMESH_TRANSFORM_3D, mm.use_colors, mm.use_custom_data)
		var part := rows.slice(0, count * w).to_byte_array()
		if rs.is_on_render_thread(): _write(id, part)
		else: rs.call_on_render_thread(_write.bind(id, part))
	mm.visible_instance_count = count

## The box round all rows of a list, `more` metres wider than their middles
static func box(rows: PackedFloat32Array, width: int, more: float) -> AABB:
	if rows.is_empty(): return AABB()
	var lo := Vector3(rows[3], rows[7], rows[11]); var hi := lo
	for k in range(0, rows.size(), width): var p := Vector3(rows[k + 3], rows[k + 7], rows[k + 11]); lo = lo.min(p); hi = hi.max(p)
	return AABB(lo - Vector3.ONE * more, hi - lo + Vector3.ONE * 2.0 * more)

static func _write(id: RID, part: PackedByteArray) -> void:
	var rs := RenderingServer; rs.get_rendering_device().buffer_update(rs.multimesh_get_buffer_rd_rid(id), 0, part.size(), part)
