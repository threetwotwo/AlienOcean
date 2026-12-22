## Tile blades check (lagoon surfaces thread, 22 Dec 2026): every seagrass tile the lagoon draws has its own blades in
## world_dress/grass_blades.json (a tile without them silently falls back to the old straps), and the numbers are blades: length,
## bend, width and density in range. Prints the blade area (a first measure of overdraw).
## Run: godot --headless --path . --script res://tests/test_grass_blades.gd
extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var names := []
	for d in ["res://assets/world/lagoon_base", "res://assets/world/lagoon_keyframe"]:
		for f in DirAccess.get_files_at(d):
			if "seagrass" in f and f.ends_with(".glb"): names.append(d.path_join(f))
	if names.is_empty(): print("SKIP G1 no seagrass tiles fetched"); quit(); return
	var holder := Node3D.new(); root.add_child(holder)
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world_dress/lagoon_v8.json"))
	var used := {}
	for it in manifest.items: used[it.p] = true
	for p in names:
		var n: String = p.get_file().get_basename()
		if n.begins_with("kf_") and not used.has(n): continue
		if FileAccess.get_file_as_bytes(p).size() < 1000: continue   # an empty tile
		holder.add_child(load(p).instantiate())
	var bad := []; var area := {}
	for st in ["nemo_tile", "nemo_tile2"]:   # (the strap styles count blades from vertex order, which the importer changes, so only the game run counts them)
		var g := GrassField.new(); g.style = GrassField.STYLES[st]; root.add_child(g); g.adopt(holder)
		var a := 0.0
		var least := 0.05 if g.style.has("young") else 0.1   # a young leaf is about half its shoot's first one
		for t in g.tiles:
			if g._tile_blades(t.src).is_empty(): bad.append("%s has no blades in the table" % t.src.name)
			for l in t.leaves:
				var b: Vector4 = Vector4((l[2] as Color).a, (l[2] as Color).b, (l[0] as Transform3D).basis.x.length() * float(g.style.w), 0.0)
				a += b.x * b.z
				if (b.x < least or b.x > 2.0 or b.y < 0.0 or b.y > 1.5 or b.z < 0.004 or b.z > 0.045): bad.append("%s blade out of range %s" % [t.src.name, b])
			(t.src as MeshInstance3D).visible = true
		area[st] = {"blades": g.stats.blades, "tris": g.stats.tris, "blade_area_m2": snappedf(a, 0.1)}
		g.free()
	# G2 the grown meadow (tools/lagoon_dress/grow_meadow.py): every tile has its leaves (or is hidden: all of its ground is a path of open sand), and they are broad ribbons that hang over in tufts
	var off := []; var rg := GrassField.new(); rg.style = GrassField.STYLES["ribbon"]; root.add_child(rg); rg.adopt(holder)
	var W := []; var L := []; var longest := 0.0; var stiff := 0; var alone := 0; var had := {}
	for t in rg.tiles: had[String(t.src.name)] = true
	for mi in holder.find_children("*", "MeshInstance3D", true, false): if "seagrass" in String(mi.name).to_lower() and not had.has(String(mi.name)) and mi.visible: off.append("%s has no leaves" % mi.name)
	for t in rg.tiles:
		var cell := {}
		for l in t.leaves: var o: Vector3 = l[0].origin; var k := Vector2i(floori(o.x / 0.25), floori(o.z / 0.25)); cell[k] = int(cell.get(k, 0)) + 1
		for l in t.leaves:
			var b: Basis = l[0].basis; W.append(b.x.length()); longest = maxf(longest, b.y.length()); if (l[2] as Color).b > 0.6: L.append(b.y.length())   # the middle of the meadow: its top stands over 60 cm
			var tip := Vector2((l[1] as Color).b, (l[1] as Color).a).length()
			if tip < 0.6 or tip > 2.6: stiff += 1
			var o: Vector3 = l[0].origin; var n := 0
			for i in [-1, 0, 1]: for j in [-1, 0, 1]: n += int(cell.get(Vector2i(floori(o.x / 0.25) + i, floori(o.z / 0.25) + j), 0))
			if n < 3: alone += 1      # a shoot is a fan of at least three
	W.sort(); L.sort()
	if W[W.size() / 2] < 0.022 or W[W.size() / 2] > 0.034 or L[L.size() / 2] < 0.9 or L[L.size() / 2] > 1.2 or longest > 1.6: off.append("width %.3f length in the middle %.2f max %.2f" % [W[W.size() / 2], L[L.size() / 2], longest])   # the key frame lead's brief, 22 Dec: 24-28 mm, 0.9-1.1 m in the middle of a meadow; tape seagrass reaches ~1.5 m
	if stiff > 0: off.append("%d leaves stand stiff" % stiff)
	if alone > 0: off.append("%d leaves stand alone" % alone)
	print("PASS" if off.is_empty() else "FAIL", " G2 ribbons: ", rg.stats.blades, " leaves, ", rg.stats.tris, " tris near, width %.0f mm, length in the middle %.2f m " % [1000.0 * W[W.size() / 2], L[L.size() / 2]], off.slice(0, 5))
	bad.append_array(off)
	print("PASS G1 tile blades " if bad.is_empty() else "FAIL G1 %s " % [bad.slice(0, 5)], area)
	quit(0 if bad.is_empty() else 1)
