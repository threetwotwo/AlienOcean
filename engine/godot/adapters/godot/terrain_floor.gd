## Terrain3D floor trial 0.1.0 (perf thread, 29 Nov 2026; Gary "Sure" to trying Terrain3D): the lagoon's sand floor tiles
## (LG_floor_*, ~127k triangles drawn in the main pass, the depth pre-pass and every shadow split) rasterised into a Terrain3D
## height map, drawn by Terrain3D's clipmap (full detail near the camera, coarser rings out). A height map is also what the
## planned sand lab deforms, so if the trial holds the two become one system.
## Trial only: needs the Terrain3D GDExtension (addons/terrain_3d, MIT, not in git yet); without it available() is false and
## nothing changes. The floor tiles keep their collision; only their drawing is swapped.

extends RefCounted

const SPACING := 0.5                 # metres between height samples (the tiles average ~0.4 m)

static func available() -> bool:
	return ClassDB.class_exists("Terrain3D")

## Rasterise the floor meshes (world space) into a float height image over their bounding box: each cell takes the highest
## triangle sample at its centre. Returns {img, origin (Vector3, the image's -x -z corner), cells}.
static func height_image(floors: Array, spacing := SPACING) -> Dictionary:
	var tris := PackedVector3Array()
	var lo := Vector3.INF; var hi := -Vector3.INF
	for mi: MeshInstance3D in floors:
		var xf := mi.global_transform
		for v in mi.mesh.get_faces():
			var w := xf * v
			tris.append(w); lo = lo.min(w); hi = hi.max(w)
	var nx := int(ceil((hi.x - lo.x) / spacing)) + 1
	var nz := int(ceil((hi.z - lo.z) / spacing)) + 1
	var h := PackedFloat32Array(); h.resize(nx * nz); h.fill(-INF)
	for t in range(0, tris.size(), 3):
		var a := tris[t]; var b := tris[t + 1]; var c := tris[t + 2]
		var x0 := int(floor((minf(a.x, minf(b.x, c.x)) - lo.x) / spacing)); var x1 := int(ceil((maxf(a.x, maxf(b.x, c.x)) - lo.x) / spacing))
		var z0 := int(floor((minf(a.z, minf(b.z, c.z)) - lo.z) / spacing)); var z1 := int(ceil((maxf(a.z, maxf(b.z, c.z)) - lo.z) / spacing))
		var d := (b.z - c.z) * (a.x - c.x) + (c.x - b.x) * (a.z - c.z)
		if absf(d) < 1e-9: continue
		for iz in range(maxi(z0, 0), mini(z1, nz - 1) + 1):
			for ix in range(maxi(x0, 0), mini(x1, nx - 1) + 1):
				var px := lo.x + ix * spacing; var pz := lo.z + iz * spacing
				var l1 := ((b.z - c.z) * (px - c.x) + (c.x - b.x) * (pz - c.z)) / d
				var l2 := ((c.z - a.z) * (px - c.x) + (a.x - c.x) * (pz - c.z)) / d
				var l3 := 1.0 - l1 - l2
				if l1 < -1e-4 or l2 < -1e-4 or l3 < -1e-4: continue
				var y := l1 * a.y + l2 * b.y + l3 * c.y
				var k := iz * nx + ix
				if y > h[k]: h[k] = y
	var img := Image.create(nx, nz, false, Image.FORMAT_RF)
	var filled := 0
	for iz in nz:
		for ix in nx:
			var y := h[iz * nx + ix]
			if y > -INF: filled += 1
			img.set_pixel(ix, iz, Color(y if y > -INF else lo.y, 0, 0))
	return {"img": img, "origin": Vector3(lo.x, 0.0, lo.z), "cells": Vector2i(nx, nz), "filled": filled}

## Build the Terrain3D node for the floor (call after it is in the tree for one frame: Terrain3D makes its data on ready).
static func make(parent: Node, cam: Camera3D) -> Node3D:
	if not available(): return null
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	t.name = "TerrainFloor"
	parent.add_child(t)
	t.set_camera(cam)
	return t

static func fill(t: Node3D, floors: Array, spacing := SPACING) -> Dictionary:
	var r := height_image(floors, spacing)
	t.set_vertex_spacing(spacing)
	t.change_region_size(256)
	# import_images places pixel (0,0) at global_position, one pixel per vertex_spacing
	t.data.import_images([r.img, null, null], r.origin, 0.0, 1.0)
	return r
