## M31 schools: stress harness on real Jolt physics (headless). Pass checks S2-S10 (plans: engine/godot/core/m31_school/PASS.md).
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_school.gd -- [--out f.json] [--monkey 3] [--monkey-secs 40] [--fault] [--only S3]
## Scripted cases + random (monkey) runs; invariants every step: no fish inside rock (S3), no explosion (S4), no
## clumping (S5); case checks: agreement with the paper's numbers (S2), cohesion (S6), 30/60/120 fps give the same school
## (S7), a calm girl parts the school without a startle (S8), a rush sets off the startle wave and the school regroups (S9),
## cost (S10). --fault plants a known bug (the swept guard off and rock push off) and S3 must FAIL.
extends SceneTree

# S16 bars (set 28 Nov from the measured raw vs zero-twitch drawing; see PASS.md)
const JERK_MAX := 40.0
const BEND_STEP_MAX := 0.06
const FLIPS_MAX := 6.0
const LAG_MAX := 20.0

const Worlds := preload("res://tests/harness/test_worlds.gd")
const Species := preload("res://core/m31_school/school_species.gd")

var out_path := ""
var monkey_runs := 0
var monkey_from := 0
var diag := false
var monkey_secs := 40.0
var fault := false
var only := ""
var results: Array = []
var rng := RandomNumberGenerator.new()
var boxes: Array = []     # [Transform3D, half size] of every rock in the current world
var world: Node3D

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--out": out_path = a[i + 1]
			"--monkey": monkey_runs = int(a[i + 1])
			"--monkey-secs": monkey_secs = float(a[i + 1])
			"--fault": fault = true
			"--only": only = a[i + 1]
			"--monkey-from": monkey_from = int(a[i + 1])
			"--diag": diag = true
	Engine.physics_ticks_per_second = 60
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _want(id: String) -> bool:
	return only == "" or only == id

# ---------------------------------------------------------------- worlds
func _new_world() -> void:
	if world: world.queue_free()
	world = Node3D.new(); root.add_child(world)
	boxes.clear()
	_rock(Vector3(0, -20.25, 0), Vector3(400, 0.5, 400))       # the sea floor (y = -20)

func _rock(c: Vector3, size: Vector3, rot_y := 0.0) -> void:
	var sb := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bs := BoxShape3D.new(); bs.size = size
	cs.shape = bs; sb.add_child(cs); sb.transform = Transform3D(Basis(Vector3.UP, rot_y), c); world.add_child(sb)
	boxes.append([sb.transform, size * 0.5])

func _inside_rock(p: Vector3) -> bool:
	for b in boxes:
		var l: Vector3 = (b[0] as Transform3D).affine_inverse() * p
		var h: Vector3 = b[1]
		if absf(l.x) < h.x and absf(l.y) < h.y and absf(l.z) < h.z: return true
	return false

func _school(id: String, n: int, sd: int, home: Vector3, tether: bool, threaded := false) -> FishSchool:
	var s := FishSchool.new()
	s.species_id = id; s.count = n; s.seed_ = sd; s.home = home; s.tethered = tether; s.threaded = threaded
	s.use_asset = false        # checks run on the record's body length (assets are gitignored); films use the export
	s.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(s)
	if fault:
		s.sim.p.rock_push = 0.0
		s.seg_fn = func(_a, _b): return {}
	return s

## Physics needs a frame to see new bodies.
func _settle_physics() -> void:
	await physics_frame
	await physics_frame

# ---------------------------------------------------------------- one run with invariants
## Advances the school(s) for secs at frame delta dt; actor_fn(t) -> Array of actors (or null). Returns the run record.
func _run_school(s: FishSchool, secs: float, dt: float, actor_fn = null, watch := {}) -> Dictionary:
	var rec := {"inside": 0, "max_speed": 0.0, "nan": 0, "nnd_min": INF, "close_max": 0.0, "max_extent": 0.0,
		"main_ms_max": 0.0, "main_list": [], "wait_sum": 0.0, "frames": 0, "step_ms_sum": 0.0, "steps": 0, "startled_max": 0, "alarmed_max": 0, "series": []}
	var bl: float = s.sim.bl
	var frames := int(round(secs / dt))
	var t0: float = s.sim.t
	for f in frames:
		if actor_fn != null: s.actors = actor_fn.call(s.sim.t - t0)
		var st0: int = s.sim.steps
		s.advance(dt)
		if s.threaded: s.sync()
		rec.main_ms_max = maxf(rec.main_ms_max, s.main_ms)
		rec.main_list.append(s.main_ms)
		rec.wait_sum += s.wait_ms; rec.frames += 1
		if s.sim.steps == st0: continue
		rec.steps += 1; rec.step_ms_sum += s.step_ms
		var sim = s.sim
		var c := Vector3.ZERO
		for i in sim.N:
			var wp: Vector3 = sim.origin + sim.x[i] * bl
			if not wp.is_finite(): rec.nan += 1; continue
			if _inside_rock(wp): rec.inside += 1
			rec.max_speed = maxf(rec.max_speed, sim.v[i])
			c += sim.x[i]
		c /= sim.N
		for i in sim.N: rec.max_extent = maxf(rec.max_extent, sim.x[i].distance_to(c))
		var st := 0
		var al := 0
		for q in sim.s:
			if q > 0.5: st += 1
			if q > 0.2: al += 1
		rec.startled_max = maxi(rec.startled_max, st)
		rec.alarmed_max = maxi(rec.alarmed_max, al)
		if sim.steps % 15 == 0:
			var m: Dictionary = sim.metrics()
			rec.nnd_min = minf(rec.nnd_min, m.nnd_min)
			rec.close_max = maxf(rec.close_max, m.close)
			if diag and m.close > 0.03: _diag_close(sim, actor_fn.call(sim.t - t0) if actor_fn != null else [])
			if watch.get("series", false):
				rec.series.append([snappedf(sim.t - t0, 0.01), snappedf(m.P, 0.001), snappedf(m.nnd_mean, 0.001), st, snappedf(sim.largest_group(watch.get("link", 3.0)), 0.001)])
	rec["step_ms"] = rec.step_ms_sum / maxf(rec.steps, 1)
	var ml: Array = rec.main_list; ml.sort()
	rec["main_ms_p95"] = ml[int(ml.size() * 0.95)] if ml.size() > 0 else 0.0
	rec["main_ms_mean"] = (ml.reduce(func(a, b): return a + b, 0.0) / ml.size()) if ml.size() > 0 else 0.0
	rec.erase("main_list")
	return rec

## Where the crowded fish are: near the girl, near rock, startled, or in open water.
func _diag_close(sim, actors) -> void:
	var drs := []; var sw := 0
	var near_actor := 0; var near_rock := 0; var startled := 0; var open := 0; var n := 0
	for i in sim.N:
		var m := INF
		for j in sim.N:
			if j != i: m = minf(m, sim.x[i].distance_to(sim.x[j]))
		if m >= 0.3: continue
		n += 1
		var wp: Vector3 = sim.origin + sim.x[i] * sim.bl
		var da := INF
		for a in actors: da = minf(da, (wp - a.pos).length() / sim.bl)
		var dr: float = sim.x[i].distance_to(sim._wall_pt[i]) if sim._wall_pt[i].is_finite() else INF
		if da < 3.0: near_actor += 1
		elif dr < 1.5:
			near_rock += 1
			drs.append(snappedf(dr, 0.01)); sw += sim._swept[i]
		elif sim.s[i] > 0.5: startled += 1
		else: open += 1
	print("DIAG t=%.1f close=%d near_actor=%d near_rock=%d startled=%d open=%d swept=%d hits=%d dr=%s" % [sim.t, n, near_actor, near_rock, startled, open, sw, sim.hits, str(drs.slice(0, 8))])

func _invariants(rec: Dictionary, p: Dictionary) -> Dictionary:
	var ok_rock: bool = rec.inside == 0
	var ok_boom: bool = rec.nan == 0 and rec.max_speed <= p.burst_v + 2.0 + 1e-6 and rec.max_extent < 60.0
	var ok_clump: bool = rec.nnd_min >= 0.2 and rec.close_max <= 0.03
	return {"S3": ok_rock, "S4": ok_boom, "S5": ok_clump}

func _add(id: String, name: String, ok: bool, detail: Dictionary) -> void:
	results.append({"id": id, "name": name, "ok": ok, "detail": detail})
	print("%s  %s %s  %s" % ["PASS" if ok else "FAIL", id, name, JSON.stringify(detail)])

# ---------------------------------------------------------------- cases
func _run() -> void:
	# S2: agreement with the paper's numbers (schoollab REF, its I3 tolerance: 10 % or two seed spreads)
	if _want("S2"):
		# open: numpy school.py itself (the code ported, S1), same start (15 BL over the floor, band 3-40 BL), seeds 1-3,
		# 20 s warm + 10 s: P 0.988, NND 0.833, 1.929 BL/s (27 Nov). schoollab's Unreal REF (P 0.965, NND 0.80) was a
		# different implementation and sits 4 % under school.py on NND.
		var REF := {"open": {"P": [0.988, 0.0015], "nnd": [0.833, 0.005], "speed": [1.929, 0.009], "N": 300, "species": "open_scad"},
			"lagoon": {"P": [0.587, 0.0896], "nnd": [1.0229, 0.0363], "speed": [0.3917, 0.0082], "N": 300, "species": "lagoon"}}
		for preset in ["open", "lagoon"]:
			var acc := {"P": 0.0, "nnd": 0.0, "speed": 0.0}
			var seeds := 3
			for sd in seeds:
				_new_world()
				await _settle_physics()
				var bl0: float = Species.params(REF[preset].species).bl_m
				var s := _school(REF[preset].species, REF[preset].N, sd + 1, Vector3(0, -20.0 + (12.0 if preset == "lagoon" else 15.0) * bl0, 0), preset == "lagoon")
				if preset == "lagoon": s.sim.p.R_home = 8.0
				await _run_school(s, 20.0, 1.0 / 30.0)    # settle
				var sums := {"P": 0.0, "nnd": 0.0, "speed": 0.0}
				for k in 10:
					await _run_school(s, 1.0, 1.0 / 30.0)
					var m: Dictionary = s.sim.metrics()
					sums.P += m.P; sums.nnd += m.nnd_mean; sums.speed += m.speed
				for key in sums: acc[key] += sums[key] / 10.0 / seeds
			var ok := true
			var det := {}
			for key in acc:
				var ref: Array = REF[preset][key]
				var tol := maxf(0.10 * ref[0], 2.0 * ref[1])
				var good: bool = absf(acc[key] - ref[0]) <= tol
				ok = ok and good
				det[key] = "%.3f (ref %.3f +- %.3f)" % [acc[key], ref[0], tol]
			_add("S2", "agreement, %s preset, 3 seeds" % preset, ok, det)
	# S3-S6: a reef of rocks across the school's path, open school roaming through
	if _want("S3") or _want("S4") or _want("S5") or _want("S6"):
		_new_world()
		for k in 9:
			_rock(Vector3(-6 + 6 * (k % 3), -16 + (k / 3) * 1.5, -6 + 6 * (k / 3)), Vector3(2.5, 8.0, 2.5), 0.3 * k)
		_rock(Vector3(0, -8, 0), Vector3(14, 1.0, 3.0))       # an overhang slab
		await _settle_physics()
		var s := _school("trevally", 160, 4, Vector3(-14, -10, 0), true)
		s.sim.p.home = Vector3(14, 0, 0) / s.sim.bl; s.sim.p.R_home = 3.0    # pulled through the reef to the far side
		var rec := await _run_school(s, 60.0, 1.0 / 60.0, null, {"series": true, "link": 3.0})
		var inv := _invariants(rec, s.sim.p)
		var lg: float = s.sim.largest_group(3.0)
		_add("S3", "no fish inside rock: trevally through a reef and under an overhang, 60 s", inv.S3, {"inside_fish_steps": rec.inside, "guard_hits_last": s.sim.hits})
		_add("S4", "no explosion", inv.S4, {"max_speed": snappedf(rec.max_speed, 0.01), "max_extent_BL": snappedf(rec.max_extent, 0.1), "nan": rec.nan})
		_add("S5", "no clumping", inv.S5, {"nnd_min": snappedf(rec.nnd_min, 0.001), "close_share_max": rec.close_max})
		_add("S6", "cohesion after the reef (largest group, gaps < 3 BL)", lg >= 0.85, {"largest_group": snappedf(lg, 0.001)})
	# S7: 30 / 60 / 120 fps give the same school (fixed-rate sim, threaded and not)
	if _want("S7"):
		# every run records its state at each step count; runs are compared step for step on the counts they share
		var runs := {}
		for thr in [false, true]:
			for rate in [30, 60, 120]:
				_new_world()
				_rock(Vector3(2, -6, 0), Vector3(2, 6, 2))
				await _settle_physics()
				var s := _school("lagoon_baitfish", 80, 9, Vector3(0, -5, 0), true, thr)
				s.actor_fn = func(tt: float) -> Array: return [{"pos": Vector3(-4 + 0.6 * tt, -5, 0), "vel": Vector3(0.6, 0, 0), "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55}]
				var dt: float = 1.0 / rate
				var snaps := {}
				while s.sim.steps < 302:
					s.advance(dt)
					if thr: s.sync()
					if s.sim.steps >= 298 and not snaps.has(s.sim.steps): snaps[s.sim.steps] = s.sim.x.duplicate()
				runs["%s_%d" % ["thr" if thr else "main", rate]] = snaps
		var ref: Dictionary = runs["main_60"]
		var worst := 0.0
		var compared := 0
		for key in runs:
			for st in runs[key]:
				if not ref.has(st): continue
				compared += 1
				var xs: PackedVector3Array = runs[key][st]
				for i in xs.size(): worst = maxf(worst, xs[i].distance_to(ref[st][i]))
		_add("S7", "30/60/120 fps, threaded and main thread: the same school, step for step", worst < 1e-4 and compared >= 6, {"worst_BL": worst, "compared": compared})
	# S8: the girl swims through calmly: the school parts, nobody startles, nobody inside her, it re-forms
	if _want("S8"):
		_new_world(); await _settle_physics()
		var s := _school("lagoon_baitfish", 120, 3, Vector3(0, -6, 0), true)
		await _run_school(s, 10.0, 1.0 / 30.0)
		var bl: float = s.sim.bl
		var girl_at := func(tt: float) -> Vector3: return Vector3(-5 + 0.6 * tt, -6, 0)
		var min_gap := INF
		var startled := 0
		for f in 600:     # 20 s at 30 fps: she crosses the whole school
			var gp: Vector3 = girl_at.call(f / 30.0)
			s.actors = [{"pos": gp, "vel": Vector3(0.6, 0, 0), "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55}]
			s.advance(1.0 / 30.0)
			for i in s.sim.N:
				var q: Vector3 = s.sim.origin + s.sim.x[i] * bl
				var cpt := gp + Vector3.RIGHT * clampf((q - gp).x, -0.55, 0.55)
				min_gap = minf(min_gap, q.distance_to(cpt) - 0.25)
			startled = maxi(startled, s.sim.metrics().startled)
		s.actors = []
		await _run_school(s, 10.0, 1.0 / 30.0)
		var lg: float = s.sim.largest_group(4.0)
		var ok: bool = startled <= s.sim.N / 20 and min_gap >= 0.9 * s.sim.p.keep_out * bl and lg >= 0.85
		_add("S8", "calm girl swims through (0.6 m/s): parts, no startle wave, nobody inside her, re-forms", ok,
			{"startled_max": startled, "min_gap_m": snappedf(min_gap, 0.001), "keep_out_m": snappedf(s.sim.p.keep_out * bl, 0.001), "largest_group_after_10s": lg})
	# S9: a rush: the startle wave crosses the school, then the alarm brings it back together
	if _want("S9"):
		# the cascade is random: five seeds, judged on the median startle share and the worst regroup
		var shares := []; var bursts := []; var groups := []; var nmin := INF; var inv_ok := true
		for sd in [5, 6, 7, 8, 9]:
			_new_world(); await _settle_physics()
			var s := _school("trevally", 160, sd, Vector3(0, -8, 0), true)
			await _run_school(s, 10.0, 1.0 / 30.0)
			var c: Vector3 = s.sim.metrics().centre_m
			var rush := func(tt: float) -> Array:
				if tt > 3.0: return []
				return [{"pos": c + Vector3(-4.0 + 2.5 * tt, 0, 0), "vel": Vector3(2.5, 0, 0), "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55}]
			var rec := await _run_school(s, 3.0, 1.0 / 30.0, rush)
			shares.append(snappedf(float(rec.alarmed_max) / s.sim.N, 0.01))      # the wave: bursting or agitated (D9)
			bursts.append(snappedf(float(rec.startled_max) / s.sim.N, 0.01))
			var rec2 := await _run_school(s, 15.0, 1.0 / 30.0)
			groups.append(snappedf(s.sim.largest_group(3.0), 0.01))
			nmin = minf(nmin, minf(rec.nnd_min, rec2.nnd_min))
			var inv := _invariants(rec, s.sim.p)
			inv_ok = inv_ok and inv.S4 and inv.S5
		var srt := shares.duplicate(); srt.sort()
		var med: float = srt[2]
		var brt := bursts.duplicate(); brt.sort()
		var bmed: float = brt[2]
		_add("S9", "rush (2.5 m/s), 5 seeds: startle wave reaches the school (median, bursting or agitated), all regroup within 15 s", med >= 0.3 and groups.min() >= 0.85 and inv_ok,
			{"alarmed_share": shares, "median": med, "largest_group_15s": groups, "nnd_min": snappedf(nmin, 0.001)})
		# S18: graded alarm (schoollab v31, D9): the wave reaches far, but only fish near the threat burst (a pocket)
		_add("S18", "graded alarm: median burst share <= half the wave's reach and <= 0.3 of the school (a pocket round the threat, agitation further out)", bmed <= 0.5 * med and bmed <= 0.3,
			{"burst_share": bursts, "burst_median": bmed, "reach_median": med})
	# S11: Thalassa calm-diver circling: a trevally school near a girl hovering still circles her at a respectful distance
	if _want("S11"):
		_new_world(); await _settle_physics()
		var s := _school("trevally", 160, 4, Vector3(0, -10, 0), true)
		await _run_school(s, 8.0, 1.0 / 30.0)
		var c: Vector3 = s.sim.metrics().centre_m
		var gp := c + Vector3(6.0, 0, 0)
		var still := func(_tt: float) -> Array: return [{"pos": gp, "vel": Vector3.ZERO, "radius": 0.25, "axis": Vector3.RIGHT, "half_len": 0.55}]
		var rec := await _run_school(s, 25.0, 1.0 / 30.0, still)
		var sim = s.sim
		var mill := 0.0; var band := 0; var dmin := INF
		for i in sim.N:
			var wp: Vector3 = sim.origin + sim.x[i] * sim.bl
			var r := Vector3(wp.x - gp.x, 0, wp.z - gp.z)
			var dd := r.length(); dmin = minf(dmin, (wp - gp).length())
			if dd > 2.6 and dd < 12.5: band += 1
			mill += r.normalized().cross(Vector3(sim.e[i].x, 0, sim.e[i].z).normalized()).y
		mill = absf(mill) / sim.N
		var inv := _invariants(rec, sim.p); var quick := 0.0; for i in sim.N: quick += sim.v[i] / sim.v0i[i] / sim.N      # (at its own easy pace: it raced round her at three times its cruise until 2 Jan 2027)
		_add("S11", "calm girl hovering (Thalassa circling): trevally circle her in the 2.6-12.5 m band at their own pace, nobody startled or inside her", mill >= 0.5 and quick <= 1.3 and float(band) / sim.N >= 0.7 and rec.startled_max <= int(0.05 * sim.N) and dmin >= 0.6 and inv.S4 and inv.S5,
			{"mill": snappedf(mill, 0.01), "pace": snappedf(quick, 0.01), "in_band": snappedf(float(band) / sim.N, 0.01), "min_dist_m": snappedf(dmin, 0.01), "startled_max": rec.startled_max})
	# S12: Thalassa silent observation: the school gathers on a viewing ring round the observing girl
	if _want("S12"):
		_new_world(); await _settle_physics()
		var s := _school("trevally", 160, 6, Vector3(0, -10, 0), true)
		await _run_school(s, 5.0, 1.0 / 30.0)
		var gp: Vector3 = s.sim.metrics().centre_m + Vector3(10.0, 0, 0)
		var obs := func(_tt: float) -> Array: return [{"pos": gp, "vel": Vector3.ZERO, "radius": 0.25, "kind": "observer", "ring_m": 4.8}]
		var rec := await _run_school(s, 30.0, 1.0 / 30.0, obs)
		var sim = s.sim
		var on_ring := 0
		for i in sim.N:
			var wp: Vector3 = sim.origin + sim.x[i] * sim.bl
			var dd := Vector2(wp.x - gp.x, wp.z - gp.z).length()
			if dd > 4.8 * 0.6 and dd < 4.8 * 1.4: on_ring += 1
		var inv := _invariants(rec, sim.p)
		_add("S12", "silent observation (Thalassa): the school gathers on the viewing ring (4.8 m) round her", float(on_ring) / sim.N >= 0.7 and inv.S4 and inv.S5,
			{"on_ring": snappedf(float(on_ring) / sim.N, 0.01), "nnd_min": snappedf(rec.nnd_min, 0.001), "close_max": rec.close_max})
	# S13: Thalassa ride escort: a ridden manta cruising past; nearby fish part round it and swim along in its slipstream
	if _want("S13"):
		_new_world(); await _settle_physics()
		var s := _school("trevally", 160, 8, Vector3(0, -10, 0), false)
		await _run_school(s, 5.0, 1.0 / 30.0)
		var c0: Vector3 = s.sim.metrics().centre_m
		var mv := Vector3(1.2, 0, 0)
		var ride := func(tt: float) -> Array: return [{"pos": c0 + Vector3(-3.0, 0.5, 0) + mv * tt, "vel": mv, "radius": 1.2, "kind": "ride", "part_m": 3.8}]
		var rec := await _run_school(s, 20.0, 1.0 / 30.0, ride)
		var sim = s.sim
		var mp: Vector3 = c0 + Vector3(-3.0, 0.5, 0) + mv * 20.0
		var near := 0; var follow := 0.0; var dmin := INF
		for i in sim.N:
			var wp: Vector3 = sim.origin + sim.x[i] * sim.bl
			var dd := wp.distance_to(mp); dmin = minf(dmin, dd)
			if dd < 14.5:
				near += 1; follow += sim.e[i].dot(mv.normalized())
		follow = follow / maxf(near, 1)
		var inv := _invariants(rec, sim.p)
		_add("S13", "ride escort (Thalassa): fish keep with the ridden manta (within 14.5 m, heading its way), none inside its body or startled", float(near) / sim.N >= 0.7 and follow >= 0.7 and dmin >= 1.2 and rec.startled_max <= int(0.05 * sim.N) and inv.S4 and inv.S5,
			{"near": snappedf(float(near) / sim.N, 0.01), "heading_with_it": snappedf(follow, 0.01), "min_dist_m": snappedf(dmin, 0.01), "startled_max": rec.startled_max})
	# S14: the creature maker's export in the school (when its gitignored glbs are present; else reported as skipped)
	if _want("S14"):
		var CM = load("res://fish/creature_school_mesh.gd")
		var aid: String = Species.params("trevally").get("asset", "")
		if not CM.available(aid):
			print("SKIP  S14 export %s not present (assets are gitignored; fetch per assets.lock.json)" % aid)
		else:
			var a: Dictionary = CM.load_species(aid)
			var ok: bool = a.meshes.size() in [3, 4]      # (4 = with the near level, maker cage/near.py)
			var snout := INF; var tail := -INF
			var m0: ArrayMesh = a.meshes[0]
			var vs: PackedVector3Array = m0.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for q in vs: snout = minf(snout, 0.5 - q.x); tail = maxf(tail, 0.5 - q.x)
			# beat: the measured (U, beat_Hz) of each r2 envelope, and the record's beat f at its cruise U_rec
			var sw: Dictionary = a.swim
			var beat_err := 0.0
			for e in sw.wave.get("envelopes_by_speed", []): beat_err = maxf(beat_err, absf(CM.beat_hz(sw, float(e.U_BLps)) - float(e.beat_Hz)))
			var f_rec: float = CM.beat_hz(sw, float(sw.steady.U_rec_BLps))
			beat_err = maxf(beat_err, absf(f_rec - float(sw.record_motion.f)))
			# burst-and-coast below U_min (r2 rule): a slow fish (v = U_min / 2) beats then glides, about half the time,
			# on the U_min table; a cruising fish (2 BL/s) beats all the time on its own speed's table
			var nd := FishSchool.new(); nd.asset = a; nd._draw_dt = 1.0 / 60.0
			nd._d_s = PackedFloat64Array([0.0, 0.0]); nd._swim_ph = PackedFloat64Array([0.0, 0.0])
			nd._bc_t = PackedFloat64Array([0.0, 0.0]); nd._bc_k = PackedFloat64Array([1.0, 1.0]); nd.look_coast = PackedByteArray([0, 0])
			nd.vary_look = false; nd._vary_setup(2); nd._swim_setup(); nd._frame_consts(1.0 / 60.0)
			var um: float = CM.u_min(sw)
			var glide := [0, 0]; var ub := [0.0, 0.0]; var steps := 600
			for t in steps:
				for j in 2:
					ub[j] = nd._swim_drive(j, [0.5 * um, 2.0][j])
					if nd._bc_k[j] < 0.1: glide[j] += 1
			nd.free()
			var g0 := float(glide[0]) / steps; var g1 := float(glide[1]) / steps
			ok = ok and absf(a.bl_m - float(sw.body_length_m)) < 1e-4 and absf(snout) < 0.01 and absf(tail - 1.0) < 0.01 and beat_err < 1e-3
			ok = ok and g0 >= 0.25 and g0 <= 0.6 and g1 == 0.0 and absf(ub[0] - um) < 1e-6 and absf(ub[1] - 2.0) < 1e-6
			_add("S14", "maker export in the school: 3 LODs (and a near level when it has one), body length from the glb, snout at s 0 and tail at s 1, beat at each envelope speed and the record's cruise; below U_min it beats then glides (r2)", ok,
				{"bl_m": a.bl_m, "body_s_range": [snappedf(snout, 0.001), snappedf(tail, 0.001)], "beat_err_Hz": snappedf(beat_err, 0.0001), "f_at_U_rec": snappedf(f_rec, 0.0001),
				 "glide_frac_slow": snappedf(g0, 0.01), "glide_frac_cruise": g1, "surfaces": [a.meshes[0].get_surface_count(), a.meshes[1].get_surface_count(), a.meshes[2].get_surface_count()]})
	# S31: the near level (62k triangles) is for the few fish that fill the view: drawn over near_px on screen, held 10 % under it, never without a
	# near file or a camera, and a mid-water fish keeps its old levels. Planted: near_px 0 draws every fish near.
	if _want("S31"):
		var P := func(px: float, was: int, near: bool, near_at := 450.0) -> int: return FishSchool.pick_level(px, was, 0, near, Vector2(120.0, 40.0), near_at)
		var got31 := [P.call(500.0, 0, true), P.call(430.0, 3, true), P.call(430.0, 0, true), P.call(400.0, 3, true), P.call(500.0, 0, false), P.call(100.0, 0, true), P.call(20.0, 1, true)]
		var planted: int = P.call(20.0, 1, true, 0.0)
		_add("S31", "near level: over 450 px on screen, held to 409, not without a near file; 100 px and 20 px fish draw levels 1 and 2; planted near_px 0 draws a 20 px fish near", got31 == [3, 3, 0, 0, 0, 1, 2] and planted == 3, {"levels": got31, "planted": planted})
	# S55 (26 Dec, two blind judges: "the eyes stare without looking at anything"): over a minute a calm fish's glances lie ahead of and below the middle of its eye, and still roam. Planted: middling glances are caught
	if _want("S55"):
		var Hm55 := preload("res://fish/head_motion.gd"); var sw55: Dictionary = preload("res://fish/creature_school_mesh.gd").load_species("caranx_melampygus_nemo").get("swim", {}); var h55 := Hm55.new(sw55, 4); var sum55 := Vector2.ZERO; var lo55 := 9.0; var hi55 := -9.0; var c55 := 0
		h55.hold_acts()
		for f in 3600:
			h55.advance(1.0 / 60.0)
			for i in 4: var g55: Color = h55.gaze(i); sum55 += Vector2(g55.r, g55.g); lo55 = minf(lo55, g55.r); hi55 = maxf(hi55, g55.r); c55 += 1
		sum55 /= c55; var rests := func(v: Vector2) -> bool: return v.x > 0.25 and v.x < 0.6 and v.y < -0.08 and v.y > -0.4
		_add("S55", "a calm fish looks a little ahead and down, and its eyes still roam; planted: glances round the middle are caught", rests.call(sum55) and hi55 - lo55 > 0.5 and not rests.call(sum55 - Hm55.GAZE_REST), {"mean": sum55, "roam": [lo55, hi55]})
	# S35 (22 Dec, "a fish that looks at her"): eyes follow what look() gives them. Ahead: both; at one side: that side's eye, the other turning with it; let go: small
	# glances. The shipped fish's eye material slides its pupil, no other material does. Planted: an aim that is never taken stays off the target
	if _want("S35"):
		var Hm := preload("res://fish/head_motion.gd"); var fish35: Dictionary = preload("res://fish/creature_school_mesh.gd").load_species("caranx_melampygus_nemo")
		var h := Hm.new(fish35.get("swim", {}), 2); var got := {}
		for q35 in [["ahead", Vector3(1, 0, 0)], ["right", Vector3(0.5, 0.3, 0.8)], ["none", Vector3.ZERO]]:
			for f in 120: h.look(0, q35[1]); h.advance(1.0 / 60.0)
			got[q35[0]] = h.gaze(0)
		var eyes := 0; var others := 0
		for m in fish35.get("meshes", []):
			for k in m.get_surface_count():
				var mt35 = m.surface_get_material(k); var v35 = mt35.get_shader_parameter("eye_gaze")
				if v35 != null and v35 > 0.0: eyes += 1; others += int(mt35.get_shader_parameter("use_albedo_tex") != 1.0)
		# the card takes 32 varyings a shader, the engine's own among them: at 12 declared here this one no longer compiled and every fish came out
		# as grey clay (the headless driver compiles nothing, so only a picture showed it)
		var slots := 0
		for ln in FileAccess.get_file_as_string("res://fish/creature_school.gdshader").split("\n"): slots += int(ln.begins_with("varying "))
		var A: Color = got.ahead; var R: Color = got.right; var N: Color = got.none
		_add("S35", "eyes follow a target: both when it is ahead, when it is beside the near side's eye, and the other turns the same way in the world, small glances when there is none", A.r > 0.95 and A.b > 0.95 and R.r > 0.5 and R.g > 0.25 and
			absf(R.b - (2.0 * Hm.GAZE_REST.x - R.r)) < 0.02 and Vector2(N.r, N.g).length() < 0.7 and h.tex.get_height() == Hm.ALL_ROWS and eyes >= 1 and others == 0 and slots <= 11,
			{"ahead": str(A), "right": str(R), "none": str(N), "eye_surfaces": eyes, "varyings": slots})
	# S38 (23 Dec, muscle layer step 3): the side fins of a fish without a skeleton. At a cruise they lie along the body and flick no further than the maker's own
	# clip; a hanging fish rows, left and right in turn; a startled one claps them shut within half a second and opens them again; no jump from one picture to the
	# next while calm. Planted: both sides in step reads as one stroke, not as rowing
	if _want("S38"):
		var h38 := preload("res://fish/head_motion.gd").new({"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"startle": {"tempo": 1.0}}}}, 8); h38.hold_acts()
		var most38 := 0.0; var jump38 := 0.0; var apart := 0.0; var was38 := h38.fins(2, 0.2, 0.0); var lift38 := 0.0; var beat38 := 0.0
		for f in 240: beat38 += TAU * 2.2 / 60.0; most38 = maxf(most38, h38.fins(2, 1.8, beat38).r)
		for f in 240:
			h38.advance(1.0 / 60.0); var c38 := h38.fins(2, 0.2, 0.0); jump38 = maxf(jump38, absf(c38.r - was38.r)); apart += absf(c38.r - c38.g) / 240.0; lift38 = maxf(lift38, c38.r); was38 = c38
		var al38 := PackedFloat64Array(); al38.resize(8); al38[2] = 1.0
		for f in 30: h38.advance(1.0 / 60.0, al38)
		var shut38 := h38.fins(2, 0.2, 0.0).r; var other38 := h38.fins(3, 0.2, 0.0).r + h38.fins(3, 0.2, 0.0).g
		for f in 600: h38.advance(1.0 / 60.0)      # (since 23 Dec a startled fish stays on guard some seconds, fins half tucked, before it is calm again)
		var open38 := h38.fins(2, 0.2, 0.0).r + h38.fins(2, 0.2, 0.0).g
		_add("S38", "side fins: a cruise flicks within the clip, a hanging fish rows left and right in turn, a fright claps them shut and calm opens them, no jumps", most38 <= 1.0 and lift38 > 2.2 and lift38 < 3.2 and apart > 0.6 and jump38 < 0.15 and shut38 < 0.05 and other38 > 1.5 and open38 > 1.5,
			{"cruise": snappedf(most38, 0.01), "row": snappedf(lift38, 0.01), "left_right": snappedf(apart, 0.01), "jump": snappedf(jump38, 0.001), "shut": snappedf(shut38, 0.001), "open": snappedf(open38, 0.01)})
	# S51 (25 Dec, two blind judges: "only the tail moves"): the school asked for the side fins at the speed its body's wave is DRAWN at, never below steady.U_min 1.45, so no fish in
	# the game ever rowed. Now it gives the fish's own speed; and a species whose export says row_U_BLps rows its way along at a cruise, both fins at once, tips behind, its body
	# almost still, until its second speed. The lift and the tip come back out of their one number
	if _want("S51"):
		var H51 := preload("res://fish/head_motion.gd"); var base51 := {"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"startle": {"tempo": 1.0}}}}
		var row51 := base51.duplicate(true); row51["row_U_BLps"] = [2.8, 4.0]; var w51 := H51.new(row51, 4); var p51 := H51.new(base51, 4); w51.hold_acts(); p51.hold_acts()
		var top51 := 0.0; var low51 := 9.0; var apart51 := 0.0; var tip51 := 0.0; var turns51 := 0; var was51 := 0.0; var plain51 := 0.0
		for f in 120:
			w51.advance(1.0 / 60.0); p51.advance(1.0 / 60.0); var c51 := w51.fins(1, 1.1, 0.0); top51 = maxf(top51, c51.r); low51 = minf(low51, c51.r); apart51 = maxf(apart51, absf(c51.r - c51.g)); var k51 := w51.curl(1).x; tip51 = maxf(tip51, absf(k51))
			if signf(k51) != signf(was51) and f > 0: turns51 += 1
			was51 = k51; var q51 := H51.bent(c51.r, k51); var by51 := floorf(q51 / 16.0); apart51 = maxf(apart51, 0.0 if absf(q51 - 16.0 * by51 - c51.r) < 1e-3 and absf(0.01 * by51 - 1.28 - k51) < 0.006 else 9.0); plain51 = maxf(plain51, p51.fins(1, 2.0, 0.0).r)
		var node51 := FileAccess.get_file_as_string("res://adapters/godot/school_node.gd"); var own51 := node51.count("head.fins(i, look_v[i]") == 1 and node51.count("head.put_shadow(") == 1 and node51.count("head.fins(i, look_u[i]") == 0      # (once: the shadow takes the eye's numbers)
		_add("S51", "rowing: the school gives a fish's own speed, a rower strokes with both side fins at a cruise, tips behind, body almost still; at speed the tail takes over; others only flick", own51 and top51 > 3.2 and low51 < 1.4 and apart51 < 0.05 and tip51 > 0.5 and turns51 >= 5 and w51.wave_left(1.1) < 0.25 and w51.wave_left(4.2) > 0.99 and w51.fins(1, 4.2, 0.0).r < 0.1 and plain51 <= 1.0 and p51.wave_left(0.3) == 1.0,
			{"stroke": [snappedf(low51, 0.01), snappedf(top51, 0.01)], "left_right": snappedf(apart51, 0.001), "tip": snappedf(tip51, 0.01), "half_strokes_2s": turns51, "body_left": snappedf(w51.wave_left(1.1), 0.01), "own_speed": own51})
	# S39 (23 Dec, Gary "gives each fish a unique slightly different look/personality"): in a school every fish carries its own number to the picture whatever order
	# it is drawn in, its nerve and curiosity follow its temperament, a record's word wins, and vary_look = false is the species itself (the old look)
	if _want("S39"):
		var M39 := preload("res://fish/creature_school_mesh.gd"); var I39 := M39.Individual; var w39 := PackedInt64Array()
		for i in 6: w39.append(I39.of(5, i))
		var t39: Image = M39.who_table(w39, {2: {"build": {"depth": 0.1}}}).get_image(); var z39: Image = M39.who_table(w39, {}, 0.0).get_image(); var ok39 := true
		for i in 6:
			var b39: Dictionary = I39.build(w39[i]); var p39 := t39.get_pixel(i, 0); var q39 := z39.get_pixel(i, 0)
			ok39 = ok39 and absf(p39.r - (0.1 if i == 2 else b39.depth)) < 1e-5 and absf(p39.a - b39.tail) < 1e-5 and q39.r == 0.0 and z39.get_pixel(i, 1).g == 0.0
		var h39 := preload("res://fish/head_motion.gd").new({"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {}}}, 6); h39.put_light(3, 1, 0.5, 4); h39.flush()
		var c39 := h39._img.get_pixel(1, 13); ok39 = ok39 and absf(c39.r - 0.5) < 1e-5 and c39.g == 4.0
		_add("S39", "every fish its own: build and coat by its number, a record's word wins, the number rides with the fish in any drawn order; planted far 0 = the species itself", ok39, {"texel": str(c39)})
	# S37 (23 Dec, "eyes might have regressed too"): the clear dome over the iris. Its surface carries the eye's own frame (axis out of the head on both
	# sides, tangent to the snout, up as the third), the shipped fish's eye material gets the dome, and an export without one is left alone
	if _want("S37"):
		var M37 := preload("res://fish/creature_school_mesh.gd"); var src37 := StandardMaterial3D.new()
		src37.set_meta("extras", {"alien_ocean": {"eye": {"dome": {"axis_gltf": [-0.3, 0.1, -0.95], "rise": 0.24, "curve_deg": 38.0, "catch": [0.3, 0.4], "rim_uv": 0.9}}}})
		var v37 := PackedVector3Array([Vector3(0.4, 0, 0.1), Vector3(0.4, 0, -0.1)]); var n37 := PackedVector3Array([Vector3.UP, Vector3.UP]); var t37 := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0])
		M37._dome_frame(StandardMaterial3D.new(), v37, n37, t37); var kept: bool = n37[0] == Vector3.UP and t37[0] == 0.0
		M37._dome_frame(src37, v37, n37, t37); var ok37 := kept
		for k in 2:
			var tg := Vector3(t37[4 * k], t37[4 * k + 1], t37[4 * k + 2]); var up37 := n37[k].cross(tg) * t37[4 * k + 3]
			ok37 = ok37 and n37[k].z * v37[k].z > 0.0 and n37[k].x > 0.2 and tg.x > 0.5 and absf(tg.dot(n37[k])) < 1e-3 and up37.y > 0.9
		var domes := {}
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo"]:
			domes[sp] = 0
			for m in M37.load_species(sp).get("meshes", []):
				for k in m.get_surface_count():
					var e37 = m.surface_get_material(k).get_shader_parameter("eye_dome")
					if e37 is Vector3 and e37.x > 0.0: domes[sp] += 1
			ok37 = ok37 and domes[sp] >= 1
		_add("S37", "clear eye dome: its frame points out of the head on both sides, to the snout and up; the shipped snapper and trevally carry it; planted export without a dome is left as it is", ok37, {"frames": str(n37), "domes": domes})
	# S40 (23 Dec): a fish close to her wears its own close maps, fins too. The near file's fins were drawn with level 0's atlas for as long as both materials were
	# called "fins": the map made for them never reached the screen, and nothing failed. Planted: the shared material
	if _want("S40"):
		var M40 := preload("res://fish/creature_school_mesh.gd"); var ok40 := true; var seen40 := {}
		var fins_of := func(m: Mesh) -> Material:
			for k in m.get_surface_count(): if String(m.get("surface_%d/name" % k)).begins_with("fins") or m.surface_get_material(k).get_shader_parameter("fan_on") != null: return m.surface_get_material(k)
			return null
		var own := func(m: Mesh) -> bool:
			var t = fins_of.call(m).get_shader_parameter("albedo_tex"); return t is Texture2D and "fish_near_fin_near" in t.resource_path
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var ms: Array = M40.load_species(sp).get("meshes", []); if ms.size() < 4: ok40 = false; continue
			var t0: Texture2D = fins_of.call(ms[0]).get_shader_parameter("albedo_tex"); var t3: Texture2D = fins_of.call(ms[3]).get_shader_parameter("albedo_tex")
			seen40[sp] = "%d px near, %d px in the school" % [t3.get_width(), t0.get_width()]; ok40 = ok40 and own.call(ms[3]) and not own.call(ms[0]) and fins_of.call(ms[1]) == fins_of.call(ms[2])
		_add("S40", "the near level's fins are drawn with their own map, the school's three levels share theirs; planted: level 0's material on the near fins", ok40, seen40)
	# S43 (23 Dec): the foot of muscle a fin stands on is lit as the skin beside it, its rays and web as a thin sheet. The near fish's fins say which is which (vertex colour R, maker
	# fin_foot.flesh), and their material wears the skin's film, relief and folds' shade there. Lit as web all over, a side fin's muscle was a pale pad with a drawn edge.
	# Planted: the same fins saying web all over; a fish whose fins were left with the old light
	if _want("S43"):
		var M43 := preload("res://fish/creature_school_mesh.gd"); var ok43 := true; var seen43 := {}
		var flesh43 := func(col: PackedColorArray) -> Array:      # (share of the points that are flesh, share that is web)
			var a := 0; var b := 0
			for c in col: a += int(c.r > 0.97); b += int(c.r < 0.905)
			return [snappedf(float(a) / maxi(col.size(), 1), 0.001), snappedf(float(b) / maxi(col.size(), 1), 0.001)]
		var good43 := func(q: Array) -> bool: return q[0] > 0.12 and q[1] > 0.4
		var lit43 := func(m, near: bool, wet := 1.0) -> bool:      # (wet: the film on this species' own body, its record says how much: a living snapper's skin is half as wet as a wrasse's, 25 Dec)
			return m.get_shader_parameter("fin_flesh") == 1.0 and (not near or (wet > 0.0 and m.get_shader_parameter("mucus") == wet and m.get_shader_parameter("relief_fill") == M43._NEAR.relief_fill and m.get_shader_parameter("ao_tex") is Texture2D))
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var ms: Array = M43.load_species(sp).get("meshes", []); if ms.size() < 4: ok43 = false; continue
			var wet43 := 0.0
			for k in ms[3].get_surface_count():
				var m = ms[3].surface_get_material(k); if m.get_shader_parameter("fan_on") == null and m.get_shader_parameter("mucus") != null: wet43 = maxf(wet43, m.get_shader_parameter("mucus"))
			for li in [0, 3]:
				for k in ms[li].get_surface_count():
					var m = ms[li].surface_get_material(k); if m.get_shader_parameter("fan_on") == null: continue
					var q: Array = flesh43.call(ms[li].surface_get_arrays(k)[Mesh.ARRAY_COLOR]); ok43 = ok43 and lit43.call(m, li == 3, wet43) and (li == 0 or good43.call(q)); seen43["%s %d" % [sp, li]] = q
		var web43 := PackedColorArray(); web43.resize(100); web43.fill(Color(0.9, 1, 1, 1)); var old43 := ShaderMaterial.new(); old43.shader = M43.SHADER
		_add("S43", "a fin's foot of muscle is lit as skin, its rays as a thin sheet, near and in the school; planted: web all over, and a fin with the old light, are caught", ok43 and not good43.call(flesh43.call(web43)) and not lit43.call(old43, false), seen43)
	# S46 (24 Dec): the skin on a fin's foot takes the light as the body's skin does, whatever the fins are. Every light value the near body and its fins disagree on is either one
	# the foot takes from the body (flesh_body, flesh_spec), or one that acts on web, on small fish or on the map alone. A trevally's silver side went on as a mauve foot: its
	# fins are pigment, and the sand's bounce came up warm on the foot and veiled on the flank.
	# Planted: a foot that keeps the fins' values, and a light value nobody has thought of
	if _want("S46"):
		var M46 := preload("res://fish/creature_school_mesh.gd"); var ok46 := true; var seen46 := {}; var pair46 := []
		var from_body := ["cl_veil_bounce", "cs_back_dark", "far_only", "cl_env_tir", "cl_spec_own"]
		var apart := ["roughness", "cl_spec_rough_min", "specular_amt", "membrane", "backlight_rgb", "cl_backlight", "alpha_mode", "alpha_cut", "tex_bias", "mark_bias", "px_small_bias", "px_small_see", "belly_fin", "who_uv", "who_laid", "flesh_body", "flesh_spec", "scale_mirror", "lip_rose", "film_tight", "mouth_on", "side_clear"]      # (side_clear is no light: it draws a small fish's clear side fins in to their root; mouth_on is no light: the linked mouth moves the head's skin, and no fin hangs on it; film_tight says where the body's turn is read from, its own channel; a foot reads the same turn off its triangles; lip_rose is the skin inside a lip, which no fin has; both roughnesses end at FLESH_ROUGH on a foot; scale_mirror: a foot's few scales lean in its relief but not in its mirror, 26 Dec: with it the fins' program weighs 12,016 of the 12,000 there are)
		var unset := {}; var rx := RegEx.create_from_string("(?m)^uniform (?:float|int|vec\\d) (\\w+)[^=;\\n]*= ([^;]+);")      # (read from the source: headless Godot keeps no defaults)
		for path in ["res://fish/creature_school.gdshader", "res://look/creature_light.gdshaderinc"]:
			for r in rx.search_all(FileAccess.get_file_as_string(path)): unset[r.get_string(1)] = str_to_var(r.get_string(2).replace("vec", "Vector"))
		var says := func(m: ShaderMaterial, k: String): var v = m.get_shader_parameter(k); return unset.get(k) if v == null else v
		var open46 := func(b: ShaderMaterial, f: ShaderMaterial) -> Array:      # the light values that part body and foot
			var out46 := []
			for p in b.shader.get_shader_uniform_list():
				var k := String(p.name); var x = says.call(b, k); var y = says.call(f, k)
				if k == "cl_sheen_end":      # ... and it runs out before the tail fin's foot, or it ends there in an upright line (24 Dec, the garden)
					if x == null or float(x) < -0.55 or float(x) > -0.3: out46.append(k)
					continue
				if k == "cl_sheen":      # the wet film's broad shine lies on the smooth body alone: on a foot each ray's own muscle took it as a bright bead
					if float(y) != 0.0: out46.append(k)
					continue
				if x is Texture2D or y is Texture2D or typeof(x) == TYPE_NIL or str(x) == str(y) or k in apart or k in from_body: continue
				if ["fin_", "fan_", "fold_", "cheek_", "head_", "seat_"].any(func(q): return k.begins_with(q)): continue
				out46.append(k)
			var fb = f.get_shader_parameter("flesh_body")
			for i in 4: if fb == null or not is_equal_approx(fb[i], float(says.call(b, from_body[i]))): out46.append(from_body[i])
			if not is_equal_approx(float(says.call(f, "flesh_spec")), float(says.call(b, "cl_spec_own"))): out46.append("cl_spec_own")
			return out46
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var ms: Array = M46.load_species(sp).get("meshes", []); if ms.size() < 4: ok46 = false; continue
			var b: ShaderMaterial = null; var f: ShaderMaterial = null
			for k in ms[3].get_surface_count():
				var m: ShaderMaterial = ms[3].surface_get_material(k)
				if m.get_shader_parameter("fan_on") != null: f = m
				elif m.get_shader_parameter("who_coat") != null: b = m
			if b == null or f == null: ok46 = false; continue
			seen46[sp] = open46.call(b, f); ok46 = ok46 and seen46[sp].is_empty(); pair46 = [b, f] if sp.begins_with("caranx") else pair46
		var kept46: ShaderMaterial = pair46[1].duplicate() if pair46.size() == 2 else ShaderMaterial.new(); kept46.set_shader_parameter("flesh_body", Vector4(says.call(kept46, "cl_veil_bounce"), 0.0, 1.0, 0.0))
		var new46: ShaderMaterial = pair46[1].duplicate() if pair46.size() == 2 else ShaderMaterial.new(); new46.set_shader_parameter("silver_diffuse", 0.6)
		var bead46: ShaderMaterial = pair46[1].duplicate() if pair46.size() == 2 else ShaderMaterial.new(); bead46.set_shader_parameter("cl_sheen", 0.75)
		_add("S46", "the skin on a fin's foot takes the light as the body's does, but not its broad shine; planted: a foot with the fins' own light, a light value nobody named, and a shine on the feet are caught", ok46 and pair46.size() == 2 and open46.call(pair46[0], bead46) == ["cl_sheen"] and pair46.size() == 2 and "cl_veil_bounce" in open46.call(pair46[0], kept46) and open46.call(pair46[0], new46) == ["silver_diffuse"], seen46)
	# S49 (24 Dec, garden judges: the snapper's side fin "a pale, opaque card"): the flank shows through the web of a side fin that lies over it. What is read there is the coat of that very
	# place: carried from the skin's points to the body's map by the fins' own numbers, they land where the body itself reads them, on both sides. And no creature's map is repeated: a fin's
	# foot lies at the edge of its map and took in the tips of other fins beyond it (blue slivers on a moon wrasse's green back). Planted: the two sides' halves of the map changed over.
	if _want("S49"):
		var M49 := preload("res://fish/creature_school_mesh.gd"); var ok49 := true; var seen49 := {}; var turned49 := true
		var off49 := func(v: PackedVector3Array, uv: PackedVector2Array, m: ShaderMaterial, other := 0.0) -> float:      # the 95th of a hundred: how far beside its own place on the map (a share of the map)
			var map: Vector4 = m.get_shader_parameter("under_map"); var at: Vector3 = m.get_shader_parameter("under_at"); var pv: PackedVector3Array = m.get_shader_parameter("fan_pv"); var d := []
			for k in v.size():
				if v[k].x < at.y or v[k].x > at.z or absf(v[k].y - 0.5 * (pv[0].y + pv[1].y)) > 0.08 or absf(v[k].z) < 0.02: continue
				d.append(uv[k].distance_to(Vector2(v[k].x * map.x + map.y, v[k].y * map.z + map.w + (0.5 if v[k].z > 0.0 else 0.0) + (other if v[k].z < 0.0 else -other))))
			d.sort(); return d[int(0.95 * d.size())] if d.size() > 50 else 9.0
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var ms: Array = M49.load_species(sp).get("meshes", []); if ms.size() < 4: ok49 = false; continue
			var skin49 := []; var web49 := []; var fins49: ShaderMaterial = null
			for k in ms[3].get_surface_count():
				var m: ShaderMaterial = ms[3].surface_get_material(k)
				if m.get_shader_parameter("fan_on") != null: fins49 = m; web49 = ms[3].surface_get_arrays(k)
				elif m.get_shader_parameter("cl_sheen_end") != null: skin49 = ms[3].surface_get_arrays(k)
			if fins49 == null or skin49.is_empty() or fins49.get_shader_parameter("under_map") == null: ok49 = false; continue
			var e: float = off49.call(skin49[Mesh.ARRAY_VERTEX], skin49[Mesh.ARRAY_TEX_UV], fins49); seen49[sp] = snappedf(e, 0.001); ok49 = ok49 and e < 0.03 and float(fins49.get_shader_parameter("fin_shows")) > 0.0
			# (and a side fin stands foot down in its row of the map: the shader reads off that how far out along the fin a point lies, fleshy at the root and clear beyond)
			var fan49: PackedByteArray = web49[Mesh.ARRAY_CUSTOM2]; var fv49: PackedVector3Array = web49[Mesh.ARRAY_VERTEX]; var pv49: PackedVector3Array = fins49.get_shader_parameter("fan_pv"); var far_out := 0.0; var row49 := [1.0, 0.0]
			for pass49 in 2:
				for k in fv49.size():
					if maxi(fan49[4 * k], fan49[4 * k + 1]) < 128: continue
					var out49 := minf(fv49[k].distance_to(pv49[0]), fv49[k].distance_to(pv49[1])); var up49 := 1.0 - fposmod(web49[Mesh.ARRAY_TEX_UV][k].y * 2.0, 1.0)
					if pass49 == 0: far_out = maxf(far_out, out49)
					elif out49 > 0.9 * far_out: row49[0] = minf(row49[0], up49)
					elif up49 < 0.3: row49[1] = maxf(row49[1], out49 / far_out)      # (its foot lies by the hinge; the short last rays end near it too, and on a round fin, a hawkfish's or a triggerfish's, the lowest rays lie almost flat. Its tip stands where the shader calls it clear: smoothstep 0.3, 0.6)
			ok49 = ok49 and far_out > 0.05 and smoothstep(0.3, 0.6, row49[0]) > 0.95 and row49[1] > 0.0 and row49[1] < 0.87; seen49[sp + " row"] = [snappedf(row49[1], 0.01), snappedf(row49[0], 0.01)]
			# (the way for a still says the same: where the eye from the side sees a point of the skin itself, it reads that point's own place)
			var eye49 := Vector3(0.1, 0.0, 8.0); var pts49 := PackedVector3Array(); var own49 := []; var v49: PackedVector3Array = skin49[Mesh.ARRAY_VERTEX]
			var uv49: PackedVector2Array = skin49[Mesh.ARRAY_TEX_UV]; var ix49: PackedInt32Array = skin49[Mesh.ARRAY_INDEX]
			var solid49 := TriangleMesh.new(); var big49 := PackedVector3Array(); big49.resize(ix49.size()); for k in ix49.size(): big49[k] = v49[ix49[k]] * 300.0
			solid49.create_from_faces(big49); var hid49 := 0
			for k in range(0, ix49.size(), 30):      # (a face's middle: a line through a corner falls between the faces. Every fortieth face gave some 200 points, where one more under the gill cover's edge tipped the 95th of a hundred: moon wrasse, 27 Dec)
				var mid49 := (v49[ix49[k]] + v49[ix49[k + 1]] + v49[ix49[k + 2]]) / 3.0; if mid49.z < 0.05 or absf(mid49.y) > 0.06: continue
				# (skin the eye does not see is not asked: what is tucked in under the gill cover, and the back of the eye's socket. A foxface's slit runs so far along its throat that 7 of 100 points lay there, 29 Dec)
				var way49 := (eye49 - mid49).normalized(); if not solid49.intersect_segment((mid49 + way49 * 0.03) * 300.0, (mid49 + way49 * 0.0004) * 300.0).is_empty(): hid49 += 1; continue
				pts49.append(mid49 + way49 * 0.03); own49.append((uv49[ix49[k]] + uv49[ix49[k + 1]] + uv49[ix49[k + 2]]) / 3.0)
			var got49 := M49.flank_seen(v49, uv49, ix49, pts49, eye49, 0.3); var each49 := []; for k in pts49.size(): each49.append(got49[k].distance_to(own49[k]))
			each49.sort(); var far49: float = each49[int(0.95 * each49.size())]; var under49 := float(hid49) / maxi(hid49 + pts49.size(), 1)      # (the rest lie along edges)
			var past49 := M49.flank_seen(v49, uv49, ix49, PackedVector3Array([Vector3(0.1, 0.6, 0.1)]), eye49, 0.3); ok49 = ok49 and pts49.size() > 20 and under49 < 0.15 and far49 < 0.01 and past49[0].x < 0.0; seen49[sp + " still"] = snappedf(far49, 0.0001); seen49[sp + " hidden"] = snappedf(under49, 0.001)
			turned49 = turned49 and off49.call(skin49[Mesh.ARRAY_VERTEX], skin49[Mesh.ARRAY_TEX_UV], fins49, 0.5) > 0.03
		var twice49 := FileAccess.get_file_as_string("res://fish/creature_school.gdshader").count("repeat_enable")
		_add("S49", "the flank shows through a side fin's web, read at its own place on the body's map (95 of 100 points within 3 % of it), and no map is repeated; planted: the two sides changed over are caught", ok49 and turned49 and twice49 == 0, seen49)
	# S45 (24 Dec): a fin is thin skin between solid rays. The map of a near fish's fins says where it is thin (alpha), and the sun behind comes through the skin at least three times
	# as strongly as through a ray, a root or a black edge. Planted: the card it was (91 % solid all over, the root as bright as the skin), and an export that does not say.
	if _want("S45"):
		var M45 := preload("res://fish/creature_school_mesh.gd"); var ok45 := true; var seen45 := {}
		var through45 := func(m: ShaderMaterial, a: float) -> float: return m.get_shader_parameter("fin_solid") + m.get_shader_parameter("membrane") * (1.0 - maxf(a, m.get_shader_parameter("fin_see_alpha_min")))
		var fair45 := func(m: ShaderMaterial, solid: float, thin: float) -> bool: return m.get_shader_parameter("fin_solid") != null and through45.call(m, thin) > 3.0 * through45.call(m, solid)
		for sp in ["lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var ms: Array = M45.load_species(sp).get("meshes", []); if ms.size() < 4: ok45 = false; continue
			for k in ms[3].get_surface_count():
				var m: ShaderMaterial = ms[3].surface_get_material(k); if m.get_shader_parameter("fan_on") == null: continue
				var im: Image = m.get_shader_parameter("albedo_tex").get_image(); if im.is_compressed(): im.decompress()
				var al := []; for y in range(0, im.get_height(), 4): for x in range(0, im.get_width(), 4): var a := im.get_pixel(x, y).a; if a > 0.1: al.append(a)      # (clear skin too, since fins are as clear as in life; 0 = no fin there)
				al.sort(); var solid: float = al[int(0.95 * al.size())]; var thin: float = al[int(0.2 * al.size())]
				ok45 = ok45 and fair45.call(m, solid, thin); seen45[sp] = [snappedf(solid, 0.01), snappedf(thin, 0.01), m.get_shader_parameter("fin_solid")]
		var card45 := ShaderMaterial.new(); card45.shader = M45.SHADER; for k in {"fin_solid": 1.0, "membrane": 2.0, "fin_see_alpha_min": 0.62}: card45.set_shader_parameter(k, {"fin_solid": 1.0, "membrane": 2.0, "fin_see_alpha_min": 0.62}[k])
		var thin45: ShaderMaterial = card45.duplicate(); for k in M45._THIN_FINS: thin45.set_shader_parameter(k, M45._THIN_FINS[k])
		_add("S45", "light comes through a fin's thin skin at least three times as strongly as through its rays, root and black edges; planted: the card it was, in its map and in its light, is caught", ok45 and seen45.size() == 14 and not fair45.call(card45, 1.0, 0.7) and not fair45.call(thin45, 0.99, 0.91) and fair45.call(thin45, 1.0, 0.7), seen45)
	# S41 (23 Dec, Gary "Fins need their bases too"): the back, belly and tail fins rise and fold. A fish at a cruise carries its spines low, a hanging or turning one has them up,
	# a startled one lays them flat within a fifth of a second; what a mood asks for wins while it is asked for and lapses by itself; a fright beats a mood; nothing jumps.
	# Planted: the same course with no spring in it (each picture takes the wanted pose at once) is caught as a jump
	if _want("S41"):
		var H41 := preload("res://fish/head_motion.gd"); var h41 := H41.new({"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"startle": {"tempo": 1.0}}}}, 4); h41.hold_acts()
		var none41 := PackedFloat64Array(); none41.resize(4); var fear41 := none41.duplicate(); fear41[1] = 1.0; var jump41 := 0.0; var want41 := 0.0; var got41 := {}; var was41 := h41.unpaired_now(1, 2.0); var w41 := was41
		for part in [["cruise", 2.0, 0.0, 90, none41], ["turn", 2.0, 0.8, 90, none41], ["hang", 0.1, 0.0, 90, none41], ["mood", 0.1, 0.0, 60, none41], ["lapsed", 0.1, 0.0, 120, none41], ["fright", 0.1, 0.0, 12, fear41]]:
			if part[0] == "mood": h41.unpaired(1, H41.RAISED, 0.5, 1.0, 0.9, 1.1)
			for f in part[3]:
				if part[0] == "fright": h41.unpaired(1, H41.RAISED, 0.0, 0.0, 0.0)
				h41.advance(1.0 / 60.0, part[4]); var c41 := h41.unpaired_now(1, part[1], part[2])
				if part[0] != "fright": jump41 = maxf(jump41, maxf(absf(c41.r - was41.r), absf(c41.b - was41.b)))
				was41 = c41
			got41[part[0]] = was41; var to41: Color = h41._ask[1] if part[0] == "mood" else h41._rest[1]; want41 = maxf(want41, absf(to41.b - w41.b)); w41 = to41
		var still41 := h41.unpaired_now(2, 2.0); var ok41: bool = absf(got41.cruise.r - H41.FOLD_CRUISE.r) < 0.02 and absf(got41.turn.r) < 0.02 and absf(got41.hang.r - H41.FOLD_HANG.r) < 0.02 and got41.mood.r < H41.RAISED + 0.02 \
			and absf(got41.mood.b - 1.0) < 0.02 and absf(got41.lapsed.b) < 0.02 and got41.fright.r > 0.95 and got41.fright.a > 0.75 and absf(still41.r) < 0.7
		_add("S41", "fins rise and fold: low at a cruise, up in a turn and at rest, flat in a fright, a mood holds them and lapses, no jumps; planted: no spring", ok41 and jump41 < 0.08 and want41 > 0.08,
			{"cruise": str(got41.cruise), "mood": str(got41.mood), "fright": str(got41.fright), "jump": snappedf(jump41, 0.001), "planted_jump": snappedf(want41, 0.01)})
	# S36 (22 Dec, the dark cave): a school of light organs. Calm: most lamps on at any time, each fish in its own rhythm; hushed (she shines a lamp,
	# or rushes): all dark within 2 s, not all in the same frame; calm again: back within 3 s. No lamp jumps: it turns out over some frames
	if _want("S36"):
		var hl := preload("res://fish/head_motion.gd").new({"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {}}}, 100); hl.hold_acts()
		var lit := func() -> float:
			var a := 0.0
			for i in 100: a += hl.light(i)
			return a / 100.0
		var jump := 0.0; var calm := 0.0; var lo := 1.0; var hi := 0.0
		for f in 600:
			var was := hl.light(3); hl.advance(1.0 / 60.0); jump = maxf(jump, absf(hl.light(3) - was))
			if f >= 120: var v: float = lit.call(); calm += v / 480.0; lo = minf(lo, v); hi = maxf(hi, v)
		hl.hush = 1.0; hl.advance(1.0 / 60.0); hl.advance(1.0 / 60.0); var at_once: float = lit.call()
		for f in 120: hl.advance(1.0 / 60.0)
		var dark: float = lit.call(); hl.hush = 0.0
		for f in 180: hl.advance(1.0 / 60.0)
		var back: float = lit.call()
		_add("S36", "light organs: 60-90 % on when calm and never all together, dark within 2 s of a fright, back within 3 s, no lamp jumps", calm > 0.6 and calm < 0.9 and hi < 0.98 and lo > 0.45 and dark < 0.01 and back > 0.55 and jump < 0.35,
			{"calm": snappedf(calm, 0.01), "lo": snappedf(lo, 0.01), "hi": snappedf(hi, 0.01), "at_once": snappedf(at_once, 0.01), "dark": dark, "back": snappedf(back, 0.01), "jump": snappedf(jump, 0.01)})
	# S34 (22 Dec, fish in the arch like a drill): a school's mood. The same species, size and lead path: travelling it moves as one, idling
	# ("lagoon") it is looser and slower, still one school, still nobody inside a neighbour. Planted: no mood reads as a drill
	if _want("S34"):
		var Mr := {}
		for mood in ["", "lagoon"]:
			var o := {} if mood == "" else {"mood": mood}
			var q := Species.params("trevally", 0.18, o); q.R_home = 5.0 / 0.18
			q.path = PackedVector3Array([Vector3(0, 0, 0), Vector3(-30, 1, 5), Vector3(-45, 0, -20), Vector3(-10, -1, -45)]); q.path_v = 0.9 * q.v0; q.path_phase = 0.0; q.lead_n = 8
			var S = load("res://core/m31_school/school_sim.gd").new(); S.setup(q, 80, 2, 0.18, Vector3(0, -5, 0)); S.spawn_on_path(17.0, 5.0)
			var P := 0.0; var close := INF
			for st in 900:
				S.step({})
				if st >= 300 and st % 60 == 0:
					var mm: Dictionary = S.metrics(); P += mm.P / 10.0; close = minf(close, mm.nnd_min)
			Mr[mood] = {"P": snappedf(P, 0.01), "nnd_min": snappedf(close, 0.01), "group": S.largest_group()}
		var idle: Dictionary = Mr["lagoon"]; var drill: Dictionary = Mr[""]
		_add("S34", "an idling school: polarisation 0.55-0.92 and at least 0.05 under the travelling one, no two fish within the clump line of S5 (0.3 BL), nine in ten in one group; planted travelling school reads as a drill (P > 0.94)",
			idle.P > 0.55 and idle.P < 0.92 and idle.P < drill.P - 0.05 and idle.nnd_min > 0.3 and idle.group > 0.9 and drill.P > 0.94, Mr)
	# S33 (22 Dec, Gary "Mouth and its neighboring anatomy should work well when opening or feeding too"): the head in motion (fish/head_motion.gd):
	# the strike opens front to back, no drive ever jumps, a startled fish gapes, and 160 fish cost little. Planted: all at once; a clip cut short
	if _want("S33"):
		var HM := load("res://fish/head_motion.gd")
		var feed := {"tempo": 0.11, "jaw": [[0.0, 1.0, 1.15, 2.2, 1.0]], "skull": [[0.0, 1.2, 1.4, 3.6, 1.0]], "throat": [[0.35, 1.75, 1.95, 4.4, 1.0]], "cover": [[0.8, 2.2, 2.4, 5.0, 1.0]]}
		var small := func(k: float) -> Dictionary: return {"tempo": 0.2, "jaw": [[0.0, 1.0, 1.5, 3.0, k]], "cover": [[0.5, 1.5, 2.0, 3.5, k]]}
		var sw := {"head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": feed, "yawn": small.call(1.0), "curious": small.call(0.3), "startle": small.call(0.3)}}}
		var h = HM.new(sw, 160, 3); var worst := 0.0; var was: Array = []; var acted := {}
		for f in 1800:
			h.advance(1.0 / 60.0)
			for i in 8:
				var c: Color = h.now(i); if h.doing(i) != "": acted[h.doing(i)] = true
				if f > 0: for j in 4: worst = maxf(worst, absf(c[j] - (was[i] as Color)[j]))
				if f == 0: was.append(c)
				was[i] = c
		var peak := func(hm, d: int) -> float:
			var best := 0.0; var at := 0.0
			for q in 600: var v: float = hm.drives("feed", q * 0.001)[d]; if v > best + 1e-4: best = v; at = q * 0.001
			return at
		var order: bool = peak.call(h, 0) < peak.call(h, 1) and peak.call(h, 1) < peak.call(h, 2)
		var one: Dictionary = feed.duplicate(true); one.throat = one.jaw; one.cover = one.jaw
		var sw2: Dictionary = sw.duplicate(true); sw2.head_motion.clips.feed = one; var h2 = HM.new(sw2, 1); var flat: bool = not (peak.call(h2, 0) < peak.call(h2, 1))
		var h3 = HM.new(sw, 1); h3.hold_acts(); h3.play(0, "feed"); h3.advance(0.12); var c0: Color = h3.now(0); h3._clip[0] = ""; var cut: bool = absf(c0.r - h3.now(0).r) > 0.3
		var h4 = HM.new(sw, 1); h4.hold_acts(); h4.advance(0.01, PackedFloat64Array([1.0])); var gasp: bool = h4.doing(0) == "startle"
		var t0 := Time.get_ticks_usec(); for f in 20: h.advance(1.0 / 60.0); for i in 160: h.put(0, i, h.now(i)); h.flush()
		var ms := (Time.get_ticks_usec() - t0) / 20000.0
		_add("S33", "heads in motion: jaw, throat, gill covers peak in that order; largest step of a drive between two frames < 0.35; fish act of their own accord; a startled one gapes; planted all-at-once strike and cut-short clip caught",
			order and flat and cut and gasp and worst < 0.35 and acted.has("feed"), {"worst_step": worst, "acted": acted.keys(), "ms_160_fish": ms})
	# S42 (23 Dec, Gary "Fish also suck in water to feed"): a bite draws the water in front of the mouth in, and what floats there with it (fish/suction.gd). The nearest goes in first, what lies
	# off further hardly stirs, food in reach is swallowed (once, while the mouth is open), food too far off is not; the jaw muscle is hard as the mouth shuts, thin while it is
	# open. Planted: a sink that pulls everything alike (no third power), a fish whose export does not say where its mouth is.
	if _want("S42"):
		var HM2 := load("res://fish/head_motion.gd"); var SU := load("res://fish/suction.gd")
		var fd := {"tempo": 0.11, "jaw": [[0.0, 1.0, 1.15, 2.2, 1.0]], "skull": [[0.0, 1.2, 1.4, 3.6, 1.0]], "throat": [[0.3, 1.4, 1.55, 3.2, 1.0]], "cover": [[0.8, 2.2, 2.4, 5.0, 1.0]]}
		var ways := []; for q in 5: ways.append([-0.003 * q, -0.008 - 0.006 * q, 0.0025 + 0.01 * q])
		var ex := {"body_length_m": 1.0, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": fd}, "reach_deg": {"skull": 10.0}, "neck": {"pivots_m": [[0.3, 0.0, 0], [0.4, 0.0, 0]], "share": [1.0, 0.5]}, "water": {"mouth_m": ways, "gill_m": [0.26, -0.04, 0.09]}}}
		var trial := func(gapes: float) -> Dictionary:
			var h = HM2.new(ex, 1); h.hold_acts(); var su = SU.new(); su.on = true; var got := []; su.swallowed.connect(func(f, id, t): got.append([f, id, t, h.now(0).r])); var xf := Transform3D(); var m: Array = su._mouth(h, 0, xf)
			var spot: Vector3 = su.aim(h, xf) + Vector3(gapes, -0.2, 0.0) * float(m[1]); su.offer(7, func(): return spot, 0.01); su.take(h, 0, 7); var pulls := [0.0, 0.0]; var last := spot
			for f in 120:
				h.advance(1.0 / 120.0); su.follow(h, 0, xf, Vector3.ZERO); su.step(h, 1.0 / 120.0); pulls = [minf(pulls[0], h.pull(0)), maxf(pulls[1], h.pull(0))]
				if su.drawn(7) != Vector3.INF: last = su.drawn(7)
			var r := {"got": got, "pulls": pulls, "moved": (last - spot).length() / float(m[1]), "h": h}; su.free(); return r
		var near_: Dictionary = trial.call(0.7); var off: Dictionary = trial.call(2.2)
		var fell := func(p: float) -> float: var v := 0.5; return (1.0 - pow(maxf(1.0 - v, 0.0), 1.0 / p)) / maxf(2.0 - pow(maxf(pow(2.0, p) - v, 0.0), 1.0 / p), 1e-6)      # how much further a thing one gape off is drawn than one at two
		var dumb: Dictionary = ex.duplicate(true); dumb.head_motion.erase("water"); var h5 = HM2.new(dumb, 1)
		_add("S42", "a bite sucks: food at 0.7 gapes is swallowed once with the mouth open, food at 2.2 gapes moves < 0.2 gapes and is left; jaw muscle > 0.5 as it shuts, < -0.3 wide open; planted flat sink and an export without a mouth caught",
			near_.got.size() == 1 and near_.got[0][1] == 7 and near_.got[0][3] > 0.2 and off.got.is_empty() and off.moved < 0.2 and near_.pulls[1] > 0.5 and near_.pulls[0] < -0.3 and fell.call(3.0) > 3.0 and fell.call(1.0) < 1.1 and not h5.has_water(),
			{"near": near_.got, "off_moved_gapes": off.moved, "pulls": near_.pulls})
	# S44 (23 Dec, Gary "one of the few ways fish can emote"): a face has a reason (fish/acting.gd). Each reason brings its own mood and lets go of it; a second one is refused while the
	# first is still felt, a fright never is; nothing jumps; a calm school feels nothing by itself; a fish too far off is left alone. Planted: a mood set without its spring jumps.
	if _want("S44"):
		var HM3 := load("res://fish/head_motion.gd"); var AC := load("res://fish/acting.gd"); var ck := {"tempo": 0.2, "jaw": [[0.0, 1.0, 2.0, 3.0, 0.4]], "cover": [[0.0, 1.0, 2.0, 3.0, 0.8]]}
		var ex3 := {"body_length_m": 0.25, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": ck, "yawn": ck, "startle": ck, "threat": ck}, "reach_deg": {"skull": 10.0}}}
		var felt := {}; var worst := 0.0; var back := true; var refused := true; var ends := {}; var stand := {}; var coil := Vector2.ZERO; var lids := 0.0
		for why in AC.REASONS:
			var h = HM3.new(ex3, 1); h.hold_acts(); var ok: bool = h.show(0, why, 1.0, Vector3(0.5, 0, 1)); var was: Color = h.now(0); var wb: Vector3 = h.mood.body(0); var peak := Vector3.ZERO; var top := Color(0, 0, 0, 0)
			if ok and why != "fright": h.show(0, "rival" if why != "rival" else "ask"); refused = refused and h.mood.feels(0) == AC.REASONS[why].mood
			felt[why] = h.mood.feels(0)
			for f in 60 * 20:
				h.advance(1.0 / 60.0); var c: Color = h.now(0); var b: Vector3 = h.mood.body(0)
				if h.doing(0) == "" and h.bite_in(0) == INF: worst = maxf(worst, maxf(absf(c.r - was.r), absf(c.b - was.b))); 
				if why == "fright": coil = Vector2(minf(coil.x, h.mood.bend(0)), maxf(coil.y, h.mood.bend(0)))
				if f == 60 and why == "rest": lids = h._gaze[0].g
				if f == 30 or f == 120: stand[why + str(f)] = h.unpaired_now(0, 0.1)
				worst = maxf(worst, (b - wb).length() / 60.0); was = c; wb = b; peak = peak.max(b.abs()); top = Color(maxf(top.r, c.r), maxf(top.g, c.g), maxf(top.b, c.b))
			ends[why] = [snappedf(peak.x, 0.1), snappedf(peak.y, 0.1), snappedf(peak.z, 0.1), snappedf(top.r, 0.01), snappedf(top.b, 0.01)]; back = back and h.mood.feels(0) == "" and h.mood.body(0) == Vector3.ZERO
		var h6 = HM3.new(ex3, 40, 3); var alone := true
		for f in 60 * 30: h6.advance(1.0 / 60.0); alone = alone and h6.mood.feeling().is_empty()
		h6.close.resize(40); var far_off: bool = not h6.show(5, "her"); h6.close[5] = 1; far_off = far_off and h6.show(5, "her")
		h6.show(5, "fright"); var scared: bool = h6.mood.feels(5) == "wary"; h6.calm(5); for f in 180: h6.advance(1.0 / 60.0)
		var let_go: bool = h6.mood.feels(5) == ""; h6.close.fill(1); for i in 40: h6.show(i, "rest")
		var t0 := Time.get_ticks_usec(); for f in 60: h6.mood.step(h6, 1.0 / 60.0)
		var ms := (Time.get_ticks_usec() - t0) / 60000.0; var jump := absf(float(AC.MOODS.threat[AC.COVER]) - float(AC.CALM[AC.COVER]))
		_add("S44", "a face has a reason: each brings its own mood and lets go of it within 20 s, a second is refused while the first is felt, a fright is not; the back fin stands in a threat, lies flat at rest and in a fright's first moment, and is up again on guard; the eyes sink within a second at rest; a fright coils the body away and kicks it back; no step of face or body over 0.35 a frame (a cough is that quick); a calm school feels nothing by itself, a far fish is left alone; <= 12 fish feel at once",
			felt.values().all(func(m): return m != "") and felt.rival == "threat" and felt.fright == "wary" and felt.rest == "sleepy" and back and refused and worst < 0.35 and stand.rival120.r < -0.1 and stand.rest120.r > 0.9 and stand.fright30.r > 0.8 and stand.fright120.r < 0.3 and lids < -0.3 and coil.x < -1.5 and coil.y > 1.0 and alone and far_off and scared and let_go and h6.mood.feeling().size() == AC.MOST and jump > 0.35,
			{"worst_step": worst, "peaks_yaw_pitch_roll_jaw_cover": ends, "ms_12_fish": ms, "eyes_at_rest": lids, "spines": [stand.rival120.r, stand.rest120.r, stand.fright30.r, stand.fright120.r], "refused": refused, "back": back, "alone": alone, "far": far_off, "let_go": let_go})
	# S47 (28 Dec, Gary: "Maybe we should not have eyelids at all", "Let the tissue and eye move around for emoting, more like in real life. Some fish have turret like eyes"): nothing slides over an eye. Both eyes of
	# a common fish turn together (one to the nose, the other to the tail), a triggerfish's and a hawkfish's each go their own way; in a turn they hold the view and then jump ahead; a fish that leans keeps them
	# level. A mood shows in how far the eye stands out: fright and interest out, rest and giving in drawn in, no jumps; the eye leads, then its skin, the jaw, the gill cover. The clear ball and the skin round it are
	# moved by one field with the same numbers, on every domed eye. Planted: turrets in place of common eyes, eyes fixed in a turning head, a face that moves all at once.
	if _want("S47"):
		var HM4 := load("res://fish/head_motion.gd"); var A = HM4.Acting; var clip := {"tempo": 0.2, "jaw": [[0.0, 1.0, 2.0, 3.0, 0.4]]}
		var made := func(id: String, n: int): return HM4.new({"body_length_m": 0.25, "eye_ways": HM4.EyeWays.of(id), "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": clip, "threat": clip, "yawn": clip, "startle": clip}, "reach_deg": {"skull": 10.0}}}, n)
		var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader") + FileAccess.get_file_as_string("res://fish/head_motion.gd"); var lidless := not RegEx.create_from_string("\\b(lid_|LID_|lids\\(|blink_)").search(code)
		# how alike the two eyes go: the share of their jumps that both make in one frame, and how their ways toward the nose go together (-1 = one's gain is the other's loss)
		var pair := func(id: String) -> Vector2:
			var h = made.call(id, 12); h.hold_acts(); h.advance(0.01); var was := []; var both := 0; var any := 0; var ab := 0.0; var aa := 0.0; var bb := 0.0
			for i in 12: was.append(h._aim[i])
			for f in 60 * 40:
				h.advance(1.0 / 60.0)
				for i in 12: var c: Color = h._aim[i]; var x: bool = c.r != was[i].r; var y: bool = c.b != was[i].b; any += int(x or y); both += int(x and y); was[i] = c; var g: Color = h.gaze(i); ab += (g.r - 0.4) * (g.b - 0.4); aa += pow(g.r - 0.4, 2.0); bb += pow(g.b - 0.4, 2.0)
			return Vector2(float(both) / any, ab / sqrt(aa * bb))
		var eyes46 := {}; for id in ["lutjanus_kasmira", "amphiprion_ocellaris", "rhinecanthus_aculeatus", "paracirrhites_forsteri"]: eyes46[id] = pair.call(id)
		var common := func(v: Vector2) -> bool: return v.x > 0.95 and v.y < -0.8      # (not all: an eye that is at its end already stays there while the other moves)
		var turret := func(v: Vector2) -> bool: return v.x < 0.2 and absf(v.y) < 0.4
		# a turn of 1.5 rad a second toward its z side, for 1.5 s: how far the view slides, against eyes that stay fixed in the head; which way they jump; and a lean of 0.3 rad
		var h = made.call("lutjanus_kasmira", 1); h.hold_acts(); h.glance_soon(0, INF); var still := 0; var jumps := 0; var ahead := true; var g0: Color = h.gaze(0)
		for f in 90:
			h.turned(0, 1.5, 0.0); h.advance(1.0 / 60.0); var g: Color = h.gaze(0); var slide: float = (g.r - g0.r) * HM4.GAZE_RAD * 60.0
			if absf(slide - 1.5) < 0.45 and absf((g.b - g0.b) * HM4.GAZE_RAD * 60.0 + 1.5) < 0.45: still += 1
			elif slide < -2.0: jumps += 1; ahead = ahead and g.b > g0.b
			g0 = g
		for f in 60 * 8: h.turned(0, 0.0, 0.0); h.advance(1.0 / 60.0)
		var home: float = absf(h.gaze(0).r - h._aim[0].r); for f in 30: h.turned(0, 0.0, 0.3); h.advance(1.0 / 60.0)
		var level: Color = h.gaze(0); var lean: float = 0.5 * (level.g - level.a) * HM4.GAZE_RAD
		var most47 := 0.0; for f in 240: h.turned(0, 6.0 * signf(sin(f * 0.05)), 0.4); h.advance(1.0 / 60.0); var g: Color = h.gaze(0); for k in 4: most47 = maxf(most47, absf(g[k]))      # (as hard as a clownfish spins)
		# the skin round the eye follows a jump softly: a little past it, then at rest on it within a second; both survive the packing into one number
		h = made.call("lutjanus_kasmira", 1); h.hold_acts(); h.glance_soon(0, INF); h.advance(0.5); var from47: float = h.gaze(0).r; h._aim[0].r = from47 - 1.0; var past47 := 0.0
		for f in 60: h.advance(1.0 / 60.0); past47 = maxf(past47, (from47 - 1.0) - h.skin(0).r)
		var soft47 := Vector2(past47, absf(h.skin(0).r - h.gaze(0).r)); var two47 := 0.0
		for a in [-1.0, -0.2, 0.0, 0.4, 1.0]: for b in [-1.3, 0.0, 0.7, 1.3]: var t := Vector2(HM4._two(a, b), 0.0); two47 = maxf(two47, maxf(absf(floorf(t.x) / 1000.0 - 2.0 - a), absf((t.x - floorf(t.x) - 0.5) / 0.24 - b)))
		var out47 := {}; var step47 := 0.0
		for why in ["", "her", "fright", "rival", "yield", "rest"]:
			h = made.call("lutjanus_kasmira", 1); h.hold_acts(); h.advance(0.1); if why != "": h.show(0, why, 1.0, Vector3.ZERO)
			var was47: float = h.stand(0)
			for f in 90: h.advance(1.0 / 60.0); step47 = maxf(step47, absf(h.stand(0) - was47)); was47 = h.stand(0)
			out47[why] = snappedf(was47, 0.01)
		h = made.call("lutjanus_kasmira", 1); h.hold_acts(); h.play(0, "feed"); var bite47 := 0.0; for f in 60: h.advance(1.0 / 60.0); bite47 = minf(bite47, h.stand(0))
		# the order of the face, half way each; planted: no waits
		var turn47 := []; var flat47 := []
		for planted in [false, true]:
			h = made.call("lutjanus_kasmira", 1); h.hold_acts(); h.advance(0.1); var cs := [A.EYE_X, A.STAND, A.JAW, A.COVER]; var at := []; at.resize(4); at.fill(INF)
			var w0: PackedFloat32Array = A._wait.duplicate(); var p0: PackedFloat32Array = A._pace.duplicate()
			if planted: A._wait.fill(0.0); A._pace.fill(A.EASE)
			h.mood.show(h, 0, "rival", 1.0, Vector3.ZERO); h.mood._on[0].act = ""; var from: PackedFloat32Array = h.mood._x[0].duplicate()
			for f in 120:
				h.advance(1.0 / 120.0); var x: PackedFloat32Array = h.mood._x[0]; var to: PackedFloat32Array = h.mood._on[0].to
				for q in 4: if at[q] == INF and absf(x[cs[q]] - from[cs[q]]) > 0.5 * absf(to[cs[q]] - from[cs[q]]): at[q] = f / 120.0
			A._wait = w0; A._pace = p0
			if planted: flat47 = at
			else: turn47 = at
		var in_turn := func(a: Array) -> bool: return a[0] < a[1] and a[1] < a[2] and a[2] < a[3] and a[3] < 0.8
		var set47 := {}
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var mesh47: ArrayMesh = load("res://fish/creature_school_mesh.gd").load_species(id).meshes[-1]; var e47 = null; var r47 := INF; var on47 := []; var body47 := PackedVector3Array(); var ball47 := false
			for k in mesh47.get_surface_count():
				var m47: ShaderMaterial = mesh47.surface_get_material(k)
				if m47.get_shader_parameter("seat_eye") == null: continue
				on47.append([m47.get_shader_parameter("seat_eye"), m47.get_shader_parameter("seat_axis"), m47.get_shader_parameter("seat_oval"), m47.get_shader_parameter("seat_free")])
				if m47.get_shader_parameter("eye_gaze") != null: ball47 = true
				else: e47 = on47[-1][0]; body47 = mesh47.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
			if e47 != null: for v in body47: r47 = minf(r47, absf(v.distance_to(Vector3(e47.x, e47.y, e47.z)) - e47.w)) if v.z > 0.0 else r47
			set47[id] = [r47 / e47.w if e47 != null else INF, on47.size() == 2 and ball47 and on47[0] == on47[1], on47[0][3] if on47.size() > 0 else 0.0]
		_add("S47", "no lid on any fish; a common fish's eyes turn together, a triggerfish's and a hawkfish's each by itself; in a turn they hold the view and jump ahead of it, and lie level in a lean; they stand out in fright, interest and warning, lie drawn in at rest, in giving in and in a bite, without jumps; the eye leads, then its skin, jaw, gill cover; ball and skin move by one field; planted swapped eyes, fixed eyes and a face all at once caught",
			lidless and common.call(eyes46.lutjanus_kasmira) and common.call(eyes46.amphiprion_ocellaris) and turret.call(eyes46.rhinecanthus_aculeatus) and turret.call(eyes46.paracirrhites_forsteri) and not common.call(eyes46.rhinecanthus_aculeatus) and not turret.call(eyes46.lutjanus_kasmira)
			and still > 60 and jumps >= 3 and ahead and home < 0.05 and soft47.x > 0.05 and soft47.x < 0.35 and soft47.y < 0.02 and two47 < 0.006 and lean > 0.12 and lean < 0.25 and most47 <= 1.0 and out47.fright > 0.6 and out47.her > 0.3 and out47.rival > 0.2 and out47["yield"] < -0.3 and out47.rest < -0.6 and absf(out47[""]) < 0.2 and bite47 < -0.2 and bite47 > -0.8 and step47 < 0.12
			and in_turn.call(turn47) and not in_turn.call(flat47) and set47.values().all(func(x): return x[0] < 0.03 and x[1]) and set47.rhinecanthus_aculeatus_nemo[2] > 1.5 and set47.lutjanus_kasmira_nemo[2] == 1.0,
			{"lidless": lidless, "eyes_together": eyes46, "turn_frames_still": still, "jump_frames": jumps, "ahead": ahead, "home": home, "skin_past_and_left": soft47, "packing_off": two47, "lean": lean, "most": most47, "stand": out47, "bite": bite47, "worst_step": step47, "half_way_s": turn47, "planted_half_way_s": flat47, "eyes": set47})
	# S53 (25 Dec): what a fish caught it chews: after the bite its jaw opens three times more, each less than the last, the throat pumps after it, and nothing jumps. Planted: a yawn is not chewed
	if _want("S53"):
		var HM53 := load("res://fish/head_motion.gd"); var ck53 := {"tempo": 0.11, "jaw": [[0.0, 1.0, 1.15, 2.2, 1.0]], "throat": [[0.3, 1.4, 1.55, 3.2, 1.0]]}; var got53 := {}
		for act in ["feed", "yawn"]:
			var h = HM53.new({"body_length_m": 0.25, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": ck53, "yawn": ck53, "startle": ck53}}}, 1); h.hold_acts(); h.breath_hz = 0.0; h._br[0] = 0.0; h.play(0, act)      # (it holds its breath: a breath that fell among the chews was counted as one)
			while h.doing(0) != "": h.advance(1.0 / 60.0)
			var tops := []; var was: Color = h.now(0); var up := false; var jump := 0.0
			for f in 80:
				h.advance(1.0 / 60.0); var c: Color = h.now(0); jump = maxf(jump, maxf(absf(c.r - was.r), absf(c.g - was.g)))
				if c.r < was.r and up and was.r > 0.03 and h._chew[0] < INF: tops.append(snappedf(was.r, 0.001))
				up = c.r > was.r; was = c
			got53[act] = {"tops": tops, "jump": snappedf(jump, 0.001)}
		var t53: Array = got53.feed.tops
		_add("S53", "a catch is chewed: three openings after the bite, each less than the last, no step over 0.1 a frame; a yawn is not", t53.size() == 3 and t53[0] > t53[1] and t53[1] > t53[2] and got53.feed.jump < 0.1 and got53.yawn.tops.is_empty(), got53)
	# S48 (24 Dec, Gary "one of the few ways fish can emote"): a mood shows at the mouth's corners (acting.gd CORNER, creature_school_mesh.mouth_weights). Content lifts them, a warning draws them down, a
	# calm fish keeps its resting mouth (CORNER_REST, 26 Dec), a wide open one hardly shows it; the number rides on the fish's own number and never turns it into another fish; and the two lips go together: points of the skin
	# that lie against each other go the same way. Planted: the corner bone's own weights, on which the lower lip left the upper behind (a clownfish drawn down gaped at both ends).
	if _want("S48"):
		var HM5 := load("res://fish/head_motion.gd"); var ck5 := {"tempo": 0.2, "jaw": [[0.0, 1.0, 2.0, 3.0, 0.4]]}; var ex5 := {"body_length_m": 0.25, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": ck5, "threat": ck5, "yawn": ck5, "startle": ck5}, "reach_deg": {"skull": 10.0}}}
		var bend48 := {}; var step48 := 0.0; var home48 := true
		for why in ["her", "rival", "yield", "clean", "tended", "rest", ""]:
			var h = HM5.new(ex5, 1); h.hold_acts(); if why != "": h.show(0, why, 1.0, Vector3(0.5, 0, 1))
			var was48: float = h.corner(0); var far48 := was48
			for f in 60 * 20: h.advance(1.0 / 60.0); var c48: float = h.corner(0); step48 = maxf(step48, absf(c48 - was48)); was48 = c48; far48 = c48 if absf(c48 - HM5.CORNER_REST) > absf(far48 - HM5.CORNER_REST) else far48
			bend48[why] = snappedf(far48, 0.01); home48 = home48 and absf(was48 - HM5.CORNER_REST) < 0.08
		# (28 Dec) a mouth held open for a cleaner goes there and back as a muscle moves it, also when it is called again, frightened or let go half way: the corners jumped because the mouth did. No quicker than a calm fish breathes; its own breath is left out, to see the opening alone.
		var breath48 := 0.0; var calm48 = HM5.new(ex5, 1); calm48.hold_acts(); var at48: Color = calm48.now(0)
		for f in 60 * 20: calm48.advance(1.0 / 60.0); var c48: Color = calm48.now(0); breath48 = maxf(breath48, maxf(absf(c48.r - at48.r), maxf(absf(c48.g - at48.g), absf(c48.b - at48.b)))); at48 = c48
		var held48 := 0.0; var wide48 := {}; var shut48 := true
		for why in ["clean", "tended"]: for then in ["", "again", "calm", "fright"]:
			var h = HM5.new(ex5, 1); h.hold_acts(); h.breathes({"jaw": 0.0, "throat": 0.0, "cover": 0.0}); var was48: Color = h.now(0); h.show(0, why, 1.0); var most48 := 0.0
			for f in 60 * 20:
				if f == 120 and then == "again": h.show(0, "clean", 0.5)
				if f == 120 and then == "calm": h.calm(0)
				if f == 120 and then == "fright": h.mood.show(h, 0, "fright")
				h.advance(1.0 / 60.0); var c48: Color = h.now(0); most48 = maxf(most48, c48.r)
				if h.doing(0) == "": for k in 3: held48 = maxf(held48, absf(c48[k] - was48[k]))      # (a clip of its own, the start's, has its own pace)
				was48 = c48
			wide48[why + " " + then] = snappedf(most48, 0.01); shut48 = shut48 and was48.r < 0.3
		var pack48 := 0.0; var same48 := true
		for i in [0, 1, 7, 511]: for c in [-1.0, -0.4, 0.0, 0.6, 1.0]: var y48: float = i + 0.45 * c; same48 = same48 and int(y48 + 0.5) == i; pack48 = maxf(pack48, absf((y48 - floorf(y48 + 0.5)) / 0.45 - c))
		var rim48 := {}; var apart48 := {}; var bones48 := {}; var top48 := {}; var long48 := {}
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo", "acanthurus_triostegus_nemo", "sargocentron_spiniferum_nemo", "paracirrhites_forsteri_nemo", "rhinecanthus_aculeatus_nemo", "balistoides_viridescens_nemo", "zanclus_cornutus_nemo", "platax_teira_nemo", "chaetodon_auriga_nemo", "siganus_vulpinus_nemo"]:
			var m48: ArrayMesh = load("res://fish/creature_school_mesh.gd").load_species(id).meshes[-1]; var body48 := 0
			for k in m48.get_surface_count(): if m48.surface_get_arrays(k)[Mesh.ARRAY_VERTEX].size() > m48.surface_get_arrays(body48)[Mesh.ARRAY_VERTEX].size() and m48.surface_get_material(k).get_shader_parameter("seat_eye") != null: body48 = k
			var a48 := m48.surface_get_arrays(body48); var v48: PackedVector3Array = a48[Mesh.ARRAY_VERTEX]; var w48: PackedByteArray = a48[Mesh.ARRAY_CUSTOM1]
			var near48 := []; apart48[id] = 0.0; bones48[id] = 0.0; top48[id] = 0
			for k in v48.size(): top48[id] = maxi(top48[id], w48[4 * k + 3]); if w48[4 * k + 3] > 100 and v48[k].z > 0.0: near48.append(k)
			var e48: Vector4 = m48.surface_get_material(body48).get_shader_parameter("seat_eye"); rim48[id] = 0.0
			for k in v48.size(): if Vector2(v48[k].x - e48.x, v48[k].y - e48.y).length() < 1.05 * e48.w: rim48[id] = maxf(rim48[id], w48[4 * k + 3] / 255.0)
			var from48 := INF; var to48 := -INF; for p in near48: from48 = minf(from48, v48[p].x); to48 = maxf(to48, v48[p].x)
			var touch48 := minf(0.0015, 0.05 * (to48 - from48)); long48[id] = snappedf(to48 - from48, 0.0001)      # (touching: a twentieth of the mouth's moving corner at most, for on a triggerfish's tiny mouth 1.5 thousandths are a good way along one lip)
			for p in near48: for q in near48: if q > p and v48[p].distance_to(v48[q]) < touch48: apart48[id] = maxf(apart48[id], absf(w48[4 * p + 3] - w48[4 * q + 3]) / 255.0); bones48[id] = maxf(bones48[id], absf(w48[4 * p] - w48[4 * q]) / 255.0)
		_add("S48", "a mood at the mouth's corners: content lifts them, a warning and giving in draw them down, calm holds them where a calm mouth rests; no step over 0.2 a frame (a snap of the jaw is that quick), home again within 20 s; a mouth held open for a cleaner opens and shuts no quicker than a calm fish breathes, also called again, let go or frightened half way; the fish's own number survives the packing; touching points of the two lips go within 0.15 of each other on every species; the skin at the eye's rim keeps still; planted: the corner bone's own weights part them",
			bend48.clean > 0.4 and bend48.rival < -0.4 and bend48["yield"] < -0.2 and absf(bend48[""] - HM5.CORNER_REST) < 0.08 and step48 < 0.2 and held48 < breath48 and wide48.values().min() > 0.7 and shut48 and home48 and same48 and pack48 < 0.001 and top48.values().all(func(x): return x > 220) and apart48.values().all(func(x): return x < 0.15) and bones48.values().max() > 0.3 and rim48.values().all(func(x): return x < 0.02),
			{"corners": bend48, "worst_step": step48, "held_step": held48, "breath_step": breath48, "held_wide": wide48, "home": home48, "number_kept": same48, "packing_off": pack48, "lips_apart": apart48, "corner_long": long48, "lips_apart_on_the_bone": bones48, "top": top48, "eye_rim": rim48})
	# S56 (26 Dec, "every mouth is a sealed, drooping fold, so every fish looks glum", blind judge on all five): between breaths a calm mouth stands a crack open, each fish its own crack, and a
	# breath still opens it much wider; the gill covers of a calm fish stay under the opening at which the dark behind them shows (0.5). Planted: a breath without the rest shuts it whole.
	if _want("S56"):
		var HM6 := load("res://fish/head_motion.gd"); var c56 := {"tempo": 0.2, "jaw": [[0.0, 1.0, 2.0, 3.0, 0.4]]}; var h = HM6.new({"body_length_m": 0.25, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"feed": c56, "threat": c56, "yawn": c56, "startle": c56}, "reach_deg": {"skull": 10.0}}}, 8)
		var lo56 := []; var hi56 := []; var shut56 := INF; var cov56 := 0.0; lo56.resize(8); lo56.fill(INF); hi56.resize(8); hi56.fill(0.0); h.hold_acts()
		for f in 60 * 6:
			h.advance(1.0 / 60.0)
			for i in 8: var c: Color = h.now(i); lo56[i] = minf(lo56[i], c.r); hi56[i] = maxf(hi56[i], c.r); cov56 = maxf(cov56, c.b); shut56 = minf(shut56, HM6.BREATH_JAW * pow(maxf(sin(TAU * h._br[i]), 0.0), 2.0))
		_add("S56", "a calm mouth never shuts whole: a crack of 0.03 .. 0.1 between breaths, no two of eight fish alike, a breath opens it at least twice as wide; its covers stay under 0.5; planted: the breath alone shuts it",
			lo56.min() > 0.03 and lo56.max() < 0.1 and lo56.max() - lo56.min() > 0.02 and range(8).all(func(i): return hi56[i] > 2.0 * lo56[i]) and cov56 > 0.3 and cov56 < 0.5 and shut56 < 0.001, {"rest": lo56, "breath": hi56, "covers": cov56, "planted": shut56})
	# S50 (24 Dec): the mouth's lining is lit as the inside of a mouth (creature_school.gdshader enclosed), the skin round it as skin. Lit as open skin an open mouth's floor stood in clear blue.
	if _want("S50"):
		var CS := load("res://fish/creature_school_mesh.gd"); var in49 := {}; var ok49 := true
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo"]:
			var m49: ArrayMesh = CS.load_species(id).meshes[-1]; var on49 := []; var skin49 := -1.0
			for k in m49.get_surface_count():
				var q49 = m49.surface_get_material(k).get_shader_parameter("enclosed"); on49.append(float(q49) if q49 != null else 0.0)
				if m49.surface_get_material(k).get_shader_parameter("seat_eye") != null: skin49 = on49[-1]
			in49[id] = on49; ok49 = ok49 and on49.count(1.0) == 1 and skin49 == 0.0
		_add("S50", "the mouth's lining, and it alone, takes the light of the wall across from it as well", ok49, in49)
	# S54 (25 Dec): on a breath the lips part in front and their sides stay together (creature_school.gdshader lip_turn). Skin and lining must go by one line: with the skin's left out, the lining alone was drawn up through the lips.
	if _want("S54"):
		var got54 := {}; var ok54 := FileAccess.get_file_as_string("res://fish/creature_school.gdshader").contains("jaw_pv, g * lip_turn(V, d.x)")
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo"]:
			for m54 in load("res://fish/creature_school_mesh.gd").load_species(id).meshes:
				var lines := []
				for k in m54.get_surface_count(): var l54 = m54.surface_get_material(k).get_shader_parameter("lip_line"); if l54 != null: lines.append(l54)
				for l54 in lines: ok54 = ok54 and l54.z > 0.46 and l54.z > l54.x + 0.02 and l54.distance_to(lines[0]) < 0.02
				got54[id] = lines[0] if not lines.is_empty() else null; ok54 = ok54 and not lines.is_empty()
		_add("S54", "a breath parts the lips in front only: skin and lining know the shut mouth's line, and it is the same one", ok54, got54)
	# S57 (26 Dec, three blind judges on the clownfish: "one straight slit"): a broad flat snout lies equally far forward from side to side, so a breath parts its lips by how far to the SIDE a point lies too.
	# Counted on the lower lip's front from the corner's height up: how wide a breath opens it, as a share of the mouth's width, with the rule and (planted) without it.
	if _want("S57"):
		var src57 := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); var pair57 := func(n57: String) -> Vector2: var a57 := src57.find("const vec2 %s = vec2(" % n57) + ("const vec2 %s = vec2(" % n57).length(); var t57 := src57.substr(a57, 40).get_slice(")", 0); return Vector2(float(t57.get_slice(",", 0)), float(t57.get_slice(",", 1)))
		var part57: Vector2 = pair57.call("LIP_PART"); var side57: Vector2 = pair57.call("LIP_SIDE"); var got57 := {}; var ok57 := src57.contains("smoothstep(LIP_PART.x, LIP_PART.y, f) * mid")
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "thalassoma_lunare_nemo"]:
			var m57: Mesh = load("res://fish/creature_school_mesh.gd").load_species(id).meshes[-1]; var w57 := 0.0; var with57 := 0.0; var bare57 := 0.0
			for k in m57.get_surface_count():
				var mat57 = m57.surface_get_material(k); var l57 = mat57.get_shader_parameter("lip_line"); if l57 == null or l57.z == 0.0: continue
				w57 = float(mat57.get_shader_parameter("lip_wide"))
				for p57 in m57.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
					var f57: float = (p57.x - l57.x) / (l57.z - l57.x); if f57 < 0.0 or absf(p57.y - lerpf(l57.y, l57.w, clampf(f57, 0.0, 1.0))) > 0.006 or absf(p57.z) > w57: continue
					var go57 := smoothstep(part57.x, part57.y, f57); if go57 > 0.5: bare57 = maxf(bare57, absf(p57.z) / w57)
					if go57 * (1.0 - smoothstep(side57.x, side57.y, absf(p57.z) / w57)) > 0.5: with57 = maxf(with57, absf(p57.z) / w57)
			got57[id] = "%.2f (without %.2f)" % [with57, bare57]; ok57 = ok57 and w57 > 0.01 and with57 > 0.1 and with57 < 0.55 and bare57 > 0.6
		_add("S57", "a breath opens a mouth in its middle half, however broad and flat the snout; without the rule all four open nearly from side to side", ok57, got57)
	# S58 (28 Dec, Gary: "Fish fins. They should be somewhat see through yes, for some species"): a close fish's fins are laid over the finished picture, water and all, in two passes, so what stands behind
	# them shows. Those materials must know all the first one knows (how the fish swims, its own coat, when the near level comes on), or a fin leaves its fish. Planted: a value set surface by surface.
	if _want("S58"):
		var got58 := {}; var ok58 := true; var Mesh58 = load("res://fish/creature_school_mesh.gd")
		var apart58 := func(m: Mesh) -> Array:
			var bad := []; var n := 0
			for k in m.get_surface_count():
				var one := m.surface_get_material(k) as ShaderMaterial; if one == null or one.get_shader_parameter("fin_through") != 1.0: continue
				var dim := one.next_pass as ShaderMaterial; var lit := (dim.next_pass if dim else null) as ShaderMaterial; n += 1
				if lit == null or dim.render_priority < 1 or lit.render_priority <= dim.render_priority or not dim.shader.code.contains("#define FIN_DIM") or not dim.shader.code.contains("blend_mul") or not lit.shader.code.contains("#define FIN_THROUGH") or lit.shader.code.contains("#define FIN_DIM") or not lit.shader.code.contains("blend_premul_alpha"): bad.append("no passes"); continue
				for two: ShaderMaterial in [dim, lit]: for u in one.shader.get_shader_uniform_list(): if not one.get_shader_parameter(u.name) == two.get_shader_parameter(u.name): bad.append(u.name)
			return bad if n > 0 else ["no clear fins"]
		for id in ["caranx_melampygus_nemo", "amphiprion_ocellaris_nemo", "sargocentron_spiniferum_nemo"]:
			var node58 = load("res://adapters/godot/school_node.gd").new(); node58.set("asset", Mesh58.load_species(id)); node58.near_px = 123.0; root.add_child(node58)
			var near58: Mesh = node58.asset.meshes[3]; var off58: Array = apart58.call(near58); var far58 := 0; var from58 := 0.0
			for q in Mesh58.materials(near58): if q.get_shader_parameter("fin_through") == 1.0: from58 = q.get_shader_parameter("fin_through_px")
			for lod in 3: for q in Mesh58.materials(node58.asset.meshes[lod]): far58 += int(q.next_pass != null)
			for k in near58.get_surface_count(): near58.surface_get_material(k).set_shader_parameter("tail_flex", Vector4(7, 7, 7, 7))
			var plant58: Array = apart58.call(near58); got58[id] = "apart %s, from %d px, planted %s" % [off58, from58, plant58]; ok58 = ok58 and off58.is_empty() and from58 == 123.0 and far58 == 0 and plant58.has("tail_flex"); node58.queue_free()
		_add("S58", "a close fish's fins have two passes over the finished picture that know all the first material knows; the school's plain levels have none", ok58, got58)
	# S52 (25 Dec, two blind judges: "a straight shadow line as if dipped", "dark blocks on the brow"): a school's shadow comes from the light copy (meshes[2]), whose flat faces stand out of the drawn skin
	# here and there and shaded it. The shader throws the shadow from SHADE_IN inside the skin (creature_school.gdshader): then hardly a face of the copy stands out of the near skin.
	if _want("S52"):
		var src52 := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); var at52 := src52.find("const float SHADE_IN = "); var in52 := float(src52.substr(at52 + 23, 8)) if at52 >= 0 else 0.0
		var out52 := {}; var was52 := {}; var seen52 := {}; var roof52 := [0, 0, 0]; var ok52 := in52 > 0.0 and src52.contains("VERTEX -= fan_on > 0.5 ? in_n * clamp(8.0 * face_on, -1.0, 1.0) * SHADE_IN + to_sun * FIN_DOWN * smoothstep(0.6, 0.25, abs(face_on)) : shade_in(in_n, to_sun);")      # (a fin is one sheet with one normal: drawn in along it, it stood before its own face wherever the sun came from the other side)
		for id in ["amphiprion_ocellaris_nemo", "lutjanus_kasmira_nemo", "caranx_melampygus_nemo", "abudefduf_vaigiensis_nemo", "thalassoma_lunare_nemo"]:
			var ms52: Array = load("res://fish/creature_school_mesh.gd").load_species(id).meshes; var skins := []
			for m in [ms52[-1], ms52[2]]:
				var b := 0
				for k in m.get_surface_count(): if m.surface_get_material(k).get_shader_parameter("alpha_mode") != 1 and m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX].size() > m.surface_get_arrays(b)[Mesh.ARRAY_VERTEX].size(): b = k      # (never the fins: since their feet grew they hold more points than the skin on four of the five, and the test read those, 27 Dec)
				skins.append(m.surface_get_arrays(b))
			var V: PackedVector3Array = skins[0][Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = skins[0][Mesh.ARRAY_NORMAL]; var cells := {}
			for k in V.size(): var c := Vector3i((V[k] * 40.0).floor()); if not cells.has(c): cells[c] = []
			for k in V.size(): cells[Vector3i((V[k] * 40.0).floor())].append(k)
			var v: PackedVector3Array = skins[1][Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = skins[1][Mesh.ARRAY_NORMAL]; var f: PackedInt32Array = skins[1][Mesh.ARRAY_INDEX]; var stands := [0, 0]; var seen := 0
			for q in range(0, f.size(), 3):
				var mid := (v[f[q]] + v[f[q + 1]] + v[f[q + 2]]) / 3.0; var nn := (n[f[q]] + n[f[q + 1]] + n[f[q + 2]]).normalized(); var best := 1e9; var j := -1; var c := Vector3i((mid * 40.0).floor())
				for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
					for k in cells.get(c + Vector3i(x, y, z), []): var d := V[k].distance_squared_to(mid); if d < best: best = d; j = k
				if j < 0 or N[j].dot(nn) < 0.5: continue      # (a fin's face, or none of the skin near it)
				seen += 1
				for w in 2: if (mid - nn * (in52 * w) - V[j]).dot(N[j]) > 0.001: stands[w] += 1
			# what faces down, the mouth's roof and the chin: drawn in along its normal it rose up through the snout (26 Dec a lattice of dots on the trevally's nose, 28 Dec a dark blot above the
			# squirrelfish's lip). With the sun overhead none of it may rise now.
			for q in v.size():
				if n[q].y > -0.3 or v[q].x < 0.3: continue      # (the head)
				var top := -1.0; for x in range(-1, 2): for y in range(-1, 3): for z in range(-1, 2):
					for k in cells.get(Vector3i((v[q] * 40.0).floor()) + Vector3i(x, y, z), []): if N[k].y > 0.4 and V[k].y > v[q].y + 0.002 and Vector2(V[k].x - v[q].x, V[k].z - v[q].z).length() < 0.006: top = maxf(top, V[k].y)
				if top > -1.0: roof52[1] += 1; roof52[0] += int(v[q].y - in52 * n[q].y > top); roof52[2] += int(v[q].y - in52 * (n[q] - 2.0 * Vector3.UP * minf(n[q].y, 0.0)).y > top)
			seen52[id] = seen; was52[id] = snappedf(float(stands[0]) / maxi(seen, 1), 0.001); out52[id] = snappedf(float(stands[1]) / maxi(seen, 1), 0.001); ok52 = ok52 and seen > 40 and out52[id] < 0.02
		_add("S52", "a school's shadow copy lies inside the drawn skin (under 2 % of its faces stand out by a thousandth of the length); planted: thrown from its own faces it does not; and what faces away from the sun, the mouth's roof and the chin, is not drawn toward it, or it comes out on top of the snout", ok52 and was52.values().max() > 0.05 and roof52[0] > 0 and roof52[2] == 0 and src52.contains("return (n - 2.0 * to_sun * min(dot(n, to_sun), 0.0)) * SHADE_IN;"), {"inside_by": in52, "roof_would_stand_out": roof52, "stands_out": out52, "stood_out": was52, "faces": seen52})
	# S32 (22 Dec): Godot 4 hands shaders a projection whose y scale is NEGATIVE (the picture is stored upside down). A size on screen read from it
	# without abs() is negative: from 14 to 22 Dec the fish shader took every fish, at 25 cm too, for a speck (blurred coat, flat mirror, white side
	# fins, brown back). No shader may read it bare. Planted: a bare read is caught, a guarded one and a comment are not.
	if _want("S32"):
		var bare := func(code: String) -> int:
			var n := 0
			for l in code.split("\n"):
				var c := l.get_slice("//", 0).replace(" ", ""); n += c.count("PROJECTION_MATRIX[1][1]") - c.count("abs(PROJECTION_MATRIX[1][1]") - c.count("INV_PROJECTION_MATRIX[1][1]")
			return n
		var found := []; var files := 0; var dirs := ["res://"]
		while not dirs.is_empty():
			var d: String = dirs.pop_back()
			for sub in DirAccess.get_directories_at(d):
				if not sub.begins_with(".") and sub != "assets": dirs.append(d.path_join(sub))
			for f in DirAccess.get_files_at(d):
				if f.get_extension() in ["gdshader", "gdshaderinc"]:
					files += 1
					if bare.call(FileAccess.get_file_as_string(d.path_join(f))) > 0: found.append(d.path_join(f))
		var pl := [bare.call("float a = PROJECTION_MATRIX[1][1] * 0.5;"), bare.call("float a = abs(PROJECTION_MATRIX[1][1]);   // PROJECTION_MATRIX[1][1]")]
		_add("S32", "no shader reads the projection's y scale without abs() (it is negative: every fish was drawn as a far speck); planted bare read caught", found.is_empty() and files > 10 and pl == [1, 0], {"shaders": files, "bare": found, "planted": pl})
	# S61 (2 Jan 2027): a calm fish swims nearly level (the trevally's record had no limit of its own: a school stood on noses and tails), and what a school of thousands changes stands in the record
	if _want("S61"):
		var steep := []; for id: String in Species.records().species: if Species.records().species[id].has("asset") and float(Species.params(id).pitch_max_deg) > 30.0: steep.append(id)
		var at := func(n: int, own := {}) -> Array: var p := Species.by_size(Species.params("trevally", 0.5, own), n, own); return [snappedf(p.d0, 0.01), snappedf(p.curious, 0.01)]
		var few: Array = at.call(160); var some: Array = at.call(1500); var many: Array = at.call(6000); var place: Array = at.call(6000, {"d0": 1.1})
		_add("S61", "every species keeps to 30 degrees of pitch at a cruise; a trevally school of thousands is looser and less curious, a small one keeps its record, a place's own word wins", steep.is_empty() and few == [1.45, 1.0] and many == [2.0, 0.15] and some[0] > 1.5 and some[0] < 1.95 and place == [1.1, 0.15], {"steep": steep, "160": few, "1500": some, "6000": many, "own": place})
	# S20: school fish textures are clean at distance (export thread 11 Dec: the lagoon film at the game's half-res FSR1 showed
	# speckle over the school). (a) every texture the school samples has mipmaps (the far LODs' shared atlas came in without);
	# (b) no fin web is hashed (glTF BLEND fins are cut at BLEND_CUT). Planted: a no-mip texture and a hashed fin are caught.
	if _want("S20"):
		var CM = load("res://fish/creature_school_mesh.gd")
		var aid: String = Species.params("trevally").get("asset", "")
		if not CM.available(aid):
			print("SKIP  S20 export %s not present (assets are gitignored; fetch per assets.lock.json)" % aid)
		else:
			var a: Dictionary = CM.load_species(aid)
			var scan := func(meshes: Array) -> Dictionary:
				var r := {"textures": 0, "no_mips": [], "hashed_fins": 0, "fin_cuts": []}
				for m in meshes:
					for i in (m as ArrayMesh).get_surface_count():
						var sm = (m as ArrayMesh).surface_get_material(i)
						if not (sm is ShaderMaterial): continue
						for tp in ["albedo_tex", "normal_tex", "metallic_tex", "roughness_tex", "ao_tex"]:
							var t = sm.get_shader_parameter(tp)
							if t is Texture2D:
								r.textures += 1
								var im: Image = t.get_image()
								if im != null and not im.has_mipmaps(): r.no_mips.append(tp)
						var pv = sm.get_shader_parameter("alpha_mode"); var md: int = 0 if pv == null else int(pv)
						var tex = sm.get_shader_parameter("albedo_tex")
						var fin: bool = tex is Texture2D and ("fin" in String(tex.resource_path) + String(tex.resource_name))
						if fin and md == 2: r.hashed_fins += 1
						if fin and md == 1: r.fin_cuts.append(snappedf(float(sm.get_shader_parameter("alpha_cut")), 0.01))
				return r
			var got: Dictionary = scan.call(a.meshes)
			# planted: LOD0 with a fin surface switched back to hashed and given a texture without mipmaps
			var pm: ArrayMesh = (a.meshes[0] as ArrayMesh).duplicate()
			var fi := -1
			for i in pm.get_surface_count():
				var t0 = (pm.surface_get_material(i) as ShaderMaterial).get_shader_parameter("albedo_tex")
				if t0 is Texture2D and "fin" in String(t0.resource_path) + String(t0.resource_name): fi = i
			var caught := false
			if fi >= 0:
				var bad: ShaderMaterial = (pm.surface_get_material(fi) as ShaderMaterial).duplicate()
				var raw := Image.create(64, 64, false, Image.FORMAT_RGBA8); var rt := ImageTexture.create_from_image(raw); rt.resource_name = "fin_planted"
				bad.set_shader_parameter("alpha_mode", 2); bad.set_shader_parameter("albedo_tex", rt); pm.surface_set_material(fi, bad)
				var pr: Dictionary = scan.call([pm])
				caught = int(pr.hashed_fins) == 1 and pr.no_mips.size() == 1
			_add("S20", "school fish textures clean at distance: every texture has mipmaps, no hashed fin web (BLEND fins cut at BLEND_CUT); planted no-mip + hashed fin caught",
				got.no_mips.is_empty() and int(got.hashed_fins) == 0 and got.fin_cuts.size() > 0 and caught,
				{"textures": got.textures, "no_mips": got.no_mips, "hashed_fins": got.hashed_fins, "fin_cuts": got.fin_cuts, "planted_caught": caught})
	# S27: fixed school clock (perf_runner --school-t, 14 Dec): restart(t) puts every fish (sim and drawn heading) exactly where
	# the same school restarted to the same time stood, whatever ran before; and where a fresh school stepped t at that dt stands.
	# Planted: the same school stepped on without a restart must differ (the check can see a move).
	if _want("S27"):
		_new_world(); await _settle_physics()
		var snap := func(sc: FishSchool) -> Array: return [sc.sim.x.duplicate(), sc.look_fwd.duplicate()]
		var far := func(a: Array, b: Array) -> float:
			var m := 0.0
			for j in 2:
				for i in (a[j] as PackedVector3Array).size(): m = maxf(m, (a[j][i] as Vector3).distance_to(b[j][i]))
			return m
		var s := _school("trevally", 60, 5, Vector3(0, -12, 0), true, true)
		for k in 180: s.advance(1.0 / 60.0)
		s.restart(2.0)
		var a: Array = snap.call(s)
		for k in 77: s.advance(1.0 / 45.0)
		s.sync()
		var moved: float = far.call(a, snap.call(s))
		s.restart(2.0)
		var b: Array = snap.call(s)
		var f := _school("trevally", 60, 5, Vector3(0, -12, 0), true, true)
		for k in 120: f.advance(1.0 / 60.0)
		f.sync()
		var c: Array = snap.call(f)
		var d_ab: float = far.call(a, b); var d_ac: float = far.call(a, c)
		_add("S27", "fixed school clock: restart(t) puts every fish (sim position, drawn heading) where the same school restarted to t stood and where a fresh school stepped t stands; stepping on without it moves them (planted)",
			d_ab == 0.0 and d_ac < 1e-6 and moved > 1e-3, {"restart_vs_restart": d_ab, "restart_vs_fresh": d_ac, "planted_move": snappedf(moved, 0.0001)})
	# S23 (fish lever b, 13 Dec 2026): no white fish. PR 327's hero wrasse drew flat white because its far LODs had no coat texture
	# (the GLB was imported before its far atlas arrived, and the importer never relinks). Every school asset shipped (each species'
	# asset and its style candidates) must give every opaque LOD surface a coat texture. Planted: a far surface without one is caught.
	if _want("S23"):
		var CM = load("res://fish/creature_school_mesh.gd")
		var ids := []
		var recs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m31_school/school_species.json")).get("species", {})
		for sp in recs:
			var aid0: String = Species.params(sp).get("asset", "")
			for aid in [aid0, aid0 + "_nemo", aid0 + "_abzu"]:
				if aid != "" and aid != "_nemo" and aid != "_abzu" and CM.available(aid) and not aid in ids: ids.append(aid)
		var white := []
		var surfaces := 0
		var untextured := func(m: ArrayMesh) -> Array:
			var out := []
			for i in m.get_surface_count():
				var sm = m.surface_get_material(i)
				if not (sm is ShaderMaterial): continue
				var am = sm.get_shader_parameter("alpha_mode")
				if am != null and int(am) == 2: continue     # the cornea: a clear hashed shell, no coat
				var og = sm.get_shader_parameter("organ_glow")
				if og is Vector3 and og != Vector3.ZERO: continue      # a light organ shines by itself, it wears no coat (flashlight fish)
				if not (sm.get_shader_parameter("albedo_tex") is Texture2D) or float(sm.get_shader_parameter("use_albedo_tex") if sm.get_shader_parameter("use_albedo_tex") != null else 0.0) < 0.5: out.append(i)
			return out
		for aid in ids:
			var a: Dictionary = CM.load_species(aid)
			for li in a.meshes.size():
				surfaces += (a.meshes[li] as ArrayMesh).get_surface_count()
				for i in untextured.call(a.meshes[li]): white.append("%s LOD%d s%d" % [aid, li, i])
		var caught := false
		if not ids.is_empty():
			var pm: ArrayMesh = (CM.load_species(ids[ids.size() - 1]).meshes[1] as ArrayMesh).duplicate()
			var bad: ShaderMaterial = (pm.surface_get_material(0) as ShaderMaterial).duplicate()
			bad.set_shader_parameter("albedo_tex", null); bad.set_shader_parameter("use_albedo_tex", 0.0); pm.surface_set_material(0, bad)
			caught = untextured.call(pm) == [0]
		_add("S23", "no white fish: every LOD surface of every shipped school asset (and style candidate) draws with its coat texture (cornea excepted); planted untextured far surface caught",
			not ids.is_empty() and white.is_empty() and caught, {"assets": ids, "surfaces": surfaces, "untextured": white, "planted_caught": caught})
	# S10: cost (cloud CPU; the Mac's P-cores are faster)
	# S15: drawn upright: the drawn frame (FishSchool.fish_basis) puts the fish's back up for every heading and pitch up
	# to the species cap, rolls into the turn by no more than the bank cap, and stays right-handed (not mirrored).
	# The headless renderer keeps no MultiMesh transforms, so the frame function itself is checked. Caught upside-down
	# schools (28 Nov).
	if _want("S15"):
		var worst_up := 1.0; var worst_hand := 1.0; var worst_head := 1.0; var roll_ok := true
		for a in 24:
			for pd in [-50.0, -20.0, 0.0, 20.0, 50.0]:
				var yaw := TAU * a / 24.0; var pr := deg_to_rad(pd)
				var fwd := Vector3(cos(pr) * cos(yaw), sin(pr), -cos(pr) * sin(yaw))
				var b0: Basis = FishSchool.fish_basis(fwd, 0.0)
				worst_up = minf(worst_up, b0.y.dot(Vector3.UP) / cos(pr))
				worst_hand = minf(worst_hand, b0.x.cross(b0.y).dot(b0.z))
				worst_head = minf(worst_head, b0.x.dot(fwd))
				# a left turn (positive bank) rolls the back toward the fish's left; the fish's left is -z in the mesh
				var bl: Basis = FishSchool.fish_basis(fwd, 0.3)
				var left: Vector3 = -b0.z
				roll_ok = roll_ok and bl.y.dot(left) > 0.25 and bl.y.dot(b0.y) > cos(0.3) - 1e-3
		_add("S15", "fish drawn upright for every heading and pitch, right-handed (not mirrored), rolling into the turn", worst_up > 0.999 and worst_hand > 0.999 and worst_head > 0.999 and roll_ok,
			{"worst_up": snappedf(worst_up, 0.0001), "handedness": snappedf(worst_hand, 0.0001), "heading": snappedf(worst_head, 0.0001), "roll_into_turn": roll_ok})
	# S30: a stopped clock (pause, photo mode, two pictures of one moment) leaves every drawn fish finite. 0 / 0 in the drawn turn rate
	# took the whole school out of the picture for good (22 Dec, 88,000 warnings in one film)
	if _want("S30"):
		_new_world(); await _settle_physics()
		var s30 := FishSchool.new(); s30.species_id = "trevally"; s30.count = 24; s30.seed_ = 7; s30.home = Vector3(0, -8, 0); s30.tethered = true
		s30.process_mode = Node.PROCESS_MODE_DISABLED; world.add_child(s30)
		for k in 60: s30.advance(1.0 / 60.0); s30.draw_now(0.0, 1.0 / 60.0)
		for k in 3: s30.draw_now(0.0, 0.0)
		s30.advance(1.0 / 60.0); s30.draw_now(0.0, 1.0 / 60.0)
		var bad30 := 0
		for i in 24: if not (is_finite(s30.look_yaw[i]) and is_finite(s30.look_bend[i]) and s30.drawn_heading(i).is_finite()): bad30 += 1
		_add("S30", "a stopped clock leaves every drawn fish in the picture", bad30 == 0, {"not_finite": bad30})
	# S16: no twitching (Gary 28 Nov: "trevally school swims funny, twitching around"). The drawn fish (what the viewer
	# sees: heading, body bend, swim table, amplitude, steady/phrase mode) over 10 s at 60 fps, 120 trevally, drawn raw
	# (the old look) and with the zero-twitch drawing. Measured per fish per frame: turn jerk (change of drawn turn rate,
	# rad/s^2), bend change, swim-speed change; mode flips per fish-minute; and how far the drawn heading trails the sim.
	if _want("S16"):
		var res := {}
		for smooth in [false, true]:
			_new_world(); await _settle_physics()
			# built here, not with _school(): this check draws the export when present (the swim phrase logic is the export's)
			var s := FishSchool.new()
			s.species_id = "trevally"; s.count = 120; s.seed_ = 7; s.home = Vector3(0, -8, 0); s.tethered = true; s.threaded = true
			s.process_mode = Node.PROCESS_MODE_DISABLED; s.smooth_look = smooth
			world.add_child(s)
			var dt := 1.0 / 60.0
			var n: int = s.sim.N
			var prev_w := PackedFloat64Array(); prev_w.resize(n)
			var prev_f := PackedVector3Array(); prev_f.resize(n)
			var prev_b := PackedFloat64Array(); prev_b.resize(n)
			var prev_u := PackedFloat64Array(); prev_u.resize(n)
			var prev_c := PackedByteArray(); prev_c.resize(n)
			var jerk := []; var dbend := []; var du := []; var lag := []; var flips := 0
			var frames := 600
			for fr in frames:
				s.advance(dt)
				if s.threaded: s.sync()
				for i in n:
					var f: Vector3 = s.look_fwd[i]
					if fr >= 2:
						var hp := Vector2(prev_f[i].x, prev_f[i].z); var hf := Vector2(f.x, f.z)
						var w := -hp.angle_to(hf) / dt if hp.length() > 1e-4 and hf.length() > 1e-4 else 0.0
						if fr >= 3:
							jerk.append(absf(w - prev_w[i]) / dt)
							dbend.append(absf(s.look_bend[i] - prev_b[i]))
							du.append(absf(s.look_u[i] - prev_u[i]) / dt)
							if s.look_coast[i] != prev_c[i]: flips += 1
						prev_w[i] = w
						var simf: Vector3 = s.sim.e[i]
						lag.append(rad_to_deg(f.angle_to(simf.normalized())))
					prev_f[i] = f; prev_b[i] = s.look_bend[i]; prev_u[i] = s.look_u[i]; prev_c[i] = s.look_coast[i]
			jerk.sort(); dbend.sort(); du.sort(); lag.sort()
			var q := func(a: Array, p: float) -> float: return a[int(p * (a.size() - 1))] if a.size() > 0 else 0.0
			res["smooth" if smooth else "raw"] = {"turn_jerk_p95": snappedf(q.call(jerk, 0.95), 0.1), "turn_jerk_p50": snappedf(q.call(jerk, 0.5), 0.1),
				"bend_step_p95": snappedf(q.call(dbend, 0.95), 0.0001), "swim_u_rate_p95": snappedf(q.call(du, 0.95), 0.01),
				"mode_flips_per_fish_min": snappedf(flips / float(n) / (frames * dt / 60.0), 0.1), "heading_lag_deg_p95": snappedf(q.call(lag, 0.95), 0.1),
				"export": not s.asset.is_empty()}
			s.queue_free(); await process_frame
		var sm: Dictionary = res.smooth; var rw: Dictionary = res.raw
		var ok: bool = sm.turn_jerk_p95 <= JERK_MAX and sm.bend_step_p95 <= BEND_STEP_MAX and sm.mode_flips_per_fish_min <= FLIPS_MAX and sm.heading_lag_deg_p95 <= LAG_MAX
		_add("S16", "no twitching: drawn turn jerk p95 <= %.0f rad/s^2, bend step p95 <= %.3f, <= %.0f mode flips per fish-minute, drawn heading within %.0f deg of the sim (p95)" % [JERK_MAX, BEND_STEP_MAX, FLIPS_MAX, LAG_MAX], ok, res)
	# S17: no clones (Fable critique 28 Nov: "the school is clones: same size, pose, phase"). 120 trevally (export when
	# present), 6 s at 60 fps, then 30 frames sampled: across the school, drawn size spread (CV), tail-beat phase spread
	# (resultant length of the phases: 1 = all in step, ~0.09 = random for 120 fish), body-bend spread, and how many fish
	# glide at once among those swimming phrases (all or none = in sync). Each fish's own variation on vs off.
	if _want("S17"):
		var res := {}
		for vary in [false, true]:
			_new_world(); await _settle_physics()
			var s := FishSchool.new()
			s.species_id = "trevally"; s.count = 120; s.seed_ = 9; s.home = Vector3(0, -8, 0); s.tethered = true; s.threaded = true
			s.process_mode = Node.PROCESS_MODE_DISABLED; s.vary_look = vary
			world.add_child(s)
			var dt := 1.0 / 60.0
			for fr in 360:
				s.advance(dt)
				if s.threaded: s.sync()
			var n: int = s.sim.N
			var cv_sum := 0.0; var rl_sum := 0.0; var bend_sd_sum := 0.0; var hsd_sum := 0.0; var glide_fr := []
			for fr in 30:
				s.advance(dt)
				if s.threaded: s.sync()
				var m := 0.0; var m2 := 0.0; var cx := 0.0; var cy := 0.0; var bm := 0.0; var bm2 := 0.0
				var coasting := 0; var gliding := 0
				var hx := 0.0; var hz := 0.0; var hs := []
				for i in n:
					var sz: float = s.sim.L[i] * s._p_size[i]
					m += sz; m2 += sz * sz
					cx += cos(s._swim_ph[i]); cy += sin(s._swim_ph[i])
					bm += s.look_bend[i]; bm2 += s.look_bend[i] * s.look_bend[i]
					var dh: Vector3 = s.drawn_heading(i)
					var sf: Vector3 = s.look_fwd[i]
					hs.append(atan2(sf.z * dh.x - sf.x * dh.z, sf.x * dh.x + sf.z * dh.z) + atan2(-sf.z, sf.x))
					if s.look_coast[i] == 1:
						coasting += 1
						if s._bc_k[i] < 0.3: gliding += 1
				m /= n; m2 /= n; bm /= n; bm2 /= n
				cv_sum += sqrt(maxf(m2 - m * m, 0.0)) / m
				rl_sum += Vector2(cx, cy).length() / n
				bend_sd_sum += sqrt(maxf(bm2 - bm * bm, 0.0))
				if coasting >= 10: glide_fr.append(float(gliding) / coasting)
				var c_ := 0.0; var s_ := 0.0
				for h in hs: c_ += cos(h); s_ += sin(h)
				var R: float = Vector2(c_, s_).length() / hs.size()
				hsd_sum += rad_to_deg(sqrt(-2.0 * log(maxf(R, 1e-6))))
			glide_fr.sort()
			res["vary" if vary else "same"] = {"size_cv": snappedf(cv_sum / 30.0, 0.001), "phase_resultant": snappedf(rl_sum / 30.0, 0.001),
				"bend_sd": snappedf(bend_sd_sum / 30.0, 0.001), "heading_sd_deg": snappedf(hsd_sum / 30.0, 0.1), "glide_share_min_max": [snappedf(glide_fr[0], 0.01), snappedf(glide_fr[-1], 0.01)] if glide_fr.size() > 0 else [],
				"export": not s.asset.is_empty()}
			s.queue_free(); await process_frame
		var v: Dictionary = res.vary
		var gl: Array = v.glide_share_min_max
		var sync_ok: bool = gl.is_empty() or gl[1] < 0.9
		_add("S17", "no clones: drawn size CV >= 0.10, tail-beat phases spread (resultant <= 0.3), body bend spread >= 0.2, drawn heading spread >= 12 deg (circular SD), never 90 % of phrase-swimming fish gliding at once", v.heading_sd_deg >= 12.0 and v.size_cv >= 0.10 and v.phase_resultant <= 0.3 and v.bend_sd >= 0.2 and sync_ok, res)
	# S19: shallow water (test level, 28 Nov: "trevally schools sit at or near the waterline in the 4 m lagoon"; Fable:
	# "a flat clump"). 160 trevally at the export's 52 cm in 4 m of water (floor y -20, surface y -16), 40 s: how close
	# fish come to the surface and the floor, and their spacing.
	if _want("S19"):
		_new_world(); await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "trevally"; s.count = 160; s.seed_ = 4; s.home = Vector3(0, -18, 0); s.tethered = true; s.threaded = true
		s.use_asset = false; s.body_m = 0.52113; s.process_mode = Node.PROCESS_MODE_DISABLED
		s.water_y = func(_x, _z, _t): return -16.0
		world.add_child(s)
		var rec := await _run_school(s, 40.0, 1.0 / 30.0)
		var sim = s.sim
		var near_surf := 0; var near_floor := 0; var dmin_s := INF; var dmin_f := INF
		for i in sim.N:
			var wp: Vector3 = sim.world_pos(i)
			dmin_s = minf(dmin_s, -16.0 - wp.y); dmin_f = minf(dmin_f, wp.y + 20.0)
			if -16.0 - wp.y < 0.75: near_surf += 1
			if wp.y + 20.0 < 0.4: near_floor += 1
		var m: Dictionary = sim.metrics()
		var inv := _invariants(rec, sim.p)
		_add("S19", "shallow water (4 m, 52 cm trevally): nobody within 0.75 m of the surface or 0.4 m of the floor, spacing NND >= 0.9 BL (not a flat clump)", near_surf == 0 and near_floor == 0 and m.nnd_med >= 0.9 and inv.S4 and inv.S5,
			{"near_surface": near_surf, "near_floor": near_floor, "min_below_surface_m": snappedf(dmin_s, 0.01), "min_above_floor_m": snappedf(dmin_f, 0.01), "nnd_med_BL": snappedf(m.nnd_med, 0.01), "P": snappedf(m.P, 0.01)})
	# S29 depth stacking (A8, 14 Dec: the lead's critics read the lagoon school as "one flat sheet at one height"). 160 trevally
	# (52 cm) in 2.4 m of water, the lagoon's depth (floor y -20, surface y -17.6), 40 s: the school must use the column
	# (fish y p10-p90 >= 0.3 m, the school's own thickness; the collapsed band pressed every fish to one height: 0.02 m on a flat floor) while nobody comes within
	# 0.3 m of the surface or the floor. Planted fault (band_fit off = the old band) must fail it.
	if _want("S29"):
		var res := {}
		for fit in [true, false]:
			_new_world(); await _settle_physics()
			var s := FishSchool.new()
			s.species_id = "trevally"; s.count = 160; s.seed_ = 4; s.home = Vector3(0, -18.8, 0); s.tethered = true; s.threaded = true
			s.use_asset = false; s.body_m = 0.52113; s.process_mode = Node.PROCESS_MODE_DISABLED
			s.water_y = func(_x, _z, _t): return -17.6
			s.overrides = {"band_fit": fit}
			world.add_child(s)
			var rec := await _run_school(s, 40.0, 1.0 / 30.0)
			var sim = s.sim
			var ys := []
			var near := 0
			for i in sim.N:
				var wp: Vector3 = sim.world_pos(i)
				ys.append(wp.y)
				if -17.6 - wp.y < 0.3 or wp.y + 20.0 < 0.3: near += 1
			ys.sort()
			var th: float = ys[int(0.9 * ys.size())] - ys[int(0.1 * ys.size())]
			var m: Dictionary = sim.metrics()
			var inv := _invariants(rec, sim.p)
			res["fit" if fit else "old"] = {"thick_p10_90_m": snappedf(th, 0.01), "near_edge": near, "y_med": snappedf(ys[ys.size() / 2] + 20.0, 0.01),
				"nnd_med_BL": snappedf(m.nnd_med, 0.01), "ok_inv": inv.S4 and inv.S5}
			s.queue_free(); await process_frame
		var f: Dictionary = res.fit
		var o: Dictionary = res.old
		_add("S29", "depth stacking in the 2.4 m lagoon: the school uses the column (fish y p10-p90 >= 0.3 m), nobody within 0.3 m of surface or floor; the old collapsed band (planted) fails",
			f.thick_p10_90_m >= 0.3 and f.near_edge == 0 and f.ok_inv and not (o.thick_p10_90_m >= 0.3 and o.near_edge == 0), res)
	# S21 lead path (D10, v8 life 13 Dec 2026): 120 juvenile trevally (0.18 m) on a closed 30 m loop round a rock, 60 s: one
	# school (largest group), strung along the path (80 % of fish within 3 m of it: the body cuts the corners a little, as a real
	# school does; long axis / short axis >= 1.5 in plan: not a ball), its centre keeping with the travelling point (median <= 5 m,
	# about the school's own length: the point leads, the body trails), nobody in rock, no explosion or clumping.
	if _want("S21"):
		_new_world()
		_rock(Vector3(0, -17, 0), Vector3(4, 6, 2))
		await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "trevally"; s.count = 120; s.seed_ = 21; s.tethered = true; s.threaded = true
		s.use_asset = false; s.body_m = 0.18; s.curious = 0.0; s.home_radius_m = 5.0; s.lead_frac = 0.1
		var pts := PackedVector3Array([Vector3(-6, -17, -3), Vector3(6, -17, -3), Vector3(8, -17, 0), Vector3(6, -17, 3), Vector3(-6, -17, 3), Vector3(-8, -17, 0)])
		s.path = pts; s.home = pts[0]; s.path_phase_m = 0.0
		s.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(s)
		if fault: s.sim.p.rock_push = 0.0; s.seg_fn = func(_a, _b): return {}
		var dlead := []
		var t_end := 60.0; var t := 0.0
		var rec := {}
		while t < t_end:
			var r := await _run_school(s, 5.0, 1.0 / 30.0)
			for k in ["inside", "nan"]: rec[k] = int(rec.get(k, 0)) + int(r[k])
			rec["max_speed"] = maxf(float(rec.get("max_speed", 0.0)), r.max_speed); rec["nnd_min"] = minf(float(rec.get("nnd_min", INF)), r.nnd_min)
			rec["close_max"] = maxf(float(rec.get("close_max", 0.0)), r.close_max); rec["max_extent"] = maxf(float(rec.get("max_extent", 0.0)), r.max_extent)
			t += 5.0
			var c := Vector3.ZERO
			for i in s.sim.N: c += s.sim.world_pos(i)
			c /= s.sim.N
			dlead.append(c.distance_to(s.sim.origin + s.sim.lead_pt * s.sim.bl))
		var sim = s.sim
		var near_path := 0
		var cc := Vector2.ZERO; var xs := []
		for i in sim.N:
			var wp: Vector3 = sim.world_pos(i)
			var dm := INF
			for q in pts.size():
				dm = minf(dm, Geometry3D.get_closest_point_to_segment(wp, pts[q], pts[(q + 1) % pts.size()]).distance_to(wp))
			if dm <= 3.0: near_path += 1
			xs.append(Vector2(wp.x, wp.z)); cc += Vector2(wp.x, wp.z)
		cc /= sim.N
		var sxx := 0.0; var szz := 0.0; var sxz := 0.0
		for v in xs: var d: Vector2 = v - cc; sxx += d.x * d.x; szz += d.y * d.y; sxz += d.x * d.y
		var tr: float = (sxx + szz) / sim.N; var det: float = (sxx * szz - sxz * sxz) / (sim.N * sim.N)
		var l1: float = tr / 2.0 + sqrt(maxf(tr * tr / 4.0 - det, 0.0)); var l2: float = maxf(tr / 2.0 - sqrt(maxf(tr * tr / 4.0 - det, 0.0)), 1e-9)
		var aspect: float = sqrt(l1 / l2)
		dlead.sort()
		var lg: float = sim.largest_group(3.0)
		var inv := _invariants(rec, sim.p)
		_add("S21", "lead path (D10): 120 juvenile trevally on a 30 m loop round a rock follow it as one strung-out school, none in rock", lg >= 0.85 and near_path >= int(0.8 * sim.N) and aspect >= 1.5 and dlead[dlead.size() / 2] <= 5.0 and rec.inside == 0 and inv.S4 and inv.S5,
			{"largest_group": snappedf(lg, 0.001), "near_path_share": snappedf(float(near_path) / sim.N, 0.01), "plan_aspect": snappedf(aspect, 0.01), "centre_to_lead_median_m": snappedf(dlead[dlead.size() / 2], 0.01), "inside": rec.inside, "nnd_min": snappedf(rec.nnd_min, 0.01)})
	# S22 hero fish (v8 life): one wrasse (count 1) round its home by a rock, tether 0.6 m, 60 s: never farther than 1.5 m from home
	# (V8 brief rule 14: small fish stay within 1.5 m of their host), never in rock, keeps swimming.
	if _want("S22"):
		_new_world()
		_rock(Vector3(0, -19.5, 0), Vector3(1.0, 1.0, 1.0))
		await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "wrasse"; s.count = 1; s.seed_ = 22; s.home = Vector3(1.0, -19.4, 0.0); s.tethered = true; s.threaded = false
		s.use_asset = false; s.home_radius_m = 0.6; s.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(s)
		var dmax := 0.0; var moved := 0.0; var last: Vector3 = s.sim.world_pos(0); var inside := 0
		for f in 1800:
			s.advance(1.0 / 30.0)
			var wp: Vector3 = s.sim.world_pos(0)
			dmax = maxf(dmax, wp.distance_to(s.home)); moved += wp.distance_to(last); last = wp
			if _inside_rock(wp): inside += 1
		_add("S22", "hero fish (count 1, tether 0.6 m): stays within 1.5 m of its home for 60 s, never in rock, keeps swimming", dmax <= 1.5 and inside == 0 and moved > 3.0,
			{"max_from_home_m": snappedf(dmax, 0.01), "swum_m": snappedf(moved, 0.1), "inside": inside})
	# S24 (13 Dec 2026, v8 second species): a sergeant major group (record 'damsel', 20 fish, home 0.8 m) hangs over its coral:
	# 60 s, the group's centre within 1.2 m of home, 90 % of fish within 2 m of home, one group, none in rock, no clumping
	if _want("S24"):
		_new_world()
		_rock(Vector3(0, -19.6, 0), Vector3(1.2, 0.8, 1.2))
		await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "damsel"; s.count = 20; s.seed_ = 24; s.home = Vector3(0.0, -18.6, 0.0); s.tethered = true; s.threaded = false
		s.use_asset = false; s.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(s)
		var cmax := 0.0; var far_share := 0.0; var inside := 0; var nnd_min := INF
		for f in 1800:
			s.advance(1.0 / 30.0)
			if f < 300: continue
			var c := Vector3.ZERO; var far := 0
			for i in s.sim.N:
				var wp: Vector3 = s.sim.world_pos(i); c += wp
				if wp.distance_to(s.home) > 2.0: far += 1
				if _inside_rock(wp): inside += 1
			c /= s.sim.N
			cmax = maxf(cmax, c.distance_to(s.home)); far_share = maxf(far_share, float(far) / s.sim.N)
			if f % 30 == 0:
				for i in s.sim.N:
					for j in range(i + 1, s.sim.N): nnd_min = minf(nnd_min, s.sim.world_pos(i).distance_to(s.sim.world_pos(j)))
		_add("S24", "sergeant major group (damsel, 20 fish, home 0.8 m) hangs over its coral for 60 s: centre within 1.2 m of home, <= 10 % beyond 2 m, none in rock, nobody closer than 0.3 BL", cmax <= 1.2 and far_share <= 0.1 and inside == 0 and nnd_min >= 0.3 * 0.11,
			{"centre_max_m": snappedf(cmax, 0.01), "beyond_2m_share_max": snappedf(far_share, 0.01), "inside": inside, "nnd_min_m": snappedf(nnd_min, 0.001)})
	# S25 (13 Dec 2026): the floor under a fish is the first face BELOW it. A juvenile school (0.2 m) round a home under a table-like
	# plate (2.4 x 0.2 x 2.4 m, its underside 1.2 m over the sand) for 30 s: share of fish-steps pressed against the plate's underside
	# (within 0.15 m below it). Before, the plate's TOP was taken for the floor and the depth band lifted the fish into its underside.
	if _want("S25"):
		_new_world()
		_rock(Vector3(0, -18.7, 0), Vector3(2.4, 0.2, 2.4))       # underside y -18.8 (1.2 m over the sand at -20)
		await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "trevally"; s.count = 40; s.seed_ = 25; s.home = Vector3(0.0, -19.3, 0.0); s.tethered = true; s.threaded = false
		s.use_asset = false; s.body_m = 0.2; s.home_radius_m = 0.6; s.curious = 0.0; s.process_mode = Node.PROCESS_MODE_DISABLED
		world.add_child(s)
		var pressed := 0; var under := 0; var inside := 0
		for f in 900:
			s.advance(1.0 / 30.0)
			if f < 150: continue
			for i in s.sim.N:
				var wp: Vector3 = s.sim.world_pos(i)
				if absf(wp.x) < 1.1 and absf(wp.z) < 1.1:
					under += 1
					if wp.y > -18.95: pressed += 1
				if _inside_rock(wp): inside += 1
		var share: float = float(pressed) / maxf(under, 1)
		_add("S25", "fish under a table plate keep off its underside (the floor is the first face below the fish): <= 5 % of fish-steps under the plate within 0.15 m of it, none in rock",
			share <= 0.05 and inside == 0 and under > 0, {"pressed_share": snappedf(share, 0.001), "fish_steps_under": under, "inside": inside})
	# S26 (13 Dec 2026, A24 critic: "left-tail trevally pitched at random, some near vertical"): drawn pitch in a lagoon school.
	# 160 trevally (record size) tethered in 2.4 m of water (floor -20, surface -17.6), smooth drawing, 40 s: the drawn heading's
	# pitch (with the fish's own pitch offset) stays within the sim's pitch cap plus that offset; reports sim and drawn p99/max.
	if _want("S26"):
		_new_world()
		await _settle_physics()
		var s := FishSchool.new()
		s.species_id = "trevally"; s.count = 160; s.seed_ = 26; s.home = Vector3(0, -18.8, 0); s.tethered = true; s.threaded = false
		s.process_mode = Node.PROCESS_MODE_DISABLED; s.water_y = func(_x: float, _z: float, _t: float) -> float: return -17.6
		world.add_child(s)
		var simp := []; var drp := []
		for fr in 2400:
			s.advance(1.0 / 60.0)
			if fr < 300: continue
			for i in s.sim.N:
				var e: Vector3 = s.sim.e[i]; var d: Vector3 = s.drawn_heading(i)
				simp.append(rad_to_deg(absf(asin(clampf(e.normalized().y, -1.0, 1.0)))))
				drp.append(rad_to_deg(absf(asin(clampf(d.normalized().y, -1.0, 1.0)))))
		simp.sort(); drp.sort()
		var q := func(a: Array, pp: float) -> float: return a[int(pp * (a.size() - 1))]
		var cap: float = float(s.params.pitch_max_deg) + 6.0
		_add("S26", "drawn pitch in a lagoon school within the sim's pitch cap + the fish's own 6 deg offset (no near-vertical fish)", drp[drp.size() - 1] <= cap,
			{"sim_p99": snappedf(q.call(simp, 0.99), 0.1), "sim_max": snappedf(simp[simp.size() - 1], 0.1), "drawn_p99": snappedf(q.call(drp, 0.99), 0.1), "drawn_p999": snappedf(q.call(drp, 0.999), 0.1), "drawn_max": snappedf(drp[drp.size() - 1], 0.1), "cap": cap})
	if _want("S10"):
		_new_world(); await _settle_physics()
		var s := _school("lagoon_baitfish", 120, 2, Vector3(0, -6, 0), true, true)
		var cam := Camera3D.new(); world.add_child(cam); cam.position = Vector3(0, -6, 6)
		var rec := await _run_school(s, 10.0, 1.0 / 60.0)
		# Reported, not gating, unless AO_TIMING_GATE=1 (test audit 28 Nov): on a shared cloud CPU it missed by 2-3 %
		# with no code change. Root: speed belongs to the Mac bench against a stored baseline, not a fixed cloud limit.
		var s10_ok: bool = rec.step_ms <= 6.0 and rec.main_ms_mean <= 0.8 and rec.main_ms_p95 <= 1.5
		if not s10_ok and OS.get_environment("AO_TIMING_GATE") != "1": print("REPORT S10 over its cloud limit (not gating; AO_TIMING_GATE=1 gates)")
		_add("S10", "cost, 120 fish (cloud CPU): worker step <= 6 ms, main thread mean <= 0.8 ms, p95 <= 1.5 ms a frame (reported; gates with AO_TIMING_GATE=1)", s10_ok or OS.get_environment("AO_TIMING_GATE") != "1",
			{"step_ms_mean": snappedf(rec.step_ms, 0.01), "main_ms_mean": snappedf(rec.main_ms_mean, 0.01), "main_ms_p95": snappedf(rec.main_ms_p95, 0.01), "main_ms_max": snappedf(rec.main_ms_max, 0.01), "wait_ms_mean_headless": snappedf(rec.wait_sum / maxf(rec.frames, 1), 0.01)})
	# S28 (fish senses round 3): the occlusion rays on real Jolt. A rock wall between a hovering girl and half the school:
	# the rays find it (some fish hidden, none hidden with the wall gone) and cost <= 0.05 ms a frame on the main thread
	if _want("S28"):
		var res20 := {}
		var main := {"on": [], "off": []}
		for rep in 2:
			for mode in ["on", "off", "nowall"]:
				_new_world()
				if mode != "nowall": _rock(Vector3(5, -8, 0), Vector3(1.0, 8.0, 6.0))      # wall from x 4.5 to 5.5, z -3..3
				await _settle_physics()
				var s := _school("lagoon_baitfish", 120, 2, Vector3(0, -8, 0), true, true)
				s.sim.occ_rays = 0 if mode == "off" else 4
				var gp := Vector3(9, -8, 0)
				var still := func(_tt: float) -> Array: return [{"id": "girl", "pos": gp, "vel": Vector3.ZERO, "radius": 0.25, "axis": Vector3.UP, "half_len": 0.44, "kind": "player"}]
				var rec := await _run_school(s, 6.0, 1.0 / 60.0, still)
				var oc = s.sim._occ.get("girl", PackedByteArray())
				var hidden := 0
				for b in oc: hidden += b
				if mode != "nowall": main[mode].append(rec.main_ms_mean)
				res20["%s_hidden" % mode] = hidden
		var d_ms: float = (main.on[0] + main.on[1] - main.off[0] - main.off[1]) / 2.0
		res20["main_ms_on"] = main.on; res20["main_ms_off"] = main.off; res20["added_ms"] = snappedf(d_ms, 0.001)
		_add("S28", "occlusion rays on Jolt: fish behind the wall are hidden from her, none with no wall; <= 0.05 ms a frame on the main thread",
			res20.on_hidden > 0 and res20.nowall_hidden == 0 and d_ms <= 0.05, res20)
	# monkey runs: random reefs, species, actor paths, frame rates; invariants S3-S5 throughout
	for mrun in range(monkey_from, monkey_from + monkey_runs):
		rng.seed = 1000 + mrun
		_new_world()
		for k in rng.randi_range(4, 14):
			_rock(Vector3(rng.randf_range(-15, 15), rng.randf_range(-19, -8), rng.randf_range(-15, 15)), Vector3(rng.randf_range(1, 5), rng.randf_range(1, 9), rng.randf_range(1, 5)), rng.randf() * TAU)
		await _settle_physics()
		var ids := Species.species_ids()
		var sid: String = ids[rng.randi() % ids.size()]
		var home := Vector3(rng.randf_range(-6, 6), rng.randf_range(-12, -6), rng.randf_range(-6, 6))
		while _inside_rock(home): home.y += 1.0
		var s := _school(sid, rng.randi_range(40, 200), mrun + 1, home, rng.randf() < 0.6, rng.randf() < 0.5)
		var rate: int = [30, 60, 120][rng.randi() % 3]
		var a0 := home + Vector3(rng.randf_range(-8, 8), rng.randf_range(-3, 3), rng.randf_range(-8, 8))
		var av := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.2, 3.0)
		var actor := func(tt: float) -> Array:
			var ph := fmod(tt, 12.0)
			return [{"pos": a0 + av * (ph - 6.0), "vel": av, "radius": 0.25, "axis": av.normalized(), "half_len": 0.55}]
		var rec := await _run_school(s, monkey_secs, 1.0 / rate, actor)
		var inv := _invariants(rec, s.sim.p)
		_add("M%d" % mrun, "monkey %s n=%d %d fps %s" % [sid, s.sim.N, rate, "threaded" if s.threaded else "main"], inv.S3 and inv.S4 and inv.S5,
			{"inside": rec.inside, "max_speed": snappedf(rec.max_speed, 0.01), "nnd_min": snappedf(rec.nnd_min, 0.001), "close_max": rec.close_max, "extent": snappedf(rec.max_extent, 0.1)})
	var all_ok := true
	for r in results: all_ok = all_ok and r.ok
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify({"results": results, "fault": fault}, "  ")); f.close()
	print("M31 schools: %s (%d checks)" % ["ALL PASS" if all_ok else "FAILURES", results.size()])
	quit(0 if all_ok else 1)
