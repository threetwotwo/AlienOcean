## Can a species be told by its movement alone? (fish movement thread, 28 Dec 2026; Gary: "Fish should be able to be identified by its movement alone") One fish of each species swims by the game's
## own school code over a bare floor, all of them on one and the same body, and what a picture of it would show is written down as numbers (speed, turns, tipping, how far tail, side fins and rays
## go and how fast). A clip of 12 seconds is then named by the species whose other clips it lies nearest to. Pass numbers: fish/GAIT.md.
##   godot --headless --fixed-fps 60 --path . --script res://tests/test_gaits.gd -- [--out FILE.json] [--only a,b] [--fault]      --fault: the wrasse moves by the surgeonfish's record (F1 must fail)
extends SceneTree

const School := preload("res://adapters/godot/school_node.gd")
const Journey := preload("res://core/m31_school/journey.gd"); const Gait := preload("res://fish/gait.gd")
const WHO := ["trevally", "wrasse", "clownfish", "snapper", "damsel", "surgeonfish", "hawkfish", "squirrelfish", "triggerfish", "titan_triggerfish", "moorish_idol", "flashlightfish", "glassysweeper", "batfish", "butterflyfish", "foxface", "boxfish", "cowfish"]
const BODY := "acanthurus_triostegus_nemo"
static var AO_OFF := OS.get_environment("AO_GAIT") == "0"
const DT := 1.0 / 48.0; const CLIP := 12.0; const CLIPS := 5
const NAMES := ["speed", "fastest", "standing", "backing", "stops and starts", "turning", "sharpest turn", "rising", "bobbing", "nose", "nose down", "leaning", "swinging nose", "tail swing", "tail beat", "side fins", "their beat", "in turn", "wings", "rays"]
# how fine an eye tells two of them apart (ESTIMATE): less than this is no difference, whatever the numbers say
const FINE := [0.15, 0.4, 0.08, 0.05, 4.0, 0.15, 0.6, 0.06, 0.006, 4.0, 6.0, 4.0, 2.0, 0.012, 0.35, 6.0, 0.35, 0.3, 8.0, 5.0]

var res: Array = []; var bad := 0; var args: PackedStringArray; var rows := {}; var jerk := {}; var halt := {}; var slid := {}; var at := -1; var school = null; var tank: Node3D; var from := 0; var seed_ := 0; var sat := {}; var only: Array = WHO

func ok(id: String, good: bool, say: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", id, say]); res.append({"id": id, "ok": good, "say": say}); bad += int(not good)
func _initialize() -> void:
	args = OS.get_cmdline_user_args(); var k := args.find("--only"); if k >= 0: only = Array(args[k + 1].split(","))
	if args.has("--fault"): Journey.record(BODY); Journey._all["thalassoma_lunare"] = Journey._all["acanthurus_triostegus"]

func _build() -> void:
	var s = School.new(); s.species_id = only[at]; s.wears = BODY; s.count = 1; s.seed_ = 11 + 7 * seed_ + 31 * at; s.threaded = false; s.home_radius_m = 0.0; s.process_mode = Node.PROCESS_MODE_DISABLED; tank = Node3D.new(); root.add_child(tank); root.add_child(s); school = s
	var bl: float = s.sim.bl; s.sim.p.R_home = 6.0; s.sim.p.depth_lo = 0.45; s.sim.p.depth_hi = 1.9; s.sim.x[0] *= 0.3; s.sim.x_prev = s.sim.x.duplicate()
	var g := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = Vector3(80, 1, 80) * bl; g.position = Vector3(0, -1.45 * bl, 0); g.add_child(c); tank.add_child(g); from = Engine.get_physics_frames()

func _process(_d: float) -> bool:
	if school == null:
		at += 1
		if at >= only.size():
			at = 0; seed_ += 1
			if seed_ > 1: _judge(); return true
		_build(); return false
	if Engine.get_physics_frames() < from + 3: return false
	_watch(); school.free(); tank.free(); school = null; return false

static func _q(a: Array, q: float) -> float: var b := a.duplicate(); b.sort(); return b[clampi(int(q * (b.size() - 1)), 0, b.size() - 1)]
static func _mean(a: Array) -> float: return a.reduce(func(x, y): return x + y, 0.0) / a.size()
static func _rms(a: Array) -> float: return sqrt(a.reduce(func(x, y): return x + y * y, 0.0) / a.size())
static func _beats(a: Array, least: float) -> float:      # how often it swings through its middle upward, for a swing worth seeing
	var m := _mean(a); if _rms(a.map(func(x): return x - m)) < least: return 0.0
	var n := 0; for k in range(1, a.size()): n += int(a[k - 1] < m and a[k] >= m)
	return n / (a.size() * DT)

func _watch() -> void:
	var s = school; var bl: float = s.sim.bl; var name_: String = only[at]
	for k in 96: s.advance(DT)
	var p0: Vector3 = s._xf[0].origin / bl; var h0: Vector3 = s._xf[0].basis.x.normalized(); var v0 := 0.0; var dead_ := 0.0
	for c in CLIPS:
		var v := []; var turn := []; var up := []; var y := []; var nose := []; var roll := []; var tail := []; var l := []; var r := []; var w := []; var ray := []; var go := 0; var moving := false; var hd := []; var acc := []
		for k in int(CLIP / DT):
			s.advance(DT); var xf: Transform3D = s._xf[0]; var p := xf.origin / bl; var h := xf.basis.x.normalized(); var f := Vector3(h.x, 0, h.z).normalized(); var step := (p - p0) / DT
			var sp := step.dot(f) if absf(h.y) < 0.9 else 0.0; v.append(sp); up.append(step.y); y.append(p.y); nose.append(rad_to_deg(asin(clampf(h.y, -1, 1)))); turn.append(absf(rad_to_deg(Vector2(h0.x, h0.z).angle_to(Vector2(h.x, h.z)))) / DT / 57.3)
			roll.append(rad_to_deg(asin(clampf(xf.basis.z.normalized().y, -1, 1)))); hd.append(rad_to_deg(atan2(h.z, h.x)))
			tail.append(0.1 * s.look_amp[0] * sin(s._swim_ph[0])); var fins: Color = s.head.fins(0, s.look_v[0], s._swim_ph[0], s.look_bend[0]) if s.head != null else Color(0, 0, 0, 0); l.append(10.0 * fins.r); r.append(10.0 * fins.g)
			w.append(rad_to_deg(s.wing(0))); ray.append(rad_to_deg(s.gait.rays_far(0)) if s.gait != null else 0.0)
			var along := step.dot(h); acc.append(absf(along - v0) / DT if k > 0 or c > 0 else 0.0); if dead_ > 0.0 and absf(along) < 0.15: halt[name_] = maxf(halt.get(name_, 0.0), dead_)
			dead_ = (along - v0) / DT if k > 0 and v0 < -0.3 and absf(along) < 0.15 else 0.0      # (from backing to standing in one step, and it stays there: a dart forward passes zero and goes on)
			v0 = along; p0 = p; h0 = h      # (along its nose, however steep: a nose past 64 degrees used to read as a dead stop)
			if s.gait != null and s.sim.go.seated[0] >= 1.0: sat[name_] = maxf(sat.get(name_, 0.0), absf(p.y + 0.95 - s._belly()))      # (how far its belly is off the floor)
			if not moving and sp > 0.8: moving = true; go += 1
			elif moving and sp < 0.35: moving = false
			# nothing slides: whoever gains speed has fins at work for it
			var gain: float = (s.sim.v[0] - s.look_v[0]) if s.gait != null else 0.0
			if s.gait != null and gain > 0.25 and s.gait._tail[0] < 0.12 and s.gait._on[0] * s.gait._power[0] < 0.2 and s.gait.rays_far(0) < 0.05: slid[name_] = slid.get(name_, 0) + 1
		var fast: Array = []; for k in range(6, hd.size() - 6): fast.append(0.5 * (wrapf(hd[k] - hd[k - 6], -180, 180) + wrapf(hd[k] - hd[k + 6], -180, 180)))
		var ys: Array = []; for k in range(8, y.size() - 8): ys.append(y[k] - 0.5 * (y[k - 8] + y[k + 8]))
		var ml := _mean(l); var mr := _mean(r); var cc := 0.0; var dl := 0.0; var dr := 0.0; for k in l.size(): cc += (l[k] - ml) * (r[k] - mr); dl += (l[k] - ml) ** 2; dr += (r[k] - mr) ** 2
		var still := float(v.filter(func(q): return absf(q) < 0.15).size()) / v.size()
		var one := [_mean(v.map(func(q): return absf(q))), _q(v, 0.97), still, float(v.filter(func(q): return q < -0.06).size()) / v.size(), go * 60.0 / CLIP, _mean(turn), _q(turn, 0.98), _rms(up), _rms(ys), _mean(nose), -_q(nose, 0.05), _q(roll.map(func(q): return absf(q)), 0.9), _rms(fast),
			_rms(tail) * 1.41, _beats(tail, 0.004), _q(l, 0.95) - _q(l, 0.05), maxf(_beats(l, 2.0), _beats(w, 4.0)), 1.0 - cc / sqrt(maxf(dl * dr, 1e-9)) if dl > 30.0 else 0.0, _q(w, 0.95) - _q(w, 0.05), _q(ray, 0.5)]
		if not rows.has(name_): rows[name_] = []
		rows[name_].append(one); jerk[name_] = maxf(jerk.get(name_, 0.0), _q(acc, 0.999))

func _judge() -> void:
	var mean := {}; var sd := {}; var n := NAMES.size()
	for w in rows: mean[w] = []; for j in n: mean[w].append(_mean(rows[w].map(func(q): return q[j])))
	for w in rows: print("%-15s %s" % [w, "  ".join(range(n).map(func(j): return "%s %.2f" % [NAMES[j], mean[w][j]]))])
	var right := 0; var all := 0; var lost := {}
	for w in rows: for c in rows[w].size():      # each clip against every species' other clips
		var best := ""; var near := INF
		for u in rows:
			var far := 0.0; var cs: Array = range(rows[u].size()).filter(func(q): return u != w or q != c)
			for j in n:
				var a: Array = cs.map(func(q): return rows[u][q][j]); var m := _mean(a); var s: float = maxf(_rms(a.map(func(q): return q - m)), FINE[j]); far += minf(((rows[w][c][j] - m) / s) ** 2, 16.0)
			if far < near: near = far; best = u
		all += 1; right += int(best == w); if best != w: lost["%s taken for %s" % [w, best]] = lost.get("%s taken for %s" % [w, best], 0) + 1
	ok("F1", right >= 0.95 * all, "a clip of 12 s names its species by movement alone, all on one body: %d of %d %s" % [right, all, lost if not lost.is_empty() else ""])
	var least := 99; var pair := ""; var ids: Array = rows.keys()
	for a in ids.size(): for b in range(a + 1, ids.size()):
		var d := 0
		for j in n:
			var qa: Array = rows[ids[a]].map(func(q): return q[j]); var qb: Array = rows[ids[b]].map(func(q): return q[j]); var gap: float = maxf(qa.min() - qb.max(), qb.min() - qa.max()); if gap > FINE[j]: d += 1
		if d < least: least = d; pair = "%s and %s" % [ids[a], ids[b]]
	ok("F2", least >= 2 or ids.size() < 2, "every two species differ, in every clip, in at least 2 things an eye can see; the nearest pair, %s: %d" % [pair, least])
	ok("F3", slid.is_empty(), "nobody gains speed with all its fins at rest (frames): %s" % slid)
	var most := 0.0; for w in jerk: most = maxf(most, jerk[w])
	ok("F4", most <= 60.0, "no jump in what is drawn: hardest change of speed %.0f BL/s2, 60 allowed %s" % [most, jerk])
	var dead := 0.0; for w in halt: dead = maxf(dead, halt[w])
	ok("F6", dead <= 25.0, "who backs up slows down before it stops (until 2 Jan 2027 it stood dead within one picture, 58): hardest %.0f BL/s2, 25 allowed %s" % [dead, halt])
	var sits: bool = not "hawkfish" in rows or AO_OFF or float(sat.get("hawkfish", 1.0)) < 0.05
	ok("F5", sits and sat.values().all(func(q): return q < 0.05), "who sits, sits on its belly, neither over the floor nor in it (BL off): %s" % sat)
	# F7: a back spine with a groove lies shut until the fish warns with it, then stands as it was drawn; its soft fins are left as they are (2 Jan 2027, titan triggerfish at her nest)
	var b: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m31_school/gaits.json")).species.balistoides_viridescens.body; var spine := Gait.new(b, {}, 1); var any_ := Color(0.4, 0.4, 0.4, 0.4); var shut := spine.carried(any_, 0.0, 0.0, 0); var stands := spine.carried(any_, 0.0, 1.0, 0)
	ok("F7", is_equal_approx(shut.r, 1.0) and is_zero_approx(stands.r) and is_equal_approx(shut.g, stands.g), "a triggerfish's back spine lies shut until it warns: folded %.2f at rest, %.2f raised" % [shut.r, stands.r])
	var k := args.find("--out"); if k >= 0: FileAccess.open(args[k + 1], FileAccess.WRITE).store_string(JSON.stringify({"results": res, "names": NAMES, "rows": rows}))
	quit(1 if bad > 0 else 0)
