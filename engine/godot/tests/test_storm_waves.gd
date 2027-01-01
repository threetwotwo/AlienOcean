## The storm is a sea, not cloth (white water thread, 29 Dec 2026; Gary: "Does not look like water. I preferred unreal era storm water. At least its shape. FFT waves."). A grown sea holds every length at once; the storms of 28 and 29 Dec put
## most of their height into one length and pushed the water twice as far sideways as it goes: folds in a sheet. So: SeaSpectrum.tank_storm stands as high as the WMO table says for its force, no single octave of lengths holds more than three fifths
## of its height, the long, the middle and the short waves are each there, and its crests are sharpened by no more than the tank did.
## Run: godot --headless --path . --script res://tests/test_storm_waves.gd   (exit 0 = pass)
extends SceneTree

static func share(d: Dictionary, a: float, b: float) -> float: return SeaSpectrum.band_moments(d, TAU / b, TAU / a).x      # what the waves from a to b metres long give to the height (m²)
func _initialize() -> void:
	var ok := true
	for f: int in [8, 9, 10, 11]:
		var p := SeaSpectrum.tank_storm(f); var d := SeaSpectrum.derive(p); var hs: float = SeaSpectrum.moments(d).hs; var want := float(SeaSpectrum.WMO_HS[f]); var all_ := share(d, 0.5, 1600.0); var most := 0.0; var at := 0.0
		for k in 11: var L := 0.78 * pow(2.0, k); var s := share(d, L, 2.0 * L) / all_; if s > most: most = s; at = L
		var long_ := share(d, 100.0, 1600.0) / all_; var mid := share(d, 20.0, 100.0) / all_; var short_ := share(d, 1.0, 20.0) / all_
		print("force %d: %.1f m high (table %.1f), most in one octave %.2f (from %.0f m), long %.2f middle %.3f short %.4f, chop %.2f" % [f, hs, want, most, at, long_, mid, short_, p.chop])
		if absf(hs - want) > 0.2 * want: ok = false; print("FAIL force %d is %.1f m high, not %.1f" % [f, hs, want])
		if most > 0.60: ok = false; print("FAIL force %d: one octave holds %.2f of the height" % [f, most])
		if long_ < 0.5 or mid < 0.03 or short_ < 0.002: ok = false; print("FAIL force %d: a part of its lengths is missing" % f)
		if float(p.chop) > 1.4: ok = false; print("FAIL force %d is pushed sideways %.2f times" % [f, p.chop])
	print("PASS storm waves" if ok else "FAIL storm waves"); quit(0 if ok else 1)
