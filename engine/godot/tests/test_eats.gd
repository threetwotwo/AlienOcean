## Does each fish eat in its own way, and is there something in its mouth when it bites? (feeding thread, 28 Dec 2026; pass numbers and sources: fish/EATS.md). One fish of each species with an `eats`
## record lives for a minute over a bare floor by the game's own school code; what its mouth, throat, gills and body do in every bite is written down.
##   godot --headless --fixed-fps 60 --path . --script res://tests/test_eats.gd -- [--fault same|air|pump]     pump: a trevally at speed goes on pumping (B3 must fail); same: all bite as the snapper does (E2 must fail); air: no fish swims down to its food (E1 must fail)
extends SceneTree

const School := preload("res://adapters/godot/school_node.gd")
const Journey := preload("res://core/m31_school/journey.gd")
const Species := preload("res://core/m31_school/school_species.gd")
const DT := 1.0 / 48.0; const SECS := 60.0; const FLOOR := -2.0
const NAMES := ["gape (body lengths)", "mouth open (s)", "throat", "gills", "lunge (BL)", "nose turns (deg)", "shakes (deg)", "bites a second in a bout", "nose down (deg)"]
const FINE := [0.012, 0.06, 0.2, 0.2, 0.05, 5.0, 5.0, 0.4, 12.0]      # less than this an eye does not see (ESTIMATE)

var who: Array = []; var at := -1; var s = null; var tank: Node3D; var from := 0; var rows := {}; var bad := 0; var fault := ""; var hits := {}; var deep := {}; var jump := {}; var none := []; var wall := -1; var walls := []; var cliff := {}; var bumps := {}; var balls := []; var bumped := 0.0; var drawn := {}

func ok(id: String, good: bool, say: String) -> void: print("%s %s %s" % ["PASS" if good else "FAIL", id, say]); bad += int(not good)
func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var k := a.find("--fault"); if k >= 0: fault = a[k + 1]
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m31_school/school_species.json")); all = all.get("species", all)
	for n in all: if all[n] is Dictionary and Journey.record(String(all[n].get("asset", ""))).has("eats"): who.append(n)
	for n in Journey._all:
		var r: Dictionary = Journey._all[n]
		if fault == "same" and r.has("eats"): r.eats = r.eats.duplicate(); for q in ["bite", "body", "again", "chew", "reach"]: r.eats[q] = Journey._all.lutjanus_kasmira.eats[q]
		if fault == "air" and r.has("goes"): for q in r.goes.acts: r.goes.acts[q].erase("ground")

func _process(_d: float) -> bool:
	if s == null:
		at += 1
		if at == who.size() and wall < 0: wall = 0; at = 0; who = walls      # once more, over deep water before a rock face
		if at == who.size() and wall == 0: wall = 1; at = 0      # ... and over corals: round knobs of all sizes, up and down by more than its length
		if at >= who.size(): _judge(); return true
		s = School.new(); s.species_id = who[at]; s.count = 1; s.seed_ = 5; s.threaded = false; s.home_radius_m = 0.0; s.near_px = 1.0; s.process_mode = Node.PROCESS_MODE_DISABLED; tank = Node3D.new(); root.add_child(tank); root.add_child(s); var bl: float = s.sim.bl; s.sim.p.R_home = 3.0 if wall < 0 else 1.5
		var g := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = Vector3(80, 1, 80) * bl; g.position = Vector3(0, FLOOR - 0.5, 0) * bl if wall < 0 else Vector3(1.4, 0, 0) * bl; g.scale = Vector3.ONE; (c.shape as BoxShape3D).size = Vector3(80, 1, 80) * bl if wall < 0 else Vector3(1, 80, 80) * bl; g.add_child(c); tank.add_child(g)
		if wall == 1: g.position = Vector3(0, FLOOR - 1.0, 0) * bl; (c.shape as BoxShape3D).size = Vector3(80, 1, 80) * bl; _corals(g, bl)
		from = Engine.get_physics_frames(); return false
	if Engine.get_physics_frames() < from + 3: return false
	if wall < 0: _watch()
	elif wall == 0: _face()
	else: _knobs()
	s.free(); tank.free(); s = null; return false

func _watch() -> void:
	var n: String = who[at]; var bl: float = s.sim.bl; var e = s.eats; var all := []; var b := {}; var was := 0; var last := Vector3.INF; var ends := []; s.head.hold_acts(); deep[n] = 0.0; jump[n] = 0.0; var gape: float = s.head.mouth(Color(1, 0, 0, 0)).z
	for f in int(SECS / DT):
		s.advance(DT); var x0: Transform3D = s._xf[0]; var x: Transform3D = e.pose(0, x0); var d: Color = s.head.now(0); var m: Vector3 = s.head.mouth(d); var p := x * Vector3(m.x, m.y, 0.0)
		if last != Vector3.INF: jump[n] = maxf(jump[n], (p - last).length() / bl / DT)
		last = p
		if e.bites > was: was = e.bites; b = {"t": f * DT, "gape": 0.0, "open": 0.0, "throat": 0.0, "gills": 0.0, "lunge": 0.0, "nose": 0.0, "yaw": 0.0, "off": INF, "down": -rad_to_deg(asin(x0.basis.x.normalized().y))}; all.append(b)
		if b.is_empty() or not e.busy(0): continue
		b.gape = maxf(b.gape, d.r * gape); b.open += DT if d.r > 0.3 else 0.0; b.throat = maxf(b.throat, d.g); b.gills = maxf(b.gills, d.b); b.lunge = maxf(b.lunge, absf((x * e._lips - x0 * e._lips).length()) / bl)
		var q := x0.basis.orthonormalized().inverse() * x.basis.orthonormalized(); b.nose = maxf(b.nose, absf(rad_to_deg(asin(clampf(q.x.y, -1, 1))))); b.yaw = maxf(b.yaw, absf(rad_to_deg(atan2(q.x.z, q.x.x))))
		if e.rec.has("blows") and e.at.has(0): b.off = minf(b.off, maxf(_beside(e.at[0].p, p, x.basis.x.normalized()), p.distance_to(e.at[0].p) - e.reach * bl) / bl)      # (it blows: its jet goes the way its mouth points and strikes the ground within reach)
		elif e.solid: b.off = minf(b.off, absf(p.y / bl - FLOOR))
		if e.solid: deep[n] = maxf(deep[n], FLOOR - p.y / bl)
		elif d.r > 0.5 and e.at.has(0): b.off = minf(b.off, p.distance_to(e.at[0].p) / bl)      # (a speck: how near the open mouth comes to it)
	if e.takes == "rock": walls.append(n)
	if e.bites > 0: drawn[n] = float(s.suction.seen_to) / e.bites if s.suction != null else 0.0
	hits[n] = all.map(func(q): return q.off)
	if all.is_empty(): none.append(n); return
	var gaps := []; for k in range(1, all.size()): if all[k].t - all[k - 1].t < 2.6: gaps.append(all[k].t - all[k - 1].t)
	var mid := func(key: String) -> float: var v := all.map(func(q): return q[key]); v.sort(); return v[v.size() / 2]
	gaps.sort(); rows[n] = [mid.call("gape"), mid.call("open"), mid.call("throat"), mid.call("gills"), mid.call("lunge"), mid.call("nose"), mid.call("yaw"), 1.0 / gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0, mid.call("down")]
	print("%-14s bites %3d  " % [n, all.size()], "  ".join(range(NAMES.size()).map(func(k): return "%s %.2f" % [NAMES[k], rows[n][k]])))

static func _beside(q: Vector3, from_: Vector3, way: Vector3) -> float: var d := q - from_; return (d - way * d.dot(way)).length()

## Before a rock face, no floor in reach: what eats off rock swims up to it and bites it.
func _face() -> void:
	var n: String = who[at]; var bl: float = s.sim.bl; var e = s.eats; var off := []; var was := 0; var best := INF; var sunk := 0.0; s.head.hold_acts()
	for f in int(SECS / DT):
		s.advance(DT); var m: Vector3 = s.head.mouth(s.head.now(0)); var x: Transform3D = e.pose(0, s._xf[0]); var p := x * Vector3(m.x, m.y, 0.0); sunk = minf(sunk, x.origin.y / bl)
		if e.bites > was: was = e.bites; off.append(best); best = INF
		if e.busy(0): best = minf(best, absf(p.x / bl - 0.9))
	off.append(best); off.remove_at(0) if not off.is_empty() else null
	cliff[n] = [e.bites, snappedf(off.max(), 0.001) if e.bites > 0 else INF, snappedf(sunk, 0.1)]

func _corals(g: StaticBody3D, bl: float) -> void:
	balls.clear(); var rng := RandomNumberGenerator.new(); rng.seed = int(OS.get_environment("SD")) if OS.has_environment("SD") else 3
	for k in 260:
		var c := CollisionShape3D.new(); var b := SphereShape3D.new(); b.radius = rng.randf_range(0.12, 0.45) * bl; c.shape = b; balls.append(c); c.position = Vector3(rng.randf_range(-3.5, 3.5), 0.5 + rng.randf_range(0.0, 2.0), rng.randf_range(-3.5, 3.5)) * bl; g.add_child(c)

## Over corals: it still finds its bites, and nothing it meets turns it about faster than a calm fish turns.
func _knobs() -> void:
	var was := Vector3.INF; var most := 0.0; var bl: float = s.sim.bl; var inside := 0; s.head.hold_acts(); s._spawn_outside_rock()      # (the corals can be felt only now)
	for f in int(SECS / DT):
		s.advance(DT); var fwd: Vector3 = s._xf[0].basis.x.normalized()
		if was != Vector3.INF: most = maxf(most, rad_to_deg(was.angle_to(fwd)) / DT)
		was = fwd
		var x: Transform3D = s.eats.pose(0, s._xf[0]); var into := 0.0
		for q: CollisionShape3D in balls: for at_ in [0.44, 0.3]: into = maxf(into, (q.shape as SphereShape3D).radius - q.global_position.distance_to(x * Vector3(at_, 0, 0)))
		inside += int(into > 0.06 * bl)
	bumps[who[at]] = [s.eats.bites, roundf(most), snappedf(100.0 * inside / (SECS / DT), 0.1)]
	var sim = s.sim; sim.s[0] = 0.0; sim.e[0] = Vector3.RIGHT; sim._swept[0] = 1; var once := [true]      # (it bumps into a slope: the guard puts it back outside and must not stand it on its tail in one step)
	sim.guard(func(a: Vector3, _b: Vector3) -> Dictionary: var h := {"point": a, "normal": Vector3(-1, 1, 0).normalized()} if once[0] else {}; once[0] = false; return h)
	bumped = maxf(bumped, rad_to_deg(Vector3.RIGHT.angle_to(sim.e[0])) / sim.dt)

func _judge() -> void:
	var off := {}; for n in hits: for q in hits[n]: if q > 0.03: off[n] = maxf(off.get(n, 0.0), q)
	ok("E1", not rows.is_empty() and off.is_empty() and none.is_empty(), "every bite meets its food, ground or speck (0.03 body lengths), and every species eats within a minute; off: %s, never: %s" % [off, none])
	var worst := 99; var pair := ""
	for a in rows: for b in rows:
		if a >= b: continue
		var k := 0; for q in NAMES.size(): k += int(absf(rows[a][q] - rows[b][q]) > FINE[q])
		if k < worst: worst = k; pair = "%s and %s" % [a, b]
	ok("E2", worst >= 3, "every two species bite differently in at least 3 things an eye can see; the nearest pair, %s: %d" % [pair, worst])
	var d := 0.0; for n in deep: d = maxf(d, deep[n])
	ok("E3", d < 0.03, "no mouth goes into the ground (0.03 body lengths): %.3f %s" % [d, deep])
	ok("E5", not cliff.is_empty() and cliff.values().all(func(q): return q[0] >= 3 and q[1] < 0.03 and q[2] > -3.0), "before a rock face over deep water: at least 3 bites in a minute, on the face (0.03 body lengths), and it does not sink past it (3): %s" % cliff)
	ok("E6", not bumps.is_empty() and bumps.values().all(func(q): return q[0] >= 3 and q[1] <= 500.0 and q[2] <= 4.0) and bumped <= 500.0, "over corals: at least 3 bites in a minute, its head inside a coral for at most 4 %% of the time, and it never turns faster than 500 degrees a second, not even when it bumps into a slope (%.0f): %s" % [bumped, bumps])
	ok("E8", not drawn.is_empty() and drawn.values().min() > 0.95, "every bite is seen to draw its water and lift its sand, however quick the next one comes (share of its bites, 0.95): %s" % drawn)
	var j := 0.0; for n in jump: j = maxf(j, jump[n])
	ok("E4", j < 9.0, "no mouth jumps: fastest %.1f body lengths a second, 9 allowed %s" % [j, jump])
	var su = load("res://fish/suction.gd").new(); var cl = su.Cloud.new(); su._bite_node(0); su.add_child(cl); SeaFloorMap.mark_mover(su); var stray := 0
	for q: Node in su.get_children(): stray |= (q as GeometryInstance3D).layers & ~SeaFloorMap.EYE_ONLY
	ok("E7", stray == 0, "grains and dust are drawn for the eye alone, not into the maps of shade and of the floor (else each bite puts the ground in the shade); other layers: %d" % stray); su.free()
	_breaths()
	quit(0 if bad == 0 else 1)

## How each breathes at rest, read off what is drawn for ten seconds.
func _breaths() -> void:
	const FELT := [0.12, 0.05, 0.12, 0.08, 0.08]      # what an eye tells apart (ESTIMATE): pace as a share of itself, mouth, throat, covers, how much of a breath is stillness
	var got := {}; var wide := 0.0; var shut := 9.0; var ram := {}; var rams := Journey._all.keys().filter(func(q): return Journey._all[q].has("breath") and Journey._all[q].breath.has("ram"))
	for n in Journey._all:
		if not Journey._all[n].has("breath"): continue
		var id := ""; var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://core/m31_school/school_species.json")); all = all.get("species", all)
		for k in all: if all[k] is Dictionary and String(all[k].get("asset", "")).begins_with(n): id = k
		var f = School.new(); f.species_id = id if id != "" else "snapper"; f.count = 1; f.threaded = false; f.process_mode = Node.PROCESS_MODE_DISABLED; root.add_child(f); var h = f.head; h.hold_acts(); h._go[0] = 0.0; h._rate[0] = 1.0
		if id == "": h.breathes(Journey._all[n].breath)      # (its movement is written down before its school is: another fish breathes for it)
		if fault == "same": h.breathes(Journey._all.lutjanus_kasmira.breath)
		if fault == "pump" and h.air.ram[0] < INF: h.air.ram = [8.0, 9.0]
		var top := Color(0, 0, 0, 0); var still := 0; var ups := 0; var was := 0.0
		for q in 480:
			h.advance(DT); var c: Color = h.now(0); top = Color(maxf(top.r, c.r), maxf(top.g, c.g), maxf(top.b, c.b), 0); shut = minf(shut, c.r); still += int(c.g < 0.02); ups += int(c.g >= 0.02 and was < 0.02); was = c.g
		wide = maxf(wide, top.b); got[n] = [ups / 10.0, top.r, top.g, top.b, still / 480.0]
		if h.air.ram[0] < INF:
			h._go[0] = 1.4; var lo := 9.0; var hi := 0.0
			for q in 96: h.advance(DT); lo = minf(lo, h.now(0).r); hi = maxf(hi, h.now(0).r)
			ram[n] = [lo, hi, float(Journey._all[n].breath.ajar)]
		f.free()
	var least := 99; var pair := ""
	for a in got: for b in got:
		if a >= b: continue
		var k := int(absf(got[a][0] / got[b][0] - 1.0) > FELT[0]); for q in range(1, 5): k += int(absf(got[a][q] - got[b][q]) > FELT[q])
		if k < least: least = k; pair = "%s and %s" % [a, b]
	ok("B1", got.size() == Journey._all.size() and least >= 1, "%d fish breathe, no two alike to the eye; the nearest pair, %s, differ in %d things" % [got.size(), pair, least])
	ok("B2", wide < 0.5 and shut > 0.03, "gill covers of a calm fish stay under the opening at which the dark behind them shows (0.5): %.2f; no mouth is shut tight: %.2f" % [wide, shut])
	# how far open is the species' own: the bluefin gapes (.34); a bigeye's lips stand a crack apart, as in Gary's photo of their school (28 Dec 2026)
	ok("B3", rams.has("caranx_melampygus") and rams.all(func(q): return ram.has(q) and ram[q][1] - ram[q][0] < 0.02 and absf(ram[q][0] - ram[q][2]) < 0.02 and ram[q][0] > 0.03) and ram.caranx_melampygus[0] > 0.3, "at speed every fish that lets the water run through (`ram`) pumps no more and holds its mouth as far open as its record says, never shut tight, the bluefin trevally wide (0.3): %s" % [ram])
