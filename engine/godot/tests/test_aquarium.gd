## Aquarium sandbox (S1) headless check (sandbox thread, 11 Dec 2026). Builds the sandbox exactly as its scene does
## (sandboxes/aquarium: tank.gd + aquarium_main.make_game) and runs it. Rows (sandboxes/aquarium/PASS.md):
##   AQ1a boots and runs --ticks game ticks (default 3,600) with every school stepping
##   AQ1b (also none inside a walk-through tunnel's tube) no drawn fish (the guarded snapshot) outside the tank's water (box + surface, 2 cm slack) at any tick: the tank's walls and window are the
##        world's own surfaces to the schools (no tank code in the school)
##   AQ1c no NaN, no fish frozen (every school's mean speed > 0.02 m/s over the run)
##   AQ1d the schools read the tank's water, not the lagoon's (their surface is the tank's level)
## --fault nowall plants a known bug: the tank's walls and window lose their collision, so AQ1b must FAIL.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_aquarium.gd -- [--ticks N] [--fault nowall] [--out f.json]
extends SceneTree

const Tank := preload("res://sandboxes/aquarium/tank.gd")
const Main := preload("res://sandboxes/aquarium/aquarium_main.gd")
const Packet := preload("res://core/m01_input/input_packet.gd")

var ticks_want := 3600
var fault := ""
var out_path := ""
var g: GameRoot
var tank: Node3D
var n_ticks := 0
var outside := 0
var first_out := ""
var nan := 0
var start_pos := {}
var travel := {}
var done := false

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		match a[i]:
			"--ticks": ticks_want = int(a[i + 1])
			"--fault": fault = a[i + 1]
			"--out": out_path = a[i + 1]
	Engine.physics_ticks_per_second = 60
	var prof := Main.load_profile("res://sandboxes/aquarium/profile.json")
	tank = Tank.new()
	if fault == "nowall": tank.walls_on = false
	root.add_child(tank); tank.build(prof)
	g = Main.make_game(prof, tank)
	g.use_camera = false
	g.input_source = func(_t): return Packet.new()
	root.add_child(g)
	g.ticked.connect(_check)

func _check(_tick: int) -> void:
	if done: return
	n_ticks += 1
	for si in g.school_nodes.size():
		var s = g.school_nodes[si]
		var wv: WaterVolume = _tank_water(si)   # each school against its own tank (several tanks per gallery)
		var snap: PackedVector3Array = s._cur     # the guarded state the school draws (sim.x is mid-step on its worker)
		for i in snap.size():
			var p: Vector3 = snap[i]
			if not p.is_finite(): nan += 1; continue
			var q := wv.global_transform.affine_inverse() * p
			var h := wv.size * 0.5 + Vector3(0.02, 0.02, 0.02)
			var in_tube := wv.tube.w > 0.5 and Vector2(q.x - wv.tube.x, q.y - wv.tube.y).length() < wv.tube.z - 0.02   # a tunnel is air
			if absf(q.x) > h.x or absf(q.z) > h.z or q.y < -h.y or p.y > wv.level + 0.02 or in_tube:
				outside += 1
				if first_out == "": first_out = "tick %d school %d fish %d at %s" % [n_ticks, si, i, p]
			var k := "%d_%d" % [si, i]
			if start_pos.has(k): travel[k] = travel.get(k, 0.0) + p.distance_to(start_pos[k])
			start_pos[k] = p
	if n_ticks >= ticks_want: _finish()

func _finish() -> void:
	done = true
	var res := []
	res.append({"id": "AQ1a", "ok": n_ticks >= ticks_want and g.school_nodes.size() > 0, "value": n_ticks, "schools": g.school_nodes.size()})
	res.append({"id": "AQ1b", "ok": outside == 0, "value": outside, "first": first_out})
	var slow := 0
	for si in g.school_nodes.size():
		var s = g.school_nodes[si]; var sum := 0.0
		for i in s.sim.N: sum += float(travel.get("%d_%d" % [si, i], 0.0))
		var mean_speed := sum / maxf(float(s.sim.N), 1.0) / (n_ticks / 60.0)
		if mean_speed <= 0.02: slow += 1
		var cen := Vector3.ZERO; var snap: PackedVector3Array = s._cur
		for p in snap: cen += p
		cen /= maxf(float(snap.size()), 1.0)
		var wq := _tank_water(si).global_transform.affine_inverse() * cen
		print("AQ school %d %s: %d fish, mean speed %.3f m/s, centre in tank %s" % [si, s.species_id, s.sim.N, mean_speed, wq])
	res.append({"id": "AQ1c", "ok": nan == 0 and slow == 0, "nan": nan, "frozen_schools": slow})
	var lv := true
	for si in g.school_nodes.size(): lv = lv and absf(float(g.school_nodes[si].water_y.call(0.0, 0.0, 0.0)) - _tank_water(si).level) < 1e-4
	res.append({"id": "AQ1d", "ok": lv, "tank_level": tank.water.level, "lagoon_level": g.world_root.water.level})
	var all_ok := true
	for r in res:
		print(("PASS " if r.ok else "FAIL ") + r.id + " " + JSON.stringify(r))
		all_ok = all_ok and r.ok
	print("AQUARIUM %s ticks %d fault '%s'" % ["GREEN" if all_ok else "RED", n_ticks, fault])
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify({"results": res, "fault": fault})); f.close()
	quit(0 if all_ok else 1)

## The water of the tank a school lives in (profile schools[i].tank; "" = the first tank).
func _tank_water(si: int) -> WaterVolume:
	var id := String(tank.prof.schools[si].get("tank", ""))
	for t in tank.tanks:
		if id == "" or String(t.cfg.id) == id: return t.water
	return tank.water
