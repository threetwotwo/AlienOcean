## Grey dusk, the animals alone 0.1.0 (22 Dec 2026): the light falls (or rises), the day fish and the night fish do what they do; no game loop.
## Measured by tests/dusk_check.py against sandboxes/grey_dusk/PASS.md. Usage: -- --seed n --hz 60 --who none|still|rush|calmed --sky k --hold hour --follow 0|1 --dawn 1
extends SceneTree

const Level := preload("res://blockout/blockout_level.gd")
const PER_S := 1.0 / 240.0
var o := {"seed": 4, "hz": 60.0, "who": "none", "sky": 1.0, "hold": 0.0, "follow": 1, "dawn": 0, "rays": 0, "mins": 80.0}
var out: Dictionary
var rec: Dictionary
var f := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		var k := a[i].trim_prefix("--"); o[k] = a[i + 1] if k == "who" else float(a[i + 1])
	rec = Level.load_record("res://sandboxes/grey_dusk/profile.json"); rec.shift.seed = int(o.seed); rec.visitors = []
	if int(o.follow) == 0: rec.shift.params.follow = 1.0
	for i in rec.colonies.size(): rec.colonies[i].seed = int(rec.colonies[i].get("seed", 1)) + 1000 * int(o.seed)
	var par := Node3D.new(); root.add_child(par); out = Level.build(par, rec, 2.4)

func _physics_process(_d: float) -> bool:
	f += 1
	if f < 4: return false
	print("RES ", JSON.stringify(_run())); quit(); return true

func _run() -> Dictionary:
	var S = out.plugs.filter(func(n): return n.get("shift") != null)[0].shift; var kd: float = S.kd
	var days: Array = out.plugs.filter(func(n): return n.get("sim") != null and not n.sim.bed.is_empty())
	var dt := 1.0 / float(o.hz); var h0 := 5.35 if int(o.dawn) == 1 else 17.55; var t := 0.0; var rows := []; var her := Vector3(0, 1e6, 0); var hv := 0.0; var us := 0; var n := 0
	var sp := root.world_3d.direct_space_state; var last: PackedVector3Array = S.pos.duplicate(); var v0: PackedVector3Array = S.vel.duplicate()
	var w := {"rock": 0, "acc": 0.0, "acc_scared": 0.0, "near": 1e9, "her": 1e9, "scared": 0}; var close := {}; var next := 0.0; var sky := 1e4; var look := 0.0; var out_rushed := 0
	if int(o.dawn) == 1:                                  # they are out, the day fish asleep
		for i in S.n: S.state[i] = S.FEED; S.pos[i] = S._feed[i]
		for c in days: c.sim.lux = 0.0; for i in c.sim.n: c.sim.out[i] = 0.0
		last = S.pos.duplicate()
	var mouth: Vector3 = S.way[3]; var seat: Vector3 = S.way[4].lerp(S.way[5], 0.3) + (S.way[5] - S.way[4]).cross(Vector3.UP).normalized() * 2.5
	for k in int(float(o.mins) * 4.0 / dt):
		t = k * dt; var h := h0 + t * PER_S
		if t >= look: look = t + 0.1; sky = float(SkyClock.sky_state(72.0 + (h if float(o.hold) <= 0.0 else float(o.hold)), 305.0).total) * float(o.sky)
		match String(o.who):
			"still": her = seat; hv = 0.0
			"rush", "calmed":
				if String(o.who) == "calmed" and (h - 18.0) * 60.0 > 42.0: her = seat; hv = 0.0
				else: her = S.way[1] + Vector3(cos(t * 1.7), 0.15 * sin(t), sin(t * 1.7)) * 1.8; hv = 3.0
		var u0 := Time.get_ticks_usec(); S.step(dt, sky, her, hv); us += Time.get_ticks_usec() - u0; n += 1; w.scared += S.last_scared if S._look == 0.0 else 0
		for c in days: c.sim.lux = sky * exp(-kd * maxf(0.0, S.level - c.sim.middle.y)); c.sim.step(dt, Vector3(0, 1e6, 0), 0.0)
		for i in S.n:
			var ac: float = (S.vel[i] - v0[i]).length() / maxf(dt, S.BEAT); v0[i] = S.vel[i]
			if S._fast[i] > 0.0: w.acc_scared = maxf(w.acc_scared, ac)
			else: w.acc = maxf(w.acc, ac)
			if hv == 0.0 and her.y < 1e5: var d: float = S.pos[i].distance_to(her); w.her = minf(w.her, d); if d < 1.6: close[i] = 1
		if t >= next:
			next += 1.0; var by := {}
			for c in days: by[c.species] = by.get(c.species, []) + [float(Array(c.sim.out).filter(func(x): return x > 0.1).size()) / c.sim.n]
			var row := [snappedf((h - (6.0 if int(o.dawn) == 1 else 18.0)) * 60.0, 0.01)]
			for sp_ in ["chromis", "damselfish", "sergeant"]: row.append(snappedf(by[sp_].reduce(func(a, b): return a + b) / by[sp_].size(), 0.001))
			row.append_array([S.count(S.HANG), S.count(S.DOOR), S.state_past(3) + S.count(S.FEED), S.count(S.BACK)]); rows.append(row)
			if int(o.rays) == 1:
				for i in S.n:
					var r := sp.intersect_ray(PhysicsRayQueryParameters3D.create(last[i], S.pos[i])) if last[i].distance_to(S.pos[i]) > 0.01 else {}
					var g := sp.intersect_ray(PhysicsRayQueryParameters3D.create(S.pos[i], S.pos[i] + Vector3.DOWN * 0.05))
					if not r.is_empty() or not g.is_empty(): w.rock += 1; if w.rock < 9: print("ROCK %.1f %s %s -> %s way %d" % [row[0], S.state[i], last[i], S.pos[i], S._i[i]])
				last = S.pos.duplicate()
	w.close = close.size(); w.ms = us / 1000.0 / n; w.trust = S.trust
	return {"o": o, "n": S.n, "rows": rows, "w": w}
