## Reef life 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): writes the DRAWN live ground of a set of streamed cells as a
## skin for the reef grower (tools/reef/grow_cells.js): the very triangles the game draws (TerrainMesher at the live step from the world
## height record, split a1-b0), so colonies are grown and seated on what is drawn, never on another copy of the ground (engine_import_v8
## lesson: grown on its own ground, a colony stood clear of the drawn one).
## Frame out: SurfGrow's (x east = Godot x, y north = -Godot z, z up = Godot y - surface_y: depth is -z).
## godot --headless --path . --script res://tools/reef/reef_skin.gd -- --cells "2,-2" --out /tmp/skin.json [--ring 1]
extends SceneTree

func _init() -> void:
	var args := {"cells": "2,-2", "out": "/tmp/reef_skin.json", "ring": "1", "world": "res://assets/world/island"}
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
	var f := FileAccess.open(args.out, FileAccess.WRITE)
	f.store_string(JSON.stringify({"format": "reef-skin/1", "frame": "x = godot x, y = -godot z, z = godot y - surface_y",
		"surface_y": w.surface_y, "cell": cell, "step": step, "split": "a0 a1 b0 / a1 b1 b0 (TerrainMesher)", "cores": cores,
		"cells": cells, "pos": Array(pos), "idx": Array(idx)}))
	f.close()
	print("REEF_SKIN cells %d verts %d tris %d -> %s" % [cells.size(), pos.size() / 3, idx.size() / 3, args.out])
	quit(0)
