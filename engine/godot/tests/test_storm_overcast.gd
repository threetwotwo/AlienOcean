## Storms bring overcast (water artifacts thread, 28 Nov 2026; Gary's style pick "From force 7"): SeaSpectrum.storm_overcast
## is 0 up to force 7, 1 from force 10, rising in between; WorldRoot draws the larger of it and its own sky_overcast.
## Run: godot --headless --path . --script res://tests/test_storm_overcast.gd   (exit 0 = pass)
extends SceneTree

func _initialize() -> void:
	var ok := true
	var v := []
	for f in 13: v.append(SeaSpectrum.storm_overcast(SeaSpectrum.BEAUFORT[f][0]))
	for f in 8: if v[f] != 0.0: ok = false; print("FAIL force %d overcast %.3f (want 0)" % [f, v[f]])
	for f in range(10, 13): if absf(v[f] - 1.0) > 1e-6: ok = false; print("FAIL force %d overcast %.3f (want 1)" % [f, v[f]])
	if not (v[8] > 0.0 and v[9] > v[8] and v[9] < 1.0): ok = false; print("FAIL forces 8-9 not rising: %.3f %.3f" % [v[8], v[9]])
	print("STORM OVERCAST by force: ", v.map(func(x): return snappedf(x, 0.01)))
	print("PASS storm overcast" if ok else "FAIL storm overcast")
	quit(0 if ok else 1)
