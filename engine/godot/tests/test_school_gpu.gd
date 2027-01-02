## The school on the graphics chip (core/m31_school/school_step.glsl) against the one on the processor (school_sim.gd), fish by fish, with the same random numbers. Needs a renderer:
##   xvfb-run -a godot --path . --rendering-driver vulkan --script res://tests/test_school_gpu.gd [-- --fault]      (exit 0 = all pass)
## SG1 one step at a time, from the other's own state, 200 trevallies while she rushes in among them; SG2 the same with no help for 30 steps; SG3 a watcher, a hunter, a ridden giant, shallow water; SG4 the school it makes: 300 fish on their own numbers, 20 s; SG5 3,000 fish for 20 s; SG6 a school placed high over deep ground stays where a level put it; SG7 nobody swims between the camera and her; SG8 and nobody minds that line.
extends SceneTree
const Sim := preload("res://core/m31_school/school_sim.gd"); const Species := preload("res://core/m31_school/school_species.gd"); const Rng := preload("res://core/m31_school/school_rng.gd"); const Gpu := preload("res://adapters/godot/school_gpu.gd")
var rd: RenderingDevice; var bad := 0; var fault := false
func ok(id: String, good: bool, say: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", id, say]); bad += 0 if good else 1

func _initialize() -> void:
	fault = "--fault" in OS.get_cmdline_user_args(); rd = RenderingServer.create_local_rendering_device()
	if rd == null: print("FAIL SG0 no rendering device"); quit(1); return
	var rush := func(s: int) -> Array: return [{"id": "girl", "pos": Vector3(3.5 - s * 0.085, 0.1, 0.2), "vel": Vector3(-2.55, 0, 0), "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55, "kind": "player", "noise_db": 110.0 if s < 20 else 130.0}]
	pair("SG1 a rush", "trevally", rush, 60, 1, -12.0, 6.0); pair("SG2 a rush, no help", "trevally", rush, 30, 30, -12.0, 6.0)
	pair("SG3 a watcher", "trevally", func(_s): return [{"pos": Vector3(4, 0, 0), "vel": Vector3.ZERO, "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55, "kind": "observer"}], 30, 1, -12.0, 6.0)
	pair("SG3 a hunter", "trevally", func(s): return [{"pos": Vector3(4 - 0.1 * s, 0, 0), "vel": Vector3(-3, 0, 0), "radius": 0.3, "kind": "predator"}], 40, 1, -12.0, 6.0)
	pair("SG3 a giant", "trevally", func(s): return [{"pos": Vector3(5 - 0.04 * s, 0.5, 0), "vel": Vector3(-1.2, 0, 0), "radius": 0.8, "kind": "ride"}], 30, 1, -12.0, 6.0)
	pair("SG3 shallow", "trevally", func(_s): return [], 30, 1, -1.2, 1.2)
	pair("SG3 another kind", "lagoon_baitfish", rush, 40, 1, -3.0, 2.0)
	if not "--pairs" in OS.get_cmdline_user_args(): alone(); crowd(); stays(); sees(); minds()
	print("RESULT ", "ALL GREEN" if bad == 0 else "%d FAIL" % bad); rd.free(); quit(1 if bad else 0)

func pair(id: String, kind: String, who: Callable, steps: int, free_run: int, floor_: float, surf: float) -> void:
	var p := Species.params(kind); var bl: float = p.bl_m; var n := 200; var s = Sim.new(); s.setup(p, n, 5, bl, Vector3.ZERO); s.occ_rays = 0; var r0 = Rng.new(9)
	for i in n: s.nerve[i] = 0.7 + 0.6 * r0.uniform(); s.keen[i] = 0.5 + r0.uniform()
	for i in n: s._floor_y[i] = floor_ / bl
	s._surf_y = surf / bl
	for q in 20: s.step({})      # (it has become a school)
	var g := Gpu.new(); g.setup(p, n, 5, bl, Vector3.ZERO); g.floor_y = floor_; g.surf_y = surf; g.test_numbers.resize(1); g.first = Gpu.state_of(s)
	if g.go != null: g.go = Gpu.Journey.new(Gpu.Journey.record(p.asset).goes, n, 5); for q in 20: for i in n: g.go.step(i, s.dt, 0.0, INF)
	g._br = Vector2(s.br_y, s.br_yd); g.t = s.t; g.start(rd); if g.bad: ok(id, false, "does not build"); return
	var wx := 0.0; var we := 0.0; var wv := 0.0; var wa := 0.0; var off := 0; var all := 0; var startled := 0; var late := 0.0; var nans := 0; var near_ := 2e-5 if free_run == 1 else 1e-3      # BL: twenty times what 32 bits against 64 make of it
	for k in steps:
		s.actors = who.call(k); g.actors = s.actors.duplicate(true)
		if k % free_run == 0 and k > 0: g.load_state(Gpu.state_of(s, s.aware.values())); rd.buffer_update(g.buf[7], 56, 4, PackedInt32Array([roundi(least(s.calm) * 1e6)]).to_byte_array())
		g._br = Vector2(s.br_y, s.br_yd); g._rng.h = s.rng.h; g.t = s.t; g.test_numbers = numbers(s, p); s.step({}); if fault: g.p.g_ali = p.g_ali * 1.02
		g.step(); rd.submit(); rd.sync(); var f := rd.buffer_get_data(g.newest()).to_float32_array(); var aw: Array = s.aware.values()
		for i in n:
			var b := i * 28; var dx: float = s.x[i].distance_to(Vector3(f[b], f[b + 1], f[b + 2])); var de: float = s.e[i].distance_to(Vector3(f[b + 4], f[b + 5], f[b + 6])); var dv: float = absf(s.v[i] - f[b + 3]); all += 1
			if not (is_finite(dx) and is_finite(de) and is_finite(dv)): off += 1; nans += 1; continue
			if dx > near_ or de > 2.0 * near_ or dv > 5.0 * near_ or absf(s.s[i] - f[b + 11]) > 1e-3: off += 1
			else: wx = maxf(wx, dx); we = maxf(we, de); wv = maxf(wv, dv)
			late = maxf(late, dx); if aw.size() > 0: wa = maxf(wa, absf(aw[0][i] - f[b + 20]))
			if s.s[i] > 0.5: startled += 1
	ok(id, float(off) / all <= (0.002 if free_run == 1 else 0.05) and wa < 1e-3, "%s: %d not numbers, %d of %d fish-steps elsewhere (worst %.4f BL), the others within %.8f BL, heading %.8f, speed %.8f; awareness within %.8f; %d startled fish-steps" % [kind, nans, off, all, late, wx, we, wv, wa, startled]); g.free_all()

func least(a: PackedFloat64Array) -> float:
	var m := 1.0
	for q in a: m = minf(m, q)
	return m
## what school_sim.gd is about to draw from its own stream, in the program's order
func numbers(s, p: Dictionary) -> PackedFloat32Array:
	var r = Rng.new(1); r.h = s.rng.h; if p.breathe > 0.0: r.normal()
	var a := PackedInt32Array(); a.resize(s.N * int(p.n_far)); r.fill_integers(a, s.N); var b := PackedFloat64Array(); b.resize(s.N * int(p.k)); r.fill_uniforms(b); var c := PackedVector3Array(); c.resize(s.N); r.fill_normals3(c)
	var o := PackedFloat32Array(); for q in a: o.append(q)
	for q in b: o.append(q)
	for q in c: o.append_array([q.x, q.y, q.z])
	return o

func measure(x: PackedVector3Array, e: PackedVector3Array, v: PackedFloat64Array) -> Dictionary:
	var n := x.size(); var h := Vector3.ZERO; var d := 0.0; var close := 0; var sp := 0.0; var pick := mini(n, 300)
	for i in n: h += e[i]; sp += v[i]
	for i in pick:
		var m := INF; for j in n: if j != i: m = minf(m, x[i].distance_squared_to(x[j]))
		d += sqrt(m); close += 1 if sqrt(m) < 0.3 else 0
	return {"P": h.length() / n, "nnd": d / pick, "close": float(close) / pick, "v": sp / n}
func read(g) -> Dictionary:
	var f := rd.buffer_get_data(g.newest()).to_float32_array(); var x := PackedVector3Array(); var e := PackedVector3Array(); var v := PackedFloat64Array()
	for i in g.N: var b: int = i * 28; x.append(Vector3(f[b], f[b + 1], f[b + 2])); e.append(Vector3(f[b + 4], f[b + 5], f[b + 6])); v.append(f[b + 3])
	return measure(x, e, v)

func alone() -> void:
	for kind in ["open", "trevally"]:
		var A := {"P": [], "nnd": [], "v": []}; var B := {"P": [], "nnd": [], "v": []}; var p := Species.params(kind, 0.45)
		for sd in 3:
			var s = Sim.new(); s.setup(p, 300, sd + 1, 0.45, Vector3.ZERO); for q in 600: s.step({})
			var g := Gpu.new(); g.setup(p, 300, sd + 1, 0.45, Vector3.ZERO); g.first = first_of(p, 300, sd + 1); g.start(rd); for q in 600: g.step(); if q % 30 == 29: rd.submit(); rd.sync()
			var a := measure(s.x, s.e, s.v); var b := read(g); g.free_all()
			for k in A: A[k].append(a[k]); B[k].append(b[k])
		var good := true; var say := ""
		for k in A: var ma: float = (A[k][0] + A[k][1] + A[k][2]) / 3.0; var mb: float = (B[k][0] + B[k][1] + B[k][2]) / 3.0; var sp: float = maxf(A[k].max() - A[k].min(), B[k].max() - B[k].min()); good = good and absf(ma - mb) <= maxf(0.1 * ma, sp); say += "%s %.3f / %.3f  " % [k, ma, mb]
		ok("SG4", good, "%s, 300 fish, 20 s, processor / chip: %s" % [kind, say])
func first_of(p: Dictionary, n: int, sd: int) -> PackedByteArray: var s = Sim.new(); s.setup(p, n, sd, 0.45, Vector3.ZERO); return Gpu.state_of(s)

func crowd() -> void:
	var p := Species.params("trevally", 0.52); var g := Gpu.new(); g.setup(p, 3000, 1, 0.52, Vector3.ZERO); g.floor_y = -40.0; g.surf_y = 15.0; g.start(rd); var t0 := 0; var took := 0.0
	for q in 600:
		g.step(); if q % 30 == 29: t0 = Time.get_ticks_usec(); rd.submit(); rd.sync(); took += Time.get_ticks_usec() - t0
	var m := read(g); var w := g.numbers(rd.buffer_get_data(g.buf[7])); ok("SG5", m.P > 0.6 and m.close <= 0.03 and w.lost == 0, "3,000 trevallies, 20 s: P %.2f, nearest %.2f BL, under 0.3 BL %.1f %%, lost %d, box %s m; %.1f ms a step on this cloud's processor" % [m.P, m.nnd, 100 * m.close, w.lost, (w.hi - w.lo), took / 600e3]); g.free_all()

func stays() -> void:      # (2 Jan 2027: the species' own heights drew it down to 21 m over the ground; without the level's band this is 7 m)
	var bl := 0.52; var p := Species.params("bigeye_trevally", bl, preload("res://blockout/blockout_crowd.gd").band(40.0, 6.0, "bigeye_trevally")); p.R_home = 6.0 / bl
	var g := Gpu.new(); g.setup(p, 1000, 1, bl, Vector3.ZERO); g.floor_y = -40.0; g.surf_y = 15.0; g.start(rd)
	for q in 600: g.step(); if q % 30 == 29: rd.submit(); rd.sync()
	var f := rd.buffer_get_data(g.newest()).to_float32_array(); var y := 0.0
	for i in 1000: y += f[i * 28 + 1] * bl / 1000.0
	ok("SG6", absf(y) < 2.0, "1,000 bigeye trevallies placed 40 m over the ground stand %.1f m from their height after 20 s (at most 2)" % y); g.free_all()

func sees() -> void:      # (2 Jan 2027: a fish swam between the camera and her head and seemed to grow out of her hair. Without the line: see the second number)
	var bl := 0.52; var n := [0, 0]; var rule := preload("res://blockout/blockout_crowd.gd").band(40.0, 6.0, "bigeye_trevally").merged({"curious": 0.15, "band_fit": false, "d0": 2.0, "pitch_max_deg": 25})
	for way in 2:
		var p := Species.params("bigeye_trevally", bl, rule); p.R_home = 6.0 / bl; var g := Gpu.new(); g.setup(p, 6000, 1, bl, Vector3.ZERO); g.floor_y = -40.0; g.surf_y = 15.0; g.start(rd)
		for q in 600:      # she climbs through the middle of it, the camera behind and under her as in the film
			var her := Vector3(0, -8.0 + 1.0 * q / 30.0 if q >= 60 else -8.0, 0); var eye := her + Vector3(0, -1.5, 2.6); var up := Vector3(0, 1.0 if q >= 60 else 0.0, 0)
			var who := [{"id": "her", "pos": her, "vel": up, "radius": 0.25, "axis": Vector3.UP, "half_len": 0.5, "kind": "player"}]
			var line: Dictionary = preload("res://adapters/godot/school_crowd.gd").sight(who, eye); who.append({"id": "lens", "pos": eye, "vel": up, "radius": 0.5, "kind": "player"}); if way == 0: who.append(line)
			g.actors = who; g.step()
			if q % 10 != 9: continue
			rd.submit(); rd.sync(); var f := rd.buffer_get_data(g.newest()).to_float32_array()
			for i in 6000: var x := Vector3(f[i * 28], f[i * 28 + 1], f[i * 28 + 2]) * bl; if x.distance_to(Geometry3D.get_closest_point_to_segment(x, her + Vector3(0, 0.75, 0), eye)) < 0.5: n[way] += 1
		g.free_all()
	ok("SG7", n[0] == 0 and n[1] > 0, "no fish between the camera and her: %d seen there in 60 looks as she climbs through the school, %d without the clear line" % n)

func minds() -> void:      # (2 Jan 2027: taken for one more diver, that line had the school close up round her and the climb went dark)
	var p := Species.params("trevally", 0.52); var seen: Array[PackedVector3Array] = []; var turned := [0.0, 0.0]
	for way in 3:      # nobody, the clear line, a diver: at the same place beside the school
		var g := Gpu.new(); g.setup(p, 300, 1, 0.52, Vector3.ZERO); g.floor_y = -40.0; g.surf_y = 15.0; g.first = first_of(p, 300, 1); g.start(rd); var side := read_places(g)
		var far := 0.0; for x in side: far = maxf(far, x.x * 0.52)
		if way > 0: g.actors = [{"pos": Vector3(far + 1.5, 0, 0), "vel": Vector3.ZERO, "radius": 0.3, "axis": Vector3.UP, "half_len": 1.5, "kind": ["", "clear", "player"][way]}]
		for q in 20: g.step()
		rd.submit(); rd.sync(); seen.append(read_places(g)); g.free_all()
	for way in 2: for i in 300: turned[way] = maxf(turned[way], seen[0][i].distance_to(seen[way + 1][i]))
	ok("SG8", turned[0] == 0.0 and turned[1] > 0.01, "a clear line 1.5 m beside the school moves no fish (%.4f BL in 20 steps), a diver there does (%.4f BL)" % turned)
func read_places(g) -> PackedVector3Array:
	var f := rd.buffer_get_data(g.newest()).to_float32_array(); var x := PackedVector3Array()
	for i in g.N: x.append(Vector3(f[i * 28], f[i * 28 + 1], f[i * 28 + 2]))
	return x
