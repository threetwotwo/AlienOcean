## Reef life 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): writes the DRAWN live ground of a set of streamed cells as a
## skin for the reef grower (tools/reef/grow_cells.js): the very triangles the game draws (TerrainMesher at the live step from the world
## height record, split a1-b0), so colonies are grown and seated on what is drawn, never on another copy of the ground (engine_import_v8
## lesson: grown on its own ground, a colony stood clear of the drawn one).
## Frame out: SurfGrow's (x east = Godot x, y north = -Godot z, z up = Godot y - surface_y: depth is -z).
## 0.2.0 (round 5, 11 Dec 2026): World Maker's 3-D rock (WorldHeight.rock, rock-mesh/1, the level design thread's Wall face: notches,
## ledges, buttresses) is drawn over a recessed ground, so the skin is the drawn rock (lod 0, the 0.5 m level drawn near) plus only the
## ground the rock does not cover: a ground triangle whose first rock hit straight up is a surface facing up (seen from inside) lies
## under the rock and is left out. Rock triangles follow the ground ones (rock_from = first rock triangle); their normals are the true
## outward ones (roofs face down), the ground's are a height field's.
## godot --headless --path . --script res://tools/reef/reef_skin.gd -- --cells "2,-2" --out /tmp/skin.json [--ring 1] [--rock 0]
extends SceneTree

func _init() -> void:
	var args := {"cells": "2,-2", "out": "/tmp/reef_skin.json", "ring": "1", "world": "res://assets/world/island", "rock": "1"}
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	var w := WorldHeight.new(); w.surface_y = LagoonWaterField.SURFACE_Y
	if not w.load_dir(args.world): push_error("no world record"); quit(1); return
	var tc := TerrainCells.new()
	var cell: float = tc.cell; var step: float = tc.live_step
	var want := {}
	var cores := []
	for k in String(args.cells).split(";"):
		var c := CellStreamer.coords(k.strip_edges()); cores.append([c.x, c.y])
		var r := int(args.ring)
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1): want["%d,%d" % [c.x + dx, c.y + dz]] = true
	var pos := PackedFloat32Array(); var idx := PackedInt32Array(); var cells := []
	for k in want:
		var c := CellStreamer.coords(k)
		var x0 := c.x * cell; var z0 := c.y * cell
		var m: Dictionary = TerrainMesher.build(w, x0, z0, cell, step, 0.0, null)
		var base := pos.size() / 3
		for v in (m.verts as PackedVector3Array):
			pos.append(v.x); pos.append(-v.z); pos.append(v.y - w.surface_y)
		for i in (m.indices as PackedInt32Array): idx.append(base + i)
		cells.append({"key": k, "x0": x0, "z0": z0, "n": m.n, "base": base})
	# the rock (SurfGrow frame: x = island x + origin.x, y = island y - origin.y, z = island z), lod 0 tiles in the area
	var rpos := PackedFloat32Array(); var ridx := PackedInt32Array()
	var bx0 := 1e9; var bx1 := -1e9; var by0 := 1e9; var by1 := -1e9
	for k in want:
		var c := CellStreamer.coords(k)
		bx0 = minf(bx0, c.x * cell); bx1 = maxf(bx1, (c.x + 1) * cell); by0 = minf(by0, -(c.y + 1) * cell); by1 = maxf(by1, -c.y * cell)
	if args.rock != "0" and w.get("rock") is Dictionary and (w.get("rock") as Dictionary).has("file"):
		var b := FileAccess.get_file_as_bytes(String(w.get("source_dir")).path_join(String(w.get("rock").file)))
		if b.size() >= 8 and b.slice(0, 4).get_string_from_ascii() == "AORP":
			var o := 8; var sky := rock_has_sky(b, String(w.get("rock").get("format", "")))
			for p in b.decode_u32(4):
				var lod := b.decode_s32(o); var nv := int(b.decode_u32(o + 12)); var nt := int(b.decode_u32(o + 16)); o += 20
				var tail := nv + (4 - nv % 4) % 4 if sky else 0
				if lod != 0: o += nv * 24 + nt * 12 + tail; continue
				var base := rpos.size() / 3
				for v in nv:
					rpos.append(b.decode_float(o + 12 * v) + w.origin.x); rpos.append(b.decode_float(o + 12 * v + 4) - w.origin.y); rpos.append(b.decode_float(o + 12 * v + 8))
				o += nv * 24     # positions, then normals (the triangle's own normal is used)
				for t in nt:     # counter-clockwise seen from outside in the island frame (right-handed, as SurfGrow's): kept as is
					var i0 := base + int(b.decode_u32(o + 12 * t)); var i1 := base + int(b.decode_u32(o + 12 * t + 4)); var i2 := base + int(b.decode_u32(o + 12 * t + 8))
					var mx := (rpos[i0 * 3] + rpos[i1 * 3] + rpos[i2 * 3]) / 3.0; var my := (rpos[i0 * 3 + 1] + rpos[i1 * 3 + 1] + rpos[i2 * 3 + 1]) / 3.0
					if mx < bx0 or mx > bx1 or my < by0 or my > by1: continue
					ridx.append(i0); ridx.append(i1); ridx.append(i2)
				o += nt * 12 + tail
	var rock_n := ridx.size() / 3; var culled := 0
	if rock_n > 0:
		# rock triangles bucketed by 1 m column; a ground triangle under the rock goes
		var grid := {}
		for t in rock_n:
			var ra := ridx[3 * t] * 3; var bb := ridx[3 * t + 1] * 3; var cc := ridx[3 * t + 2] * 3
			for i in range(floori(minf(rpos[ra], minf(rpos[bb], rpos[cc]))), floori(maxf(rpos[ra], maxf(rpos[bb], rpos[cc]))) + 1):
				for j in range(floori(minf(rpos[ra + 1], minf(rpos[bb + 1], rpos[cc + 1]))), floori(maxf(rpos[ra + 1], maxf(rpos[bb + 1], rpos[cc + 1]))) + 1):
					var key := Vector2i(i, j)
					if not grid.has(key): grid[key] = PackedInt32Array()
					grid[key].append(t)
		var kept := PackedInt32Array()
		for t in idx.size() / 3:
			var p := Vector3.ZERO
			for q in 3: var v := idx[3 * t + q] * 3; p += Vector3(pos[v], pos[v + 1], pos[v + 2]) / 3.0
			var best := 1e9; var up := false
			for rt in grid.get(Vector2i(floori(p.x), floori(p.y)), PackedInt32Array()):
				var A := Vector3(rpos[ridx[3 * rt] * 3], rpos[ridx[3 * rt] * 3 + 1], rpos[ridx[3 * rt] * 3 + 2])
				var B := Vector3(rpos[ridx[3 * rt + 1] * 3], rpos[ridx[3 * rt + 1] * 3 + 1], rpos[ridx[3 * rt + 1] * 3 + 2])
				var C := Vector3(rpos[ridx[3 * rt + 2] * 3], rpos[ridx[3 * rt + 2] * 3 + 1], rpos[ridx[3 * rt + 2] * 3 + 2])
				var hit = Geometry3D.ray_intersects_triangle(p - Vector3(0, 0, 0.05), Vector3(0, 0, 1), A, B, C)
				if hit != null and hit.z < best: best = hit.z; up = (B - A).cross(C - A).z > 0.0
			if best < 1e8 and up: culled += 1; continue
			for q in 3: kept.append(idx[3 * t + q])
		idx = kept
	var rock_from := idx.size() / 3
	var gbase := pos.size() / 3
	pos.append_array(rpos)
	for i in ridx: idx.append(gbase + i)
	print("REEF_SKIN rock tris %d, ground tris under the rock left out %d" % [rock_n, culled])
	var f := FileAccess.open(args.out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": "reef-skin/1", "frame": "x = godot x, y = -godot z, z = godot y - surface_y",
		"surface_y": w.surface_y, "cell": cell, "step": step, "split": "a0 a1 b0 / a1 b1 b0 (TerrainMesher)", "cores": cores,
		"cells": cells, "rock_from": rock_from, "pos": Array(pos), "idx": Array(idx)}))
	f.close()
	print("REEF_SKIN cells %d verts %d tris %d -> %s" % [cells.size(), pos.size() / 3, idx.size() / 3, args.out])
	quit(0)

## rock-mesh/1 pieces may carry a u8 sky per vertex padded to 4 bytes after the indices (World Maker R4b+): true when they do (a dry pass ends at the file's end)
static func rock_has_sky(b: PackedByteArray, fmt := "") -> bool:
	if fmt == "alien-ocean/rock-mesh/2": return true     # World Maker f22a16f: /2 = sky bytes after the indices; /1 files from R4b-e799eae carried them unannounced
	var o := 8
	for p in b.decode_u32(4):
		var nv := int(b.decode_u32(o + 12)); var nt := int(b.decode_u32(o + 16)); o += 20 + nv * 24 + nt * 12 + nv + (4 - nv % 4) % 4
		if o > b.size(): return false
	return o == b.size()
