## Grass no-jitter check (test level thread, 28 Nov 2026; Gary: "make sure no-jitter, good rule to apply everywhere").
## A stand-in girl swims a smooth arc through GrassField's pushers. Her body moves once per 60 Hz game tick, as in the game;
## frames are drawn at 30, 60, 120 and 144 Hz with +-10% frame-time noise. GrassField.jitter replays the push at world-fixed
## probes and measures the bend's acceleration per frame. The same swim with a perfectly continuous girl (no ticks) is the
## reference: smooth motion has real acceleration, jitter is acceleration beyond it. Each rate must stay within RATIO of
## the reference (p99 and max). Planted fault --fault stepped turns GrassField's tick interpolation off; it must be caught.
## Run: godot --headless --path . --script res://tests/test_grass_jitter.gd [-- stepped]
extends SceneTree

const RATIO := 1.35
const JUMP := 50.0      # mm a frame may add to a leaf's speed (99 of 100 frames, any rate, at 60 a second): more is a leaf that flips from one side of the body to the other, however true to the continuous motion

func _initialize() -> void:
	_run.call_deferred()

func _swim(style: String, hz: float, stepped_body: bool, interp: bool) -> Dictionary:
	var g := GrassField.new(); g.style = GrassField.STYLES[style]; root.add_child(g)
	g.material = ShaderMaterial.new()
	g.interpolate = interp
	var tick := 1.0 / 60.0
	var st := {"t": 0.0, "acc": 0.0, "p": Vector3(0.0, 0.4, 0.0)}   # pos_at(0): from ZERO the first trail sample lay 40 cm too low when no tick fell in frame 0
	var pos_at := func(t: float) -> Vector3: return Vector3(3.0 * sin(t * 0.25), 0.4, 3.0 * cos(t * 0.25) - 3.0)
	g.girl_fn = func(): return st.p
	if g.style.has("meadow"):
		g.movers = GrassField.LeafMovers.new(); g.movers.smooth = interp; g._union = AABB(Vector3(-9, -9, -9), Vector3(18, 18, 18))
		g.movers.parts_fn["girl"] = func(): return [[st.p + Vector3(0, 0, 0.5), st.p - Vector3(0, 0, 0.5), 0.2]]
	g.girl_capsule_fn = func(): return [st.p, Vector3(0, 0, 1), 0.5]
	g.frac_fn = func(): return st.acc / tick if stepped_body else 1.0
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	for f in int(hz * 8.0):
		var dt: float = (1.0 / hz) * rng.randf_range(0.9, 1.1)
		st.acc += dt; st.t += dt
		if stepped_body:
			while st.acc >= tick:
				st.acc -= tick
				st.p = pos_at.call(st.t - st.acc)   # the body moves on ticks only
				if g.movers != null: g.movers.tick()
				else: g._tick_capsule()
		else:
			st.p = pos_at.call(st.t - tick)          # continuous, with the same one-tick lag
			if g.movers != null: g.movers.tick()
			else: g._tick_capsule()
		g._process(dt)
	var srt := g._jerks.slice(int(hz * 0.25)); srt.sort()   # skip the first quarter second (the swim starting from rest)
	var n := srt.size()
	var out := {"p99": srt[int(n * 0.99)] if n > 0 else 0.0, "max": srt[n - 1] if n > 0 else 0.0}
	g.queue_free()
	return out

func _run() -> void:
	await process_frame
	var fault := "stepped" in OS.get_cmdline_user_args()
	var bad := {}   # style -> true where a rate fails its limit
	var rows := []
	for st: String in ["nemo", "nemo_tile", "ribbon"]:   # the straps' push, the tile blades' bend, the ribbons' curve (22 Dec)
		for hz: float in [30.0, 60.0, 120.0, 144.0]:
			var ref := _swim(st, hz, false, true)
			var got := _swim(st, hz, true, not fault)
			var r99: float = got.p99 / maxf(ref.p99, 1e-6); var rmax: float = got.max / maxf(ref.max, 1e-6)
			rows.append({"style": st, "hz": hz, "p99_mm": snappedf(got.p99, 0.01), "ref_p99_mm": snappedf(ref.p99, 0.01), "ratio_p99": snappedf(r99, 0.01), "ratio_max": snappedf(rmax, 0.01)})
			if r99 > RATIO or rmax > RATIO or (got.p99 > JUMP and not fault): bad[st] = true
	var verdict := bad.size() == 3 if fault else bad.is_empty()   # the planted fault must be caught in every style
	print(("PASS" if verdict else "FAIL"), " J1 grass no-jitter", (" (fault stepped: caught)" if fault and verdict else ""), " ", rows)
	# J2: a tile blade keeps its length however far it is bent, and the CPU curve above is the shader's (same numbers in both sources)
	var worst := 0.0
	for m in 32:
		var b := Vector2(0.05 * m, 0.0); var len_ := 0.0
		for i in 64: len_ += GrassField.bend_pos(b, (i + 1) / 64.0).distance_to(GrassField.bend_pos(b, i / 64.0))
		worst = maxf(worst, absf(len_ - 1.0))
	var src := FileAccess.get_file_as_string("res://look/seagrass.gdshader"); var gone := []
	for needle in ["BEND_TURN = %s;" % GrassField.BEND_TURN, "0.173927 * (bend_dir(b, h * 0.069432) + bend_dir(b, h * 0.930568)) + 0.326073 * (bend_dir(b, h * 0.330009) + bend_dir(b, h * 0.669991))",
			"off / (0.75 * L)", "if (bm > 1.2) bend *= (1.2 + 0.35 * tanh((bm - 1.2) / 0.35)) / bm;", "float a = 1.0 - min(h / BEND_TURN, 1.0); return 1.0 - a * a;"]:
		if not needle in src: gone.append(needle)
	var j2 := worst < 0.005 and gone.is_empty()
	print("PASS" if j2 else "FAIL", " J2 tile blade bend: length off by at most %.4f; shader and check differ in %s" % [worst, gone])
	# J3: the same two questions for a ribbon: it keeps its length however far it hangs or is pushed, and both sources hold one curve
	var far := 0.0
	for m in 24:
		var foot := Vector2(0.4, 0.1); var tip := Vector2(0.09 * m, 0.3); var push := Vector2(-0.05 * m, 0.02 * m); var len_ := 0.0
		var q := [foot, tip, push, push * 0.5, push, Vector2(0.0, 1.6) if m % 2 else Vector2.ZERO, 1.0]
		for i in 64: len_ += GrassField.leaf_curve((i + 1) / 64.0, q).distance_to(GrassField.leaf_curve(i / 64.0, q))
		far = maxf(far, absf(len_ - 1.0))
	var rs := FileAccess.get_file_as_string("res://look/ribbon_leaf.gdshaderinc"); var off := []
	for needle in ["uniform float foot_share = %s;" % GrassField.RIBBON_FOOT, "uniform float push_soft = %s;" % GrassField.PUSH_SOFT, "float s = mix(foot_share, 1.0, h * h * h * (4.0 - 3.0 * h));",
			"soft_cap(mix(q.foot, q.tip, s) + (q.d0 * (1.0 - h) + q.d1 * h) * (h * give(q.L)), 1.0, 1.5);", "soft_cap(b + q.push * (1.12 * h / (h + 0.12)), 1.45, 1.9);", "return 2.4 * L * L / (L * L + 0.2);",
			"float over = dot(b, n) - (w - 1.0) * s; b -= n * 0.5 * (over + sqrt(over * over + 0.004));", "0.173927 * (dir_of(lean(h * 0.069432", "return exp(-2.6 * s) * cos(3.9 * s) * (1.0 - s * s * s);",
			"(e * e * (3.0 - min(e, 1.5)) * 0.5 * push_soft / ((0.4 + 0.3 * float(k)) * L))", "q.push = soft_cap(sum / much, 1.1, 1.7);", "+ 0.35 * W + 0.004", "uniform float skin_soft = %s;" % GrassField.SKIN_SOFT, "n_ = normalize(v + R * (way - ax * dot(way, ax)));", "uniform float bend_m = %s;" % GrassField.BEND_M, "soft = k < 3 ? skin_soft : 0.02;", "(k == 2 ? 2.0 : 1.0) * (length(off) + 1e-6)", "T = max(m, R) + near_ * near_ / (4.0 * soft);", "p += n_ * (sqrt(b * b + T * T - m * m) - b) * mover_c[i].z", "vec3 way = vec3(q.push.x, -0.4, q.push.y) / (length(q.push) + 1.0);", "#define MOVERS %d" % GrassField.LeafMovers.MAX]:
		if not needle in rs: off.append(needle)
	var j3 := far < 0.03 and off.is_empty()
	print("PASS" if j3 else "FAIL", " J3 ribbon curve: length off by at most %.4f; shader and check differ in %s" % [far, off])
	quit(0 if verdict and j2 and j3 else 1)
