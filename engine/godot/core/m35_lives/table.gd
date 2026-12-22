## M35 Lives, the ray's table 0.1.0 (22 Dec 2026): a ray feels buried food through the sand and digs it out; the cloud it raises is seen from
## afar, small fish come for what it turns up, and a bigger one that sees them there takes the best place until it has had enough. None of
## that is an order of events: each of them acts on what it senses.
##   ray        glides low over sand, feels food only when it is nearly on top of it (REC.feel_m: the electric sense), digs, leaves a pit
##   small fish live at the corals round the sand; they see a cloud, or another small one that is on its way, and go and look
##   trevally   on its round; sees the cloud or the ray at work, comes when hungry, and the small ones give it room
##   her        sand that she stirs herself is a cloud like any other: the small ones come and look, find nothing, and go again (OUR IDEA)
## Real: shoals of 5 to 8 follow a stirring ray for 40 to 84 s (Garrone-Neto & Sazima); needlefish keep 5 to 30 cm off a digging ray
## (PMC12622979); pits stay open for days and others feed in them (O'Shea et al. 2012, Ningaloo, MF11180). Our guesses: every other number.
## Engine-free; its own seed, so the other animals' choices do not move when a ray is added.
## Place record "table": {ray: {home, face}, sand: [{c, r}], homes: [Vector3 ...] (where the small ones live), big: {home, face}, round: [Vector3 ...]}
extends RefCounted

const Scent := preload("res://core/m35_lives/scent.gd")

class Small:
	extends RefCounted
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var home := Vector3.ZERO
	var state := "home"                  # home, go (to a cloud), table, flee
	var t := 0.0
	var hunger := 0.5
	var place := Vector3.ZERO            # where it last saw a cloud
	var seen_t := -99.0
	var ang := 0.0
	var food = null
	var since := 0.0                     # when it came to the table
	var of := ""                         # whose cloud
	var near: Array = []
	var near_at := Vector3(0, 1e6, 0)
	var again := 0.0                     # not before then: it has just found nothing here
	var goal := Vector3.ZERO
	var v := 0.3
	var push := Vector3.ZERO
	var far := false                     # on its way home
	var fear := Vector3.INF

var L                                    # the Lives
var p := {}
var rng := RandomNumberGenerator.new()
var sand: Array = []
var ray = null
var big = null
var small: Array = []
var round_: Array = []
var food: Array = []                     # buried: [{p, until (s: empty till then)}]
var bits: Array = []                     # turned up: [{p, vel, t, by}]
var silt = Scent.new()                   # the cloud
var pits: Array = []                     # [{p, r, t}]
var bouts: Array = []                    # s, every visit of a small one
var _way := 0.0                          # the ray's heading (rad)
var _dig = null
var _wp := 0
var _patch := 0
var _moved := 0.0
var _look := 0
var _quiet := 99.0                       # s since the ray last dug
var _eaten := {"small": 0, "big": 0, "lost": 0}

func setup(lives, place: Dictionary, seed_: int) -> void:
	L = lives; p = L.rec.table; rng.seed = seed_ * 7919 + 11; sand = place.sand; round_ = place.round
	silt.current = L.scent.current; silt.s0 = 0.30; silt.k = 0.012; silt.life = float(p.cloud_s); silt.every = 0.45
	ray = L.add_animal({"sp": "ray", "home": place.ray.home, "face": place.ray.face, "half": 0.16}, rng); big = L.add_animal({"sp": "trevally", "home": place.big.home, "face": place.big.face, "half": 0.16}, rng)
	L._go(ray, "bury"); ray.wait = rng.randf_range(4.0, 9.0); L._go(big, "cruise"); _way = rng.randf() * TAU
	for s in sand:
		for i in int(s.r * s.r * PI * float(p.food_m2)):
			var a := rng.randf() * TAU; var q: Vector3 = s.c + Vector3(cos(a), 0, sin(a)) * float(s.r) * sqrt(rng.randf()); q.y = _floor(q); food.append({"p": q, "until": 0.0})
	for h in place.homes:
		for i in int(p.small_each):
			var f := Small.new(); f.home = h + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 0.5), rng.randf_range(-0.5, 0.5)); f.pos = f.home; f.ang = rng.randf() * TAU; f.hunger = rng.randf_range(0.4, 0.9); small.append(f)

func _floor(q: Vector3) -> float: return float(L.floor_y.call(q.x, q.z))
func _sand_at(q: Vector3, more := 0.0):
	for s in sand:
		if L._flat(q - s.c).length() < float(s.r) + more: return s
	return null

func step(dt: float, told: float) -> void:
	_quiet += dt
	if told > 0.0:
		silt.step(told); _stirred_by_her(told)
		for i in small.size():
			if (i + _look) % 3 == 0: _see(small[i])      # each three times a second or so
		_look += 1; _under = _feel(ray.body.pos) if ray.state == "glide" else null
		for f in small: _mind(f, told)
	_ray(dt); _big(dt); _bits(dt)
	for f in small:
		if f.state != "home" or f.far: _swim(f, dt)
		elif told > 0.0: _swim(f, told)      # hanging at its coral: ten times a second does

## ---- the ray ----
func _ray(dt: float) -> void:
	var a = ray; var b = a.body; L._wants(a, dt); a.danger = 0.0
	var goal: Vector3 = b.pos; var v := 0.0; var up := 0.16; var flap := 0.0; var face := Vector3.ZERO
	match a.state:
		"bury":        # under a skin of sand, only the eyes out
			a.doing = "lying under the sand"; up = 0.03
			a.wait -= dt * L.stage.sooner(a); a.pale = minf(1.0, a.pale + dt * 0.4)
			if a.wait <= 0.0 or a.want.hunger > 0.9: L._go(a, "glide"); L._say(a, "leaves its bed")
		"glide":       # low over the sand, this way and that, until it feels something under it
			a.doing = "feeling for food in the sand"; v = float(a.p.cruise); a.pale = maxf(0.0, a.pale - dt * 1.2)
			_way += (sin(a.t * 0.8 + a.leg) * 0.35 + rng.randf_range(-0.6, 0.6)) * dt
			goal = b.pos + Vector3(cos(_way), 0, sin(_way)) * 1.6
			if _sand_at(goal) == null:                                  # the edge of the sand: back in, or over to the next patch
				var s = sand[_patch]
				if L.t > _moved + float(p.patch_s) and sand.size() > 1: _moved = L.t; _patch = (sand.find(s) + 1) % sand.size()      # this patch has had its turn
				var to: Vector3 = sand[_patch].c - b.pos; _way = lerp_angle(_way, atan2(to.z, to.x), 1.0 - exp(-2.5 * dt))
			var f = _under
			if f != null and a.want.hunger > 0.15: _dig = f; _under = null; L._go(a, "dig"); a.wait = L._mid(p.dig_s, rng) ; L._say(a, "digs", "", "sand"); pits.append({"p": f.p, "r": 0.0, "t": L.t}); a.leg = rng.randf() * TAU
			elif a.want.hunger < 0.15 or a.want.tired > 0.98: L._go(a, "bury"); a.want.tired = 0.0; a.wait = L._mid(p.bury_s, rng); L._say(a, "buries itself")
		"dig":         # flat on it: it blows and flaps the sand away
			a.doing = "digging in the sand" if _company_n() == 0 else "digging, with followers"; goal = _dig.p; v = float(a.p.slow); up = 0.05; a.pale = maxf(0.0, a.pale - dt * 0.6)      # the sand slides off its back
			if b.pos.distance_to(_dig.p) < 0.45:
				if a.t <= 1.0: a.side = L._flat(b.fwd()).normalized()
				a.side = a.side.rotated(Vector3.UP, 0.22 * sin(a.t * 0.35 + a.leg) * dt); face = a.side; v = 0.0      # it settles, and only shifts round a little
				flap = 1.0; _quiet = 0.0; silt.leak(_dig.p + Vector3.UP * 0.18, 0.6, 1.0); var pit: Dictionary = pits[-1]; pit.r = minf(float(p.pit_m), pit.r + dt * 0.03)
				a.leg_t -= dt
				if a.leg_t <= 0.0: a.leg_t = L._mid(p.bit_s, rng); _turn_up(_dig.p, "ray")
			else: a.t = minf(a.t, 1.0)
			if a.t > a.wait * L.stage.longer(a):
				_dig.until = L.t + float(p.again_s); a.want.hunger = maxf(0.0, a.want.hunger - 0.16); a.fed += 1; L._go(a, "glide"); _way += rng.randf_range(-0.5, 0.5)
		"off":         # away from her, a good stretch, then on as before
			a.doing = "fleeing"; v = float(a.p.burst); up = 0.5; a.pale = 0.0
			var from: Vector3 = L._flat(b.pos - a.mind.where("her", b.pos - b.fwd())).normalized(); goal = b.pos + from * 4.0
			if _sand_at(goal, 3.0) == null: goal = b.pos + (from.rotated(Vector3.UP, 1.2) if from.rotated(Vector3.UP, 1.2).dot(sand[0].c - b.pos) > from.rotated(Vector3.UP, -1.2).dot(sand[0].c - b.pos) else from.rotated(Vector3.UP, -1.2)) * 4.0
			if a.t > 3.0: v = float(a.p.cruise)
			if not a.spooked and a.t > 5.0: L._go(a, "glide"); _way = atan2(sand[0].c.z - b.pos.z, sand[0].c.x - b.pos.x)
	goal.y = _floor(goal) + up + b.half
	b.step(dt, goal, v, L.floor_y, L.solids, face, 0.0, a.state == "off" and a.t < 2.0)
	if a.state in ["bury", "dig"]: b.pos.y = lerpf(b.pos.y, _floor(b.pos) + up, 1.0 - exp(-5.0 * dt))
	a.shake = lerpf(a.shake, flap, 1.0 - exp(-4.0 * dt))

func _feel(q: Vector3):
	var best = null; var bd := float(p.feel_m)
	for f in food:
		if f.until > L.t: continue
		var d: float = L._flat(f.p - q).length()
		if d < bd: bd = d; best = f
	return best

func _turn_up(at: Vector3, by: String) -> void:
	var a := rng.randf() * TAU; bits.append({"p": at + Vector3(cos(a), 0.1, sin(a)) * 0.35, "vel": Vector3(cos(a) * 0.35, 0.55, sin(a) * 0.35), "t": 0.0, "by": by})
func _bits(dt: float) -> void:
	for q in bits:
		q.t += dt; q.vel = (q.vel as Vector3).lerp(L.scent.current * 0.6 + Vector3.DOWN * 0.10, 1.0 - exp(-2.0 * dt)); q.p += q.vel * dt; q.p.y = maxf(q.p.y, _floor(q.p) + 0.03)
	while not bits.is_empty() and bits[0].t > float(p.bit_life): bits.pop_front(); _eaten.lost += 1
func _company_n() -> int:
	var n := 0
	for f in small: n += int(f.state == "table" and f.of == "ray")
	return n + int(big.state == "table")

## Sand she stirs: close over it, on the move, but not in a rush (that only frightens). No food in it.
func _stirred_by_her(_dt: float) -> void:
	if L.her_v > 0.45 and L.her_v < 1.3 and L.her.y - _floor(L.her) < float(p.stir_m) and _sand_at(L.her) != null: silt.leak(Vector3(L.her.x, _floor(L.her) + 0.2, L.her.z), 0.5, 0.7); _hers = L.t
var _hers := -99.0
var _under = null                        # what the ray feels under it
var _full := 0.0                         # the trevally does not come back before then

## ---- the small ones ----
func _see(f) -> void:
	var best := float(p.sees_m) if f.state == "home" else float(p.sees_m) * 0.7; var got := false
	for i in range(silt.puffs.size() - 1, maxi(-1, silt.puffs.size() - 14), -1):      # the newest of the cloud
		var q: Dictionary = silt.puffs[i]; var d: float = q.p.distance_to(f.pos)
		if q.age < 8.0 and d < best and not L.hid(f.pos, q.p): best = d; f.place = q.p; got = true
	if not got and f.state == "home":                                       # or another one, on its way somewhere
		for o in small:
			if o != f and o.state in ["go", "table"] and o.pos.distance_to(f.pos) < 5.0: f.place = o.place; got = true; break
	if got: f.seen_t = L.t

func _round(f) -> Array:
	if f.pos.distance_squared_to(f.near_at) > 4.0:
		f.near_at = f.pos; f.near = L.solids.filter(func(s): return L._flat(s.c - f.pos).length() < float(s.r) + 3.0)
	return f.near

func _mind(f, dt: float) -> void:
	f.t += dt; f.hunger = minf(1.0, f.hunger + dt / float(p.small_hunger_s)); f.goal = f.home; f.v = 0.35
	f.fear = Vector3.INF                                                     # a hunter on the hunt, or she too fast or too near
	for a in L.animals:
		if a.danger > 0.8 and a != big and a.body.pos.distance_to(f.pos) < 2.6: f.fear = a.body.pos
	var hd: float = L.her.distance_to(f.pos)
	if hd < 0.8 + 1.6 * maxf(0.0, L.her_v - 0.9): f.fear = L.her
	if f.fear != Vector3.INF and f.state != "flee": _leave(f); f.state = "flee"; f.t = 0.0
	match f.state:
		"home":
			f.goal = f.home + Vector3(sin(L.t * 0.5 + f.ang), 0.4 * sin(L.t * 0.7 + f.ang * 2.0), cos(L.t * 0.45 + f.ang)) * 0.3
			if L.t - f.seen_t < 1.0 and f.hunger > 0.35 and L.t > f.again: f.state = "go"; f.t = 0.0
		"go":
			f.goal = f.place + Vector3(cos(f.ang), 0.5, sin(f.ang)) * 0.5; f.v = 1.1
			if f.pos.distance_to(f.goal) < 0.8:
				f.of = "ray" if ray.body.pos.distance_to(f.pos) < 2.5 and _quiet < 5.0 else "her" if L.t - _hers < 12.0 and hd < 6.0 else "an old cloud"
				f.state = "table"; f.t = 0.0; f.since = L.t
				if f.of != "an old cloud" and small.filter(func(o): return o.state == "table" and o.of == f.of).size() == 1: L.events.append([snappedf(L.t, 0.01), "wrasse", "comes to", f.of, "sand"])
			elif L.t - f.seen_t > 6.0 or f.t > 25.0: _leave(f)
		"table":     # close behind the one that digs, downstream where the cloud goes; a bigger guest gets room
			var at: Vector3 = ray.body.pos if f.of == "ray" else f.place
			var crowd: bool = big.state == "table" and big.body.pos.distance_to(at) < 2.5
			var an: float = f.ang + 0.35 * sin(L.t * 0.6 + f.ang * 3.0)
			f.goal = at + Vector3(cos(an), 0.0, sin(an)) * (float(p.room_m) if crowd else 0.62) + L.scent.current.normalized() * 0.35 + Vector3.UP * (0.28 + 0.15 * sin(L.t * 0.9 + f.ang)); f.v = 0.9
			if f.food != null and not f.food in bits: f.food = null
			if f.food == null and f.hunger > 0.1:
				var bd := 0.9 if crowd else 1.5
				for q in bits:
					var d: float = q.p.distance_to(f.pos)
					if q.t > 0.35 and d < bd and not (crowd and q.p.distance_to(big.body.pos) < 1.1): bd = d; f.food = q
			if f.of == "ray" and (_quiet > float(p.idle_s) or f.hunger < 0.06 or ray.state in ["bury", "off"] or ray.body.pos.distance_to(f.pos) > 6.0) or f.of != "ray" and f.t > 11.0: _leave(f)
		"flee":
			f.v = 2.4; f.goal = f.home if f.fear == Vector3.INF or L._flat(f.home - f.pos).dot(f.pos - f.fear) > 0.0 else f.pos + (f.pos - f.fear).normalized() * 2.0
			if f.t > 4.0 and f.fear == Vector3.INF: f.state = "home"; f.t = 0.0
	f.far = f.pos.distance_to(f.home) > 1.0; f.push = Vector3.ZERO
	if f.state == "home" and f.far: f.v = 0.9
	if f.state == "home" and not f.far: return
	for o in small:                                                             # room for each other
		if o == f or o.state == "home": continue
		var q2: Vector3 = f.pos - o.pos; var l: float = q2.length()
		if l < 0.3 and l > 1e-3: f.push += q2 / l * (0.3 - l) * 2.5

func _swim(f, dt: float) -> void:
	var goal: Vector3 = f.goal; var v: float = f.v
	if f.food != null:
		goal = f.food.p; v = 1.7
		if f.pos.distance_to(goal) < 0.12:
			if f.food in bits: bits.erase(f.food); f.hunger = maxf(0.0, f.hunger - 0.22); _eaten.small += 1
			f.food = null
	var to: Vector3 = goal - f.pos; var d2 := to.length()
	f.vel = f.vel.lerp(to / maxf(d2, 1e-4) * minf(v, d2 * 2.2) + f.push, 1.0 - exp(-(9.0 if f.state == "flee" else 4.5) * dt)); f.pos += f.vel * dt; f.pos.y = maxf(f.pos.y, _floor(f.pos) + 0.07)
	if f.far:
		for s in _round(f):                                                      # over what stands in its way
			if L._flat(f.pos - s.c).length() < float(s.r) + 0.2 and f.pos.y < s.c.y + float(s.h) + 0.15: f.pos.y = minf(s.c.y + float(s.h) + 0.15, f.pos.y + 1.6 * dt)

func _leave(f) -> void:
	if f.state == "table" and f.of == "ray": bouts.append(snappedf(L.t - f.since, 0.1))
	if f.state != "home": f.again = L.t + rng.randf_range(4.0, 12.0)
	f.state = "home"; f.t = 0.0; f.food = null; f.seen_t = -99.0

## ---- the trevally ----
func _big(dt: float) -> void:
	var a = big; var b = a.body; L._wants(a, dt); a.danger = 0.0; var goal: Vector3 = b.pos; var v := float(a.p.cruise); var hurry := false; var gape := 0.0; a.look_at = null
	match a.state:
		"cruise":
			a.doing = "on its round"; goal = round_[_wp]
			if b.pos.distance_to(goal) < 2.0: _wp = (_wp + 1) % round_.size()
			if a.want.hunger > 0.45 and L.t > _full and ray.state == "dig" and _quiet < 2.0 and (b.pos.distance_to(ray.body.pos) < float(p.big_sees_m)) and (a.mind.aware(ray) or L._sees(a, ray.body.pos + Vector3.UP * 0.6)): L._go(a, "come"); a.want.hunger = maxf(a.want.hunger, 0.6)
		"come":
			a.doing = "coming to the ray"; goal = ray.body.pos + Vector3.UP * 0.9; v = float(a.p.cruise) * 1.5
			if ray.state in ["bury", "off"]: L._go(a, "cruise")
			elif b.pos.distance_to(goal) < 1.3: L._go(a, "table"); L._say(a, "takes over at", "ray" if _company_n() < 2 else "the ray's table")
			elif a.t > 20.0 or _quiet > float(p.idle_s): L._go(a, "cruise")
		"table":     # shoulder over the ray, and first at whatever comes up
			a.doing = "following the ray"; var q = null; var bd := 2.2; a.fin = 0.6
			for x in bits:
				if x.t > 0.25 and x.p.distance_to(b.pos) < bd: bd = x.p.distance_to(b.pos); q = x
			var back: Vector3 = ray.body.fwd(); goal = ray.body.pos + Vector3(-back.x, 0, -back.z) * 0.35 + ray.body.fwd().cross(Vector3.UP).normalized() * 0.35 * sin(L.t * 0.35) + Vector3.UP * 0.62; v = 0.9
			if q != null and a.want.hunger > 0.05:
				goal = q.p + Vector3.UP * 0.05; v = 1.9; gape = smoothstep(0.9, 0.4, bd)
				if bd < 0.45: bits.erase(q); a.want.hunger = maxf(0.0, a.want.hunger - 0.13); a.fed += 1; _eaten.big += 1
			if a.want.hunger < 0.08 or _quiet > float(p.idle_s) or ray.state in ["bury", "off"]: L._say(a, "leaves", "ray"); L._go(a, "cruise"); _full = L.t + 20.0
		"off":
			a.doing = "fleeing"; v = float(a.p.burst); hurry = a.t < 1.0; goal = b.pos + (b.pos - a.mind.where("her", b.pos - b.fwd())).normalized() * 5.0 + Vector3.UP * 0.5
			if not a.spooked and a.t > 4.0: L._go(a, "cruise")
	b.step(dt, goal, v, L.floor_y, L.solids, Vector3.ZERO, 0.0, hurry)
	a.gape = lerpf(a.gape, gape, 1.0 - exp(-12.0 * dt)); a.fin = lerpf(a.fin, 0.2, 1.0 - exp(-2.0 * dt))
