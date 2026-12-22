## What an animal of core/m35_lives notices and what it does not (PASS.md L7). Run: godot --headless --path . --script res://tests/test_lives_senses.gd
extends SceneTree
const Mind := preload("res://core/m35_lives/mind.gd")
func _initialize() -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m35_lives/lives.json"))
	var coral := [{"c": Vector3(0, 0, -4), "r": 1.0, "h": 3.0}]
	var r := {}
	# it looks along -z from (0, 1, 0)
	r.seen = _notices(rec.grouper, Vector3(3, 1, -7), 0.5, coral)
	r.hidden = _notices(rec.grouper, Vector3(0, 1, -8), 0.5, coral)
	r.behind_still = _notices(rec.grouper, Vector3(0, 1, 6), 0.0, coral)
	r.behind_rush = _notices(rec.grouper, Vector3(0, 1, 1.6), 3.4, coral)
	r.far = _notices(rec.moray, Vector3(9, 1, -9), 0.5, coral)
	print("SENSES ", JSON.stringify(r)); quit()
func _notices(p: Dictionary, at: Vector3, v: float, solids: Array) -> bool:
	var m = Mind.new(); m.setup(p); var me := Vector3(0, 1, 0)
	for i in 30: m.sense("her", me, Vector3.FORWARD, at, {"radius": 0.3, "half_len": 0.6, "vel": Vector3(v, 0, 0), "noise_db": 88.0 + 12.0 * clampf(v / 2.5, 0.0, 1.0)}, Mind.hidden(me, at, solids), 0.1, i * 0.1)
	return m.aware("her")
