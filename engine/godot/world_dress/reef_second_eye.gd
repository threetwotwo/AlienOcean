## A reef's corals for a second eye 0.1.0 (companions thread, 28 Dec 2026: what Atlas's camera sees, adapters/godot/atlas_lens.gd). ReefCell gives the game's eye only what lies in HER picture, each at the
## level that fits HER distance: from elsewhere corals were missing, and those close by were drawn with a few edges. This one has batches of its own, on a layer only its camera sees, chosen for its own place,
## lens and size of picture. While it is open that camera leaves hers out (ReefCell.apart). One choice at a time, on a worker, only after it has moved or turned; nothing is worked or drawn while it is shut.
##   var e := ReefSecondEye.new(cell); e.look(camera transform, half height tan, half width tan, lines of the picture)   once for each picture;   e.shut()
class_name ReefSecondEye
extends RefCounted
const LAYER := 1 << 11          # AtlasLens.SUN_LAYER: his camera alone
const FINER := 0.5              # her levels are set for a picture of SHADE_REF_H lines and shown on three times as many; his has 204 and is shown small: half of what his lines ask for shows no edge
const BEST := 2                 # the finest level he is given, up to some 7,000 triangles a coral: the ones before it are for a face held against the polyps
const MOST := 200000            # triangles of corals in one of his pictures: above that all are chosen a step coarser, until they fit (half a million for the whole picture)
const LEAST := 3.0              # pixels across: a coral that shows smaller is left out; in a picture full of reef up to six times that
const FAR := 38.0               # m: beyond, the water leaves nothing of a coral in a picture this small
const NEAR := 4.0               # m: what stands so close gives way last when all has to become coarser
const MOVED := 0.35; const TURNED := 4.0; const MARGIN := 8.0      # m, degrees from the last choice to the next; degrees round the picture that are given too

var cell: ReefCell; var given := 0; var rounds := 0; var triangles := 0      # corals in the last choice, how often it was made coarser, their triangles
var _mm: Array[MultiMesh] = []; var _rid: Array[RID] = []; var _tris := PackedInt32Array(); var _task := -1; var _fresh := []; var _sent: Array[PackedInt32Array] = []; var _at := Vector3.INF; var _way := Vector3.ZERO; var _tall := 0.0; var _open := false

func _init(c: ReefCell) -> void: cell = c

func _make() -> void:
	var rs := RenderingServer; var scen := cell.get_world_3d().scenario; var xf := cell.global_transform * Transform3D(Basis.IDENTITY, cell.centre); var n := cell.draw_mm.size(); _mm.resize(n); _rid.resize(n); _tris.resize(n); _sent.resize(n)
	for i in n:
		var own: MultiMesh = cell.draw_mm[i]; _sent[i] = PackedInt32Array()
		if own.mesh == null or (cell.draw_ids[i] as PackedInt32Array).is_empty(): continue
		var mm := ReefCell._as(own, own.mesh); mm.instance_count = (cell.draw_ids[i] as PackedInt32Array).size(); mm.visible_instance_count = 0
		var file := cell._file(i); var skin := CoralSkin.of(file); var mat := ReefCell.mat_of(skin, file); var q := rs.instance_create2(mm.get_rid(), scen); rs.instance_set_transform(q, xf); rs.instance_geometry_set_material_override(q, mat.get_rid())
		rs.instance_geometry_set_shader_parameter(q, "reef_win", Vector3(0.0, 1e4, 0.0))      # (which level is drawn is settled here, not by her distance)
		if skin > 0.0: rs.instance_geometry_set_shader_parameter(q, "skin_kind", skin)
		if mat in ReefCell._bend.values(): cell._rise(q, i)
		cell._life(q, i); rs.instance_geometry_set_cast_shadows_setting(q, rs.SHADOW_CASTING_SETTING_OFF); rs.instance_set_layer_mask(q, LAYER); rs.instance_set_visible(q, false)
		_mm[i] = mm; _rid[i] = q; _tris[i] = ReefCell._tris(own.mesh)

func look(eye: Transform3D, tan_v: float, tan_h: float, lines: float) -> void:
	if not is_instance_valid(cell) or not cell.is_inside_tree() or cell._made < cell._rids.size(): return
	if _mm.is_empty(): _make()
	if not _open: _open = true; ReefCell.apart(cell, true); _at = Vector3.INF
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()
	var e := cell.global_transform.affine_inverse() * eye; var way := -e.basis.z.normalized()
	if e.origin.distance_to(_at) < MOVED and way.angle_to(_way) < deg_to_rad(TURNED) and absf(tan_v / _tall - 1.0) < 0.08: return
	var first := not _at.is_finite(); _at = e.origin; _way = way; _tall = tan_v
	var m := deg_to_rad(MARGIN); var th := tan(atan(tan_h) + m); var tv := tan(atan(tan_v) + m); var fpx := lines * 0.5 / tan_v * FINER
	if first: _choose(e, th, tv, fpx); _apply()      # (the picture that opens has its corals)
	else: _task = WorkerThreadPool.add_task(_choose.bind(e, th, tv, fpx), true, "reef second eye")

func _choose(e: Transform3D, th: float, tv: float, fpx: float) -> void:      # worker: reads only what never changes, writes _fresh
	var n := cell.seat.size(); var d := PackedFloat32Array(); d.resize(n); var x := e.basis.x.normalized(); var y := e.basis.y.normalized(); var z := -e.basis.z.normalized(); var gh := sqrt(1.0 + th * th); var gv := sqrt(1.0 + tv * tv)
	for i in n:
		var v := cell.seat[i] - e.origin; var g := 2.4 * cell.radius[i]; var a := v.dot(z)
		d[i] = 1e9 if v.length() > FAR or a <= -g or absf(v.dot(x)) > th * maxf(a, 0.0) + g * gh or absf(v.dot(y)) > tv * maxf(a, 0.0) + g * gv else v.length()
	var keeps: Array[PackedInt32Array] = []; keeps.resize(_mm.size())
	var fpx0 := fpx; var least := LEAST / (2.0 * ReefCell.DRAW_R * fpx / FINER)
	for round in 8:
		rounds = round
		var sum := 0
		for m in _mm.size():
			keeps[m] = PackedInt32Array()
			if not is_instance_valid(_mm[m]): continue
			var ids: PackedInt32Array = cell.draw_ids[m]; var w0 := window(m, fpx0); var w1 := window(m, fpx); var keep := PackedInt32Array()
			for j in ids.size():
				var r := cell.radius[ids[j]]; var l := d[ids[j]]; var w := w0 if l < NEAR else w1
				if l > NEAR and l * least > r: continue
				if l >= minf(w.x * r, ReefCell.END) and l < minf(w.y * r, ReefCell.END): keep.append(j)
			keeps[m] = keep; sum += keep.size() * _tris[m]
		if sum <= MOST: break
		fpx *= 0.6; fpx0 *= 0.93; least *= 1.3
	var out := []; out.resize(_mm.size())
	for m in _mm.size(): if is_instance_valid(_mm[m]) and keeps[m] != _sent[m]: out[m] = [keeps[m]] + (cell._packed(m, keeps[m]) if not keeps[m].is_empty() else [])
	_fresh = out

## An entry's distances per metre of radius for a picture with so many pixels a radian: her own rule (ReefCell.shade_win), at his size
func window(m: int, fpx: float) -> Vector3:
	var w: Vector3 = cell.draw_win[m]; var own := cell.lens * fpx * 2.0 / ReefCell.SHADE_REF_H if cell.lens > 0.0 else fpx / (ReefCell.SHADE_REF_H * 0.5 / tan(deg_to_rad(37.0)))
	var got := ReefCell.shade_win(Vector3(w.x * own, w.y if w.z > 0.5 else w.y * own, w.z), cell._tsq[m], cell._tsqn[m], fpx) if m < cell._tsq.size() else w
	if cell.draw_tier[m] == BEST or cell.draw_tier[m] < BEST and w.z > 0.5: got.x = 0.0
	elif cell.draw_tier[m] < BEST: got = Vector3(0.0, 0.0, 0.0)
	return got

func _apply() -> void:
	for m in _fresh.size():
		if _fresh[m] == null: continue
		var keep: PackedInt32Array = _fresh[m][0]; _sent[m] = keep
		if not keep.is_empty(): ReefCell._send(_mm[m], _fresh[m][1]); _mm[m].custom_aabb = _fresh[m][3]
		_mm[m].visible_instance_count = keep.size(); RenderingServer.instance_set_visible(_rid[m], not keep.is_empty())
	_fresh = []; given = 0; triangles = 0
	for m in _sent.size(): given += _sent[m].size(); triangles += _sent[m].size() * _tris[m]

func shut() -> void:
	if not _open: return
	_open = false
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()
	if is_instance_valid(cell): ReefCell.apart(cell, false)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	for q in _rid: if q.is_valid(): RenderingServer.free_rid(q)
