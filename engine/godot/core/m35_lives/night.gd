## M35 Lives, the night 0.1.0 (ecosystem thread, 23 Dec 2026): the eel that keeps to its hole by day goes from coral to coral and smells for
## sleepers. Parrotfish sleep in a bubble of slime they spin (cocoon 0..1), and a finished one keeps their smell in. One kind has none.
## Nothing here is a scene: a sleeper gives off smell (scent.gd) by how much of its bubble is missing, the current carries it, the eel
## follows it with the nose it has by day (lives.gd "trail"); found or startled, the sleeper flees to another bed and lies there open until
## it has spun a new one. She wakes them by moving fast close by.
## Real: under an hour to spin one, and it keeps parasites off (Grutter et al. 2010); eels ate species with a bubble less often (Winn & Bardach
## 1959; that it hides the smell was never properly tested). Our guesses: every number; our choice: the sleeper always gets away.
## Engine-free, its own seed. Record: lives.json "night". Place record "night": {beds: [{p, face, out}], nodes: [{p, out}], sleepers: [{bed, cocoon, bare}]}
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")

var L                                    # the Lives
var p := {}
var rng := RandomNumberGenerator.new()
var beds: Array = []
var nodes: Array = []                    # places the eel looks at on its round: the foot of a coral, a hole where something may sleep
var sleepers: Array = []                 # Lives.Animal, sp "parrotfish"
var smells := 1.0                        # 0 in a test: the sleepers smell of nothing
var by := {}                             # eel -> the sleeper beside it now
var count := {"finds": 0, "passes": 0, "wakes": 0}
var _seen := {}                          # node -> when the eel was last there
var _node = null
var _out_t := 0.0
var _puff := 0.0

func setup(lives, place: Dictionary, seed_: int) -> void:
	L = lives; p = L.rec.night; rng.seed = seed_ + 977; beds = place.beds; nodes = place.nodes
	for q in place.sleepers:
		var a = L.Animal.new(); a.sp = "parrotfish"; a.id = "parrotfish_%d" % sleepers.size(); a.p = Wariness.DEFAULTS.duplicate(); a.p.merge(p.sleeper, true)
		a.p.label = p.bare_label if q.get("bare", false) else a.p.label
		a.body = Body.new(); a.body.turn = 3.0; a.body.half = 0.13; a.body.trail_len = 0.6; a.set_meta("bare", q.get("bare", false)); a.set_meta("cocoon", float(q.get("cocoon", 0.0)))
		_lie(a, beds[int(q.bed)]); a.body.place(a.home, a.home_face); a.state = "sleep"; a.wait = rng.randf() * TAU; sleepers.append(a)

func cocoon(a) -> float: return a.get_meta("cocoon")
func bare(a) -> bool: return a.get_meta("bare")
## How much of its smell gets out: a hole in the bubble lets most of it through, so it only helps once it is nearly shut.
func leaks(a) -> float: return smells * (1.0 if a.state != "sleep" else (0.7 if bare(a) else 1.0 - 0.99 * smoothstep(0.35, 1.0, cocoon(a))))
func _lie(a, b: Dictionary) -> void: a.at = b; a.home = b.p; a.home_face = b.face

func step(dt: float, told: float) -> void:
	_puff += told; var puff := _puff >= 1.0
	if puff: _puff -= 1.0
	for a in sleepers:
		a.t += dt; a.look_at = null
		var d: float = a.body.pos.distance_to(L.her)
		match a.state:
			"sleep":
				a.doing = "asleep without a bubble" if bare(a) else "asleep in its bubble" if cocoon(a) > 0.97 else "spinning its bubble"
				if not bare(a): a.set_meta("cocoon", minf(1.0, cocoon(a) + dt / float(p.spin_s)))
				a.gape = 0.35 + 0.35 * sin(L.t * 1.6 + a.wait) if not bare(a) and cocoon(a) < 0.97 else 0.12 + 0.10 * sin(L.t * 1.1 + a.wait)      # it spins through its mouth
				var reach: float = Wariness.reach(L.her_v, 0.0, a.p); a.spooked = d < reach * 3.0 and L.her_v > float(a.p.calm_v)      # it feels her coming: no calm picture of it
				if a.spooked: a.doing = "stirring in its sleep"
				if d < reach: wake(a, L.her, "her")
				elif puff and leaks(a) > 0.02: _smell(a.body.pos, leaks(a))
				else: a.body.vel = Vector3.ZERO
			"flee":      # along the ground to a bed it knows
				a.doing = "looking for a new bed"; a.spooked = a.t < 3.0
				a.body.step(dt, a.home, float(a.p.burst) if a.t < 2.5 else float(a.p.cruise), L.floor_y, L.solids, a.home_face, 0.0, a.t < 1.2)
				if puff and smells > 0.0: _smell(a.body.pos, 0.6)
				var off: Vector3 = a.home - a.body.pos
				if L._flat(off).length() < 0.35 and absf(off.y) < 0.7 and a.body.speed < 0.7: L._go(a, "settle")
			"settle":    # it sinks onto its side of the coral
				a.doing = "looking for a new bed"; var k := 1.0 - exp(-smoothstep(0.0, 0.8, a.t) * 2.4 * dt); var b = a.body
				var j: Vector3 = b.pos - a.home; var w: Vector3 = b.vel + j * 2.6; var x := exp(-2.6 * dt)      # critically damped, exact: it keeps the speed it came with
				b.pos = a.home + (j + w * dt) * x; b.vel = (b.vel - w * 2.6 * dt) * x; b.speed = 0.0; b.yaw = lerp_angle(b.yaw, atan2(-a.home_face.x, -a.home_face.z), k); b.pitch = lerpf(b.pitch, 0.0, k)
				if a.t > 2.5: L._go(a, "sleep"); L._say(a, "lies down in", "a new bed")

func _smell(at: Vector3, s: float) -> void:
	L.scent.puffs.append({"p": at, "age": 0.0, "s": s, "born": L.scent.t, "h": at.y - float(L.floor_y.call(at.x, at.z))})

func wake(a, from: Vector3, who: String) -> void:
	count.wakes += 1; var best = null; var bs := -INF
	for b in beds:                       # a free one, away from what woke it and not too far
		if b == a.at or sleepers.any(func(o): return o.at == b): continue
		var s: float = minf(b.p.distance_to(from), 12.0) - 0.9 * b.p.distance_to(a.body.pos) + rng.randf_range(0.0, 5.0)
		if s > bs: bs = s; best = b
	if best != null: _lie(a, best)
	L._go(a, "flee"); a.set_meta("cocoon", 0.0); L._say(a, "wakes and flees from", who)

## ---- the eel by night. True: this step is done here, not in lives.gd ----
func moray(a, dt: float) -> bool:
	var b = a.body; by.erase(a)
	if a.spooked or a.state in ["home", "back"]: return false
	for s in sleepers:
		if s.state != "sleep": continue
		var d: float = s.body.pos.distance_to(b.pos)
		if d < float(p.find_m) and leaks(s) > 0.1 and a.state in ["trail", "prowl"] and a.smell > float(a.p.nose):      # its nose is on it
			count.finds += 1; L._say(a, "finds", "parrotfish", "bare" if bare(s) else "open bubble"); wake(s, b.pos, "moray"); L._go(a, "lunge"); a.aim = s.body.pos + (s.home - s.body.pos).normalized() * 1.5; return true
		if d < 1.2 and cocoon(s) > 0.97 and not bare(s) and a.state in ["trail", "prowl"]: by[a] = s
	if by.has(a):
		if not a.has_meta("by") or a.get_meta("by") != by[a]: a.set_meta("by", by[a]); count.passes += 1; L._say(a, "goes past", "parrotfish", "bubble")
	elif a.has_meta("by") and a.get_meta("by").body.pos.distance_to(b.pos) > 2.5: a.remove_meta("by")
	match a.state:
		"rest":
			if a.t < float(p.rest_s): return false
			_out_t = 0.0; L._go(a, "prowl"); L._say(a, "goes out", "", "into the night"); return true
		"trail":
			_out_t += dt; a.t = minf(a.t, 100.0)      # it is out for the night: it does not go home for losing one trail
			if a.smelt_t > float(p.lost_s): L._say(a, "loses", "the scent"); _node = null; L._go(a, "prowl"); return true
			if by.has(a): a.doing = "going past a sleeper it cannot smell"
			return false                              # up the current, across it: as by day
		"lunge":
			b.step(dt, a.aim, a.p.burst, L.floor_y, L.solids, Vector3.ZERO, 0.0, true); a.gape = lerpf(a.gape, 1.0, 1.0 - exp(-12.0 * dt)); a.doing = "striking"
			if a.t > 0.9: L._say(a, "misses", "parrotfish"); a.smelt_t = 99.0; a.smell = 0.0; _node = null; L._go(a, "prowl")
			return true
		"prowl":
			_out_t += dt; a.danger = 0.0; a.doing = "hunting by smell in the dark"
			if by.has(a): a.doing = "going past a sleeper it cannot smell"
			if a.smelt_t < 0.3 and a.t > 1.5: L._go(a, "trail"); a.leg = 2.0; L._say(a, "picks up", "a scent"); return true
			if _out_t > float(p.out_s): L._go(a, "home"); a.want.hunger = 0.2; return true
			if _node == null: _node = _next(b.pos); a.wait = 0.0; a.leg_t = 0.0
			var goal: Vector3 = _node.p + _node.out * 0.55; var near: bool = L._flat(b.pos - goal).length() < 0.5
			a.leg_t += dt
			if near or a.wait > 0.0:                  # it puts its nose to the foot of the coral and goes on
				a.wait += dt; goal = _node.p + _node.out * 0.45 + _node.out.cross(Vector3.UP) * 0.5 * sin(a.wait * 1.3)
				if a.wait > float(p.look_s): _seen[_node] = L.t; _node = null
			elif a.leg_t > 30.0: _seen[_node] = L.t; _node = null
			goal.y = float(L.floor_y.call(goal.x, goal.z)) + 0.30
			b.step(dt, goal, a.p.slow * 1.2 if near else a.p.cruise, L.floor_y, L.solids); a.gape = lerpf(a.gape, 0.25 + 0.2 * sin(L.t * 1.5), 1.0 - exp(-8.0 * dt)); return true
	return false

func _next(from: Vector3):
	var best = null; var bs := INF
	for n in nodes:
		var s: float = n.p.distance_to(from) + rng.randf_range(0.0, 9.0) + (60.0 if L.t - float(_seen.get(n, -999.0)) < 150.0 else 0.0)
		if s < bs: bs = s; best = n
	return best
