## Rock shadow copies (world_dress/shadow_copy.gd): built through DressCell on the game's own layout, as TestLevel does.
## SC1 every rock head of MIN_TRIS or more has a copy: the copy only casts, the drawn rock casts nothing
## SC2 the copies hold at most 30 % of those rocks' triangles
## SC3 no copy stands outside its rock (bounding box, to the pull-in distance: an underside's open edge is pulled outward) and its error is within MAX_ERR in the world
## SC4 the lever hands the shadow back to the drawn rock and returns
## SC5 every big coral of the dress casts from a copy too, half its triangles or fewer and within CORAL_ERR, but no sea fan does (it sways, a copy would not)
## SC6 the copies have coarser levels for far off, and each level is a whole copy (no triangle of a level uses a corner of another)
## SC7 a big stone with no coarser level good enough for near by still gets a copy: its full shape near, coarser levels far off
## SC8 near by a stone is simplified by its shape alone: fewer triangles, still within MAX_ERR
## SC9 what the maps from above draw of the lagoon's corals (ReefCell._map_mesh) keeps the corals' skin, nine tenths of each at least; planted inside: at the stones' tolerance (MAP_ERR) many do not
## Planted fault: --fault noerr (no error allowed near by, so every copy keeps its full shape there) must fail SC2.
## Run: godot --headless --path . --script res://tests/test_shadow_copy.gd [-- --fault noerr]     exit 0 = green
extends SceneTree

func _initialize() -> void:
	var bad := 0
	var rep := func(id: String, ok: bool, what: String) -> int:
		print("PASS " if ok else "FAIL ", id, " ", what); return 0 if ok else 1
	var fault := "noerr" in OS.get_cmdline_user_args()
	var d := DressCell.new(); d.setup("res://world_dress/lagoon_v8.json", "res://assets/world/lagoon_keyframe")
	if fault: d.shadow_max_err = 0.0
	root.add_child(d); d.build()
	var big := 0; var with := 0; var drawn := 0; var light := 0; var out := 0; var worst := 0.0
	var corals := 0; var c_with := 0; var c_drawn := 0; var c_light := 0; var c_worst := 0.0; var fans := 0; var rough := 0
	for e in d.items:
		if e.kind == "coral":
			for mi in e.node.get_children():
				if not mi is MeshInstance3D or mi.name == "Near" or mi.mesh.get_faces().size() / 3 < ShadowCopy.MIN_TRIS: continue   # near bodies cast nothing
				var c := mi.get_node_or_null("Copy_shadow") as MeshInstance3D
				if "fan" in String(e.p): fans += 1 if c != null else 0; continue
				if c == null and float(RenderingServer.mesh_get_surface(mi.mesh.get_rid(), 0).lods[0].edge_length) * e.node.transform.basis.get_scale().x > ShadowCopy.CORAL_ERR: rough += 1; continue   # its first coarser level is already too far off
				corals += 1; c_drawn += mi.mesh.get_faces().size() / 3
				if c != null: c_with += 1; c_light += c.mesh.get_faces().size() / 3
		if e.kind != "rock": continue
		for mi in e.node.get_children():
			if not mi is MeshInstance3D: continue
			var n: int = mi.mesh.get_faces().size() / 3
			if n < ShadowCopy.MIN_TRIS: continue
			big += 1; drawn += n
			var c := mi.get_node_or_null("Copy_shadow") as MeshInstance3D
			if c == null: continue
			if c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: with += 1
			light += c.mesh.get_faces().size() / 3
			var a := c.mesh.surface_get_arrays(0); var box: AABB = mi.mesh.get_aabb().grow(ShadowCopy.MAX_ERR * ShadowCopy.INSET)      # the near level's own corners
			for i in a[Mesh.ARRAY_INDEX]: if not box.has_point(a[Mesh.ARRAY_VERTEX][i]): out += 1; break
	for k: String in d._shadow_copies: if k.begins_with("kf_"): c_worst = maxf(c_worst, float(d._shadow_copies[k].get("err", 0.0)) * float(k.get_slice("/", k.get_slice_count("/") - 1)))
	for k in d._shadow_copies: worst = maxf(worst, float(d._shadow_copies[k].get("err", 0.0)) * float(k.get_slice("/", k.get_slice_count("/") - 1)))
	bad += rep.call("SC1", big > 0 and with == big, "%d of %d rock heads cast from a copy" % [with, big])
	bad += rep.call("SC2", light > 0 and light <= drawn * 0.3, "copies %d of %d triangles" % [light, drawn])
	bad += rep.call("SC3", out == 0 and worst <= ShadowCopy.MAX_ERR, "%d outside their rock, worst error %.1f mm" % [out, worst * 1000.0])
	var n4 := ShadowCopy.set_all(d, false); var back := 0
	for sh in d.find_children("Copy_shadow", "MeshInstance3D", true, false):
		if not sh.visible and sh.get_parent().cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: back += 1
	ShadowCopy.set_all(d, true)
	bad += rep.call("SC4", n4 == with + c_with and back == n4, "lever: %d back to the drawn rock" % back)
	bad += rep.call("SC5", corals > 0 and c_with == corals and c_light <= c_drawn * 0.5 and c_worst <= ShadowCopy.CORAL_ERR and fans == 0, "%d of %d big corals, copies %d of %d triangles, worst error %.1f mm; %d without a level that near; fans with one %d" % [c_with, corals, c_light, c_drawn, c_worst * 1000.0, rough, fans])
	var lv := 0; var none := 0; var mixed := 0
	for k in d._shadow_copies:
		if not d._shadow_copies[k].has("mesh"): continue
		var m: Mesh = d._shadow_copies[k].mesh; var lods: Array = RenderingServer.mesh_get_surface(m.get_rid(), 0).get("lods", []); none += 1 if lods.is_empty() and m.surface_get_array_index_len(0) / 3 > 6 * ShadowCopy.FAR_MIN else 0      # (a copy that small has nothing to gain far off)
		var ix: PackedInt32Array = m.surface_get_arrays(0)[Mesh.ARRAY_INDEX]; var top := Array(ix).max() as int
		for l in lods:
			var li := ShadowCopy._indices(l.index_data, m.surface_get_array_len(0)); lv += 1
			if Array(li).min() <= top: mixed += 1
			top = Array(li).max()
	bad += rep.call("SC6", lv > 0 and none == 0 and mixed == 0, "%d far levels, copies without %d, levels that share corners %d" % [lv, none, mixed])
	var ball := SphereMesh.new(); ball.radial_segments = 96; ball.rings = 48; var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, ball.get_mesh_arrays()); im.generate_lods(25.0, 60.0, [])
	ShadowCopy.shape_only = false      # (the engine's own levels, as AO_ROCK_SHADOW_SHAPE=0; SC8 has the levels by shape)
	var stone := im.get_mesh(); var first := float(RenderingServer.mesh_get_surface(stone.get_rid(), 0).lods[0].edge_length); var c7 := ShadowCopy.make(stone, ShadowCopy.MAX_ERR * 1.1 / first)      # its finest coarser level just misses
	bad += rep.call("SC7", not c7.is_empty() and c7.tris == c7.src_tris and c7.err == 0.0 and c7.far > 0, "a stone that just misses: %s" % str(c7))
	ShadowCopy.shape_only = true; var c8 := ShadowCopy.make(stone, ShadowCopy.MAX_ERR * 1.1 / first); var off := 0.0; var fs: PackedVector3Array = c8.mesh.get_faces()      # by its shape alone: how far do its faces stray from the ball?
	for k in range(0, fs.size(), 3): off = maxf(off, 0.5 - ((fs[k] + fs[k + 1] + fs[k + 2]) / 3.0).length())
	var fw := stone.get_faces(); var own := 0.0
	for k in range(0, fw.size(), 3): own = maxf(own, 0.5 - ((fw[k] + fw[k + 1] + fw[k + 2]) / 3.0).length())      # (the drawn ball's own flat faces lie inside it too)
	off -= own
	var s8 := ShadowCopy.MAX_ERR * 1.1 / first; bad += rep.call("SC8", c8.tris < c7.tris * 0.8 and c8.far > 0 and off * s8 <= ShadowCopy.MAX_ERR, "a near stone by its shape alone: %d of %d triangles, off by %.1f mm at most" % [c8.tris, c7.tris, off * s8 * 1000.0])
	ReefCell.MATS = ["res://assets/world/reef/lib_garden9/reef.tres"]; var kinds := {}; var thin := 0; var coarse := 0; var least := 1.0
	for f in DirAccess.get_files_at("res://assets/world/reef/cells_lagoon_v8"):
		if not f.ends_with(".scn"): continue
		var c := (load("res://assets/world/reef/cells_lagoon_v8/" + f) as PackedScene).instantiate() as ReefCell; root.add_child(c)
		for i in c.draw_mm.size():
			var m: Mesh = c.draw_mm[i].mesh; if m == null or c.draw_win[i].z <= 0.5 or kinds.has(m) or c.draw_ids[i].is_empty(): continue
			kinds[m] = 1; c.draw_mm[i].instance_count = c.draw_ids[i].size(); var own_skin := ShadowCopy.skin(m); var k := ShadowCopy.skin(c._map_mesh(i)) / own_skin; least = minf(least, k); if k < 0.9: thin += 1
			var wide_copy := ShadowCopy.for_maps(m, 0.7); if wide_copy != null and ShadowCopy.skin(wide_copy) / own_skin < 0.9: coarse += 1
		c.free()
	bad += rep.call("SC9", kinds.size() > 50 and thin == 0 and coarse > kinds.size() / 4, "%d kinds of coral in the maps, %d without a tenth of their skin (least %.2f kept); at the stones' tolerance %d" % [kinds.size(), thin, least, coarse])
	print("SHADOW_COPY ", "green" if bad == 0 else "RED")
	d.free(); quit(0 if bad == 0 else 1)
