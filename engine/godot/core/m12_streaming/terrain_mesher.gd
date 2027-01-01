## M12 World streaming: terrain mesher 0.1.0 (open world streaming thread, 4 Dec 2026). Builds the arrays of one square of
## streamed ground at one tier from the world's height record (core/world/world_height.gd). Engine-agnostic logic, plain
## packed arrays out; safe on a worker thread (reads the record, writes only its own arrays).
## Seamless by construction (CDLOD, Strugar 2009): every vertex also carries the NEXT COARSER tier's surface at its spot
## (height, normal, paint), interpolated on the coarse tier's own triangle (same diagonal), so the seabed shader can morph
## the fine mesh into the coarse one over a band before the ring's edge. Where two tiers meet, both draw the same surface:
## no cracks, no skirts, and a tier change never shows.
## Triangles: each quad a0 a1 / b0 b1 is split along a1-b0 (as IslandTerrain and ReefTerrain draw), at every tier.
## Normals: central differences at the tier's own step from a one-sample border, so a vertex on a cell's edge gets the same
## normal from both cells (WorldHeight.normal_at gives the same number).
class_name TerrainMesher
extends RefCounted

## Build a square of ground.
##   world   WorldHeight (read only)
##   x0, z0  Godot x z of the square's -x -z corner; size: its side (m); step: vertex spacing (m), size / step whole
##   coarse  the next coarser tier's spacing (a whole multiple of step dividing size), 0 = none (the coarsest tier)
##   painter an object with paint(p: Vector3, n: Vector3) -> Color (world position and normal); null = white
## Returns {n, verts (WORLD space, drawn with an identity transform: two pieces' shared edge vertices are then bit-identical
## on the GPU, so the edge is watertight; per-piece transforms rounded differently left 1 px pinholes, S4R 4 Dec), normals, colors, morph (CUSTOM0: the nearest coarse vertex's
## world y and normal; its x z = the vertex's own snapped to the coarse grid, worked out in the shader), morph_col (CUSTOM1: its paint), heights (n x n world y, row = +z, for a height-map collider), indices}.
static func build(world: WorldHeight, x0: float, z0: float, size: float, step: float, coarse: float, painter: Object) -> Dictionary:
	var n := int(roundf(size / step)) + 1
	var b := n + 2
	var hb := PackedFloat32Array(); hb.resize(b * b)          # heights with a one-sample border
	for j in b:
		for i in b:
			hb[j * b + i] = world.y_at(x0 + (i - 1) * step, z0 + (j - 1) * step, step)   # the level of its own step (no aliasing)
	var verts := PackedVector3Array(); verts.resize(n * n)
	var nrm := PackedVector3Array(); nrm.resize(n * n)
	var col := PackedColorArray(); col.resize(n * n)
	var heights := PackedFloat32Array(); heights.resize(n * n)
	for j in n:
		for i in n:
			var k := j * n + i
			var y := hb[(j + 1) * b + i + 1]
			heights[k] = y
			verts[k] = Vector3(x0 + i * step, y, z0 + j * step)   # world space: see verts below
			var hx := hb[(j + 1) * b + i + 2] - hb[(j + 1) * b + i]
			var hz := hb[(j + 2) * b + i + 1] - hb[j * b + i + 1]
			nrm[k] = Vector3(-hx, 2.0 * step, -hz).normalized()
			col[k] = painter.paint(Vector3(x0 + i * step, y, z0 + j * step), nrm[k]) if painter else Color.WHITE
	var out := {"n": n, "verts": verts, "normals": nrm, "colors": col, "heights": heights, "indices": indices(n, PackedByteArray())}
	# the near tier's substrate for the ground material (CUSTOM2.xy = bare hard rock, living reef framework; surfaces thread's
	# WsGround.hard / .frame, all-angles look r3 5 Dec): only where the ground material draws (steps under 4 m)
	if step < 4.0 and painter and painter.has_method("reef_cover"):
		var sub := PackedFloat32Array(); sub.resize(n * n * 2)
		for j in n:
			for i in n:
				var k := j * n + i
				var rc: Vector2 = painter.reef_cover(verts[k], nrm[k])
				sub[k * 2] = rc.x; sub[k * 2 + 1] = rc.y
		out["substrate"] = sub
	if coarse > 0.0:
		var c := build(world, x0, z0, size, coarse, 0.0, painter)
		var cn: int = c.n
		var ratio := int(roundf(coarse / step))
		var morph := PackedFloat32Array(); morph.resize(n * n * 4)
		var mcol := PackedFloat32Array(); mcol.resize(n * n * 4)
		var ch: PackedFloat32Array = c.heights; var cnr: PackedVector3Array = c.normals; var cc: PackedColorArray = c.colors
		for j in n:
			for i in n:
				# full CDLOD morph: the vertex slides to the NEAREST coarse vertex (ties up, as the shader's floor(x / step + 0.5))
				# and takes its height, normal and paint. At morph 1 the mesh is the coarse mesh itself, vertex for vertex, so
				# where a finer node meets a coarser one they share exact vertices: no T-junctions (pinholes, S4R 4 Dec).
				var si := mini(int((i + (ratio >> 1)) / float(ratio)), cn - 1); var sj := mini(int((j + (ratio >> 1)) / float(ratio)), cn - 1)
				var t := sj * cn + si
				var k := j * n + i
				morph[k * 4] = ch[t]; morph[k * 4 + 1] = cnr[t].x; morph[k * 4 + 2] = cnr[t].y; morph[k * 4 + 3] = cnr[t].z
				mcol[k * 4] = cc[t].r; mcol[k * 4 + 1] = cc[t].g; mcol[k * 4 + 2] = cc[t].b; mcol[k * 4 + 3] = cc[t].a
		out["morph"] = morph; out["morph_col"] = mcol
	return out

## Triangle indices of an n x n vertex grid; holes: one byte per quad ((n-1) x (n-1), row = +z), non-zero = leave it out.
static func indices(n: int, holes: PackedByteArray) -> PackedInt32Array:
	var idx := PackedInt32Array()
	var q := n - 1
	idx.resize(q * q * 6)
	var w := 0
	for j in q:
		for i in q:
			if holes.size() > 0 and holes[j * q + i] != 0: continue
			var a0 := j * n + i; var a1 := a0 + 1; var b0 := a0 + n; var b1 := b0 + 1
			idx[w] = a0; idx[w + 1] = a1; idx[w + 2] = b0; idx[w + 3] = a1; idx[w + 4] = b1; idx[w + 5] = b0
			w += 6
	idx.resize(w)
	return idx

## The same triangles as indices(n, holes), cut from the full list (indices(n, empty)) row by row in runs of kept quads: native
## slices instead of a loop over every quad, so a hole change costs tens of microseconds on the main thread.
static func indices_cut(full: PackedInt32Array, n: int, holes: PackedByteArray) -> PackedInt32Array:
	var q := n - 1
	var out := PackedInt32Array()
	for j in q:
		var i := 0
		while i < q:
			while i < q and holes[j * q + i] != 0: i += 1
			var s := i
			while i < q and holes[j * q + i] == 0: i += 1
			if i > s: out.append_array(full.slice((j * q + s) * 6, (j * q + i) * 6))
	return out

## An index list as the GPU holds it (stride 2: 16-bit, Godot's choice while the vertices fit; 4: 32-bit), for writing index
## regions in place. Worker-thread work (a loop per index).
static func index_bytes(idx: PackedInt32Array, stride: int) -> PackedByteArray:
	if stride == 4: return idx.to_byte_array()
	var b := PackedByteArray(); b.resize(idx.size() * 2)
	for i in idx.size(): b.encode_u16(i * 2, idx[i])
	return b
