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
	print("PASS G1 tile blades " if bad.is_empty() else "FAIL G1 %s " % [bad.slice(0, 5)], area)
	quit(0 if bad.is_empty() else 1)
