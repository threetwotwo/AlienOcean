## Shadow copy 0.2.0 (60 fps thread, 22 Dec 2026; coarser with distance and big corals 23 Dec): a light stand-in mesh that casts a rock's sun shadow in place of the drawn one.
## Every rock head is drawn again in up to four shadow splits, and near ones at full detail: the v8 layout's rock was ~80 % of the
## frame's shadow triangles (cost line 70f295d). The copy is the drawn mesh's own LOD (GlbLoader makes them; the engine keeps each
## LOD's worst error in metres), the coarsest within MAX_ERR, positions only. It is pulled in along the normals by INSET x that
## error, so it does not stand proud of the drawn rock and shade it. The drawn mesh casts nothing itself and still receives.
## Same idea as ReefTerrain's half-resolution seabed shadow. AO_ROCK_SHADOW_COPY=0 = the drawn mesh casts, as before.
class_name ShadowCopy
extends RefCounted

const MAX_ERR := 0.035      # m, in the world: the copy's surface is at most this far from the drawn one
const CORAL_ERR := 0.012    # m: the same for a big coral of the dress, whose branches are a few cm thick (23 Dec 2026)
const INSET := 0.2          # of the LOD's error (rays over 5 rocks, sun 75 and 35 deg, 22 Dec: 0 = up to 8.7 % of the lit rock falsely shaded at a 4 mm bias, 0.5 = 1 to 2 % of light leaking under ledges)
const FAR_BIAS := 0.3      # a far copy may be this much coarser than the picture's own rule: off by 3 pixels at a 1440 wide screen, in a shadow with soft edges (23 Dec 2026)
const FAR_ERR := 0.25      # m, in the world: no copy is further off than this, however far away (used from about 30 m on)
const FAR_MIN := 60        # triangles: no copy gets coarser than this
const SHAPE_ERR := 0.014    # m: a stone near by, simplified by its shape alone (shape_only)
const SHAPE_INSET := 0.35   # of SHAPE_ERR: at .2 with .018 m one facet stood proud of a hollow in a near stone and drew a dark triangle on it
const FAR_SHAPE := 0.5      # of the error the engine gives a far level
const MIN_TRIS := 1200      # smaller meshes keep casting themselves
## The engine's own levels also keep the normals right (they are for looking at), which a shadow does not need: the calm garden's stones, 4 to 27 m long, kept 18,000 to 60,000 triangles within
## MAX_ERR. By the shape alone it is about two thirds of that at the same true error: SHAPE_ERR near, FAR_SHAPE of the engine's word far off (the engine's levels are truer than their word).
## Sun on white stones at four views of the garden, against the drawn stones casting themselves: 1.6 % of the pixels a fifth lighter or darker before and now (26 Dec 2026). AO_ROCK_SHADOW_SHAPE=0 = the engine's levels, as before.
static var shape_only := OS.get_environment("AO_ROCK_SHADOW_SHAPE") != "0"
static var on := OS.get_environment("AO_ROCK_SHADOW_COPY") != "0"

## The copy of mesh for an item drawn at world scale s, or {} when no LOD helps (a small mesh, or none within the error, near or far). Until 25 Dec a big stone whose first
## coarser level missed MAX_ERR by a millimetre got no copy, and so cast its full mesh into every split however far off (calm garden: 14 of 24 stones).
## {mesh, tris, src_tris, err}: err in the mesh's own units.
static func make(mesh: Mesh, s := 1.0, max_err := MAX_ERR, inset := INSET) -> Dictionary:
	var pos := PackedVector3Array(); var idx := PackedInt32Array(); var err := 0.0; var src := 0; var far := {}
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		if a[Mesh.ARRAY_INDEX] == null or nr.is_empty(): return {}
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		src += ix.size() / 3
		var e := 0.0; var rest := []      # the still coarser levels, for the engine to draw far off
		var tool: SurfaceTool = null; var size := mesh.get_aabb().get_longest_axis_size()
		if shape_only and max_err > CORAL_ERR and ix.size() / 3 >= MIN_TRIS: tool = SurfaceTool.new(); tool.create_from(mesh, si)
		for l in RenderingServer.mesh_get_surface(mesh.get_rid(), si).get("lods", []):
			if float(l.edge_length) * s > max_err: rest.append(l); continue   # finest first
			e = float(l.edge_length); ix = _indices(l.index_data, v.size())
		if tool:      # within the same error, but by the shape alone: a third to a sixth of the triangles
			var li := tool.generate_lod(minf(max_err, SHAPE_ERR) / s / size, 0)
			if li.size() > 0 and li.size() < ix.size():
				ix = li; e = minf(max_err, SHAPE_ERR) / s
				if not rest.is_empty(): var b := []; b.resize(Mesh.ARRAY_MAX); b[Mesh.ARRAY_VERTEX] = v; b[Mesh.ARRAY_INDEX] = ix; tool = SurfaceTool.new(); tool.create_from_arrays(b)      # the far ones from this one: quicker
			else: tool = null      # (the engine's level is the lighter one)
		err = maxf(err, e)
		idx.append_array(_pulled_in(v, nr, ix, e * (SHAPE_INSET if tool else inset), pos))
		if mesh.get_surface_count() == 1:
			var last := ix.size()
			for l in rest:      # each with corners of its own, pulled in by its own error
				var li := tool.generate_lod(maxf(float(l.edge_length) * FAR_SHAPE, e) / size, 0) if tool else _indices(l.index_data, v.size())
				if li.size() < last and li.size() >= 3 * FAR_MIN and float(l.edge_length) * s <= FAR_ERR: far[float(l.edge_length)] = _pulled_in(v, nr, li, float(l.edge_length) * inset, pos); last = li.size()
	if src < MIN_TRIS or idx.size() / 3 > src * 0.6 and far.is_empty(): return {}      # (no level good enough for near by: the drawn shape there, the coarser ones from where the picture's rule allows them)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = pos; arr[Mesh.ARRAY_INDEX] = CornerOrder.of(idx, pos)
	for l: float in far: far[l] = CornerOrder.of(far[l], pos)
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], far)
	return {"mesh": m, "tris": idx.size() / 3, "src_tris": src, "err": err, "far": far.size()}

## The triangles ix with every corner moved in by "by" along the normals: the corners go on the end of pos, the new indices come back.
## One corner per place: a bake's UV seams split vertices, and split ones would part when pulled in.
static func _pulled_in(v: PackedVector3Array, nr: PackedVector3Array, ix: PackedInt32Array, by: float, pos: PackedVector3Array) -> PackedInt32Array:
	var at := {}; var sum := PackedVector3Array(); var base := pos.size(); var out := PackedInt32Array(); out.resize(ix.size())
	for k in ix.size():
		var i := ix[k]; var key := Vector3i((v[i] * 1.0e4).round())
		var j: int = at.get(key, -1)
		if j < 0:
			j = sum.size(); at[key] = j; sum.append(Vector3.ZERO); pos.append(v[i])
		sum[j] += nr[i]; out[k] = base + j
	for j in sum.size(): pos[base + j] -= sum[j].normalized() * by
	return out

const MAP_ERR := 0.047      # m, in the world: the maps' own rule, a quarter of a texel of the sea floor's (SeaFloorMap mesh_lod_threshold; half a texel of RockShade's)
const MAP_SKIN := 0.9       # a copy for the maps keeps at least this share of the drawn skin's area, or there is none
## The drawn mesh with its coat, for the maps from above (SeaFloorMap.MAP_LAYER), or null when there is nothing to win. The engine chose the full mesh of nearly every garden stone there: its first coarser level
## misses the maps' rule by a few mm, as it did for the shadows.
## err: MAP_ERR for a stone, CORAL_ERR for a coral. The error the simplifier is given is a mean one: on a stone it holds, on a coral of thin arms and sheets the true one is up to eight times that. With MAP_ERR the
## lagoon's corals stood in the maps 12 cm off with a third of their skin gone, and the light under its ledge came out yellower (26 to 28 Dec 2026, look check LC1; tests/test_shadow_copy.gd SC9)
static func for_maps(mesh: Mesh, s: float, err := MAP_ERR) -> ArrayMesh:
	var out := ArrayMesh.new(); var size := mesh.get_aabb().get_longest_axis_size(); var n := 0; var full := 0
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si); if a[Mesh.ARRAY_INDEX] == null: return null
		var tool := SurfaceTool.new(); tool.create_from(mesh, si); var ix := tool.generate_lod(err / s / size, 0)
		full += a[Mesh.ARRAY_INDEX].size(); n += ix.size(); if ix.is_empty(): return null
		a[Mesh.ARRAY_INDEX] = ix; tool = SurfaceTool.new(); tool.create_from_arrays(a); tool.deindex(); tool.index()      # (only the corners it uses)
		if CornerOrder.on: tool.optimize_indices_for_cache()
		tool.commit(out)
	return out if n < full * 0.8 and (err >= MAP_ERR or skin(out) >= skin(mesh) * MAP_SKIN) else null

## The area of a mesh's skin
static func skin(mesh: Mesh) -> float:
	var f := mesh.get_faces(); var a := 0.0
	for i in range(0, f.size(), 3): a += (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length()
	return a * 0.5

## A light solid that lies inside a drawn stone, for looks from the eye (ReefCell.screen): its triangles, corner after corner, true to half of err (m, in the world) and pulled in by all of it
static func inner(mesh: Mesh, s: float, err: float) -> PackedVector3Array:
	var pos := PackedVector3Array(); var idx := PackedInt32Array(); var size := mesh.get_aabb().get_longest_axis_size()
	for si in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(si); if a[Mesh.ARRAY_INDEX] == null or a[Mesh.ARRAY_NORMAL] == null: continue
		var tool := SurfaceTool.new(); tool.create_from(mesh, si); var ix := tool.generate_lod(err * 0.5 / s / size, 0)
		idx.append_array(_pulled_in(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], ix if ix.size() > 0 else a[Mesh.ARRAY_INDEX], err / s, pos))
	var out := PackedVector3Array(); out.resize(idx.size())
	for k in idx.size(): out[k] = pos[idx[k]]
	return out

## Gives a drawn rock its copy (a child, so it follows whatever moves the rock). c: make()'s answer. false = nothing done.
static func give(mi: MeshInstance3D, c: Dictionary) -> bool:
	if c.is_empty(): return false
	var sh := MeshInstance3D.new(); sh.name = "Copy_shadow"; sh.mesh = c.mesh; sh.lod_bias = FAR_BIAS
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; sh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(sh)
	return true

## Bench and picture lever ("rock_shadow_copy", test_level/shadow_levers.gd): under root, the copies cast (true) or the drawn rocks do.
static func set_all(root: Node, use: bool) -> int:
	var n := 0
	for sh in root.find_children("Copy_shadow", "MeshInstance3D", true, false):
		sh.visible = use; n += 1
		(sh.get_parent() as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return n

## Lever "shadow_copy_light": as since 23 Dec (true), or every copy at its near level however far off, and the big corals casting for themselves.
static func set_light(root: Node, use: bool) -> void:
	for sh: MeshInstance3D in root.find_children("Copy_shadow", "MeshInstance3D", true, false):
		sh.lod_bias = FAR_BIAS if use else 1000.0
		if sh.get_parent().get_parent().name.begins_with("kf_"):
			sh.visible = use; (sh.get_parent() as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

## A LOD's index buffer as the engine keeps it: 16-bit up to 65,536 vertices, else 32-bit.
static func _indices(b: PackedByteArray, verts: int) -> PackedInt32Array:
	if verts > 65536: return b.to_int32_array()
	var out := PackedInt32Array(); out.resize(b.size() / 2)
	for i in out.size(): out[i] = b.decode_u16(i * 2)
	return out
