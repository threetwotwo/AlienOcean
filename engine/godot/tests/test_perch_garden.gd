## The crab on the clownfish family's anemone, over one whole visit to the calm garden (tests/test_calm_garden.gd's visitors): does a clownfish swim through it, and does the garden's visit go on as before?
##   PG1 none of the family comes nearer than 2 cm to its shell   PG2 none stays within 5 cm for long   PG3 it stays on its seat   PG4 what it costs
## --trail file: every tenth of a second where the four are, to choose a seat by (tools/perch_seats.gd)
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_perch_garden.gd -- --who calm|rushed --out x.json
extends "res://tests/test_calm_garden.gd"
var _crab_off := {}; var _crab_n := 0; var _pc = null; var _trail := []; var _crab_far := 0.0; var _crab_did := {}; var _crab_m := 1e9
func _process(dt: float) -> bool:
	if g != null and g.ready_done and not done and g.get("level") != null and g.level != null:
		if _pc == null: for q in g.level.plugs: if is_instance_valid(q) and q.name == "Perch": _pc = q
		if _pc != null and not _pc.ones.is_empty():
			var o: Dictionary = _pc.ones[0]; var at: Vector3 = o.body.global_position + o.seat.up * 0.018; _crab_n += 1; _crab_far = maxf(_crab_far, 0.0 if o.seat.folding() else (o.body.global_position - o.seat.at - o.seat.moved + o.seat.up * o.seat.duck).length()); _hid(o); _crab_did[o.mind.act] = _crab_did.get(o.mind.act, 0) + 1; _crab_m = minf(_crab_m, g.girl.eye_point().distance_to(at))
			_trail.append(_p().family.fish.map(func(f): return [snappedf(f.pos.x - _mid().x, 0.001), snappedf(f.pos.y - _mid().y, 0.001), snappedf(f.pos.z - _mid().z, 0.001), snappedf(f.face.x, 0.01), snappedf(f.face.y, 0.01), snappedf(f.face.z, 0.01), f.len, f.state]))
			for f in _p().family.fish:
				var c := Geometry3D.get_closest_point_to_segment(at, f.pos - f.face * f.len * 0.45, f.pos + f.face * f.len * 0.45); var off := c.distance_to(at) - 0.02 - 0.18 * float(f.len); var r: Array = _crab_off.get(f.i, [1e9, 0, ""])
				if off < r[0]: r[0] = off; r[2] = "%s at %.0f s" % [_p().Family.DOING[f.state], g.clock.t]
				if off < 0.05: r[1] += 1
				_crab_off[f.i] = r
	return super._process(dt)
var _why := {}; var _hides := []      # why it lay low, and when it began to
func _hid(o: Dictionary) -> void:
	if o.mind.act != "flat": _why["was"] = false; return
	var w := "the anemone folds in" if o.seat.folding() else "she is fast" if o.mind.her_v > 1.2 else "it waits"; _why[w] = _why.get(w, 0) + 1
	if not _why.get("was", false): _hides.append("%.0f s: %s, %.1f m off at %.1f m/s" % [g.clock.t, w, o.mind.her.distance_to(o.seat.at), o.mind.her_v])
	_why["was"] = true
func _finish() -> void:
	if _over: return
	if _arg("--trail", "") != "": var tf := FileAccess.open(_arg("--trail", ""), FileAccess.WRITE); tf.store_string(JSON.stringify(_trail)); tf.close()
	for i in _crab_off: print("PERCH fish %d (%.0f cm): nearest %.1f cm (%s), within 5 cm %.1f %% of the visit" % [i, _p().family.fish[i].len * 100.0, _crab_off[i][0] * 100.0, _crab_off[i][2], 100.0 * _crab_off[i][1] / _crab_n])
	print("PERCH seat %.1f mm, she came within %.2f m, acts %s, %.2f ms a tick" % [_crab_far * 1000.0, _crab_m, _crab_did, _pc.tick_ms / maxf(_pc.ticks, 1)])
	_why.erase("was"); print("PERCH it hid %d times: %s; %s" % [_hides.size(), _why, " | ".join(_hides)])
	var near := 1e9; var long := 0.0
	for i in _crab_off: near = minf(near, _crab_off[i][0]); long = maxf(long, 100.0 * _crab_off[i][1] / _crab_n)
	for r in [["PG1 none of the family comes nearer than 2 cm to its shell", near >= 0.02, "%.1f cm" % (near * 100.0)], ["PG2 none stays within 5 cm for more than 5 % of the visit", long <= 5.0, "%.1f %%" % long], ["PG3 it keeps within 2 cm of its seat", _crab_far <= 0.02, "%.1f mm" % (_crab_far * 1000.0)], ["PG4 less than .3 ms a tick", _pc.tick_ms / maxf(_pc.ticks, 1) < 0.3, "%.2f ms" % (_pc.tick_ms / maxf(_pc.ticks, 1))]]:
		print("%s  %s: %s" % ["PASS" if r[1] else "FAIL", r[0], r[2]])
	super._finish()
