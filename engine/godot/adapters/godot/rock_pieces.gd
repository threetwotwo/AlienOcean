## Rock pieces 0.3.0 (0.3.0: reads rock-mesh/3, the builder's pond share per vertex for the sediment paint (level design R22); 0.2.0: native decode + paint on the worker threads, any rock-mesh/2 block (the caves, level design R19); 0.1.1: paint from the rock's own form, TerrainPaint.rock_paint with the builder's per-vertex sky; level design thread, 11 Dec 2026, round 4: the Wall face): draws the 3-D rock World Maker's S3 stage grew
## over the streamed ground (tools/worldmaker, lib/rock_wall.js; descriptor block "rock", format alien-ocean/rock-mesh/2: per-vertex sky bytes after the indices). The
## island grid under the rock was recessed by the same build (never holed), so the rock is the only surface there and the live
## ground and its collider need no change. Pieces sit on 64 m island tiles in two levels: lod 0 (0.5 m field) near, lod 1 (1 m
## field, re-meshed not decimated) far and as the collision (one static concave shape per tile).
## Paint: the same TerrainPaint rule and ground material as the live tier (colour + sand share, CUSTOM2 hard/frame), so the
## rock's rim meets the ground in the same colour; the copy of the material has the CDLOD morph off (rock does not morph).
class_name RockPieces
extends Node3D

const NEAR_M := 140.0          # lod 0 to lod 1 hand-over (visibility range with a fade margin)
const FADE_M := 20.0

var tris := {0: 0, 1: 0}

## block: the descriptor block to draw (default the Wall + places "rock"; GameRoot passes w.caves for the caves, level design R19)
func build(w: WorldHeight, painter: TerrainPaint, ground: Material, block = null) -> bool:
	var blk: Dictionary = w.rock if block == null else block
	if blk.is_empty() or not blk.has("file"): return false
	var path := w.source_dir.path_join(String(blk.get("file", "")))
	var b := FileAccess.get_file_as_bytes(path)
	var fmt := String(blk.get("format", ""))
	if fmt != "alien-ocean/rock-mesh/2" and fmt != "alien-ocean/rock-mesh/3":
		push_error("RockPieces: rock block format %s, this reader reads alien-ocean/rock-mesh/2 and /3" % fmt); return false
	var v3 := fmt.ends_with("/3")   # /3 (level design R22): the vertex byte = 0 under rock, else 128 + 127 x pond (sediment share); /2 = 0/255 sky
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "AORP":
		push_error("RockPieces: %s is not a rock-mesh/2 file" % path); return false
	var mat: Material = ground
	if ground is ShaderMaterial:
		mat = ground.duplicate()
		(mat as ShaderMaterial).set_shader_parameter("morph_band", Vector2.ZERO)
	var n := b.decode_u32(4)
	var o := 8
	# 1) decode every piece with native slices (island frame -> Godot by a basis swap: x, z up -> y, y north -> -z)
	var P: Array = []
	var ox := w.origin.x; var oz := w.origin.y; var sy := w.surface_y
	for p in n:
		var lod := b.decode_s32(o); var tx := b.decode_s32(o + 4); var ty := b.decode_s32(o + 8)
		var nv := int(b.decode_u32(o + 12)); var nt := int(b.decode_u32(o + 16)); o += 20
		var fp := b.slice(o, o + nv * 12).to_float32_array(); o += nv * 12
		var fn := b.slice(o, o + nv * 12).to_float32_array(); o += nv * 12
		var idx := b.slice(o, o + nt * 12).to_int32_array(); o += nt * 12
		var sky := b.slice(o, o + nv); o += nv + (4 - nv % 4) % 4
		P.append({"lod": lod, "tx": tx, "ty": ty, "nv": nv, "nt": nt, "fp": fp, "fn": fn, "idx": idx, "sky": sky,
			"verts": PackedVector3Array(), "nrm": PackedVector3Array(), "col": PackedColorArray(), "sub": PackedFloat32Array()})
	# 2) per piece on the worker threads (read-only painter and world): positions, normals and the TerrainPaint colour (read-only painter and world)
	var job := func(i: int) -> void:
		var q: Dictionary = P[i]; var nv: int = q.nv; var fp: PackedFloat32Array = q.fp; var fn: PackedFloat32Array = q.fn; var skb: PackedByteArray = q.sky
		var verts := PackedVector3Array(); verts.resize(nv); var nrm := PackedVector3Array(); nrm.resize(nv)
		var col := PackedColorArray(); col.resize(nv); var sub := PackedFloat32Array(); sub.resize(nv * 2)
		for v in nv:
			var vp := Vector3(fp[3 * v] + ox, sy + fp[3 * v + 2], -fp[3 * v + 1] + oz); var vn := Vector3(fn[3 * v], fn[3 * v + 2], -fn[3 * v + 1])
			verts[v] = vp; nrm[v] = vn
			var bv: int = skb[v]
			var sk := (1.0 if bv >= 128 else 0.0) if v3 else bv / 255.0
			var pd := (maxf(0.0, bv - 128.0) / 127.0) if v3 else 1.0
			col[v] = painter.rock_paint(vp, vn, sk, pd)
			var rc := painter.rock_cover(vn, sk, pd); sub[2 * v] = rc.x; sub[2 * v + 1] = rc.y
		var idx: PackedInt32Array = q.idx
		var ntq: int = q.nt
		for t in ntq:   # the builder winds counter-clockwise seen from outside; Godot's front faces are clockwise
			var k := 3 * t + 1; var s2 := idx[k]; idx[k] = idx[k + 1]; idx[k + 1] = s2
		q.verts = verts; q.nrm = nrm; q.col = col; q.sub = sub; q.idx = idx
	painter.rock_paint(Vector3(ox, sy - 10.0, oz), Vector3.UP, 1.0)   # warm any lazy painter state on this thread before the workers read it
	var gid := WorkerThreadPool.add_group_task(job, P.size(), -1, true, "RockPieces paint")
	WorkerThreadPool.wait_for_group_task_completion(gid)
	# 3) meshes and colliders on this thread
	for q in P:
		var lod: int = q.lod; var tx: int = q.tx; var ty: int = q.ty; var nt: int = q.nt
		var verts: PackedVector3Array = q.verts; var idx: PackedInt32Array = q.idx
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = q.nrm; arr[Mesh.ARRAY_COLOR] = q.col; arr[Mesh.ARRAY_INDEX] = idx
		arr[Mesh.ARRAY_CUSTOM2] = q.sub
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		var mi := MeshInstance3D.new(); mi.name = "Rock_l%d_%d_%d" % [lod, tx, ty]; mi.mesh = am; mi.material_override = mat
		if lod == 0: mi.visibility_range_end = NEAR_M; mi.visibility_range_end_margin = FADE_M
		else: mi.visibility_range_begin = NEAR_M; mi.visibility_range_begin_margin = FADE_M
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if block != null: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED   # cave sheets are one-sided (closed toward the water): the sun sees a roof's back face, which the cull_back shadow pass dropped (look gap thread, 12 Dec)
		add_child(mi)
		tris[lod] += nt
		if lod == 1:   # collision before import: the far level as one static concave shape per tile
			var faces := PackedVector3Array(); faces.resize(nt * 3)
			for k in nt * 3: faces[k] = verts[idx[k]]
			var shp := ConcavePolygonShape3D.new(); shp.set_faces(faces); shp.backface_collision = true
			var body := StaticBody3D.new(); body.name = "RockBody_%d_%d" % [tx, ty]
			var cs := CollisionShape3D.new(); cs.shape = shp; body.add_child(cs); add_child(body)
	return true

