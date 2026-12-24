## Grey hatch play test 0.1.0 (24 Dec 2026): a scripted visitor at the clownfish family from sunset until the young have gone up, through the game's own input. calm: comes slowly, stays with the camera up, looks at the eggs when both parents are at them and follows
## the young up. rushed: tears in when it begins and tries to film, once. Measured by tests/hatch_check.py.
## Run: godot --headless --fixed-fps 30 --path . --script res://tests/test_grey_hatch.gd -- --who calm --secs 260 --out x.json
extends "res://tests/test_grey_family.gd"

func _record() -> String: return _arg("--record", "res://sandboxes/grey_hatch/profile.json")
func _going() -> bool: return _p().family.hatch >= 1
func _look_at() -> Vector3:
	var F = _p().family; var y: Dictionary = _p().clutch.observe_subject(g.girl.eye_point(), Vector3.FORWARD)
	if F.hatch >= 1 and not y.is_empty() and fmod(F.t, 24.0) > 9.0: return y.pos      # down to the parents, and up with the young
	return F.eggs + Vector3.UP * 0.1 if F.hatch >= 1 or F.fish[1].state == F.State.EGGS and F.night > 0.9 else super._look_at()
func _calm() -> Array:
	return [["mark", "in"], ["go2", 2.4, 0.45, 0.3], ["go2", 1.1, 0.2, 0.3], ["mark", "there"], ["watch", _going, 240.0], ["mark", "it begins"], ["watch", func(): return _p().family.hatch == 2 and step_t > 85.0, 110.0], ["up", 1.0], ["mark", "done"], ["end"]]
func _rushed() -> Array:
	return [["mark", "in"], ["wait", func(): return _going() and _p().family.let_go > 20, 260.0, _mid], ["mark", "it begins"], ["go2", 0.9, 2.0, 0.9], ["film", "clownfish", 6.0], ["mark", "rushed"], ["go", w(-18.0, -3.2, -7.9), 0.8, 1.0], ["wait", func(): return _p().family.hatch == 2, 110.0, _mid], ["end"]]
func _finish() -> void:
	if _over: return
	super._finish(); var F = _p().family; var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.out = F.let_go; d.hatch = F.hatch; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
