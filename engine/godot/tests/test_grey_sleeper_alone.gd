## Sleeper test 0.1.0 (23 Dec 2026): core/m35_lives/sleeper.gd and the lights on the ledges without a game, on the way of sandboxes/grey_sleeper.
## Run: godot --headless --path . --script res://tests/test_grey_sleeper_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|calm|early|late|follow|rush]
extends SceneTree
const Level := preload("res://blockout/blockout_level.gd")
const Colony := preload("res://blockout/blockout_colony.gd")
const Sleeper := preload("res://core/m35_lives/sleeper.gd")
var o := {"from": 1.0, "secs": 200.0, "hz": 30.0, "who": "none"}
func w(x: float, y: float, z: float) -> Vector3: return Level.world([x, y, z], 0.0)

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	print("RES ", JSON.stringify(_run(Level.load_record("res://sandboxes/grey_sleeper/profile.json")))); quit()

func _run(rec: Dictionary) -> Dictionary:
	var v: Dictionary = rec.visitors.filter(func(q): return q.has("sleeps"))[0]; var route := PackedVector3Array(v.route.map(func(q): return Level.world(q, 0.0))); var B := Sleeper.new(); B.lie(route, int(v.station), v.params, int(o.from))
	var cols: Array = []
	for c in rec.colonies:
		if c.species != v.sleeps.lit_by: continue
		var at := PackedVector3Array(c.at.map(func(q): return Level.world(q, 0.0))); var n = Colony.new(); n.setup("glow", at, at, int(c.seed) + int(o.from), c); cols.append(n)
	var dt := 1.0 / float(o.hz); var rest := w(3, 103, -26.0); var her := w(17, 87, -21.5) if o.who != "none" else Vector3(0, 1e6, 0); var hv := 0.0; var still := -1.0; var moved := -1.0; var full := -1.0; var first := -1.0; var peak := 0.0
	var out_t := -1.0; var head := -1.0; var left := -1.0; var v10 := 0.0; var close := 99.0; var hurry := false; var top := -1.0; var top_d := -1.0; var acc := 0.0; var v0 := Vector3.ZERO; var trust_at := 0.0; var gone := 0.0; var was_away := -1
	for i in int(float(o.secs) / dt):
		var t := i * dt; var goal := her; var sp := 0.0; var leave: bool = B.state == 3
		match o.who:
			"calm": goal = rest; sp = 0.9
			"early": goal = rest if still < 0.0 or t - still < 7.0 else w(17, 87, -21.5); sp = 0.9 if goal == rest else 1.5
			"late": goal = rest if full < 0.0 else w(17, 87, -21.5); sp = 0.9 if goal == rest else 1.5
			"follow": goal = rest if not leave else B.pos + (her - B.pos).normalized() * 3.0; sp = 0.9 if not leave else 1.0
			"rush": goal = B.pos + Vector3(sin(t * 2.0), 0.6, cos(t * 2.0)) * 1.5; sp = 4.0
		var d := goal - her; hv = minf(sp, d.length() * (1.5 if o.who != "rush" else 9.0)); her += d.normalized() * minf(hv * dt, d.length())
		if hv < 0.05 and still < 0.0 and o.who != "none": still = t
		if still >= 0.0 and moved < 0.0 and hv > 0.5 and o.who in ["early", "late"]: moved = t
		var sh := 0.0
		for c in cols: c.sim.step(dt, her, hv); c.settle(dt); sh += c.shine() / cols.size()
		B.seen = sh > 0.5; B.step(dt, her, hv)
		if o.who != "none" and first < 0.0 and sh > 0.02: first = t
		if full < 0.0 and sh > 0.9: full = t
		if o.who == "early": peak = maxf(peak, sh)
		if moved >= 0.0 and out_t < 0.0 and sh < 0.05: out_t = t
		if B.waking > 0.0 and head < 0.0: head = t
		if B.state == 3 and left < 0.0: left = t
		if left >= 0.0 and B.state == 3:
			gone += B.v * dt; hurry = hurry or B.spooked
			if gone < 10.0: v10 = maxf(v10, B.v); close = minf(close, B.pos.distance_to(her))
		if top < 0.0 and B.state == 3 and B.pos.distance_to(w(29.5, 70.8, -14.5)) < 1.0: top = t; top_d = B.pos.distance_to(her)
		was_away = 5 if B.state == 0 else was_away - 1
		if i % maxi(1, int(float(o.hz) / 30.0)) == 0:      # over a thirtieth of a second at every step rate
			if was_away < 0 and v0 != Vector3.ZERO and i > 5: acc = maxf(acc, (B.vel - v0).length() * 30.0)
			v0 = B.vel if B.state != 0 else Vector3.ZERO
	for c in cols: c.free()
	return {"seed": o.from, "who": o.who, "still": still, "first": first - still if first > 0.0 else -1.0, "full": full - still if full > 0.0 else -1.0, "peak": peak, "out": out_t - moved if out_t > 0.0 else -1.0, "head": left - head if left > 0.0 else -1.0,
		"after": left - full if left > 0.0 and full > 0.0 else -1.0, "left": left, "v10": v10, "close": close, "hurry": hurry, "top": top - left if top > 0.0 else -1.0, "top_d": top_d, "acc": acc, "trust": B.trust, "back": B.state}
