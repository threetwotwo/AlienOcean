## Storm foam lingers (water artifacts thread, 28 Nov 2026; Gary: storm foam "soft patches that linger"): SeaSpectrum.foam_life
## is the tank's 4 s in a fresh breeze and grows so the cover (breaking x life) follows Monahan & O'Muircheartaigh's
## W = 3.84e-6 U^3.41: about 18 s at force 10, never shorter than 4 s, rising with the wind, capped by W <= 0.6.
## Run: godot --headless --path . --script res://tests/test_foam_life.gd   (exit 0 = pass)
extends SceneTree

func _initialize() -> void:
	var ok := true
	var v := []
	for f in 13: v.append(SeaSpectrum.foam_life(SeaSpectrum.BEAUFORT[f][0]))
	for f in 13: if v[f] < SeaSpectrum.FOAM_TAU - 1e-6: ok = false; print("FAIL force %d life %.2f under %.1f s" % [f, v[f], SeaSpectrum.FOAM_TAU])
	for f in range(1, 13): if v[f] < v[f - 1] - 1e-6: ok = false; print("FAIL force %d life %.2f falls from %.2f" % [f, v[f], v[f - 1]])
	if absf(v[5] - 4.0) > 0.8: ok = false; print("FAIL force 5 life %.2f (want about 4 s)" % v[5])
	if v[10] < 16.0 or v[10] > 20.0: ok = false; print("FAIL force 10 life %.2f (want about 18 s)" % v[10])
	if v[12] > 30.0: ok = false; print("FAIL force 12 life %.2f over 30 s" % v[12])
	print("FOAM LIFE by force: ", v.map(func(x): return snappedf(x, 0.1)))
	print("PASS foam life" if ok else "FAIL foam life")
	quit(0 if ok else 1)
