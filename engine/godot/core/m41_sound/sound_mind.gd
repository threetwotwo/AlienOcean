## The mind of the game's sound 1.1.0 (29 Dec 2026, sound thread). It knows no engine: numbers from the game come in (how deep, how fast, how hard), and it says which
## small pieces of real recordings are to be heard, when, how loud and where. What goes with what is written in recipes.json, not here:
##   numbers  the game's own, by name (what the ear sends: adapters/godot/sound_ear.gd)
##   curve    ["speed", [[0, -60], [1, -12]]]: a number turned into decibels (or Hz, or a count), straight between the points
##   bed      a layer that never stops: it wanders through long recordings, never the same stretch twice running; its level follows its curves
##   cue      a thing that happens: a handful of pieces laid over one another, each picked by what fits, none that was heard a moment ago
##   rain     small things that go on for ever, each on its own and somewhere else about the ear, or about "at" (the reef's shrimps, real raindrops): so many a second, as its curves say
##   start    what sets a cue off when a number passes a mark
##   word     a cue with "ways": Atlas says something, in notes of the scale the music is written in, each time another way
##   again    [15, 32]: seconds until it may come again, another number each time
##   flutter  [dB, Hz]: a bed that beats like blades going by
##   pitch    a bed that is a machine turns faster and higher with its curve (Hz); water, breath and animals never change theirs
##   clock    [number, mark]: a new number, the seconds since that one went over the mark (0 while it is under): what goes on can settle
## Same numbers, same seed: the same sound, whatever the picture rate.
class_name SoundMind
extends RefCounted

const SILENT := -60.0
var book: Dictionary; var bank: Dictionary; var rng := RandomNumberGenerator.new()
var n := {}                    # the numbers as they are now
var t := 0.0
var beds := {}                 # name -> {"db", "lanes": [{"file", "from", "s", "left", "side"}]}
var due: Array = []            # pieces that wait for their moment, the next one last
var hush := 0.0                # dB the beds are held down by just now (0 or less); a layer of a cue may ask for its share too
var played := {}               # cue -> how often (checks)
var logs := false; var log: Array = []      # checks: [when, cue, her speed] of all that was said
var _hush_to := 0.0; var _hush_till := -1.0; var _hush_back := 1.0
var _way := {}; var _gap := {}; var _talks := -1.0      # the way a word was said last; until when Atlas is speaking
var _said := {}                # family -> the pieces heard last
var _since := {}; var _armed := {}; var _last := {}; var _next := {}; var _dice := RandomNumberGenerator.new(); var _rests := {}

## the book as the game plays it: what is marked "not_yet" (made, Gary has not said yes) stays out, or keeps its old lines; all = true: with everything that waits; lot: with what waits for that one yes ("lot": "rain" beside "not_yet")
static func agreed(recipes: Dictionary, all := false, lot := "") -> Dictionary:
	for part: String in ["beds", "cues", "rains", "buses"]:
		for k: String in recipes[part].keys():
			var w = recipes[part][k].get("not_yet"); if w == null: continue
			var in_: bool = all or (lot != "" and recipes[part][k].get("lot", "") == lot)
			if w is Dictionary and in_: recipes[part][k].merge(w, true)
			if w is Dictionary or in_: recipes[part][k].erase("not_yet")
			else: recipes[part].erase(k)
	recipes.starts = recipes.starts.filter(func(q): return recipes.cues.has(q.cue)); return recipes
## without the recipes whose recordings are not there (the files are older than the book: tools/fetch_assets.py); all others play
static func known(recipes: Dictionary, grains: Dictionary) -> Array:
	var gone := []
	for b: String in recipes.beds.keys(): if not grains.beds.has(recipes.beds[b].of): gone.append(b); recipes.beds.erase(b)
	for part: String in ["cues", "rains"]:
		for k: String in recipes[part].keys(): if _of(recipes[part][k]).any(func(f): return not grains.grains.has(f)): gone.append(k); recipes[part].erase(k)
	recipes.starts = recipes.starts.filter(func(q): return recipes.cues.has(q.cue)); return gone
static func _of(r: Dictionary) -> Array: return r.get("layers", []).map(func(l): return l.of) + ([r.of] if r.has("of") else [])      # (a word of notes may have layers beside it)
## the packs of pieces a book needs
static func packs(recipes: Dictionary) -> Array:
	var out := {}
	for part: String in ["cues", "rains"]:
		for k: String in recipes[part]: for f: String in _of(recipes[part][k]): out[f] = true
	return out.keys()

func _init(recipes: Dictionary, grains: Dictionary, seed_ := 29) -> void:
	book = recipes; bank = grains; rng.seed = seed_; _dice.seed = seed_ + 1000
	for b: String in book.beds: beds[b] = {"db": SILENT, "hz": 0.0, "lanes": range(int(book.beds[b].get("lanes", 2))).map(func(k): return {"left": -1.0, "file": {}, "from": 0.0, "side": k, "fresh": false})}

# ------------------------------------------------------------------ reading a recipe
static func bend(p: Array, x: float) -> float:
	if x <= p[0][0]: return p[0][1]
	for i in range(1, p.size()): if x <= p[i][0]: return lerpf(p[i - 1][1], p[i][1], (x - p[i - 1][0]) / maxf(float(p[i][0]) - float(p[i - 1][0]), 1e-9))
	return p[-1][1]
## a plain number, a curve, or a list of them added up
func value(v, with := {}) -> float:
	if v is Array:
		if v.size() == 2 and v[0] is String: return bend(v[1], float(with.get(v[0], n.get(v[0], 0.0))))
		var s := 0.0
		for q in v:
			s += value(q, with)
			if s < -68.0: break      # (silent already: the rest of its curves cannot bring it back)
		return s
	return float(v)
func _rest(what: String) -> float:      # how long until it may come again; each cue has its own dice, so that a cue mixed alone comes when it comes in the whole
	var a = book.cues[what].get("again", 0.0); if not a is Array: return _between(a)
	if not _rests.has(what): _rests[what] = RandomNumberGenerator.new(); _rests[what].seed = _dice.seed + what.hash()
	return _rests[what].randf_range(a[0], a[1])
func _between(v, with := {}) -> float:      # [lo, hi]: anywhere between; else as value()
	if v is Array and v.size() == 2 and not v[0] is String and not v[0] is Array: return rng.randf_range(v[0], v[1])
	return value(v, with)

# ------------------------------------------------------------------ the scale
## the music's own notes: step 0 is the root, five steps an octave (book.scale: {"root": Hz, "steps": [0, 2, 4, 7, 9]}); the number "key" moves the root with the music, in semitones
func note(step: float) -> float:
	var S: Array = book.scale.steps; var i := roundi(step); var m := S.size(); return float(book.scale.root) * pow(2.0, (floorf(float(i) / m) * 12.0 + float(S[posmod(i, m)]) + float(n.get("key", 0.0))) / 12.0)
## how far (a share of itself) this pitch is from the nearest note
func astray(hz: float) -> float:
	var up := 12.0 * log(hz / float(book.scale.root)) / log(2.0) - float(n.get("key", 0.0)); var best := 99.0
	for q in book.scale.steps: var d := fposmod(float(q) - up + 6.0, 12.0) - 6.0; if absf(d) < absf(best): best = d
	return pow(2.0, best / 12.0) - 1.0

# ------------------------------------------------------------------ choosing
## a piece of this family that fits: by = what of it is asked for ("hz", "len", "bright", "raw"), want = how much. Not one of those heard last
func choose(fam: String, by := "", want := 0.0, tune := 0.0) -> int:
	var G: Array = bank.grains[fam]; var said: Array = _said.get_or_add(fam, []); var keep := mini(int(G.size() * 0.75), 70); var best := -1; var top := -INF
	for i in G.size():
		if i in said: continue
		var fit := rng.randf()
		if by != "": var has: float = float(G[i].n) / bank.rate if by == "len" else float(G[i].get(by, 0.0)); fit = fit * 0.5 - (absf(has - want) / 12.0 if by == "raw" else absf(log(maxf(has, 1e-3) / maxf(want, 1e-3))) * 1.6)
		if tune > 0.0: fit -= tune * minf(absf(astray(float(G[i].hz))) * 9.0, 0.9)      # (of what fits, rather one that is in tune)
		if fit > top: top = fit; best = i
	said.append(best)
	while said.size() > keep: said.pop_front()
	return best

# ------------------------------------------------------------------ what happens
## at: where (world); INF = nowhere, all round. with: this one's own numbers (size, speed...), read before the game's
func cue(what: String, at := Vector3.INF, with := {}) -> void:
	if with.has("word"): what += " " + String(with.word)
	var c: Dictionary = book.cues.get(what, {}); if c.is_empty(): return
	if t - float(_last.get(what, -INF)) < float(_gap.get(what, 0.0)): return
	if c.has("ways") and not _free(c): return
	_gap[what] = _rest(what); _last[what] = t; played[what] = int(played.get(what, 0)) + 1; if logs: log.append([snappedf(t, 0.001), what, snappedf(float(n.get("speed", 0.0)), 0.01), at])
	if c.has("ways"): _sing(what, c, at, with)
	for l: Dictionary in c.get("layers", []):
		if l.has("only") and value(l.only, with) <= 0.0: continue
		var many := _between(l.get("many", 1), with); var count := int(many) + (1 if rng.randf() < many - floorf(many) else 0)
		for k in count:
			var db := value(l.get("db", 0.0), with) + rng.randf_range(-1.0, 1.0) * float(l.get("loose", 1.5)) + hush * float(l.get("hush", 0.0)); if db < -52.0: continue
			var i := choose(l.of, l.get("by", ""), value(l.get("want", 0.0), with) * exp(clampf(rng.randfn(), -1.8, 1.8) * float(l.get("vary", 0.0))), float(l.get("tune", 0.0))); if i < 0: continue
			var off := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * float(l.get("spread", 0.0))
			if l.has("sides") and at != Vector3.INF: off += (at - (n.get("at_ear", at + Vector3.BACK) as Vector3)).cross(Vector3.UP).normalized() * value(l.sides, with) * (float(k % 2) * 2.0 - 1.0)      # one left, one right
			var late := maxf(_between(l.get("after", 0.0), with), 0.0)      # sinks: dB a second, what comes later is softer
			_wait({"t": t + late, "of": l.of, "i": i, "db": db - late * float(l.get("sinks", 0.0)), "at": at + off if at != Vector3.INF else Vector3.INF, "bus": l.get("bus", "sea"), "rate": _rate(l, i, with), "cue": what, "rides": l.get("rides", "")})
	for q: String in c.get("instead", {}): _last[q] = t + float(c.instead[q]); _gap[q] = _rest(q)      # (it stands in for these: a gasp in the air is the next breath)
	if c.has("hush"):
		var h: Array = c.hush; var deep := value(h[0], with)
		if deep < _hush_to or t > _hush_till: _hush_to = deep; _hush_till = t + value(h[1], with); _hush_back = float(h[2])
## a machine's or a whoosh's own rate; else a hair off, never twice the same (a bubble with "tune" leans that hair toward the nearest note)
func _rate(l: Dictionary, i: int, with: Dictionary) -> float:
	var live := float(l.get("live", 0.03)); var r := 1.0 + rng.randf_range(-1.0, 1.0) * live
	if l.has("tune"): r = 1.0 + clampf(astray(float(bank.grains[l.of][i].hz)), -live, live)
	return r * value(l.get("rate", 1.0), with)

# ------------------------------------------------------------------ Atlas speaks
func _free(c: Dictionary) -> bool: return c.get("over", false) or _talks - t < float(c.get("waits", 0.6))      # one word after another: it waits a moment for its turn, or is left unsaid
## ways: [[step, shape, when, dB], ...]: one is taken, not the last one; the whole word may sit a step or two higher or lower (moves), and is said a little faster or slower. Steps are the music's
## notes, so no word is ever out of tune with it. "step": a curve the word climbs along (the reading light over an animal, the picture he draws)
func _sing(what: String, c: Dictionary, at: Vector3, with: Dictionary) -> void:
	var W: Array = c.ways; var k := rng.randi() % W.size()
	if W.size() > 1: while k == int(_way.get(what, -1)): k = rng.randi() % W.size()
	_way[what] = k; var M: Array = c.get("moves", [0]); var up: float = float(M[rng.randi() % M.size()]) + value(c.get("step", 0.0), with); var pace := rng.randf_range(0.9, 1.14); var from := t if c.get("over", false) else maxf(t, _talks + 0.05); var end := from
	for q: Array in W[k]:
		var hz := note(float(q[0]) + up); var i := _syllable(c.of, hz, q[1]); var g: Dictionary = bank.grains[c.of][i]; var rate := hz / float(g.hz); var when := from + float(q[2]) * pace
		var db := value(c.get("db", 0.0), with) + (float(q[3]) if q.size() > 3 else 0.0) + rng.randf_range(-1.0, 1.0) * float(c.get("loose", 0.8)) - maxf(log(hz / 587.0) / log(2.0), 0.0) * 3.0      # (high notes carry: softer)
		_wait({"t": when, "of": c.of, "i": i, "db": db, "at": at, "bus": c.get("bus", "atlas"), "rate": rate * (1.0 + rng.randf_range(-0.003, 0.003)), "cue": what, "rides": c.get("rides", "")}); end = maxf(end, when + float(g.n) / bank.rate / rate)
	if not c.get("over", false): _talks = end
## a piece of this shape that has to be bent least to land on the note, not the one just heard
func _syllable(fam: String, hz: float, shape: String) -> int:
	var G: Array = bank.grains[fam]; var said: Array = _said.get_or_add(fam, []); var best := 0; var top := -INF
	for i in G.size():
		if shape != "" and G[i].get("shape", shape) != shape: continue
		var fit := rng.randf() * 0.3 - absf(log(float(G[i].hz) / hz)) * 3.0 - (1.0 if i in said else 0.0)
		if fit > top: top = fit; best = i
	said.append(best); if said.size() > 4: said.pop_front()
	return best
func _wait(g: Dictionary) -> void:
	var lo := 0; var hi := due.size()
	while lo < hi: var mid := (lo + hi) >> 1; if due[mid].t > g.t: lo = mid + 1
	else: hi = mid
	due.insert(lo, g)
## the pieces whose moment has come
func take() -> Array:
	var out := []
	while not due.is_empty() and due[-1].t <= t + 1e-6: out.append(due.pop_back())
	return out

func tick(dt: float, numbers: Dictionary, now: float) -> void:
	n = numbers; t = now
	for k: String in book.get("clocks", {}):
		var c: Array = book.clocks[k]; if float(n.get(c[0], 0.0)) <= float(c[1]): _since.erase(k)
		elif not _since.has(k): _since[k] = t
		n[k] = t - float(_since.get(k, t))
	for s: Dictionary in book.get("starts", []): _start(s)
	for r: String in book.get("rains", {}): _rain(r, book.rains[r])
	if t > _hush_till: _hush_to = 0.0
	hush += (_hush_to - hush) * (1.0 - exp(-dt / (0.05 if _hush_to < hush else _hush_back * 0.45)))
	_odd = not _odd; var turn := _odd
	for b: String in beds:      # what beats or turns is worked out every tick, all the rest every other one, by turns: it glides anyway
		var r: Dictionary = book.beds[b]; var m: Dictionary = beds[b]; turn = not turn; m.owed = float(m.get("owed", 0.0)) + dt; m.now = turn or r.has("flutter") or r.has("pitch")
		if m.now: _bed(b, r, m, m.owed); m.owed = 0.0
var _odd := false
## a number that climbs over a mark (over) or falls under one (under); it has to come back a way (slack) before it counts again
func _start(s: Dictionary) -> void:
	var x := float(n.get(s.when, 0.0)); var up := s.has("over"); var mark := float(s.over if up else s.under); var id := "%s %s %s" % [s.cue, s.when, mark]; var slack := float(s.get("slack", 0.2))
	var past := x > mark if up else x < mark
	if not _armed.has(id): _armed[id] = not past
	if past and _armed[id]:
		_armed[id] = false; var with := {}; for k: String in s.get("with", {}): with[k] = value(s.with[k])
		cue(s.cue, n.get(s.get("at", ""), Vector3.INF), with)
	elif not past and absf(x - mark) > slack: _armed[id] = true
## (its own dice: how often it falls never changes what else is chosen)
func _rain(id: String, r: Dictionary) -> void:
	var rate := value(r.rate)
	if rate <= 0.0: _next.erase(id); return
	if not _next.has(id): _next[id] = t - log(maxf(_dice.randf(), 1e-4)) / rate
	for k in 8:
		if _next[id] > t: return
		var i := _pick(r.of); var a := _dice.randf() * TAU; var up := _dice.randf_range(r.up[0], r.up[1]); var d := lerpf(r.far[0], r.far[1], sqrt(_dice.randf())); var way := Vector3(cos(a), up, sin(a)).normalized() * d
		var db := value(r.db) + minf(_dice.randfn() * float(r.loose), float(r.get("top", INF))); _next[id] -= log(maxf(_dice.randf(), 1e-4)) / rate
		if db > -52.0: _wait({"t": t, "of": r.of, "i": i, "db": db, "at": n.get(r.get("at", "at_ear"), Vector3.ZERO) + way, "bus": r.bus, "rate": 1.0 + _dice.randf_range(-1.0, 1.0) * float(r.live), "cue": id, "rides": ""})
func _pick(fam: String) -> int:
	var many: int = bank.grains[fam].size(); var said: Array = _said.get_or_add(fam, []); var i := _dice.randi() % many
	while i in said: i = (i + 1) % many
	said.append(i); if said.size() > int(many * 0.6): said.pop_front()
	return i
func _bed(_id: String, r: Dictionary, b: Dictionary, dt: float) -> void:
	var to := clampf(value(r.db) + hush * float(r.get("hush", 1.0)), SILENT, 12.0); var slow := float(r.get("rise", 0.4) if to > b.db else r.get("fall", 0.6))
	b.db += (to - b.db) * (1.0 - exp(-dt / maxf(slow, 1e-3))); var turns := 1.0
	if r.has("pitch"): var hz := value(r.pitch); b.hz = hz if b.hz <= 0.0 else b.hz * exp(log(hz / b.hz) * (1.0 - exp(-dt / float(r.get("glide", 0.25)))))
	var asleep: bool = b.db < -62.0 and to < -62.0      # (half of all beds, most of the time)
	if r.has("flutter"): b.beat = fposmod(float(b.get("beat", 0.0)) + dt * value(r.flutter[1]), 1.0)      # the blades go by: a soft beat, faster with the rotors
	for l: Dictionary in b.lanes:
		if r.has("pitch"): turns = b.hz / float(l.file.get("hz", b.hz))
		l.rate = turns; l.left -= dt * turns; l.fresh = false
		if r.has("sways") and not asleep: var h := float(l.side) * 2.6 + float(_id.hash() % 97); var u := t * float(r.get("pace", 1.0)); l.sway = float(r.sways) * (0.6 * sin(u * 0.83 + h) * sin(u * 0.21 + h * 1.7) + 0.4 * sin(u * 0.47 + h * 2.3))      # each side swells and sinks by itself: the sea is never one steady noise
		if r.has("flutter") and not asleep: l.sway = float(l.get("sway", 0.0)) * float(r.has("sways")) + value(r.flutter[0]) * sin((float(b.beat) + float(l.side) * 0.3) * TAU)
		if l.left <= 0.0:      # on to another stretch, laid over the end of this one
			var F: Array = bank.beds[r.of]; var fade := float(r.get("fade", 3.0)); var run := fade * (2.0 if r.has("pitch") else 1.0); var s := rng.randf_range(r.stretch[0], r.stretch[1]); var f: Dictionary = F[rng.randi() % F.size()]
			for tries in 6:
				if F.size() < 2 or f.file != l.file.get("file", ""): break
				f = F[rng.randi() % F.size()]
			s = minf(s, float(f.s) - run - 0.1); var from := rng.randf() * maxf(float(f.s) - s - run - 0.05, 0.0)
			for tries in 8:      # never back into what this layer has just played
				if f.file != l.file.get("file", "") or absf(from - float(l.from)) > minf(s, float(f.s) * 0.3): break
				from = rng.randf() * maxf(float(f.s) - s - run - 0.05, 0.0)
			l.file = f; l.from = from; l.left = s; l.fade = fade; l.fresh = true; if r.has("pitch"): l.rate = b.hz / float(f.hz)
