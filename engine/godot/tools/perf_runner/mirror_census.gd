## Mirror census 0.1.0 (60 fps thread, 23 Dec 2026): what the surface's mirror camera (adapters/godot/sea_mirror.gd) draws at a station, part by part
## and step by step, in triangles and draws, beside the main view. Counts only, so a software renderer will do. Args as perf_runner.gd.
extends "res://tools/perf_runner/perf_runner.gd"

const ShadowLevers := preload("res://adapters/godot/test_level/shadow_levers.gd")

func _part_times(st: Dictionary) -> void:
	SeaMirror.EVERY = 1; SeaMirror.RES_K = 0.25 * 2704.0 / root.size.x      # the size it has on the Mac
	var mi: SeaMirror = lvl.find_children("*", "SeaMirror", true, false)[0] if not lvl.find_children("*", "SeaMirror", true, false).is_empty() else null
	if mi == null: push_error("no mirror"); return
	var vp: RID = mi._vp.get_viewport_rid(); var cam = lvl.game.cam
	var count := func() -> Dictionary:
		for k in 3:
			_aim(cam, st); await process_frame
		return _geometry(vp)
	for k in 40:
		_aim(cam, st); await process_frame
	lvl.game.clock.paused = true      # the same fish in the same places for every count
	var lever := func(what: String) -> void:
		var o: Dictionary = await count.call()
		print("  MLEVER %-34s camera %5d k in %3d draws, shadow %4d k in %3d; main view %d k, shadow %d k; shade map %s" % [what, o.main_tris / 1000, o.main_draws, o.shadow_tris / 1000, o.shadow_draws, _geometry(root.get_viewport_rid()).main_tris / 1000, _geometry(root.get_viewport_rid()).shadow_tris / 1000, _shade_tris()])
	ShadowLevers.set_lever(lvl, "mirror_light", false); ShadowLevers.set_lever(lvl, "fish_once", false); await lever.call("as on 22 Dec")
	ShadowLevers.set_lever(lvl, "fish_once", true); await lever.call("+ each fish once")
	SeaMirror.LIGHT = true; await lever.call("+ fish, detail, 40 m")
	ReefCell.set_mirror(lvl, true); await lever.call("+ corals")
	for g in lvl.find_children("*", "GrassField", true, false): g.set_mirror(true)
	await lever.call("+ seagrass (all of mirror_light)")
	for px in [2.0, 3.0]:
		for far in [40.0, 25.0]: SeaMirror.LOD_PX = px; SeaMirror.FAR_M = far; await lever.call("detail %.0f px, %.0f m" % [px, far])
	SeaMirror.LOD_PX = 3.0; SeaMirror.FAR_M = 40.0
	var all: Dictionary = await count.call()
	print("MIRROR %s size %s: camera %d k in %d draws, its shadow %d k in %d" % [st.name, mi._vp.size, all.main_tris / 1000, all.main_draws, all.shadow_tris / 1000, all.shadow_draws])
	var gs := PartGroups.collect(root); var rows := []
	for g in gs:
		PartGroups.show(gs[g], false); var o: Dictionary = await count.call(); PartGroups.show(gs[g], true)
		rows.append([g, all.main_tris - o.main_tris, all.shadow_tris - o.shadow_tris, all.main_draws - o.main_draws])
	rows.sort_custom(func(a, b): return a[1] + a[2] > b[1] + b[2])
	for r in rows.slice(0, 22): print("  MPART %-46s camera %5d k, shadow %5d k, %d draws" % [r[0], r[1] / 1000, r[2] / 1000, r[3]])

func _shade_tris() -> String:
	var ms := root.find_children("*", "MoverShade", true, false)
	return "%d k" % (_geometry(ms[0]._vps[0].get_viewport_rid()).main_tris / 1000) if not ms.is_empty() else "none"
