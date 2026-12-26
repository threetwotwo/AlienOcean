## Stirred light (blockout/blockout_stir.gd): only living flashes are drawn, and every living one is (26 Dec 2026: all 2,400 slots went through every picture, at noon too).
##   SL1 a minute of things passing: at each tick every flash that is not over lies among the drawn slots, unharmed by newer ones; a fifth of the slots at most is drawn, with six swimmers at it at once
##   SL2 3 s after the last one nothing is drawn at all
##   SL3 no map from above sees it, the eye and the mirror do
## Run: godot --headless --path . --script res://tests/test_stirred_light.gd [-- --fault]      (--fault = the drawn slots counted one short: SL1 must fail)
extends SceneTree
func _initialize() -> void:
	var bad := 0; var fault := "--fault" in OS.get_cmdline_user_args()
	var say := func(id: String, ok: bool, what: String) -> int: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); return 0 if ok else 1
	var s = preload("res://blockout/blockout_stir.gd").new(); var mm: MultiMesh = s.multimesh; var live := {}; var lost := 0; var most := 0; const DT := 1.0 / 30.0
	for t in 1800:
		s.tick(DT)
		for k in 6:
			var was: int = s.made; var had: PackedFloat32Array = s._end.duplicate(); s.stir(Vector3(k, 0, t * 0.05), Vector3(1.5, 0, 0), 0.2, DT)
			if s.made == was: continue
			for i in s.MOST:
				if s._end[i] == had[i]: continue
				if had[i] >= s.now: lost += 1      # a living one was overwritten
				live[i] = s._end[i]; break
		var n: int = mm.visible_instance_count - (1 if fault else 0); most = maxi(most, n)
		for i in live: if live[i] >= s.now and i >= n: lost += 1
	bad += say.call("SL1", s.made > 500 and lost == 0 and most < s.MOST / 5, "%d flashes, %d lost, at most %d of %d slots drawn" % [s.made, lost, most, s.MOST])
	for t in 90: s.tick(DT)
	bad += say.call("SL2", mm.visible_instance_count == 0 and not s.visible, "%d drawn after 3 s of stillness" % mm.visible_instance_count)
	var fm := SeaFloorMap.new(); var rs := RockShade.new(); var seen := 0
	for cam in fm._cams + [rs._cam]: seen += int(cam.cull_mask & s.layers != 0)
	var mi := SeaMirror.new(fm); bad += say.call("SL3", seen == 0 and mi._cam.cull_mask & s.layers and s.layers & 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1), "%d map cameras see it" % seen)
	print("STIRRED LIGHT ", "GREEN" if bad == 0 else "RED"); quit(bad)
