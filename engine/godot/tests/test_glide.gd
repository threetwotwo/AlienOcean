## What floats goes up and down with the sea without hops (2 Jan 2027, found by the rain thread: Gary had said "Jittery"). The sea's height comes back from the card every few pictures only. In a sea that does not break height_at stood still between two readings and
## jumped at the next. Here readings of a swell come in every 4th picture, 2 pictures late, and a float is followed picture by picture.
##   godot --headless --path . -s res://tests/test_glide.gd        FAULT=1: as it was (must fail)
extends SceneTree
const DT := 1.0 / 30.0; const H := 0.5; const T := 6.0
func _initialize() -> void:
	await process_frame
	var sea := FftSea.new(); var n := FftSea.NS; var bad := 0
	sea.params = {"breakers": false}
	var at := func(t: float) -> PackedByteArray:
		var b := PackedByteArray(); b.resize(n * n * 8); var h := H * sin(TAU * t / T)
		for i in n * n: b.encode_half(i * 8 + 4, h)
		return b
	var none := PackedByteArray(); none.resize(n * n * 8); var was := 0.0; var v0 := 0.0; var hop := 0.0; var off := 0.0
	for k in 90:
		sea.time_s = k * DT
		if k % 4 == 2 and k > 2:
			var t := (k - 2) * DT; sea._got(at.call(t), 0, t); sea._got(none, 1, t)
		if OS.get_environment("FAULT") != "": sea._ha_t = -1.0
		var h := sea.height_at(0.3, 0.7); var v := (h - was) / DT
		if k > 20: hop = maxf(hop, absf(v - v0) * DT); off = maxf(off, absf(h - H * sin(TAU * sea.time_s / T)))
		was = h; v0 = v
	var ok := hop < 0.006 and off < 0.02; bad += 0 if ok else 1
	print("PASS " if ok else "FAIL ", "GL1 a float in a swell of 1 m: at most %.1f mm of hop from one picture to the next, at most %.1f mm beside the sea" % [hop * 1000.0, off * 1000.0])
	print("GLIDE ", "FAIL" if bad else "PASS"); sea.free(); quit(1 if bad else 0)
