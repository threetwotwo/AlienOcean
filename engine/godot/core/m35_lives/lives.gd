## M35 Lives 0.5.0 (ecosystem thread, 22 Dec 2026): animals that live with each other, not only with her. A few free animals with wants
## that rise (hunger, itch, tiredness), a memory of where something happened, and partners they need to get what they want. Nothing here is
## a scene: the hunt, the plea for help, the queue at the cleaner's come out of the wants, so they run when nobody looks, go well or badly,
## and are never twice the same. First cast: a grouper and a moray (Bshary et al. 2006), the coral fish they hunt (m08_wary colonies), the
## cleaners' rock, and her.
## Engine-free, fixed step, seeded. Prior work ported in idea: behaviour/v18 brain.js (acts only on what it senses, commitment, a remembered
## home), research/relationships (percept, need, response), Atlas (a chronicle line for every event). Records: lives.json.
## 0.2: no animal knows what it has not sensed. Each has a mind (mind.gd: eyes, side line, hearing, memory of who was where and which corals
## had fish out), the water carries scent (scent.gd) and the eel follows it as eels do: up the current while it smells it, across it when it has
## lost it, slower within a metre (Carton & Montgomery 2003). Near the camera a stage manager leans on the timing (stage.gd), never the outcome.
## 0.3: a ray, its small followers and a trevally (table.gd), when the place has sand for them.
## 0.4: the night (night.gd): the eel goes out and smells for sleepers, where the place has beds for them.
## 0.5: a day (day.gd): the wants come from an animal's life (core/m37_days) and not from a stopwatch, where the level keeps one.
## Use: setup(rec, place, seed); step(dt, her, her_v, guests); read animals[], events.
extends RefCounted

const Wariness := preload("res://core/m08_wary/wariness.gd")
const Nature := preload("res://core/m08_wary/nature.gd")
const Body := preload("res://core/m35_lives/swimmer_body.gd")
const Mind := preload("res://core/m35_lives/mind.gd")
const Scent := preload("res://core/m35_lives/scent.gd")
const Stage := preload("res://core/m35_lives/stage.gd")
const Table := preload("res://core/m35_lives/table.gd")
const Night := preload("res://core/m35_lives/night.gd")
const Day := preload("res://core/m35_lives/day.gd")

class Animal:
	extends RefCounted
	var id := ""
	var sp := ""
	var p := {}                      # its record
	var body = null
	var state := ""
	var t := 0.0                     # s in this state
	var want := {"hunger": 0.0, "itch": 0.0, "tired": 0.0}
	var trust := 0.0
	var temper := {}                   # bold, lively, curious (nature.gd): this one, not its kind
	var spooked := false
	var fright_t := 99.0
	var home := Vector3.ZERO
	var home_face := Vector3.RIGHT
	var at = null                    # the coral it is busy with (an entry of heads)
	var last = null                  # the coral before
	var wait := 0.0
	var shake := 0.0                 # 0..1: how hard it shakes its head (drawn)
	var nose := 0.0                  # rad: a headstand
	var gape := 0.0                  # 0..1 mouth
	var fin := 0.0                   # 0..1 back fin raised
	var pale := 0.0                  # 0..1 colour at the cleaner's
	var danger := 0.0                # 0..1: how much a small fish has to fear from it now
	var aim := Vector3.ZERO          # the fish it goes for
	var tries := 0
	var fed := 0
	var doing := ""
	var partner = null               # an Animal, or the Lives itself when the partner is her
	var there := false               # it has reached the one it asks
	var home_solid = null            # the coral its home is in
	var mind = Mind.new()
	var side := Vector3.RIGHT        # the side of a coral it comes to
	var side_of := []
	var look_at = null               # what has caught its eye (a place), or null
	var look_t := 0.0
	var smell := 0.0                 # what its nose holds now
	var smelt_t := 99.0              # s since it last had the scent
	var leg := 2.0
	var leg_t := 0.0
	var cast := 1.0                  # which way across the current it searches

var rec := {}
var rng := RandomNumberGenerator.new()
var t := 0.0
var heads: Array = []                # corals with fish: {c: foot, r, h, colony (m08 colony), name}
var solids: Array = []
var floor_y: Callable
var station := Vector3.ZERO          # where a guest hangs to be cleaned; ZERO = none
var animals: Array = []
var events: Array = []               # [t, who, verb, whom, where]: the chronicle
var bolt := {}                       # a fish driven out of a coral: {pos, vel, to (head), from, t}
var her := Vector3(0, 1e6, 0)
var her_v := 0.0
var scent = Scent.new()
var stage = Stage.new()
var table = null                     # table.gd, or null where there is no sand
var night = null                     # night.gd, or null by day
var day = null                       # day.gd, or null where nobody keeps their days
var station_taken := false           # by an animal of somebody else's (the turtle)
var _alarm_t := {}
var _waves: Array = []               # [{c, t, from}]

var place_seed := 1
func setup(record: Dictionary, place: Dictionary, seed_: int) -> void:
	rec = record; rng.seed = seed_; place_seed = seed_; heads = place.heads; solids = place.solids; _grid = Mind.grid_of(solids); floor_y = place.floor
	station = place.get("station", Vector3.ZERO); scent.current = place.get("current", Vector3(0.12, 0, 0)); scent.floor_y = floor_y
	for q in place.animals: _go(add_animal(q, rng), "rest"); animals[-1].wait = rng.randf_range(2.0, 6.0)
	for a in animals:                # neighbours know each other's doors
		for b in animals:
			if a != b: a.mind.known[b] = {"aw": 0.0, "pos": b.home, "vel": Vector3.ZERO, "t": 0.0}
	if place.has("table"): table = Table.new(); table.setup(self, place.table, seed_)
	if place.has("night"): night = Night.new(); night.setup(self, place.night, seed_)

func add_animal(q: Dictionary, r: RandomNumberGenerator):
	var a := Animal.new(); a.sp = q.sp; a.id = q.get("id", q.sp); a.p = Wariness.DEFAULTS.duplicate(); a.p.merge(rec[q.sp], true)
	a.temper = Nature.Individual.temper(int(q.get("who", Nature.Individual.of(int(place_seed), animals.size()))), q); Nature.shape(a.p, a.temper)
	a.home = q.home; a.home_face = q.face; a.home_solid = q.get("solid")
	a.body = Body.new(); a.body.turn = a.p.turn; a.body.half = float(q.get("half", 0.28)); a.body.over = a.sp != "moray"; a.body.trail_len = float(a.p.len_m) * 1.2 + 0.2
	a.body.place(a.home, a.home_face)
	var s: Dictionary = a.p.get("start", {})
	for k in s: a.want[k] = clampf(float(s[k]) + r.randf_range(-0.12, 0.12), 0.0, 1.0)
	a.mind.setup(a.p); animals.append(a)
	return a

func get_animal(sp: String): 
	for a in animals:
		if a.sp == sp: return a
	return null

var _grid := {}
func hid(p: Vector3, q: Vector3) -> bool: return Mind.hidden_in(p, q, _grid)      # is there a coral between?
func _say(a, verb: String, whom := "", where := "") -> void: events.append([snappedf(t, 0.01), a.sp, verb, whom, where])
func _go(a, s: String) -> void: a.state = s; a.t = 0.0; a.there = false
func _between(q: Array) -> float: return _mid(q, rng)
func _mid(q: Array, r: RandomNumberGenerator) -> float: return r.randf_range(float(q[0]), float(q[1]))

func step(dt: float, her_: Vector3, her_v_: float) -> void:
	t += dt; her_vel = (her_ - her) / dt if her_.distance_to(her) < 1.0 else Vector3.ZERO; her = her_; her_v = her_v_
	_look += dt; var told := 0.0
	if _look >= 0.0999: told = _look; _look = 0.0; scent.step(told); stage.step(told, animals, func(p, q): return hid(p, q))      # ten times a second is as fast as a fish's eye tells its brain
	for a in animals:
		a.t += dt; a.look_t -= dt
		if told > 0.0: _sense(a, told)
		_company(a, dt)
		match a.sp:
			"grouper": _grouper(a, dt)
			"moray": _moray(a, dt)
	if table != null: table.step(dt, told)
	if night != null: night.step(dt, told)
	_bolting(dt)
	if night == null: _fright(dt)

## ---- the senses: all an animal is told ----
var her_vel := Vector3.ZERO
var _look := 0.0

func _sense(a, dt: float) -> void:
	var me: Vector3 = a.body.pos; var f: Vector3 = a.body.fwd()
	for o in animals:
		if o == a or a.sp == "ray" or a.sp == "trevally" and o.sp != "ray": continue      # the ray feels and smells its way; the trevally has eyes for the ray
		var had: bool = a.mind.aware(o)
		a.mind.sense(o, me, f, o.body.pos, {"radius": float(o.p.len_m) * 0.16, "half_len": float(o.p.len_m) * 0.4, "vel": o.body.vel + Vector3.RIGHT * o.shake * 0.8}, hid(me, o.body.pos), dt, t)
		if not had and a.mind.aware(o): a.look_at = o.body.pos; a.look_t = 1.6
	var knew: bool = a.mind.aware("her")
	if her.distance_to(me) < 40.0: a.mind.sense("her", me, f, her, {"radius": 0.3, "half_len": 0.6, "vel": her_vel.normalized() * her_v, "noise_db": 88.0 + 12.0 * clampf(her_v / 2.5, 0.0, 1.0)}, hid(me, her), dt, t)
	elif a.mind.known.has("her"): a.mind.known["her"].aw *= exp(-dt / 4.0)
	if not knew and a.mind.aware("her"): a.look_at = her; a.look_t = 2.2
	if a.look_t < 0.0: a.look_at = null
	if a.sp == "grouper" and fmod(t + float(a.p.len_m), 0.5) < dt - 1e-4:                                # the corals it can see from here, twice a second
		for h in heads:
			var top: Vector3 = h.c + Vector3.UP * (float(h.h) + 0.3)
			if top.distance_to(me) < 14.0 * a.mind.eye and not hid(me, top): a.mind.places[h] = {"share": h.colony.out_share(), "t": t}
	if a.p.has("nose"):
		var c: float = scent.at(me + f * 0.1)
		a.smell = lerpf(a.smell, c, 1.0 - exp(-4.0 * dt)); a.smelt_t = 0.0 if a.smell > float(a.p.nose) else a.smelt_t + dt

func _sees(a, q: Vector3) -> bool: return q.distance_to(a.body.pos) < 12.0 * a.mind.eye and not hid(a.body.pos, q)
func _share(a, h) -> float: return float(a.mind.places[h].share) if a.mind.places.has(h) else 0.7      # never seen: worth a look

## ---- her ----
func _company(a, dt: float) -> void:
	var d: float = a.body.pos.distance_to(her)
	var knows: bool = a.mind.aware("her")
	var near: bool = knows and d < Wariness.reach(her_v, a.trust, a.p)
	a.fright_t = 0.0 if near else a.fright_t + dt
	if a.spooked and a.fright_t > float(a.p.calm_s): a.spooked = false; _go(a, "roam" if a.sp == "grouper" else a.state) if a.sp in ["grouper", "moray"] else null
	var scared := 0.0
	var hunting: bool = a.partner is RefCounted and a.partner == self and a.state in ["point", "strike"] and her_v <= float(a.p.calm_v)      # it asked her to be there
	if near and not a.spooked and not hunting and not (a.sp == "moray" and a.state == "rest" and her_v <= float(a.p.calm_v)):
		a.spooked = true; scared = 1.0; _say(a, "flees", "her")
		if a.partner is Animal: a.partner.partner = null
		a.partner = null; _go(a, {"moray": "home", "grouper": "hide"}.get(a.sp, "off"))
	if knows: a.trust = Wariness.company(a.trust, d, her_v, scared, dt, a.p)      # it can only get used to what it has noticed

func _wants(a, dt: float) -> void:
	if day != null: return              # its day says what it wants (day.gd)
	var top := ""
	for k in a.want:
		if top == "" or a.want[k] > a.want[top]: top = k
	for k in a.want:
		if a.p.has(k + "_s"): a.want[k] = minf(1.0, a.want[k] + dt / float(a.p[k + "_s"]) * (stage.sooner(a) if k == top else 1.0))

## ---- the grouper: hunts in the open, cannot reach into the reef ----
func _grouper(a, dt: float) -> void:
	_wants(a, dt)
	if day != null and day.grouper(a, dt): return
	var m0 = get_animal("moray")
	var b = a.body
	var goal: Vector3 = b.pos; var v := 0.0; var face := Vector3.ZERO; var nose := 0.0; var hurry := false
	var shake := 0.0; var gape := 0.0; var fin := 0.0; var pale := 0.0; a.danger = 0.0
	match a.state:
		"rest":
			goal = a.home; v = a.p.cruise; face = a.home_face; a.doing = "resting under its roof" if a.t > 0.1 and b.pos.distance_to(a.home) < 0.6 else "going home"
			if b.pos.distance_to(a.home) < 0.6:
				a.want.tired = maxf(0.0, a.want.tired - dt * 0.05); a.wait -= dt * stage.sooner(a)
				if a.wait <= 0.0: a.want.tired = 0.0; _go(a, "roam")
		"hide":
			goal = a.home; v = float(a.p.burst) * 0.55; hurry = true; face = a.mind.where("her", b.pos + a.home_face) - b.pos; a.doing = "hiding"
		"roam":      # from coral to coral, looking; what it wants most decides
			a.doing = "looking for food" if a.want.hunger > 0.5 else "on its round"
			if a.want.hunger < 0.55 and a.want.itch > 0.5 and station != Vector3.ZERO: _go(a, "queue"); a.at = null; _say(a, "goes to", "cleaner")
			elif a.want.hunger < 0.55 and a.want.tired > 0.75: _go(a, "rest"); a.wait = float(a.p.rest_s) * rng.randf_range(0.8, 1.3); _say(a, "rests")
			elif a.want.hunger > 0.5 and m0 != null and m0.state in ["trail", "search"] and a.mind.aware(m0) and m0.partner == null:
				a.partner = m0; m0.partner = a; a.at = null; _go(a, "join"); _say(a, "joins", "moray")
			else:
				if a.at == null: a.at = _next_head(a)
				if a.at != null:
					goal = _beside(a, a.at, 3.4); v = a.p.cruise
					if b.pos.distance_to(goal) < 1.0:
						if a.want.hunger > 0.55 and _share(a, a.at) > 0.6: _go(a, "stalk"); _say(a, "stalks", a.at.colony_name, a.at.name)
						elif a.t > 5.0: a.last = a.at; a.at = null; a.t = 0.0
					elif a.t > 40.0: a.last = a.at; a.at = null; a.t = 0.0      # no way through: another one
		"join":      # it has seen the eel out hunting, and keeps above it: whatever it drives out is a chance
			var m1 = a.partner; a.doing = "hunting together with the moray"
			if not (m1 is Animal) or not (m1.state in ["trail", "search", "follow"]) or a.mind.since(m1, t) > 8.0 or a.t > 90.0: _done(a)
			else:
				goal = a.mind.where(m1, b.pos) + Vector3.UP * 0.9 - _flat(m1.body.fwd()) * 0.7; v = a.p.cruise; fin = 0.6
				if m1.state == "search" and m1.at != null and _sees(a, m1.at.c + Vector3.UP * (float(m1.at.h) + 0.2)): a.at = m1.at; _go(a, "point")
		"stalk":     # low and slow; the small fish do not mind a grouper that is not hunting, so it comes near before it goes
			goal = _beside(a, a.at, float(a.p.rush_m) * 0.8); goal.y = a.at.c.y + float(a.at.h) + 0.35; v = a.p.slow; fin = 0.0; a.danger = 0.12; a.doing = "stalking"
			face = a.at.c + Vector3.UP * float(a.at.h) - b.pos
			if a.at.colony.out_share() < 0.4: _go(a, "roam"); a.last = a.at; a.at = null
			elif b.pos.distance_to(goal) < 0.5 or a.t > 14.0: a.aim = a.at.colony.nearest_out(b.pos); _go(a, "rush")
		"rush":
			goal = a.aim; v = a.p.burst; hurry = true; a.danger = 1.0; gape = smoothstep(1.6, 0.5, b.pos.distance_to(a.aim)); a.doing = "striking"
			if a.t > 0.75 or b.pos.distance_to(a.aim) < 0.35:
				if rng.randf() < float(a.p.alone_p) and a.at.colony.take(a.aim): _ate(a, a.at.name, "")
				else: _say(a, "misses", a.at.colony_name, a.at.name); a.tries = 0; scent.leak(a.at.c + Vector3.UP * float(a.at.h) * 0.6, float(rec.scent.miss_s), 1.0); _go(a, "wait"); a.wait = _between(a.p.wait_s)
		"wait":      # it knows where they went, and it cannot get in
			goal = _beside(a, a.at, 1.0); goal.y = a.at.c.y + float(a.at.h) + 0.55; v = a.p.slow; face = a.at.c + Vector3.UP * float(a.at.h) * 0.6 - b.pos; nose = -0.35; a.danger = 0.5; a.doing = "waiting over a hiding place"
			if m0 != null and m0.state in ["trail", "search"] and a.mind.aware(m0): a.partner = m0; m0.partner = a; _go(a, "join"); _say(a, "joins", "moray")
			elif a.t > a.wait * stage.longer(a):
				var m = _who_can_help(a)
				if m != null: a.partner = m; _go(a, "ask"); a.tries += 1; _say(a, "asks", _name(m), a.at.name)
				else: _go(a, "point"); _say(a, "points", "", a.at.name)
		"ask":       # head beside head, 3 to 6 shakes a second, back fin up; then it waits for an answer
			var m = a.partner
			if m == null: _go(a, "roam")
			elif m is Animal and m.state in ["trail", "search"] and a.mind.aware(m): m.partner = a; _go(a, "join"); _say(a, "joins", "moray")
			else:
				var hp: Vector3 = a.mind.where(m if m is Animal else "her", b.pos); var side: Vector3 = _front(m, b.pos)
				var spot: Vector3 = _off_floor(hp + side * 0.85, b.half + 0.05) if m is Animal else hp + side * 2.3
				goal = _to_door(b.pos, m, spot) if m is Animal else spot; v = a.p.cruise; face = hp - b.pos
				a.doing = "asking the moray for help" if m is Animal else "asking you for help"
				if not a.there and b.pos.distance_to(spot) < 0.7: a.there = true; a.t = 0.0      # it is there: now the asking starts
				if a.there:
					fin = 1.0; shake = 1.0 if fmod(t, 2.6) < 1.5 else 0.0
					if m is Animal:
						if m.state in ["home", "back"]: a.t = minf(a.t, 2.0)      # it waits for it to come in
						if m.state == "rest" and m.t > 1.0 and m.mind.aware(a): m.partner = a; _go(m, "asked"); m.wait = _between(m.p.think_s)
						if m.state == "follow": _go(a, "guide"); _say(a, "leads", "moray", a.at.name)
						elif not a.mind.aware(m) and a.t > 3.0 and not m.state in ["asked", "refused"]: _say(a, "finds nobody home at", "moray"); a.partner = null; _refused_until = t + 45.0; _go(a, "wait"); a.wait = 1.0
						elif m.state == "refused" or a.t > float(a.p.ask_s): _say(a, "gives up asking", "moray"); a.partner = null; _refused_until = t + 60.0; _go(a, "wait"); a.wait = 1.0
					elif a.t > 5.0: _go(a, "point"); _say(a, "points", "her", a.at.name)
				elif a.t > 45.0: a.partner = null; _go(a, "roam")
		"guide":     # one to three lengths ahead, and it looks back
			var m2 = a.partner
			if not (m2 is Animal) or m2.state != "follow": a.partner = null; _go(a, "roam")
			else:
				goal = _beside(a, a.at, 1.0); goal.y = a.at.c.y + float(a.at.h) + 0.7
				var gap: float = b.pos.distance_to(a.mind.where(m2, b.pos))
				v = float(a.p.cruise) * clampf((float(a.p.gap_m[1]) - gap) / (float(a.p.gap_m[1]) - float(a.p.gap_m[0])), 0.0, 1.0); a.doing = "hunting together with the moray"
				if v < 0.15: face = a.mind.where(m2, b.pos) - b.pos
				if b.pos.distance_to(goal) < 0.7: _go(a, "point"); _say(a, "points", "moray", a.at.name)
		"point":     # it stands on its head over the spot
			goal = a.at.c + Vector3.UP * (float(a.at.h) + 0.75); v = a.p.slow; face = a.at.c - b.pos; nose = -1.25; fin = 1.0; a.danger = 0.5
			shake = 1.0 if fmod(t, 2.2) < 1.2 and b.pos.distance_to(goal) < 0.5 else 0.0
			a.doing = "pointing at a hidden fish"
			if a.partner is Animal and a.partner.state in ["follow", "search"]: a.doing = "hunting together with the moray"; a.t = minf(a.t, 1.0)
			elif bolt.is_empty() and _her_helps(a): _drive_out(a.at, "her"); _say(a, "is helped by", "her", a.at.name)
			if not bolt.is_empty() and _sees(a, bolt.pos): a.aim = bolt.pos; _go(a, "strike"); a.wait = _between(a.p.react_s)
			elif a.t > float(a.p.point_s) * (1.0 if a.partner != null else 0.5) * stage.longer(a): _say(a, "gives up", "", a.at.name); a.want.tired = minf(1.0, a.want.tired + 0.3); _done(a); a.want.hunger = 0.4      # it loses heart for a while
		"strike":
			hurry = true; v = a.p.burst; a.danger = 1.0; gape = 1.0; a.doing = "striking"
			if a.t < a.wait: v = 0.0; face = bolt.pos - b.pos if not bolt.is_empty() else face
			if bolt.is_empty() or a.t > a.wait + 1.5: _say(a, "misses", "the one that fled", a.at.name); _done(a)
			else:
				a.aim = bolt.pos; goal = bolt.pos + bolt.vel * clampf(b.pos.distance_to(bolt.pos) / 5.0, 0.05, 0.4)
				if b.pos.distance_to(bolt.pos) < float(a.p.strike_m): bolt = {}; a.at.colony.lose_one(); _ate(a, a.at.name, "")
		"queue":     # a hunter among its prey, and nobody hides: at the cleaners' there is a truce
			a.doing = "waiting its turn at the cleaner's"
			var busy: bool = station_taken
			goal = station + _flat(b.pos - station).normalized() * 3.3 + Vector3.UP * 0.2 if busy else station; v = a.p.cruise; face = station - b.pos
			if not busy and b.pos.distance_to(station) < 0.45: _go(a, "cleaned"); a.wait = float(a.p.clean_s) * rng.randf_range(0.8, 1.2); _say(a, "is cleaned by", "cleaner"); _jolt = rng.randf_range(0.35, 1.3) * a.wait
			elif a.t > (70.0 if busy else 110.0):      # so long it waits for a bigger guest
				if busy: _say(a, "gives up its turn", "cleaner")
				a.want.itch = 0.3; _go(a, "roam")
		"cleaned":
			goal = station; face = Vector3(1, 0, 0); gape = 0.75 + 0.15 * sin(t * 0.9); fin = 1.0; pale = 1.0; nose = 0.30; a.doing = "being cleaned"; v = 0.2
			if a.t > _jolt and a.t < _jolt + 0.5:                                  # a cleaner that takes a bite of skin: the guest starts, and the cleaner is sent off
				shake = 1.0; gape = 0.0
				if a.t - dt <= _jolt: _say(a, "is bitten by", "cleaner"); jolted = true
			if a.t > a.wait: a.want.itch = 0.0; _say(a, "leaves", "cleaner"); _go(a, "roam")
			elif station_taken: _go(a, "queue"); _say(a, "makes room for", "turtle")
	b.step(dt, goal, v, floor_y, solids, face, nose, hurry)
	a.shake = lerpf(a.shake, shake, 1.0 - exp(-10.0 * dt)); a.gape = lerpf(a.gape, gape, 1.0 - exp(-12.0 * dt)); a.fin = lerpf(a.fin, fin, 1.0 - exp(-5.0 * dt)); a.pale = lerpf(a.pale, pale, 1.0 - exp(-0.9 * dt))

var _jolt := 0.0
var jolted := false                  # true on the step a cleaner bites: whoever draws the cleaners sends them off
var _refused_until := 0.0

func _done(a) -> void: a.last = a.at; a.at = null; a.partner = null; a.tries = 0; a.want.hunger = minf(a.want.hunger, 0.75); _go(a, "roam")
func _ate(a, where: String, whom: String) -> void:
	a.fed += 1; a.want.hunger = 0.0; a.want.itch = maxf(a.want.itch, 0.62); _say(a, "eats", whom, where); a.last = a.at; a.at = null; a.partner = null
	_go(a, "roam" if a.sp == "grouper" else "home")

func _who_can_help(a):
	var m = get_animal("moray")
	if m != null and t > _refused_until and a.mind.since(m, t) < 900.0 and a.body.pos.distance_to(m.home) < float(a.p.partner_m): return m      # it goes to the door it knows; whether anyone is in, it finds out there
	# nobody at home, or it said no: a grouper that knows her comes to her (OUR IDEA, on top of the real behaviour)
	if a.trust > 0.6 and a.mind.since("her", t) < 6.0 and her.distance_to(a.body.pos) < 14.0 and her_v < float(a.p.calm_v): return self
	return null
func _name(m) -> String: return "moray" if m is Animal else "her"
func _front(m, from: Vector3) -> Vector3: return m.home_face if m is Animal else _flat(from - her).normalized()
func _flat(q: Vector3) -> Vector3: return Vector3(q.x, 0, q.z)
func _her_helps(a) -> bool:          # she comes to the coral slowly and looks in: that is enough to drive one out
	return a.partner == self and a.t > 2.0 and her.distance_to(a.at.c + Vector3.UP * float(a.at.h)) < 2.4

func _next_head(a):
	var best = null; var bs := INF
	for h in heads:
		if h == a.last or h.get("not_hunted", false): continue
		var s: float = a.body.pos.distance_to(h.c) + rng.randf_range(0.0, 14.0) + (30.0 if _share(a, h) < 0.5 and t - float(a.mind.places[h].t) < 45.0 else 0.0)
		if s < bs: bs = s; best = h
	return best
func _beside(a, h: Dictionary, off: float) -> Vector3:
	if a.side_of != [h.c, a.state]:
		a.side_of = [h.c, a.state]
		a.side = stage.side(a, h.c, _flat(a.body.pos - h.c).normalized())      # chosen once, as it sets out; not a side where another coral stands
		for i in 8:
			var q: Vector3 = h.c + a.side * (float(h.r) + off) + Vector3.UP * (float(h.h) + 0.5); var ok := true
			for s in solids:
				if s != h.solid and _flat(q - s.c).length() < float(s.r) + a.body.half + 0.3 and q.y < s.c.y + float(s.h) + a.body.half + 0.2: ok = false
			if ok and float(floor_y.call(q.x, q.z)) + a.body.half + 0.1 < q.y: break
			a.side = a.side.rotated(Vector3.UP, 0.7 * (i + 1) * (1.0 if i % 2 == 0 else -1.0))
	return h.c + a.side * (float(h.r) + off) + Vector3.UP * (float(h.h) + 0.5)

## ---- the moray: hunts inside the reef, sleeps by day unless it is asked ----
func _moray(a, dt: float) -> void:
	var b = a.body; var goal: Vector3 = b.pos; var v := 0.0; var gape := 0.25 + 0.25 * sin(t * 1.5); a.danger = 0.0
	b.through = null; _wants(a, dt)
	if night != null and night.moray(a, dt) or day != null and day.moray(a, dt): return
	match a.state:
		"rest":      # head out of its hole, breathing
			var tuck := 0.45 if a.spooked or a.mind.aware("her") and her.distance_to(b.pos) < 1.6 else 0.0
			goal = a.home - a.home_face * tuck; v = 0.5; a.doing = "watching from its hole"
			if a.smelt_t < 0.5 and not a.spooked and a.t > 3.0 and a.want.hunger > float(a.p.go_hunger):      # something is in the water: it tastes it, nose out
				_in_hole(a, dt, a.home + a.home_face * 0.22 + a.home_face.cross(Vector3.UP) * 0.10 * sin(t * 1.9)); a.gape = gape; a.doing = "smelling the water"; a.wait += dt
				if a.wait > float(a.p.sniff_s): a.wait = 0.0; _go(a, "trail"); _say(a, "leaves its hole after", "a scent")
				return
			a.wait = 0.0
			_in_hole(a, dt, goal); a.gape = gape; return
		"asked":
			_in_hole(a, dt, a.home + a.home_face * 0.12); a.gape = gape; a.doing = "being asked to hunt"
			if a.partner == null: _go(a, "rest")
			elif a.t > a.wait:
				if rng.randf() < (float(a.p.answers_p) if day == null else float(day.yes_p)): _go(a, "follow"); _say(a, "comes out for", "grouper")
				else: _go(a, "refused"); _say(a, "stays in")
			return
		"refused":
			_in_hole(a, dt, a.home - a.home_face * 0.25); a.gape = gape; a.doing = "watching from its hole"
			if a.t > 4.0: a.partner = null; _go(a, "rest")
			return
		"trail":     # up the current while it smells it, across when it has lost it
			a.doing = "hunting together with the grouper" if a.partner != null else "following a scent"; a.danger = 0.35
			var up: Vector3 = -scent.current.normalized(); var across: Vector3 = up.cross(Vector3.UP)
			var near := _coral_at(b.pos, 1.0)
			if a.smelt_t < 0.6: goal = b.pos + up * 2.0 + across * 0.35 * sin(t * 1.7); v = a.p.cruise; a.cast = signf(sin(t * 1.7))
			else:
				goal = b.pos + across * a.cast * 2.0 - up * 0.3; v = float(a.p.cruise) * 0.8
				if a.smelt_t < 0.6 + dt * 1.5: a.leg = 2.0; a.leg_t = 0.0
				a.leg_t += dt
				if a.leg_t > a.leg: a.leg_t = 0.0; a.leg *= 1.7; a.cast = -a.cast                       # wider every time
				var by := _coral_at(b.pos, 3.5)
				if a.smelt_t > 2.5 and a.t > 6.0 and not by.is_empty(): near = by; goal = by.c; goal.y = b.pos.y      # it was strong here: it tries the nearest hole
			if a.smell > float(a.p.source) * 0.5: v = a.p.slow * 1.4
			goal.y = float(floor_y.call(goal.x, goal.z)) + (0.55 if night == null else 0.22)      # a sleeper's smell lies on the ground
			if not near.is_empty() and (a.smell > float(a.p.source) or a.smelt_t > 2.5) and _flat(b.pos - near.c).length() < float(near.r) + 0.9 and a.t > 2.0: a.at = near; _go(a, "search"); a.wait = _between(a.p.search_s); _say(a, "searches", near.colony_name, near.name)
			elif a.smelt_t > float(a.p.lost_s) or a.t > float(a.p.stay_out_s): _say(a, "loses", "the scent"); a.partner = null; a.want.hunger = minf(a.want.hunger, 0.2); _go(a, "home")
		"follow":
			var g = a.partner
			if g != null and a.mind.since(g, t) > 12.0: _say(a, "loses sight of", "grouper"); g.partner = null; a.partner = null; _go(a, "home")
			elif g == null or a.t > float(a.p.stay_out_s): _go(a, "home")
			else:
				a.doing = "hunting together with the grouper"; v = a.p.cruise
				if g.state == "point" and g.at != null:
					goal = g.at.c + Vector3.UP * float(g.at.h) * 0.45; b.through = g.at.solid; a.danger = 0.8
					if b.pos.distance_to(goal) < float(g.at.r) * 0.55 + 0.25: _go(a, "search"); a.at = g.at; a.wait = _between(a.p.search_s); _say(a, "searches", g.at.colony_name, g.at.name)
				else: goal = a.mind.where(g, b.pos) - g.body.fwd() * 0.9 + Vector3.DOWN * 0.35
		"search":    # in one side of the coral and out of the other
			b.through = a.at.solid; a.danger = 1.0; v = a.p.slow; a.doing = "searching inside a coral"
			var u: float = a.t * 0.9
			goal = a.at.c + Vector3(cos(u) * float(a.at.r) * 0.7, float(a.at.h) * (0.4 + 0.25 * sin(u * 1.7)), sin(u) * float(a.at.r) * 0.7)
			if a.t > a.wait:
				var x := rng.randf(); var g2 = a.partner
				if x < float(a.p.flush_p):
					a.at.colony.lose_one(); _say(a, "eats", "", a.at.name); a.fed += 1; a.want.hunger = 0.0
					if g2 != null: _done(g2)
				elif x < 0.92: a.want.hunger = minf(a.want.hunger, 0.25); _drive_out(a.at, "moray")
				else:
					_say(a, "finds nothing", "", a.at.name); a.want.hunger = minf(a.want.hunger, 0.25)
					if g2 != null: _done(g2)
				_go(a, "home"); a.partner = null; b.through = a.at.solid
		"home":
			var door := _off_floor(a.home + a.home_face * 0.8, b.half + 0.05)      # the ground before it may be higher than the hole
			goal = _to_door(b.pos, a, door)
			v = float(a.p.cruise) * (1.7 if a.spooked else 1.0); a.doing = "going home"
			if b.pos.distance_to(door) < 0.35:   # it turns at the door and backs in, tail first
				_go(a, "back"); a.at = null
		"back":
			a.doing = "going home"; _in_hole(a, dt, a.home); a.gape = gape
			if a.t > 3.5: _go(a, "rest"); _say(a, "is home")
			return
	b.step(dt, goal, v, floor_y, solids, Vector3.ZERO, 0.0, a.spooked)
	a.gape = lerpf(a.gape, gape, 1.0 - exp(-8.0 * dt))

func _coral_at(p: Vector3, off: float) -> Dictionary:
	var best := {}; var bd := off
	if night != null: return best      # the small fish are deep in their corals: by night it is after sleepers
	for h in heads:
		var d: float = _flat(p - h.c).length() - float(h.r)
		if d < bd: bd = d; best = h
	return best

func _off_floor(q: Vector3, h: float) -> Vector3: return Vector3(q.x, maxf(q.y, float(floor_y.call(q.x, q.z)) + h), q.z)

## The way to somebody's door: round to its front first, never over the roof.
func _to_door(from: Vector3, m, goal: Vector3) -> Vector3:
	if _flat(from - m.home).normalized().dot(m.home_face) > 0.6 and from.y < maxf(m.home.y, float(floor_y.call(from.x, from.z))) + 1.2 or from.distance_to(goal) < 0.8: return goal
	var q: Vector3 = m.home + m.home_face * 3.2; q.y = float(floor_y.call(q.x, q.z)) + 0.5
	return q

## In its hole only the head shows; the rest of the body lies straight back into the rock.
func _in_hole(a, dt: float, nose: Vector3) -> void:
	var b = a.body; var k := 1.0 - exp(-2.2 * dt)
	var p0: Vector3 = b.pos
	b.pos = b.pos.lerp(nose + Vector3(0.0, 0.03 * sin(t * 0.8), 0.0) + a.home_face.cross(Vector3.UP) * 0.05 * sin(t * 0.55), k); b.vel = (b.pos - p0) / maxf(dt, 1e-5); b.speed = 0.0
	b.yaw = lerp_angle(b.yaw, atan2(-a.home_face.x, -a.home_face.z), k); b.pitch = lerpf(b.pitch, 0.0, k)
	for i in b.trail.size(): b.trail[i] = b.trail[i].lerp(b.pos - a.home_face * Body.STEP * i, k)

## ---- the small fish ----
func _drive_out(h: Dictionary, by: String) -> void:
	var to = null; var bs := INF
	for q in heads:
		if q == h: continue
		var d: float = q.c.distance_to(h.c)
		if d < bs: bs = d; to = q
	var from: Vector3 = h.c + Vector3.UP * float(h.h) * 0.7
	var dir := Vector3(rng.randf_range(-1, 1), 0.35, rng.randf_range(-1, 1)).normalized()
	bolt = {"pos": from, "vel": dir * 2.2, "to": to, "from": h, "t": 0.0}
	h.colony.send_out(); events.append([snappedf(t, 0.01), h.colony_name, "breaks cover from", by, h.name])

func _bolting(dt: float) -> void:
	if bolt.is_empty(): return
	bolt.t += dt
	var goal: Vector3 = bolt.to.c + Vector3.UP * float(bolt.to.h)
	var zig := Vector3(sin(bolt.t * 9.0), 0.0, cos(bolt.t * 7.0)) * 0.9
	bolt.vel = (bolt.vel as Vector3).lerp((goal - bolt.pos).normalized() * 3.3 + zig, 1.0 - exp(-3.0 * dt))
	bolt.pos += bolt.vel * dt
	bolt.pos.y = maxf(bolt.pos.y, float(floor_y.call(bolt.pos.x, bolt.pos.z)) + 0.3)
	if bolt.pos.distance_to(goal) < 0.6 or bolt.t > 14.0:
		events.append([snappedf(t, 0.01), bolt.from.colony_name, "reaches safety", "", bolt.to.name]); bolt.from.colony.come_back(); bolt = {}

## What the small fish have to fear now: [{pos, reach (m)}] for their colonies (m08_wary/wary_colony.gd threats).
func threats() -> Array:
	var o := []
	for a in animals:
		if a.danger > 0.0: o.append({"pos": a.body.pos, "reach": 0.5 + 2.6 * a.danger * clampf(0.5 + a.body.speed / 3.0, 0.5, 1.3)})
	return o

## A group that bolts for cover frightens the next one, and so on: the fright runs across the garden ahead of the hunter.
func _fright(_dt: float) -> void:
	var al: Dictionary = rec.alarm
	for h in heads:
		var c = h.colony
		if c.n > 0 and float(c.last_scared) / c.n >= float(al.share) / 3.0 and t - float(_alarm_t.get(c, -99.0)) > float(al.again_s):
			_alarm_t[c] = t; _waves.append({"c": c.middle, "t": t, "from": c, "hit": {}})
			events.append([snappedf(t, 0.01), h.colony_name, "takes fright", "", h.name])
	for w in _waves:
		for h in heads:
			var c = h.colony; var d: float = c.middle.distance_to(w.c)
			if c == w.from or w.hit.has(c) or d > float(al.reach_m) or t - w.t < d / float(al.speed): continue
			w.hit[c] = true; _alarm_t[c] = t; c.flinch(1.0 - d / float(al.reach_m))
	while not _waves.is_empty() and t - _waves[0].t > 3.0: _waves.pop_front()
