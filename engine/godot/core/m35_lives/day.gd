## M35 Lives, the day 0.1.0 (ecosystem thread, 23 Dec 2026): what an animal wants here comes from its life (core/m37_days): asleep in its hole at night, hungry in
## the half light, at the cleaners' in the morning, in the shade at noon. The day says what for; how it goes about it, and how it ends, stays with lives.gd:
## the miss, the plea, the no. A plan never breaks into an act between two: it waits until the hunt, or the fright, is over.
## Use: lives.day = Day.new(); day.setup(lives); day.plan(animal, act, at, face); day.yes_p; day.dark
extends RefCounted

const BUSY := ["stalk", "rush", "ask", "guide", "point", "strike", "join", "hide", "cleaned", "asked", "follow", "trail", "search", "refused", "home", "back"]

var L = null
var yes_p := 0.58                    # will the moray come out today? (m37_days)
var dark := false
var met := false                     # it has met her, and goes hunting with her: its life should know
var nosed := {}                      # animal: {t: s since a big snout came into its hole, from: where}
var plans := {}                      # animal: {act, at, face, told, fed}

func setup(lives) -> void: L = lives

func plan(a, act: String, at: Vector3, face := Vector3.ZERO) -> void:
	var p: Dictionary = plans.get(a, {})
	if p.get("act", "") == act and (act == "hunts" or (p.at as Vector3).distance_to(at) < 0.5): return
	plans[a] = {"act": act, "at": at, "face": face if face != Vector3.ZERO else a.home_face, "told": false, "fed": a.fed}

func _take(a) -> void:              # it turns to the next thing of its day, when it is free to
	var p: Dictionary = plans.get(a, {})
	if p.is_empty() or p.told or a.spooked or a.state in BUSY: return
	if a.state == "queue" and L.station_taken and not p.act in ["is cleaned", "waits its turn"]: L._say(a, "gives up its turn", "cleaner")
	p.told = true; a.at = null; a.partner = null; a.there = false
	a.want = {"hunger": 0.3, "itch": 0.1, "tired": 0.0}
	match p.act:
		"hunts", "hunts with", "asks": a.want.hunger = 1.0; L._go(a, "roam" if a.sp == "grouper" else "prowl")
		"is cleaned", "waits its turn": a.want.itch = 1.0; L._go(a, "queue")
		"waits for": L._go(a, "meet")
		"sleeps", "rests": L._go(a, "bed" if a.sp == "grouper" else "rest" if a.body.pos.distance_to(a.home) < 1.0 else "home")
		_: L._go(a, "roam" if a.sp == "grouper" else "rest")

func grouper(a, dt: float) -> bool:
	_take(a)
	var p: Dictionary = plans.get(a, {})
	if p.is_empty(): return false
	if a.state == "roam" and p.act == "hunts" and a.fed == p.fed and a.t > 12.0 and a.want.hunger < 0.7: a.want.hunger = 0.8      # it takes heart again
	a.want.tired = 0.0                    # when it rests is for its day to say
	if a.state == "rest": L._go(a, "bed")
	if not a.state in ["bed", "meet"]: return false
	var b = a.body; var goal: Vector3 = p.at; var v: float = a.p.cruise; var face: Vector3 = p.face; var fin := 0.0; var pale := 0.0; var shake := 0.0; a.danger = 0.0; a.gape = lerpf(a.gape, 0.12 + 0.08 * sin(L.t * 1.3), 1.0 - exp(-3.0 * dt))
	if not p.act in ["sleeps", "rests", "waits for"]: L._go(a, "roam"); return false
	var here: bool = b.pos.distance_to(goal) < 0.6
	if a.state == "bed":
		a.doing = ("asleep in its hole" if p.act == "sleeps" else "resting in the shade" if goal.distance_to(a.home) > 1.0 else "resting under its roof") if here else "going home" if p.act == "sleeps" or goal.distance_to(a.home) < 1.0 else "looking for shade"
		pale = 0.7 if here and p.act == "sleeps" else 0.35 if here else 0.0
		var by: Dictionary = nosed.get(a, {})
		if here and not by.is_empty() and L.t - float(by.t) < 9.0:      # a snout as big as itself in the door: back against the rock, wide awake, fin up
			v = 0.6; goal -= p.face * 0.32; face = by.from - b.pos; fin = 1.0; pale = 0.0; a.doing = "pressed against the back of its hole"; shake = 1.0 if L.t - float(by.t) < 0.8 else 0.0
		elif here: v = 0.25; goal += Vector3(0, 0.02 * sin(L.t * 0.7), 0)
		else: goal = _in(b.pos, goal, p.face); face = Vector3.ZERO      # it goes in nose first, and turns round inside
	else:                               # it knows where she comes in, and hangs there, looking out for her
		a.doing = "waiting for you"
		if here: v = 0.3; face = p.face.rotated(Vector3.UP, 0.5 * sin(L.t * 0.35))
		if a.mind.aware("her"):
			var hp: Vector3 = a.mind.where("her", b.pos); var d: float = b.pos.distance_to(hp)
			face = hp - b.pos; fin = 0.6
			if d < 13.0 and L.her_v < float(a.p.calm_v) and not a.there:
				a.doing = "coming to meet you"; goal = hp + L._flat(b.pos - hp).normalized() * 2.3; v = a.p.cruise
				if d < 3.0: a.there = true; a.t = 0.0; L._say(a, "meets", "her")
			elif a.there:
				fin = 1.0; goal = hp + L._flat(b.pos - hp).normalized() * 2.3; a.doing = "greeting you"; shake = 1.0 if a.t < 1.2 else 0.0
				if a.t > 5.0:              # and then it shows her what it wants
					a.want.hunger = 1.0; p.act = "hunts"; p.at = a.home; met = true; p.fed = a.fed; L._refused_until = L.t + 240.0; L._go(a, "roam"); L._say(a, "shows the way to", "her")
	if a.state == "meet": goal.y = maxf(goal.y, float(L.floor_y.call(goal.x, goal.z)) + 0.7)
	b.step(dt, goal, v, L.floor_y, L.solids, face, 0.0, false)
	a.shake = lerpf(a.shake, shake, 1.0 - exp(-10.0 * dt)); a.fin = lerpf(a.fin, fin, 1.0 - exp(-5.0 * dt)); a.pale = lerpf(a.pale, pale, 1.0 - exp(-0.9 * dt))
	return true

## The way in under a roof: round to the open side first, low, never down through the top.
func _in(from: Vector3, bed: Vector3, open: Vector3) -> Vector3:
	var q: Vector3 = bed + open * 2.6; var off: Vector3 = L._flat(from - bed); var side: float = off.normalized().dot(open)
	if off.length() < 0.8 and absf(from.y - bed.y) < 0.6 or side > 0.75 and from.y < bed.y + 0.5 and off.length() < 4.5: return bed
	return Vector3(q.x, maxf(bed.y, float(L.floor_y.call(q.x, q.z)) + 0.45), q.z)

## The eel's night, seen from afar: low from coral to coral, through each of them. (Where a level has sleepers and beds, night.gd does it by smell.)
func moray(a, dt: float) -> bool:
	_take(a)
	if a.state != "prowl": return false
	var b = a.body; a.doing = "hunting in the dark"; a.danger = 0.3
	if a.at == null: a.at = L._next_head(a); a.t = 0.0
	if a.at == null: return false
	var goal: Vector3 = a.at.c + Vector3.UP * minf(0.45, float(a.at.h) * 0.4); b.through = a.at.solid
	if b.pos.distance_to(goal) < float(a.at.r) * 0.6 + 0.3 or a.t > 45.0: a.last = a.at; a.at = null
	b.step(dt, goal, a.p.slow * 1.3, L.floor_y, L.solids, Vector3.ZERO, 0.0, false)
	a.gape = lerpf(a.gape, 0.25 + 0.2 * sin(L.t * 1.5), 1.0 - exp(-8.0 * dt))
	return true
