## Grotto test 0.1.0 (23 Dec 2026): core/m35_lives/lamps.gd without a game, in the room of sandboxes/grey_grotto.
## Run: godot --headless --path . --script res://tests/test_grey_grotto_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|rush|again|still|warn] [--see 0] [--calls 0]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const Plug := preload("res://blockout/blockout_lamps.gd")
var o := {"from": 1.0, "secs": 180.0, "hz": 30.0, "who": "none", "see": 1.0, "calls": 1.0}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	var rec := Level.load_record("res://sandboxes/grey_grotto/profile.json"); rec.lamps.seed = int(o.from)
	var pl = Plug.new(); pl.setup(rec.lamps, 0.0); print("RES ", JSON.stringify(_run(pl.lamps))); pl.free(); quit()

func _run(L) -> Dictionary:
	L.see = o.see > 0.0; L.calls = o.calls > 0.0
	var dt := 1.0 / float(o.hz); var far := Vector3(0, 1e6, 0); var her := far; var hv := 0.0; var n := int(float(o.secs) / dt); var us := 0; var mid: Vector3 = L.rooms[2][0]
	var low := 0.0; var low_max := 0.0; var nn: Array = []; var meals: Array = []; var had := {}; var out_ := 0.0; var acc := 0.0; var v0: PackedVector3Array = L.vel.duplicate(); var lagged: PackedFloat32Array = L.lag.duplicate()
	var went: Dictionary = {}; var near0 := 0; var first_back := -1.0; var back80 := -1.0; var most_lit := 0; var warn_t := -1.0; var dark_t := -1.0; var still_from := 30.0; var again := 1.0; var face := 0; var face_t := 0.0; var rush_end := 0.0; var b0 := 0; var went_n := 0; var close: Array = []
	for i in n:
		var t := i * dt
		match o.who:
			"rush", "again":            # at 20 s she tears through the room from one end to the other; `again` never stops
				if t >= 20.0 and (o.who == "again" or rush_end == 0.0):
					if her == far:
						her = Vector3(-9, -22, 9); mid = Vector3.ZERO      # right into the thick of them
						var thick := -1
						for a in L.n:
							var c := 0
							for b in L.n: c += int(L.pos[a].distance_to(L.pos[b]) < 2.0)
							if c > thick: thick = c; mid = L.pos[a]
					var goal: Vector3 = mid if o.who == "rush" else L.rooms[int(t / 2.5) % L.rooms.size()][0]; var d := goal - her; hv = 4.0
					if o.who == "rush" and d.length() < 0.3: hv = 0.0; rush_end = t
					else: her += d.normalized() * minf(4.0 * dt, d.length())
			"still": if t >= still_from: her = mid; hv = 0.05
			"warn":
				if t >= 20.0:
					if her == far: her = mid + Vector3(14, 0, 3)
					var c := Vector3.ZERO
					for q in L.pos: c += q / L.n
					hv = 1.8; her += (c - her).normalized() * hv * dt
		var u0 := Time.get_ticks_usec(); L.step(dt, her, hv); us += Time.get_ticks_usec() - u0
		if t > 5.0 and L.open_count() < 3 and o.who == "none": low += dt; low_max = maxf(low_max, low)
		else: low = 0.0
		if i == int(5.0 / dt): b0 = L.blinks
		for k in L.n:
			if L.lag[k] < 1e-6: acc = maxf(acc, (L.vel[k] - v0[k]).length() / maxf(dt, 1.0 / 30.0)); v0[k] = L.vel[k]
		if i % int(o.hz) == 0:
			for q in L.pos: out_ = maxf(out_, L.outside(q))
			if t > 40.0:
				var ds: Array = []
				for a in L.n:
					var m := INF
					for b in L.n: if b != a: m = minf(m, L.pos[a].distance_to(L.pos[b]))
					ds.append(m)
				ds.sort(); nn.append(ds[ds.size() / 2])
		for k in L.clouds.size():                         # how many come to a cloud that one of them has found
			var c: Dictionary = L.clouds[k]; var eat := 0
			for a in L.n: eat += int(L.state[a] == 1 and L._at[a] == k)
			if had.has(k):
				var h: Array = had[k]
				if c.food > h[2] or eat == 0 and t - h[0] > 12.0:      # eaten up, or left
					if h[1] > 0: meals.append(h[1])
					had.erase(k)
				else:
					h[2] = c.food
					if t - h[0] <= 12.0: h[1] = maxi(h[1], eat)
			elif eat > 0: had[k] = [t, eat, c.food]
		if o.who in ["rush", "again"] and t >= 20.0:
			for k in L.n: if L.state[k] == 2 and not went.has(k): went[k] = t
			var lit_n: int = L.n - L.state.count(2)
			if o.who == "again" and t > 26.0: most_lit = maxi(most_lit, went.keys().filter(func(k): return L.state[k] != 2).size())      # of those that went dark
			if rush_end > 0.0:
				if t < rush_end + dt * 1.5: near0 = 0; went_n = went.size(); for k in L.n: near0 += int(L.state[k] != 2 and L.pos[k].distance_to(her) < 6.0)
				elif first_back < 0.0 and lit_n > near0 + int(L.n - went_n - near0): first_back = t - rush_end
				if back80 < 0.0 and t > rush_end + 2.0 and lit_n >= 0.8 * L.n: back80 = t - rush_end
		if o.who == "warn" and t >= 20.0:
			var w := 0
			for k in L.n: w += int(L._warn[k] > 0.5)
			if warn_t < 0.0 and w >= 1: warn_t = t
			if dark_t < 0.0 and L.state.count(2) > 0: dark_t = t
		if o.who == "still" and t > still_from:
			var c := 0
			for k in L.n: c += int(L.state[k] != 2 and L.pos[k].distance_to(her) < 1.6)
			face_t += dt * int(c >= 5)
			if c > face: face = c
	nn.sort(); var wt: Array = went.values(); wt.sort()
	return {"seed": o.from, "who": o.who, "bpm": float(L.blinks - b0) / L.n / (float(o.secs) - 5.0) * 60.0, "low": low_max, "nn": nn[nn.size() / 2] if nn.size() > 0 else -1.0, "meals": meals, "out": out_, "acc": acc, "ms": us / 1000.0 / n,
		"went": wt.size(), "wave": wt[int(0.9 * (wt.size() - 1))] - wt[0] if wt.size() > 1 else -1.0, "left_near": near0, "first_back": first_back, "back80": back80, "most_lit": most_lit, "warn": dark_t - warn_t if dark_t > 0.0 and warn_t > 0.0 else -1.0, "face": face, "face_s": face_t, "trust": L.trust}
