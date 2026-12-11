## Rock pieces 0.1.1 (0.1.1: paint from the rock's own form, TerrainPaint.rock_paint with the builder's per-vertex sky; level design thread, 11 Dec 2026, round 4: the Wall face): draws the 3-D rock World Maker's S3 stage grew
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

func build(w: WorldHeight, painter: TerrainPaint, ground: Material) -> bool:
	if w.rock.is_empty() or not w.rock.has("file"): return false
	var path := w.source_dir.path_join(String(w.rock.get("file", "")))
	var b := FileAccess.get_file_as_bytes(path)
	if String(w.rock.get("format", "")) != "alien-ocean/rock-mesh/2":
		push_error("RockPieces: rock block format %s, this reader reads alien-ocean/rock-mesh/2" % w.rock.get("format", "")); return false
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "AORP":
		push_error("RockPieces: %s is not a rock-mesh/2 file" % path); return false
	var mat: Material = ground
	if ground is ShaderMaterial:
		mat = ground.duplicate()
		(mat as ShaderMaterial).set_shader_parameter("morph_band", Vector2.ZERO)
	var n := b.decode_u32(4)
	var o := 8
	for p in n:
		var lod := b.decode_s32(o); var tx := b.decode_s32(o + 4); var ty := b.decode_s32(o + 8)
		var nv := int(b.decode_u32(o + 12)); var nt := int(b.decode_u32(o + 16)); o += 20
		var verts := PackedVector3Array(); verts.resize(nv)
		var nrm := PackedVector3Array(); nrm.resize(nv)
		var col := PackedColorArray(); col.resize(nv)
		var sub := PackedFloat32Array(); sub.resize(nv * 2)
		for v in nv:   # island frame (x east, y north, z up) -> Godot (x, y up, z south)
			verts[v] = Vector3(b.decode_float(o + 12 * v) + w.origin.x, w.surface_y + b.decode_float(o + 12 * v + 8), -b.decode_float(o + 12 * v + 4) + w.origin.y)
		o += nv * 12
		for v in nv:
			nrm[v] = Vector3(b.decode_float(o + 12 * v), b.decode_float(o + 12 * v + 8), -b.decode_float(o + 12 * v + 4))
		o += nv * 12
		var idx := PackedInt32Array(); idx.resize(nt * 3)
		for t in nt:   # the builder winds counter-clockwise seen from outside; Godot's front faces are clockwise
			idx[3 * t] = int(b.decode_u32(o + 12 * t)); idx[3 * t + 1] = int(b.decode_u32(o + 12 * t + 8)); idx[3 * t + 2] = int(b.decode_u32(o + 12 * t + 4))
		o += nt * 12
		# sky per vertex from the builder (it holds the rock field): ledge tops under a roof get no sediment
		var sky := PackedFloat32Array(); sky.resize(nv)
		for v in nv: sky[v] = b[o + v] / 255.0
		o += nv + (4 - nv % 4) % 4
		for v in nv:
			col[v] = painter.rock_paint(verts[v], nrm[v], sky[v])
			var rc := painter.rock_cover(nrm[v], sky[v]); sub[2 * v] = rc.x; sub[2 * v + 1] = rc.y
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = nrm; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
		arr[Mesh.ARRAY_CUSTOM2] = sub
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		var mi := MeshInstance3D.new(); mi.name = "Rock_l%d_%d_%d" % [lod, tx, ty]; mi.mesh = am; mi.material_override = mat
		if lod == 0: mi.visibility_range_end = NEAR_M; mi.visibility_range_end_margin = FADE_M
		else: mi.visibility_range_begin = NEAR_M; mi.visibility_range_begin_margin = FADE_M
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		tris[lod] += nt
		if lod == 1:   # collision before import: the 1 m level as one static concave shape per tile
			var faces := PackedVector3Array(); faces.resize(nt * 3)
			for k in nt * 3: faces[k] = verts[idx[k]]
			var shp := ConcavePolygonShape3D.new(); shp.set_faces(faces); shp.backface_collision = true
			var body := StaticBody3D.new(); body.name = "RockBody_%d_%d" % [tx, ty]
			var cs := CollisionShape3D.new(); cs.shape = shp; body.add_child(cs); add_child(body)
	return true

