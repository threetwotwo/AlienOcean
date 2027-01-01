## Cave noon test 0.1.0 (25 Dec 2026): the sharks of the First Cave by day (core/m35_lives/heap.gd) in the real rock with the real sun, without a game. Measured by tests/noon_check.py.
## Run: godot --headless --path . --script res://tests/test_cave_noon_alone.gd -- [--runs "seed who hz sun touch night;..."] [--log 1]     who: none | rest (she hangs still beside the bed) | rush
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const HeapPlug := preload("res://blockout/blockout_heap.gd")
var o := {"runs": "1 none 30 1 1 0", "log": 0.0, "secs": 420.0, "hold": 0.0, "place": ""}
var place := {"rec": "res://sandboxes/cave_noon/profile.json", "light": "res://world_dress/light/canyons.json", "spot": [28.3, -21.6, -17.7], "rush": [[36.0, -22.8, -16.0], [25.5, -20.6, -18.4]]}      # --place FILE: another cave (record, light, the sharks' own file, where she hangs, where she rushes from and to)
func w(p: Array) -> Vector3: return Vector3(p[0], p[2], -p[1])

func _initialize() -> void: call_deferred("go")
func go() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] in ["--runs", "--place"] else float(a[i + 1])
	if o.place != "": place = JSON.parse_string(FileAccess.get_file_as_string(o.place))
	var rec := Level.load_record(place.rec); var heap: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(place.heap)) if place.has("heap") else rec.heap; rec.hour = float(place.get("hour", rec.hour)); if place.has("hour"): rec.hours_per_second = 0.0
	rec.erase("light_grid"); if o.hold > 0.0: rec.hour = o.hold      # --hold 14.6: the Canyons' own hour
	for k in ["colonies", "visitors", "schools", "items", "forest", "place", "doors", "light", "heap"]: rec.erase(k)
	var r := Node3D.new(); root.add_child(r); var out := Level.build(r, rec, 0.0); for i in 3: await physics_frame
	for q: String in String(o.runs).split(";"):
		var c := q.split(" "); var h := heap.duplicate(true); h.seed = int(c[0]); if c[1] == "none": h.params.waits_m = 0.0      # (nobody comes: they would wait for ever)
		var pl = HeapPlug.new(); pl.setup(h, 0.0, out.height); r.add_child(pl); pl.set_process(false); pl.feel_walls()
		print("RES ", JSON.stringify(_run(pl, rec, c, r.get_world_3d().direct_space_state))); pl.free()
	quit()

func _run(pl, rec: Dictionary, c: PackedStringArray, sp) -> Dictionary:
	var H = pl.heap; var who := c[1]; var dt := 1.0 / float(c[2]); var sun := c[3] == "1"; H.touch = c[4] == "1"; var night := c[5] == "1"
	var rng := RandomNumberGenerator.new(); rng.seed = 100 + int(c[0]); var vary := 0.0 if int(c[0]) == 1 else 1.0      # run 1 is the level as it stands; the others stand up to 3 minutes of the day earlier or later, and she hangs up to 0.7 m elsewhere
	var her := Vector3(0, 1e6, 0); var hv := 0.0; var hour: float = rec.hour + vary * rng.randf_range(-0.05, 0.05); var spot := w(place.spot) + vary * Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.4, 0.5), rng.randf_range(-0.7, 0.7)); var turn := float(JSON.parse_string(FileAccess.get_file_as_string(place.light)).sun.turn)
	var ss := SphereShape3D.new(); ss.radius = 0.22; var qs := PhysicsShapeQueryParameters3D.new(); qs.shape = ss; qs.collision_mask = 1; var rock := 0; var n_rock := 0; var at := []; var n := int(float(o.secs) / dt); var every := maxi(1, int(round(float(c[2]) / 30.0)))
	var vel := {}; var jump := 0.0; var near := {}; var near_at := {}; var touch_ := 1e6; var us := 0; var woke := {}; var gone := -1.0; var back := -1.0; var beds := {}; var fold := 0.0; var folds := {}; var fold_at := ""; var close_ := 1e6; var bed0: Vector3 = H.sharks[0].bed; if sun: H.lit = pl.lit_at
	var lain := 0; var sunny := 0; var bent := 0.0; var high := 0.0
	for s in H.sharks: near[s.name] = 1e6; vel[s] = Vector3.ZERO
	for i in n:
		var t := i * dt; hv = 0.0
		if i % (15 * every) == 0: var up: Vector3 = WorldRoot.to_godot(SkyClock.sky_state(hour + t * float(rec.hours_per_second), turn).sun.dir); pl._to_sun = WaterOptics.refract_sun(up)
		match who:
			"rest": her = spot
			"rush":
				if t >= 20.0: if her.y > 1e5: her = w(place.rush[0])
				if t >= 20.0 and t < 27.0: var d: Vector3 = w(place.rush[1]) - her; hv = 3.4 if d.length() > 0.3 else 0.0; her += d.limit_length(hv * dt)
		var u0 := Time.get_ticks_usec(); H.step(dt, 0.2 if night else 4e4, her, hv); us += Time.get_ticks_usec() - u0
		for s in H.sharks:
			if s.state != H.FLEE and s.body.pos.distance_to(her) < near[s.name]: near[s.name] = s.body.pos.distance_to(her); near_at[s.name] = "%s %.0f" % [H.DOING[s.state], t]
			if sun and i % (every * 30) == 0 and s.state == H.SLEEP and s.set_ == 1:      # in the shade bed: how much of its back lies in the sun, and how far it is bent from head to tail
				var h0: Vector3 = s.body.back(0.0) - s.body.back(s.length * 0.2); var h1: Vector3 = s.body.back(s.length * 0.6) - s.body.back(s.length * 0.85); if t - s.t > 0.0 and s.t > 4.0 and h0.length() > 0.02 and h1.length() > 0.02: bent = maxf(bent, rad_to_deg(h0.angle_to(h1)))
				if s.t > 10.0:      # and how far the middle of its back hangs over the sand, more than its nose does
					var over_: float = H._lie(s).y - pl.floor_at(s.bed.x, s.bed.z)
					for b in [0.3, 0.5, 0.8]: var bq: Vector3 = s.body.back(s.length * b); high = maxf(high, absf(bq.y - pl.floor_at(bq.x, bq.z) - over_))
				for b in [0.1, 0.3, 0.5, 0.7]: lain += 1; sunny += int(pl.lit_at(s.body.back(s.length * b) + Vector3.UP * 0.35) > 0.5)
			if i % every == 0:
				if i > every and s.state != H.FLEE: jump = maxf(jump, (s.body.vel - vel[s]).length())
				vel[s] = s.body.vel
			if i % every == 0 and s.state in [H.ROUND, H.LOOK, H.SETTLE]:      # how far its nose has turned from the way it lay half a body back, degrees
				var x0: Vector3 = s.body.back(0.0) - s.body.back(s.length * 0.2); var x1: Vector3 = s.body.back(s.length * 0.4) - s.body.back(s.length * 0.6)
				if x0.length() > 0.02 and x1.length() > 0.02: var f_ := rad_to_deg(x0.angle_to(x1)); folds[H.DOING[s.state].substr(0, 8)] = maxf(folds.get(H.DOING[s.state].substr(0, 8), 0.0), snappedf(f_, 1.0)); if f_ > fold: fold = f_; fold_at = "%s %s %.1f" % [s.name, H.DOING[s.state], t]
			if i % (every * 8) == 0 and not H.in_bed(s) and s.state != H.SETTLE:
				for b in [0.0, 0.4]:
					n_rock += 1; qs.transform.origin = s.body.back(s.length * b) + Vector3.UP * 0.05
					if not sp.intersect_shape(qs, 1).is_empty(): rock += 1; at.append([snappedf(t, 0.1), H.DOING[s.state], b, snappedf(s.body.pos.x, 0.1), snappedf(-s.body.pos.z, 0.1), snappedf(s.body.pos.y, 0.1)])
		if o.log > 0.0 and i % int(float(c[2]) * float(o.log)) == 0: print("%5.1f h%.2f %s" % [t, hour + t * float(rec.hours_per_second), "  ".join(H.sharks.map(func(s): return "%s:%s gl%.2f tr%.2f v%.2f %s" % [s.name.substr(4, 5), H.DOING[s.state].substr(0, 14), s.glare, s.trust, s.body.speed, Vector3(s.body.pos.x, -s.body.pos.z, s.body.pos.y).snapped(Vector3.ONE * 0.1)]))])
		if who == "rush" and gone < 0.0 and t > 20.0 and H.sharks.all(func(s): return s.body.pos.distance_to(bed0) > 3.0): gone = t - 20.0
		if gone >= 0.0 and back < 0.0 and H.sharks.any(func(s): return s.state == H.SLEEP): back = t - 20.0
	var lie: Array = H.sharks.map(func(s): return [H.DOING[s.state], s.set_, snappedf(Vector2(s.body.pos.x - s.bed.x, s.body.pos.z - s.bed.z).length(), 0.01), pl.lit_at(s.body.pos + Vector3.UP * 0.15)])
	return {"run": " ".join(c), "dark_beds": range(H.beds.size()).filter(func(k): return H._dark(k)).size(), "events": H.events, "near": near, "near_at": near_at, "jump": jump, "fold": fold, "fold_at": fold_at, "folds": folds, "rock": float(rock) / maxi(n_rock, 1), "rock_at": at.slice(0, 8), "gone": gone, "back": back, "lie": lie, "bent": bent, "high": high, "sunny": float(sunny) / maxi(lain, 1), "ms": us / 1000.0 / n}
