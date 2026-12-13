## Reef life (lagoon v8 key frames, 13 Dec 2026): a reef skin (format reef-skin/1, the one tools/reef/grow_cells.js reads) from a
## DRESS manifest (world_dress/dress_cell.gd: the lagoon key-frame place, rock heads as pieces). The rock is the very triangles DressCell
## draws (each rock piece's visible meshes at its item transform); the ground is the sand under them.
## STAND-IN (dry run): the sand is a flat 1 m grid at the anchor's height (y 0), not the game's drawn lagoon ground (lagoon_base +
## worldtex) and items are not seated (DressCell.seat needs the floor collision). Root: read the drawn lagoon floor like reef_skin reads
## the streamed live ground; owner reef life, when the v8 manifest leaves massing (coherence lead swaps in grown heads).
## Frame out: SurfGrow's (x = godot x, y = -godot z, z = godot y - surface_y). Skirts (sand banks round heads) count as ground.
## godot --headless --path . --script res://tools/reef/reef_skin_dress.gd -- --manifest <json> --pieces <dir> --out <skin.json>
##   [--bounds "x0,y0,x1,y1"] (key-frame metres, default the manifest's items + 4 m) [--cell 64]
extends SceneTree

var args := {"manifest": "", "pieces": "", "out": "/tmp/skin_dress.json", "bounds": "", "cell": "64"}

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): args[a[i].trim_prefix("--")] = a[i + 1]
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	var sy := 2.4
	var d := DressCell.new()
	d.setup(String(args.manifest), String(args.pieces))
	if d.manifest.is_empty(): push_error("no manifest"); quit(1); return
	sy = float(d.manifest.get("water_z", 2.4))
	root.add_child(d)
	d.build()
	var bx := []
	if String(args.bounds) != "": bx = Array(String(args.bounds).split_floats(","))
	else:
		bx = [1e9, 1e9, -1e9, -1e9]
		for it in d.manifest.items:
			bx[0] = minf(bx[0], it.at[0] - 4.0); bx[1] = minf(bx[1], it.at[1] - 4.0); bx[2] = maxf(bx[2], it.at[0] + 4.0); bx[3] = maxf(bx[3], it.at[1] + 4.0)
	var pos := PackedFloat32Array(); var idx := PackedInt32Array()
	var sg := func(g: Vector3) -> Vector3: return Vector3(g.x, -g.z, g.y - sy)
	# ground: flat sand grid (stand-in, see top) over the bounds, 1 m
	var x0 := 1e9; var x1 := -1e9; var z0 := 1e9; var z1 := -1e9     # the anchor turns with the sun (match_sun_hour): box all 4 corners
	for c in [[bx[0], bx[1]], [bx[2], bx[1]], [bx[0], bx[3]], [bx[2], bx[3]]]:
		var g: Vector3 = d.to_world([c[0], c[1], 0.0]); x0 = minf(x0, g.x); x1 = maxf(x1, g.x); z0 = minf(z0, g.z); z1 = maxf(z1, g.z)
	var nx := int(ceil(x1 - x0)) + 1; var nz := int(ceil(z1 - z0)) + 1
	for j in nz:
		for i in nx:
			var p: Vector3 = sg.call(Vector3(x0 + i, 0.0, z0 + j)); pos.append_array([p.x, p.y, p.z])
	for j in nz - 1:
		for i in nx - 1:
			var a0 := j * nx + i; var a1 := a0 + 1; var b0 := a0 + nx; var b1 := b0 + 1
			idx.append_array([a0, a1, b0, a1, b1, b0])
	var counts := {"rock_pieces": 0, "skirt_pieces": 0, "rock_tris": 0}
	# skirts (sand banks) are ground too: before rock_from, normals made upward by grow_cells
	var add_mesh := func(e: Dictionary) -> int:
		var h: Node3D = e.node; var n := 0
		for mi in h.get_children():
			if not mi is MeshInstance3D: continue
			var f: PackedVector3Array = (mi as MeshInstance3D).mesh.get_faces(); var xf: Transform3D = (mi as MeshInstance3D).global_transform
			for k in range(0, f.size(), 3):
				var a: Vector3 = xf * f[k]; var b: Vector3 = xf * f[k + 1]; var c: Vector3 = xf * f[k + 2]
				if e.kind == "rock" and maxf(a.y, maxf(b.y, c.y)) < -0.02: continue     # rock buried in the sand (pieces sink into it): not habitat
				var base := pos.size() / 3
				for v in [a, c, b]:   # get_faces winds clockwise from outside: flipped so (b-a)x(c-a) faces out in SurfGrow's frame
					var p: Vector3 = sg.call(v); pos.append_array([p.x, p.y, p.z])
				idx.append_array([base, base + 1, base + 2]); n += 1
		return n
	# what is rock / sand skirt: DressCell's kind (SB_ pieces) or, for grown v8 pieces (surfaces' heads: v8_head_*, v8_bommie_*,
	# v8_pinnacle_*), the name: "<piece>_skirt" is its sand skirt
	var kind_of := func(e: Dictionary) -> String:
		var p := String(e.p)
		if p.begins_with("v8_"): return "skirt" if p.ends_with("_skirt") else "rock"
		return String(e.kind)
	for e in d.items:
		e.kind = kind_of.call(e)
	for e in d.items:
		if e.kind == "skirt": add_mesh.call(e); counts.skirt_pieces += 1
	var rock_from := idx.size() / 3
	for e in d.items:
		if e.kind == "rock": counts.rock_tris += add_mesh.call(e); counts.rock_pieces += 1
	# checked 13 Dec: unflipped, the 200 highest rock triangles had mean nz -0.89; flipped, rock tops face up
	var cell := float(args.cell)
	var cores := []
	var cmin := Vector2i(floori(x0 / cell), floori(z0 / cell)); var cmax := Vector2i(floori(x1 / cell), floori(z1 / cell))
	for cz in range(cmin.y, cmax.y + 1):
		for cx in range(cmin.x, cmax.x + 1): cores.append([cx, cz])
	var out := {"format": "reef-skin/1", "frame": "x = godot x, y = -godot z, z = godot y - surface_y", "surface_y": sy, "cell": cell,
		"cores": cores, "cells": [], "step": 1.0, "split": "dress manifest: sand grid then skirts (ground), rock pieces from rock_from",
		"rock_from": rock_from, "pos": Array(pos), "idx": Array(idx), "source": {"manifest": args.manifest, "pieces": args.pieces, "bounds_kf": bx},
		"stand_in": "flat sand at y 0, items unseated (dry run)", "counts": counts}
	var f := FileAccess.open(String(args.out), FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close()
	print("REEF_SKIN_DRESS ", JSON.stringify(counts), " ground grid %dx%d rock_from %d tris %d cores %s" % [nx, nz, rock_from, idx.size() / 3, str(cores)])
	quit(0)
