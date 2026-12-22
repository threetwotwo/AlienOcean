## Rock shadow copies (world_dress/shadow_copy.gd): built through DressCell on the game's own layout, as TestLevel does.
## SC1 every rock head of MIN_TRIS or more has a copy: the copy only casts, the drawn rock casts nothing
## SC2 the copies hold at most 30 % of those rocks' triangles
## SC3 no copy stands outside its rock (bounding box, to the pull-in distance: an underside's open edge is pulled outward) and its error is within MAX_ERR in the world
## SC4 the lever hands the shadow back to the drawn rock and returns
## Planted fault: --fault noerr (no error allowed, so no LOD may be used) must fail SC1.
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
	for e in d.items:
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
			if not mi.mesh.get_aabb().grow(ShadowCopy.MAX_ERR * ShadowCopy.INSET).encloses(c.mesh.get_aabb()): out += 1
	for k in d._shadow_copies: worst = maxf(worst, float(d._shadow_copies[k].get("err", 0.0)) * float(k.get_slice("/", k.get_slice_count("/") - 1)))
	bad += rep.call("SC1", big > 0 and with == big, "%d of %d rock heads cast from a copy" % [with, big])
	bad += rep.call("SC2", light > 0 and light <= drawn * 0.3, "copies %d of %d triangles" % [light, drawn])
	bad += rep.call("SC3", out == 0 and worst <= ShadowCopy.MAX_ERR, "%d outside their rock, worst error %.1f mm" % [out, worst * 1000.0])
	var n4 := ShadowCopy.set_all(d, false); var back := 0
	for sh in d.find_children("Copy_shadow", "MeshInstance3D", true, false):
		if not sh.visible and sh.get_parent().cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: back += 1
	ShadowCopy.set_all(d, true)
	bad += rep.call("SC4", n4 == with and back == n4, "lever: %d back to the drawn rock" % back)
	print("SHADOW_COPY ", "green" if bad == 0 else "RED")
	d.free(); quit(0 if bad == 0 else 1)
