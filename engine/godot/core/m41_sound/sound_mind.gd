## The mind of the game's sound 1.0.0 (29 Dec 2026, sound thread). It knows no engine: numbers from the game come in (how deep, how fast, how hard), and it says which
## small pieces of real recordings are to be heard, when, how loud and where. What goes with what is written in recipes.json, not here:
##   numbers  the game's own, by name (what the ear sends: adapters/godot/sound_ear.gd)
##   curve    ["speed", [[0, -60], [1, -12]]]: a number turned into decibels (or Hz, or a count), straight between the points
##   bed      a layer that never stops: it wanders through long recordings, never the same stretch twice running; its level follows its curves
##   cue      a thing that happens: a handful of pieces laid over one another, each picked by what fits, none that was heard a moment ago
##   start    what sets a cue off when a number passes a mark
## Same numbers, same seed: the same sound, whatever the picture rate.
class_name SoundMind
extends RefCounted

const SILENT := -60.0
var book: Dictionary; var bank: Dictionary; var rng := RandomNumberGenerator.new()
var n := {}                    # the numbers as they are now
var t := 0.0
var beds := {}                 # name -> {"db", "lanes": [{"file", "from", "s", "left", "side"}]}
var due: Array = []            # pieces that wait for their moment, the next one last
var hush := 0.0                # dB the beds are held down by just now (0 or less)
var played := {}               # cue -> how often (checks)
var logs := false; var log: Array = []      # checks: [when, cue, her speed] of all that was said
var _hush_to := 0.0; var _hush_till := -1.0; var _hush_back := 1.0
var _said := {}                # family -> the pieces heard last
var _armed := {}; var _last := {}

func _init(recipes: Dictionary, grains: Dictionary, seed_ := 29) -> void:
	book = recipes; bank = grains; rng.seed = seed_
	for b: String in book.beds: beds[b] = {"db": SILENT, "lanes": range(int(book.beds[b].get("lanes", 2))).map(func(k): return {"left": -1.0, "file": {}, "from": 0.0, "side": k})}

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
		for q in v: s += value(q, with)
		return s
	return float(v)
func _between(v, with := {}) -> float:      # [lo, hi]: anywhere between; else as value()
	if v is Array and v.size() == 2 and not v[0] is String and not v[0] is Array: return rng.randf_range(v[0], v[1])
	return value(v, with)

# ------------------------------------------------------------------ choosing
## a piece of this family that fits: by = what of it is asked for ("hz", "len", "bright", "raw"), want = how much. Not one of those heard last
func choose(fam: String, by := "", want := 0.0) -> int:
	var G: Array = bank.grains[fam]; var said: Array = _said.get_or_add(fam, []); var keep := mini(int(G.size() * 0.6), 24); var best := -1; var top := -INF
	for i in G.size():
		if i in said: continue
		var fit := rng.randf()
		if by != "": var has: float = float(G[i].n) / bank.rate if by == "len" else float(G[i].get(by, 0.0)); fit = fit * 0.5 - (absf(has - want) / 12.0 if by == "raw" else absf(log(maxf(has, 1e-3) / maxf(want, 1e-3))) * 1.6)
		if fit > top: top = fit; best = i
	said.append(best)
	while said.size() > keep: said.pop_front()
	return best

# ------------------------------------------------------------------ what happens
## at: where (world); INF = nowhere, all round. with: this one's own numbers (size, speed...), read before the game's
func cue(what: String, at := Vector3.INF, with := {}) -> void:
	var c: Dictionary = book.cues.get(what, {}); if c.is_empty(): return
	if t - float(_last.get(what, -INF)) < float(c.get("again", 0.0)): return
	_last[what] = t; played[what] = int(played.get(what, 0)) + 1; if logs: log.append([snappedf(t, 0.001), what, snappedf(float(n.get("speed", 0.0)), 0.01)])
	for l: Dictionary in c.layers:
		if l.has("only") and value(l.only, with) <= 0.0: continue
		var many := _between(l.get("many", 1), with); var count := int(many) + (1 if rng.randf() < many - floorf(many) else 0)
		for k in count:
			var db := value(l.get("db", 0.0), with) + rng.randf_range(-1.0, 1.0) * float(l.get("loose", 1.5)); if db < -52.0: continue
			var i := choose(l.of, l.get("by", ""), value(l.get("want", 0.0), with)); if i < 0: continue
			var off := Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * float(l.get("spread", 0.0))
			_wait({"t": t + maxf(_between(l.get("after", 0.0), with), 0.0), "of": l.of, "i": i, "db": db, "at": at + off if at != Vector3.INF else Vector3.INF, "bus": l.get("bus", "sea"), "rate": 1.0 + rng.randf_range(-1.0, 1.0) * float(l.get("live", 0.03)), "cue": what, "rides": l.get("rides", "")})
	if c.has("hush"):
		var h: Array = c.hush; var deep := value(h[0], with)
		if deep < _hush_to or t > _hush_till: _hush_to = deep; _hush_till = t + value(h[1], with); _hush_back = float(h[2])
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
	for s: Dictionary in book.get("starts", []): _start(s)
	if t > _hush_till: _hush_to = 0.0
	hush += (_hush_to - hush) * (1.0 - exp(-dt / (0.05 if _hush_to < hush else _hush_back * 0.45)))
	for b: String in beds: _bed(b, book.beds[b], beds[b], dt)
## a number that climbs over a mark (over) or falls under one (under); it has to come back a way (slack) before it counts again
func _start(s: Dictionary) -> void:
	var x := float(n.get(s.when, 0.0)); var up := s.has("over"); var mark := float(s.over if up else s.under); var id := "%s %s %s" % [s.cue, s.when, mark]; var slack := float(s.get("slack", 0.2))
	var past := x > mark if up else x < mark
	if not _armed.has(id): _armed[id] = not past
	if past and _armed[id]:
		_armed[id] = false; var with := {}; for k: String in s.get("with", {}): with[k] = value(s.with[k])
		cue(s.cue, n.get(s.get("at", ""), Vector3.INF), with)
	elif not past and absf(x - mark) > slack: _armed[id] = true
func _bed(_id: String, r: Dictionary, b: Dictionary, dt: float) -> void:
	var to := clampf(value(r.db) + hush * float(r.get("hush", 1.0)), SILENT, 12.0); var slow := float(r.get("rise", 0.4) if to > b.db else r.get("fall", 0.6))
	b.db += (to - b.db) * (1.0 - exp(-dt / maxf(slow, 1e-3)))
	for l: Dictionary in b.lanes:
		l.left -= dt; l.fresh = false
		if l.left <= 0.0:      # on to another stretch, laid over the end of this one
			var F: Array = bank.beds[r.of]; var fade := float(r.get("fade", 3.0)); var s := rng.randf_range(r.stretch[0], r.stretch[1]); var f: Dictionary = F[rng.randi() % F.size()]
			for tries in 6:
				if F.size() < 2 or f.file != l.file.get("file", ""): break
				f = F[rng.randi() % F.size()]
			s = minf(s, float(f.s) - fade - 0.1); var from := rng.randf() * maxf(float(f.s) - s - fade - 0.05, 0.0)
			for tries in 8:      # never back into what this layer has just played
				if f.file != l.file.get("file", "") or absf(from - float(l.from)) > minf(s, float(f.s) * 0.3): break
				from = rng.randf() * maxf(float(f.s) - s - fade - 0.05, 0.0)
			l.file = f; l.from = from; l.left = s; l.fade = fade; l.fresh = true
