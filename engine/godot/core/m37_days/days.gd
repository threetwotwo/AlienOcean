## M37 Days 0.2.0 (ecosystem thread, 23 Dec 2026): a few animals that are somebody live all the time, also while she is away. Each has wants that rise by the
## hour, a home, a memory of every hole, of its partners and of her, and so a day of its own and another one tomorrow. Nobody writes the story: the shark's
## round makes a hole feel unsafe, the owner moves, and two partners become neighbours or fall out.
## Atlas's ideas (atlas/core/atlas_core.h), new and small: fixed steps, so a week in one jump is the same week as minute by minute; one chronicle line for each
## event; take_over() and hand_back() for the near brain (core/m35_lives); report() for what happened near her; save() and load_from() keep all of it.
## Engine-free, seeded. Records: days.json. Pass numbers: PASS.md.
## Use: setup(rec, place, seed, hour); run_to(hour); where(id); tale(since); report(kind, id).
extends RefCounted

const STEP := 1.0 / 12.0             # h: five minutes

var rec := {}
var places := {}                     # id: {kind, pos: Vector3, safe 0..1}
var who := {}                        # id: a plain dictionary, so that it can be saved
var events: Array = []               # [hour, who, verb, whom, where]
var seed_ := 0
var ticks := 0                       # whole steps since hour 0: no sum of small numbers that drifts
var t := 0.0

func setup(record: Dictionary, place: Dictionary, seed_n: int, hour := 6.0) -> void:
	rec = record; seed_ = seed_n; places = place.places; ticks = roundi(hour / STEP); t = ticks * STEP; events = []; who = {}
	for q in place.who:
		var a := {"id": q.id, "sp": q.sp, "home": q.home, "at": q.home, "to": "", "arrive": 0.0, "act": "", "until": t, "acts": 0, "whom": "",
			"hunger": 0.4, "itch": 0.3, "tired": 0.3, "bond": float(rec.bond.start), "fallen": false, "her": float(rec.her.start), "met_her": -999.0,
			"holes": {}, "ate": t, "fails": 0, "sulk": 0.0, "breath": t, "near": false, "waited": -1.0, "moved": t}
		for k in ["hunger", "itch", "tired"]: a[k] = clampf(float(a[k]) + _r(a, k) * 0.3 - 0.15, 0.0, 1.0)
		who[a.id] = a

## A number from 0 to 1 that depends only on the seed, the animal, how many acts it has done, and what it is for: nothing to save, nothing one animal's luck changes in another's.
func _r(a: Dictionary, what: String) -> float: return float(hash([seed_, a.id, int(a.acts), what]) & 0xffffff) / 16777216.0
func _mid(a: Dictionary, q: Array, what: String) -> float: return lerpf(float(q[0]), float(q[1]), _r(a, what))

func run_to(hour: float) -> void:
	var end := floori(hour / STEP + 1e-6)
	while ticks < end: ticks += 1; t = ticks * STEP; _step()

## ---- the clock ----
static func clock(hour: float) -> float: return fposmod(hour, 24.0)
func day() -> int: return floori(t / 24.0)
func light() -> String:
	var h := clock(t); var c: Dictionary = rec.calendar
	if h < float(c.dawn) or h >= float(c.dark): return "dark"
	if h < float(c.sunrise) + 0.6 or h > float(c.sunset) - 0.6: return "half"
	return "day"
func moon() -> float:                # 1 full, 0 new
	return 0.5 + 0.5 * cos(TAU * (t / 24.0 - float(rec.calendar.full_day)) / float(rec.calendar.moon_days))
func egg_night() -> bool:
	var h := clock(t); var night := floori((t - 12.0) / 24.0)          # one night is one night, before and after twelve
	var since := fposmod(night - float(rec.calendar.full_day), float(rec.calendar.moon_days))
	var q: Array = rec.calendar.egg_nights_after_full
	return since >= float(q[0]) - 1.0 and since < float(q[0]) and (h > 19.5 and h < 22.5)

func _step() -> void:
	for id in who:
		var a: Dictionary = who[id]; var p: Dictionary = rec[a.sp]; var asleep: bool = a.act in ["sleeps", "rests", "dozes"]
		for k in ["hunger", "itch", "tired"]: a[k] = clampf(float(a[k]) + float(p[k + "_h"]) * STEP * (0.35 if asleep and k == "hunger" else 1.0), 0.0, 1.0)
		if asleep: a.tired = maxf(0.0, float(a.tired) - 0.17 * STEP)
		_forget(a)
		if a.to != "":
			if t < float(a.arrive): continue
			a.at = a.to; a.to = ""
		if a.near and not a.get("shown", false) and a.act == "is cleaned" and float(a.itch) > 0.1 and t < float(a.until) + 1.0: continue      # near her it takes as long as it takes: the way there, the queue
		if t >= float(a.until):
			if a.get("coming", false) and t < float(a.until) + 1.5: continue      # near her it is still on its way there
			if not a.near or a.get("shown", false): _end(a, p)      # near her its near brain says what came of it (report)
			a.acts += 1; call("_" + a.sp, a, p)

func _forget(a: Dictionary) -> void:
	var d := STEP / 24.0
	a.bond = move_toward(float(a.bond), 0.5, float(rec.bond.heals_day) * d); a.her = move_toward(float(a.her), float(rec.her.start), float(rec.her.fades_day) * d)
	for h in a.holes: a.holes[h] = minf(1.0, float(a.holes[h]) + float(rec.hole.heals_day) * d)
	if a.sp == "moray":
		if not a.fallen and float(a.bond) < float(rec.bond.fallen): a.fallen = true; _say(a, "wants no more of", "grouper")
		elif a.fallen and float(a.bond) > float(rec.bond.made_up): a.fallen = false; _say(a, "is friends again with", "grouper")

func _say(a: Dictionary, verb: String, whom := "", where_ := "") -> void: events.append([snappedf(t, 0.01), a.id, verb, whom, where_ if where_ != "" else a.at])

func _do(a: Dictionary, act: String, place: String, hours: float, whom := "") -> void:
	var again: bool = a.act == act and place == a.at and whom == a.whom      # it only goes on with it: nothing to tell
	a.act = act; a.whom = whom
	var d := 0.0
	if place != a.at: d = _pos(a.at).distance_to(_pos(place)) / float(rec[a.sp].speed) / 3600.0; a.to = place
	a.arrive = t + d; a.until = t + d + maxf(hours, STEP)
	if not again: _say(a, act, whom, place)

func _pos(id: String) -> Vector3: return places[id].pos
func _of(kind: String) -> Array:
	var o := []
	for id in places:
		if places[id].kind == kind: o.append(id)
	return o
func _pick(a: Dictionary, kind: String, what: String, reach := 1e9) -> String:
	var o := _of(kind).filter(func(q): return _pos(q).distance_to(_pos(a.home)) < reach)
	return a.at if o.is_empty() else o[mini(int(_r(a, what) * o.size()), o.size() - 1)]
func _taken(place: String, but := "") -> String:      # who is busy there
	for id in who:
		if id != but and who[id].at == place and who[id].to == "" or id != but and who[id].to == place: return id
	return ""
func _one(sp: String) -> Dictionary:
	for id in who:
		if who[id].sp == sp: return who[id]
	return {}

## ---- what an act has brought, when it is over ----
func _end(a: Dictionary, p: Dictionary) -> void:
	match a.act:
		"hunts", "hunts with":
			var q := float(p.alone_p)
			if a.act == "hunts with": q = float(rec.grouper.with_p)
			if a.sp == "grouper" and light() == "half": q = minf(0.9, q * (float(p.half_light) if a.act == "hunts" else 1.15))
			if a.act == "hunts with" and a.sp == "moray": return      # the grouper's end tells for both
			if _r(a, "catch") < q: _ate(a)
			else: a.fails += 1; _say(a, "comes away empty")
			if a.act == "hunts with":
				var m := _one("moray"); var good: bool = a.fails == 0; var k := float(rec.bond.good) if good else -float(rec.bond.bad)
				for x in [a, m]: x.bond = clampf(float(x.bond) + k, 0.0, 1.0)
				if good: m.hunger = maxf(0.0, float(m.hunger) - 0.35)
				elif not good: a.sulk = t + 3.0
		"searches", "searches elsewhere":
			if _r(a, "catch") < float(p.eat_p): _ate(a)
		"feeds": a.hunger = maxf(0.0, float(a.hunger) - 0.6); a.ate = t
		"is cleaned": a.itch = 0.0
		"breathes": a.breath = t
func _ate(a: Dictionary) -> void: a.hunger = maxf(0.0, float(a.hunger) - 0.7); a.ate = t; a.fails = 0; a.itch = minf(1.0, float(a.itch) + 0.1); _say(a, "eats")

## ---- the grouper that asks ----
func _grouper(a: Dictionary, p: Dictionary) -> void:
	var l := light(); var h := clock(t)
	if l == "dark": _do(a, "sleeps", a.home, _until(5.2 + _r(a, "wake") * 0.8)); return
	if h < 8.0 and int(a.moved) / 24 != day() and float(a.holes.get(a.home, 1.0)) < float(p.house_low): _move_house(a, p)
	if a.act == "waits for" and a.whom == "her": pass
	elif h < 10.0 and float(a.her) > float(rec.her.waits_from) and float(a.met_her) < floorf(t / 24.0) * 24.0 and float(a.waited) < day():
		a.waited = float(day()); _do(a, "waits for", _of("door")[0], 1.0 + _r(a, "wait"), "her"); return
	var want_food: bool = float(a.hunger) > float(p.full)
	var pal := _one("moray"); var could_ask: bool = a.fails > 0 and t > float(a.sulk) and a.act != "asks" and pal.at == pal.home and pal.to == "" and not pal.near and (not pal.fallen or float(pal.bond) > float(rec.bond.tries_again))
	if want_food and l == "half" and not could_ask and a.act != "asks": _do(a, "hunts", _pick(a, "food", "where", float(p.range_m)), _mid(a, p.hunt_h, "long") * 0.7); return
	if l == "day" and a.itch > 0.45 and float(a.itch) > float(a.hunger) * 0.75:
		var s: String = _of("cleaner")[0]; var b := _taken(s, a.id)
		if b == "": _do(a, "is cleaned", s, _mid(a, p.clean_h, "long")); return
		if a.act != "waits its turn": _do(a, "waits its turn", _of("queue")[0], 0.25 + 0.4 * _r(a, "patience"), b); return
		_say(a, "gives up its turn", b)
	if want_food:
		if could_ask: _do(a, "asks", pal.home + "_door", STEP, pal.id); return
		if a.act == "asks" and a.whom != "":
			var m2: Dictionary = who[a.whom]
			var yes := yes_p()
			if m2.act == "sleeps" and not m2.near and _r(a, "yes") < yes:
				var w := _pick(a, "food", "where", float(p.range_m)); var n := _mid(a, p.hunt_h, "long")
				_say(m2, "comes out for", a.id, m2.home); _do(a, "hunts with", w, n, m2.id); _do(m2, "hunts with", w, n + STEP, a.id); return
			_say(m2, "stays in, whatever is asked by", a.id, m2.home); a.sulk = t + 2.5
			for x in [a, m2]: x.bond = maxf(0.0, float(x.bond) - float(rec.bond.refused))      # a no makes the next no likelier
		if h > 14.0 or h < 10.0: _do(a, "hunts", _pick(a, "food", "where", float(p.range_m)), _mid(a, p.hunt_h, "long")); return
	if _r(a, "stroll") < 0.35: _do(a, "goes its round", _pick(a, "food", "where", float(p.range_m)), 0.4 + 0.5 * _r(a, "long")); return
	_do(a, "rests", _pick(a, "shade", "where", 60.0) if h > 9.5 and h < 15.5 else a.home, _mid(a, p.shade_h, "long"))

## Will the moray come out for it? What they have been through counts, and how hungry it is.
func yes_p() -> float:
	var m := _one("moray"); var y := clampf(float(rec.moray.yes_p) + 0.9 * (float(m.bond) - 0.5) + 0.3 * (float(m.hunger) - 0.5), 0.02, 0.95)
	return y * 0.35 if m.fallen and float(m.bond) < float(rec.bond.tries_again) else y

func _until(clock_h: float) -> float: var q := fposmod(clock_h - clock(t), 24.0); return q if q < 14.0 else 0.25      # just past it, and still dark: a little longer

## ---- its partner ----
func _moray(a: Dictionary, p: Dictionary) -> void:
	if light() == "dark" and float(a.tired) < 0.9:
		if float(a.hunger) > float(p.full) or _r(a, "out") < 0.33: _do(a, "hunts", _pick(a, "food", "where", float(p.range_m)), _mid(a, p.hunt_h, "long")); return
		_do(a, "sleeps", a.home, 0.6); return
	if clock(t) < 9.0 and int(a.moved) / 24 != day() and float(a.holes.get(a.home, 1.0)) < float(p.house_low): _move_house(a, p)
	if float(a.itch) > 0.6 and light() == "day": a.itch = 0.0; _say(a, "is cleaned at home by", "shrimps")      # they live in its hole
	_do(a, "sleeps", a.home, 1.0 if light() != "dark" else 0.5)

## ---- the old turtle: habits as old as it is ----
func _turtle(a: Dictionary, p: Dictionary) -> void:
	var h := clock(t); var dark := light() == "dark"
	if egg_night() and a.act != "watches the eggs": _do(a, "watches the eggs", "trees", 1.5); return
	if t - float(a.breath) > (_mid(a, p.breath_night_h, "air") if dark else _mid(a, p.breath_day_h, "air")) and a.act != "breathes": _do(a, "breathes", "air", STEP); return
	if dark: _do(a, "sleeps", a.home, _mid(a, p.breath_night_h, "long")); return
	if h > float(p.clean_from) and h < 11.5 and float(a.itch) > 0.3 and _taken(_of("cleaner")[0], a.id) in ["", "grouper"]:
		var g := _taken(_of("cleaner")[0], a.id)
		if g != "" and not who[g].near and who[g].to == "": _give_way(who[g], a)
		_do(a, "is cleaned", _of("cleaner")[0], _mid(a, p.clean_h, "long")); return
	if h < float(p.clean_from) and float(a.itch) > 0.3: _do(a, "sleeps", a.home, float(p.clean_from) - h); return      # the cleaners first, then breakfast
	if h > 11.0 and h < 14.5 and float(a.hunger) < 0.7: _do(a, "dozes", "trees", minf(0.5, _mid(a, p.doze_h, "long"))); return
	_do(a, "feeds", _pick(a, "sponge", "where"), minf(0.6, _mid(a, p.feed_h, "long")))

## ---- the shark with the torn fin: its round moves everybody's house ----
func _shark(a: Dictionary, p: Dictionary) -> void:
	if light() == "dark" or light() == "half" and clock(t) > 12.0:
		if egg_night() and _r(a, "eggs") < 0.6: _do(a, "goes to look at the eggs", "trees", 1.0); return
		if a.act == "searches" and a.at in _of("hole") and not a.near: _nose_in(a)
		var night := floori((t - 12.0) / 24.0)      # one night it takes this reef, another night another one
		if fposmod(float(hash([seed_, "round", night]) & 0xffff) / 65536.0, 1.0) > float(p.here_p) * (float(p.moon_far) if moon() > 0.6 else 1.0): _do(a, "searches elsewhere", "far", 1.5); return
		if float(a.hunger) > float(p.full) or _r(a, "out") < 0.5:
			var o := _of("hole"); var best := ""; var bs := -1.0; var far := 45.0 * (float(p.moon_far) if moon() > 0.6 else 1.0)
			for q in o:
				var owner := _owner(q); var s := _r(a, "hole" + q) * (1.0 + (0.35 if owner != "" else 0.0)) * exp(-_pos(q).distance_to(_pos("reef")) / far) * (0.2 if q == a.at else 1.0)
				if s > bs: bs = s; best = q
			_do(a, "searches", best, _mid(a, p.search_h, "long")); return
		_do(a, "goes its round", _pick(a, "food", "where"), 0.7); return
	if float(a.itch) > 0.6 and clock(t) > 15.5 and clock(t) < 17.0:
		var c: String = _of("cleaner")[0]; var b := _taken(c, a.id)
		if b == "grouper" and not who[b].near and who[b].to == "": _give_way(who[b], a)
		if b in ["", "grouper"]: _do(a, "is cleaned", c, 0.5); return
	_do(a, "sleeps", a.home, 1.0)

func _give_way(g: Dictionary, to: Dictionary) -> void:
	_say(g, "makes room for", to.id); g.itch = float(g.itch) * 0.6; g.act = "makes room"; g.until = t; g.at = _of("queue")[0]

func _nose_in(s: Dictionary, seen := false) -> void:
	var o := _owner(s.at)
	if o == "" or who[o].near and not seen or float(who[o].get("nosed", -99.0)) > t - 8.0: return      # a second look the same night tells nobody anything new
	var a: Dictionary = who[o]
	a["nosed"] = t
	a.holes[s.at] = clampf(float(a.holes.get(s.at, 1.0)) - float(rec.hole.visit) * (1.0 if a.at == s.at else 0.6), 0.0, 1.0)
	for q in _of("hole"):               # and what lies close by feels no safer: it moves away, not next door
		if q != s.at and _pos(q).distance_to(_pos(s.at)) < float(rec.hole.near_m): a.holes[q] = clampf(float(a.holes.get(q, 1.0)) - float(rec.hole.visit) * 0.8, 0.0, 1.0)
	if a.at == s.at: a.tired = minf(1.0, float(a.tired) + 0.2); _say(s, "puts its head into the hole of", o)
	else: _say(s, "smells about in the empty hole of", o)

func _owner(hole: String) -> String:
	for id in who:
		if who[id].home == hole: return id
	return ""
func _worth(a: Dictionary, hole: String) -> float: return float(a.holes.get(hole, 1.0)) * float(places[hole].get("safe", 0.7))

func _move_house(a: Dictionary, p: Dictionary) -> void:
	var best := ""; var bs := _worth(a, a.home) + 0.12
	for q in _of("hole"):
		if q == a.home: continue
		var o := _owner(q); var s := _worth(a, q) - _pos(q).distance_to(_pos(a.home)) / float(p.holes_m) * 0.22 + (_r(a, "like" + q) - 0.5) * 0.12 - (0.1 if o != "" else 0.0)
		if s > bs: bs = s; best = q
	if best == "": return
	var from: String = a.home; var had := _owner(best); a.home = best; a.moved = t; a.holes[best] = 1.0
	_say(a, "moves house", from, best)
	if had != "":                       # it was somebody's: the bigger one has it, the other goes to what is left
		var b: Dictionary = who[had]; b.home = from; b.holes[from] = maxf(float(b.holes.get(from, 1.0)), 0.8); b.moved = t
		if b.at == best and not b.near: b.act = ""; b.until = t
		b.bond = maxf(0.0, float(b.bond) - 0.2); a.bond = maxf(0.0, float(a.bond) - 0.1); _say(a, "takes the hole of", had, best)
	elif a.sp in ["grouper", "moray"]:
		var o2 := _one("moray" if a.sp == "grouper" else "grouper")
		if not o2.is_empty() and _pos(o2.home).distance_to(_pos(best)) < 6.0: a.bond = minf(1.0, float(a.bond) + 0.1); o2.bond = minf(1.0, float(o2.bond) + 0.1); _say(a, "is now a neighbour of", o2.id, best)

## ---- the near brain and she ----
## Near her the day still says what it does next; how it goes, and what comes of it, is the near brain's (report). Two that are both near hunt together there.
## shown: only its body is here (comer.gd): it goes where its day says, and what comes of it is still drawn by the day's own odds.
func take_over(id: String, shown := false) -> Dictionary: who[id].near = true; who[id].shown = shown; _say(who[id], "is seen"); return who[id]
func hand_back(id: String, place: String) -> void:
	var a: Dictionary = who[id]; a.near = false; a.shown = false; a.coming = false; a.at = place; a.to = ""; a.act = ""; a.until = t; _say(a, "goes on with its day")
## What happened near her: "helped", "watched", "rushed", "looked_in" (her), "eats", "cleaned", "met", "good_hunt", "bad_hunt" (its own near brain).
func report(kind: String, id: String) -> void:
	var a: Dictionary = who[id]
	match kind:
		"eats": _ate(a)
		"cleaned": a.itch = 0.0
		"there": a.until = t + maxf(STEP, float(a.until) - float(a.arrive)); a.arrive = t; a.coming = false      # it has got there: now its time begins
		"nosed": _nose_in(a, true)
		"made_room": a.itch = float(a.itch) * 0.6; _say(a, "makes room for", "turtle")
		"gave_up":
			_say(a, "gives up its turn", "turtle"); a.itch = minf(float(a.itch), 0.44)
			if a.act in ["is cleaned", "waits its turn"]: a.until = t
		"met": a.act = "hunts"; a.whom = "her"; a.until = t + 0.8; a.fails = 1; a.met_her = t; _say(a, "meets", "her")
		"refused": a.sulk = t + 2.5; a.bond = maxf(0.0, float(a.bond) - float(rec.bond.refused)); var m := _one("moray"); m.bond = maxf(0.0, float(m.bond) - float(rec.bond.refused))
		"good_hunt", "bad_hunt":
			for x in [a, _one("moray")]: x.bond = clampf(float(x.bond) + (float(rec.bond.good) if kind == "good_hunt" else -float(rec.bond.bad)), 0.0, 1.0)
		_: a.her = clampf(float(a.her) + float(rec.her[kind]), 0.0, 1.0); a.met_her = t; _say(a, {"helped": "is helped by", "watched": "is watched by", "rushed": "is scared by", "looked_in": "is looked in on by"}[kind], "her")

func where(id: String) -> Vector3:
	var a: Dictionary = who[id]
	if a.to == "": return _pos(a.at)
	var d := _pos(a.at).distance_to(_pos(a.to)); var left := maxf(0.0, float(a.arrive) - t) * 3600.0 * float(rec[a.sp].speed)
	return _pos(a.to).lerp(_pos(a.at), clampf(left / maxf(d, 0.01), 0.0, 1.0))

## What is worth telling of the time she was away.
const NEWS := ["moves house", "takes the hole of", "is now a neighbour of", "wants no more of", "is friends again with", "puts its head into the hole of", "watches the eggs", "waits for", "meets"]
func tale(since: float) -> Array: return events.filter(func(e): return e[0] >= since and e[2] in NEWS)

func save() -> Dictionary: return {"m37": 1, "seed": seed_, "ticks": ticks, "who": who.duplicate(true), "events": events.duplicate(true)}
func load_from(d: Dictionary, record: Dictionary, place: Dictionary) -> void:
	rec = record; places = place.places; seed_ = int(d.seed); ticks = int(d.ticks); t = ticks * STEP; who = d.who.duplicate(true); events = d.events.duplicate(true)
	for id in who: who[id].near = false; who[id].shown = false; who[id].coming = false      # she has gone: they live on by themselves
