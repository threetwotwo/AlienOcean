## The simple bodies a fish of under 70, 24 and 14 pixels is drawn with (fish/far_mesh.gd): whole, closed, of the fish's own size, no face that looks away from the skin it stands for. Every species of the game. PASS.md L13, L14.
## Until 1 Jan 2027 they were made by joining corners box by box: torn skin, a fin in shards, a white slit under the belly. Gary: "Fish looks pasted/fake".
## Run: godot --headless --path . --script res://tests/test_far_mesh.gd [-- --fault torn | fold]      (torn: the mouth is left open; fold: the folds stay)
extends SceneTree
const CM := preload("res://fish/creature_school_mesh.gd"); const FarFish := preload("res://fish/far_mesh.gd")
const AWAY := 0.006     # of the body's skin at most may look more than 72 degrees away from its own corners' normals (0.004 on the day; 0.010 with the folds left in); the smallest body's 24 large faces 12 %
const SIZE := 0.1       # ... and its height and length differ from the export's last level (the smallest, for under 14 px, twice as much; a Moorish idol there 0.35: the thread of its banner). A cowfish may take ten triangles more: its horns
func _initialize() -> void:
	var u := OS.get_cmdline_user_args(); var fault := u[u.find("--fault") + 1] if u.has("--fault") else ""; var bad := 0; var n := 0; var worst := 0.0; var most := {}
	FarFish.turns = fault != "fold"; FarFish.shuts = fault != "torn"
	for sp in DirAccess.get_directories_at("res://assets/creatures"):
		if not sp.ends_with("_nemo") or not CM.available(sp): continue
		var m: ArrayMesh = CM.load_species(sp).meshes[2]; n += 1; var x := m.get_aabb().size
		for q: Vector2i in [FarFish.SOME, FarFish.FEW, FarFish.LEAST]:
			var f := FarFish.of(m, q); var y := f.get_aabb().size; var say := PackedStringArray(); var big := 0; var all := 0
			for s in f.get_surface_count(): all += f.surface_get_array_index_len(s) / 3; if f.surface_get_array_index_len(s) > f.surface_get_array_index_len(big): big = s
			var got := _look(f.surface_get_arrays(big)); if q != FarFish.LEAST: worst = maxf(worst, got.x)
			most[q] = maxi(most.get(q, 0), all)
			if got.x > (AWAY if q != FarFish.LEAST else 0.12): say.append("%.1f %% of its skin looks away" % (100.0 * got.x))
			if got.y > 0.0: say.append("%d open edges" % int(got.y))
			for k in 2: if absf(y[k] / x[k] - 1.0) > (0.35 if sp.begins_with("zanclus") and q == FarFish.LEAST else 2.0 * SIZE if q == FarFish.LEAST else SIZE): say.append("%.2f of its %s" % [y[k] / x[k], ["length", "height"][k]])
			if all > (q.x + q.y) * 3 / 2 + (10 if sp.begins_with("lactoria") else 0): say.append("%d triangles" % all)
			if not say.is_empty(): bad += 1; print("   ", sp, " ", q.x + q.y, ": ", ", ".join(say))
	print("%s L13 the simple bodies of %d species are whole: closed, of the fish's own size, at most %.1f %% of the skin looks away from its own corners (limit %.1f), at most %s triangles" % ["PASS" if bad == 0 and n >= 15 else "FAIL", n, 100.0 * worst, 100.0 * AWAY, most.values()])
	quit(1 if bad > 0 or n < 15 else 0)

func _look(a: Array) -> Vector2:      # the share of its skin that looks away from its corners' normals, and how many edges of it are open (the eyes, plates of their own, left out)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var away := 0.0; var whole := 0.0; var edges := {}; var at := PackedInt32Array(); var place := {}; var up := PackedInt32Array()
	for p in v: var k := Vector3i((p * 8192.0).round()); if not place.has(k): place[k] = place.size(); up.append(place.size() - 1)
	for p in v: at.append(place[Vector3i((p * 8192.0).round())])
	for t in range(0, ix.size(), 3):
		var f := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]); var l := f.length(); whole += l; if f.normalized().dot((nrm[ix[t]] + nrm[ix[t + 1]] + nrm[ix[t + 2]]).normalized()) < 0.3: away += l
		for c in 3: var i := at[ix[t + c]]; var j := at[ix[t + (c + 1) % 3]]; edges[Vector2i(i, j)] = edges.get(Vector2i(i, j), 0) + 1; up[FarFish._root(up, i)] = FarFish._root(up, j)
	var count := {}; for t in range(0, ix.size(), 3): var r := FarFish._root(up, at[ix[t]]); count[r] = count.get(r, 0) + 1
	var open := 0; for e: Vector2i in edges: if not edges.has(Vector2i(e.y, e.x)) and edges[e] < 2 and count[FarFish._root(up, e.x)] > 8: open += 1
	return Vector2(away / maxf(whole, 1e-9), open)
