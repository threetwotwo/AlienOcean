## Sound checks 1.1.0 (29 Dec 2026, sound thread): the live sound system without a game and without a speaker (the mix itself is judged by tools/sound/mix_check.py on a wav).
##   S1  every recipe names pieces, beds and buses that are there, and every curve climbs along its numbers
##   S2  same story, same seed: the same pieces at the same moments; another seed: another choice
##   S3  no copy: a piece is not heard again before seven tenths of its family's memory have passed (what was chosen first may sound later), and over five minutes no two breaths in a row are the same recording
##   S4  30, 60 or 120 ticks a second: the same happenings, the beds as loud (within 1.5 dB)
##   S5  a stretch of a bed never runs past the end of its recording, and never goes back to where it just was
##   S6  the ear: her breath says in and out by turns, one gulp's bubbles are one gulp, a mark that trembles starts a cue once, day and night cross without a gap
##   S7  a busy minute stays inside the voices: at most 40 of 48 at once, none stolen
##   S8  in the game with a window, silent with AO_SOUND=0, and in a run without a window unless AO_SOUND=1
##   S9  Atlas speaks: every note lands on the music's scale (within 12 cents), no word comes twice running the same way, two words never lie over each other
##   S10 his motor climbs with his rotors, sounds higher coming near and lower going away, and a cut of the camera does not make it howl
##   S11 room for music: with music every sound that goes on all the time steps back by 3 dB or more, and none of Atlas's words does
##   S12 the picture leads: what is large and in the middle of it counts, what is behind the lens does not; the rest steps back while the eye is on Atlas; her breath sinks as she grows small in it
##   S13 touch: a hand that comes down on sand is heard once, not while it rests there or trembles; it is heard as long as it slides; a steep face is rock; a hand down among the leaves is heard as it goes in; a hanging girl touches nothing
##   S14 the ship: its start-up is heard name by name, once each, in the clock's order; a lever pushed on clicks once a notch and is silent while it rests; its screws beat at 7.2 blades a second at full; a ship that hovers unmanned says nothing
##   S15 a sound that waits for Gary's yes (recipes.json, "not_yet") is not in the game, and what he approved keeps its lines; the ship's start-up is in
##   S16 rain: none falls, none is heard; it grows with how hard it rains, in every layer; over the sea drops and her crown, under it plinks and the rain from below, never both; the glass only from the seat and only when it stands out of the sea; deeper is softer
##   S17 a cave: in a room of rock the ear says so, how wide it is and which way the open water lies; in the open, and under a ledge beside open water, it is no cave; inside the reef steps back and the room is heard, outside every line is as it was
## Planted faults (-- --fault NAME, must FAIL): eager (what waits is played all the same), flat (Atlas a third of a tone off), echo (one way for each word), deaf (nothing steps back for music), repeat (no memory of what was heard), slack (a mark that starts again at every tremble), curve (a curve out of order), drip (rain where none falls), rush (every cue twelve times)
## Run: godot --headless --path . --script res://tests/test_sound.gd
extends SceneTree
var bad := 0; var told := 0; var fault := ""; var book: Dictionary; var bank: Dictionary
func say(id: String, ok: bool, what: String) -> void:
	print("%s %s  %s" % ["PASS" if ok else "FAIL", id, what]); told += 1; if not ok: bad += 1
func mind(seed_ := 29) -> SoundMind: return SoundMind.new(book.duplicate(true), bank, seed_)
## a made story: numbers and happenings of a second, by the clock only
func story(t: float) -> Dictionary:
	var v := 2.0 + 2.0 * sin(t * 0.4); var j := 1.0 if fmod(t, 20.0) > 14.0 else 0.0
	return {"deep": 6.0, "her_deep": 6.0, "speed": v, "jet": j, "jet_want": j, "reef": 0.5, "night": 0.0, "swell": 0.06 * sin(t * 1.1), "lift": 0.05, "force": 2.0, "work": 0.3, "atlas": 1.0, "atlas_go": 0.5 + 0.5 * sin(t * 0.7), "atlas_scan": -1.0, "atlas_cast": -1.0, "at_atlas": Vector3(1, -6, -3), "turn": 0.1, "used": 0.0, "at_top": Vector3(0, 0, 0), "at_her": Vector3(0, -6, -2)}
func run(m: SoundMind, secs: float, rate: float) -> Dictionary:
	var out := []; var level := {}; var n := int(secs * rate); var most := 0; var live := []
	for k in n:
		var t := k / rate; m.tick(1.0 / rate, story(t), t)
		for q: Array in [["breath in", 4.0, 0.2], ["breath out", 4.0, 1.9], ["gulp", 4.0, 2.0], ["stroke", 1.3, 0.5], ["kick", 0.7, 0.1], ["fish passes", 2.7, 0.3]]:
			if int(floor((t + 1e-6 - q[2]) / q[1])) > int(floor((t + 1e-6 - 1.0 / rate - q[2]) / q[1])):
				for r in (12 if fault == "rush" else 1): m._last.erase(q[0] if fault == "rush" else ""); m.cue(q[0], Vector3(0, -6, -2), {"long": 1.6, "amp": 1.0, "mm": 10.0, "pull": 1.5, "kick": 1.2, "flick": 1.5, "nth": 0.0})
		for g: Dictionary in m.take(): out.append([snappedf(t, 0.001), g.of, g.i, g.cue]); live.append(t + float(bank.grains[g.of][g.i].n) / bank.rate)
		live = live.filter(func(x): return x > t); most = maxi(most, live.size())
		for b: String in m.beds: level[b] = float(level.get(b, 0.0)) + float(m.beds[b].db) / n
	return {"out": out, "level": level, "most": most}

func _initialize() -> void:
	var A := OS.get_cmdline_user_args(); if A.has("--fault"): fault = A[A.find("--fault") + 1]
	say("S8", GameSound.wanted("", false) and not GameSound.wanted("0", false) and not GameSound.wanted("", true) and GameSound.wanted("1", true), "in the game, silent with AO_SOUND=0 and in a run without a window")
	SoundEar.NEW = true; SoundEar.PULL = 0.62; var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(GameSound.RECIPES)); book = SoundMind.agreed(raw.duplicate(true), true)      # (all but S15 try all there is, S15 what the game plays)
	if not GameSound.there(): print("FAIL S0  assets/sound is not there: run tools/fetch_assets.py"); quit(1); return
	bank = JSON.parse_string(FileAccess.get_file_as_string(GameSound.DIR + "grains.json"))
	if fault == "curve": book.beds["reef body"].db = [-10, ["deep", [[3, 0], [1, -4]]]]
	_book(); _same(); _copies(); _rates(); _beds(); _ear(); _voices(); _speaks(); _motor(); _music(); _picture(); _touches(); await process_frame; _ship(); _waits(raw); _rainy(); _caves(); bad += absi(17 - told); print("SOUND ", "ok" if bad == 0 else "%d wrong, %d of 17 told" % [bad, told]); quit(1 if bad > 0 else 0)      # (a check that broke off says nothing: that is a fault too)

func _curves(v, at: String, wrong: Array) -> void:
	if v is Dictionary: for k in v: _curves(v[k], at + " " + str(k), wrong)
	elif v is Array:
		if v.size() == 2 and v[0] is String and v[1] is Array:
			for i in range(1, v[1].size()): if float(v[1][i][0]) <= float(v[1][i - 1][0]): wrong.append(at)
		else: for q in v: _curves(q, at, wrong)
## a line with waiting parts is played without them
func _as_it_was(line: Dictionary, whole: Dictionary) -> bool:
	if line.has("not_yet"): return false
	if whole.get("not_yet") is Dictionary: for k: String in whole.not_yet: if str(line.get(k)) != str(whole.get(k)): return false
	return true
## S15: what Gary has not said yes to stays out of the game
func _waits(raw: Dictionary) -> void:
	var mine := SoundMind.agreed(raw.duplicate(true), fault == "eager"); var m := SoundMind.new(mine.duplicate(true), bank, 29); var P := SoundMind.packs(mine); var heard := []; var mute := []; var held := 0; var odd := []
	for c: String in raw.cues:
		m.tick(0.5, story(0.0), m.t + 30.0); m.take(); m.cue(c, Vector3(0, -6, -2), {"long": 1.6, "hard": 1.0, "fast": 1.0, "amp": 1.0, "mm": 10.0, "pull": 1.5, "kick": 1.2, "flick": 1.5, "size": 0.5}); var got := m.due.size() > 0 or m.take().size() > 0; m.due.clear()
		var back: bool = raw.cues[c].get("not_yet") is bool; held += int(back)
		if back and got: heard.append(c)
		if not back and not got and c.begins_with("ship "): mute.append(c)
	for part: String in ["beds", "rains"]:
		for b: String in raw[part]:
			if raw[part][b].get("not_yet") is bool:
				held += 1; if mine[part].has(b): heard.append(b)
			elif not _as_it_was(mine[part][b], raw[part][b]): odd.append(b)
	for k: String in ["cues", "buses"]: for c: String in mine[k]: if not _as_it_was(mine[k][c], raw[k][c]): odd.append(c)
	for f: String in P: if not bank.grains.has(f): odd.append(f)
	var few := bank.duplicate(); few.beds = bank.beds.duplicate(); few.beds.erase("ship_engine"); few.grains = bank.grains.duplicate(); few.grains.erase("ship_bell"); var old := mine.duplicate(true); var gone := SoundMind.known(old, few); if not gone.has("ship engine left") or not gone.has("ship ready") or gone.has("ship relay") or gone.has("breath in") or not SoundMind.known(mine.duplicate(true), bank).is_empty(): odd.append("older files: %s" % [gone])
	var lot := SoundMind.agreed(raw.duplicate(true), false, "touch"); for b: String in raw.beds: if raw.beds[b].get("not_yet") is bool and lot.beds.has(b) != (raw.beds[b].get("lot", "") == "touch"): odd.append("lot " + b)
	if not mine.rains.has("rain drops") or not mine.beds.has("rain on the sea"): odd.append("the rain he said yes to")
	say("S15", heard.is_empty() and mute.is_empty() and odd.is_empty() and held > 0, "%d sounds wait for Gary's yes and are not in the game %s; silent though they should be heard: %s" % [held, heard + odd, mute])

func _book() -> void:
	var wrong := []; _curves(book, "", wrong)
	for b: String in book.beds:
		if not bank.beds.has(book.beds[b].of): wrong.append("bed " + b)
		if not book.buses.has(book.beds[b].bus): wrong.append("bus of " + b)
	for c: String in book.cues:
		var C: Dictionary = book.cues[c]; if not C.has("ways"): continue
		if not bank.grains.has(C.of) or not book.buses.has(C.get("bus", "atlas")): wrong.append(c); continue
		for w: Array in C.ways: for q: Array in w: if q[1] != "" and not bank.grains[C.of].any(func(g): return g.get("shape", "") == q[1]): wrong.append("%s: no syllable %s" % [c, q[1]])
	for c: String in book.cues: for l: Dictionary in book.cues[c].get("layers", []):
		if not bank.grains.has(l.of): wrong.append("%s: no %s" % [c, l.of])
		if not book.buses.has(l.get("bus", "sea")): wrong.append("%s: no bus %s" % [c, l.bus])
		if l.has("by") and l.by != "len" and bank.grains.has(l.of) and not bank.grains[l.of][0].has(l.by): wrong.append("%s: %s knows no %s" % [c, l.of, l.by])
	for s: Dictionary in book.starts: if not book.cues.has(s.cue): wrong.append("start " + s.cue)
	say("S1", wrong.is_empty(), "%d beds, %d cues, all their pieces and buses there, all curves in order %s" % [book.beds.size(), book.cues.size(), wrong])
func _same() -> void:
	var a: Array = run(mind(), 40.0, 60.0).out; var b: Array = run(mind(), 40.0, 60.0).out; var c: Array = run(mind(5), 40.0, 60.0).out
	say("S2", a == b and a != c and a.size() > 60, "%d pieces, the same again with the same seed, others with another" % a.size())
func _copies() -> void:
	var m := mind(); var last := {}; var again := 0; var kinds := {}; var n := 0
	for q: Array in _five(m):
		var keep := int(mini(int(bank.grains[q[1]].size() * 0.6), 24) * 0.7); var L: Array = last.get_or_add(q[1], []); n += 1
		if q[2] in L.slice(maxi(L.size() - keep, 0)): again += 1
		L.append(q[2]); kinds.get_or_add(q[1], {})[q[2]] = true
	var used := 0; var have := 0
	for f in kinds: used += kinds[f].size(); have += bank.grains[f].size()
	say("S3", again == 0 and used > have * 0.7, "%d pieces in five minutes, %d came back too soon, %d of %d recordings heard" % [n, again, used, have])
func _five(m: SoundMind) -> Array:
	var out := []
	for k in 300 * 20:
		var t := k / 20.0; m.tick(0.05, story(t), t)
		if k % 80 == 4: m.cue("breath in", Vector3.ZERO, {"long": 1.6})
		if k % 80 == 38: m.cue("breath out", Vector3.ZERO, {"long": 2.0}); m.cue("gulp", Vector3.ZERO, {"mm": 6.0 + (k % 7)})
		if k % 26 == 0: m.cue("stroke", Vector3.ZERO, {"pull": 0.8 + (k % 5) * 0.3})
		if fault == "repeat": m._said.clear()
		for g: Dictionary in m.take(): out.append([t, g.of, g.i])
	return out
func _rates() -> void:
	var R := {}
	for r in [30.0, 60.0, 120.0]: R[r] = [run_counts(r), run(mind(), 40.0, r).level]
	var worst := 0.0; var where := ""
	for b: String in R[60.0][1]: for r in [30.0, 120.0]: var d := absf(R[r][1][b] - R[60.0][1][b]); if d > worst: worst = d; where = b
	say("S4", R[30.0][0] == R[60.0][0] and R[120.0][0] == R[60.0][0] and worst < 1.5, "the same happenings at 30, 60 and 120 ticks (%s), beds within %.2f dB (%s)" % [R[60.0][0], worst, where])
func run_counts(r: float) -> Dictionary: var m := mind(); run(m, 40.0, r); return m.played
func _beds() -> void:
	var m := mind(); var over := 0; var back := 0; var n := 0; var was := {}
	for k in 600 * 10:
		m.tick(0.1, story(k * 0.1), k * 0.1)
		for b: String in m.beds: for i in m.beds[b].lanes.size():
			var l: Dictionary = m.beds[b].lanes[i]
			if not l.fresh or not m.beds[b].now: continue      # (now: worked out in this tick)
			n += 1; var id := b + str(i)
			if l.from + l.left + l.fade * (2.0 if book.beds[b].has("pitch") else 1.0) > float(l.file.s) + 0.01 or l.from < 0.0: over += 1
			if was.has(id) and was[id][0] == l.file.file and absf(was[id][1] - l.from) < 0.2: back += 1
			was[id] = [l.file.file, l.from]
	say("S5", over == 0 and back <= n * 0.02, "%d stretches in ten minutes, %d ran past the end, %d began where the last one did" % [n, over, back])
class Air: var heard: Array = []
func _ear() -> void:
	var e := SoundEar.new(); var a := Air.new(); e.bubbles = a; a.heard = [[Vector3.ZERO, 9.0, "exhale"], [Vector3.ZERO, 3.0, "exhale"], [Vector3.ZERO, 12.0, "exhale"], [Vector3(200, 0, 0), 12.0, "exhale"]]; e._air(Vector3.ZERO)
	var gulps := e.said.filter(func(q): return q[0] == "gulp"); var order: bool = gulps.size() == 2 and gulps[0][2].nth == 0.0 and gulps[1][2].nth == 1.0
	e.said = []; for k in 12: e.went_in("girl", Vector3(k, 0, 0), Vector3(0, -4, 0), 0.1, 0.2); e._goes_in(0.0)
	for k in 60: e._goes_in(0.0)
	var one: bool = e.said.filter(func(q): return q[0] == "goes in").size() == 1
	var gap := 0.0; var was := SoundEar._night(0.0)
	for k in 24 * 60: var w := SoundEar._night((k + 1) / 60.0); gap = maxf(gap, absf(w - was)); was = w
	var night := SoundEar._night(0.0) == 1.0 and SoundEar._night(12.0) == 0.0 and gap < 0.03
	var m := mind(); if fault == "slack": for s: Dictionary in m.book.starts: s.slack = -1.0
	for k in 600: var N := story(0.0); N.jet_want = 0.15 + 0.02 * sin(k * 0.9); m.tick(1.0 / 60.0, N, k / 60.0)
	var lit := int(m.played.get("jets light", 0))
	say("S6", order and one and night and lit <= 1, "the gulps of a breath in order %s, a body that goes in is heard once %s, night and day join %s, a trembling mark starts the jets %d times" % [order, one, night, lit])
func _voices() -> void:
	var r := run(mind(), 60.0, 60.0); say("S7", r.most <= 40 and r.most > 4, "at most %d pieces at once (48 voices)" % r.most)
func _speaks() -> void:
	var b2: Dictionary = book.duplicate(true)
	if fault == "echo": for c: String in b2.cues: if b2.cues[c].has("ways"): b2.cues[c].ways = [b2.cues[c].ways[0], b2.cues[c].ways[0]]
	var m := SoundMind.new(b2, bank, 29); var W: Array = b2.cues.keys().filter(func(c): return c.begins_with("atlas says")); var last := {}; var twice := 0; var off := 0.0; var over := 0; var said := 0; var till := -1.0; var ends := {}; var t := 0.0
	for k in 240 * 30:
		t = k / 30.0; m.tick(1.0 / 30.0, story(t), t)
		if k % 40 == 0:
			var w: String = W[(k / 40) % W.size()]; var n0 := m.due.size(); m._last.erase(w); m.cue("atlas says", Vector3.ZERO, {"word": w.trim_prefix("atlas says ")}); if m.due.size() == n0: continue
			said += 1; var mine: Array = m.due.filter(func(g): return g.cue == w and g.t >= t - 1e-6); var shape := ""; mine.sort_custom(func(a, b): return a.t < b.t)
			for g: Dictionary in mine: shape += "%s " % bank.grains[g.of][g.i].shape
			if last.get(w, "") == str(b2.cues[w].ways[m._way[w]]) : twice += 1
			last[w] = str(b2.cues[w].ways[m._way[w]]); if (mine[0].t as float) < till - 1e-3: over += 1
			till = m._talks
			for g: Dictionary in mine: off = maxf(off, absf(m.astray(float(bank.grains[g.of][g.i].hz) * g.rate * (1.019 if fault == "flat" else 1.0)))); ends[w] = true
		m.take()
	var cents := 1200.0 * log(1.0 + off) / log(2.0)
	say("S9", cents < 12.0 and twice == 0 and over == 0 and ends.size() == W.size() and W.size() >= 10, "%d words said %d times, at most %.0f cents beside the scale, %d times the same way twice, %d over one another" % [ends.size(), said, cents, twice, over])
func _motor() -> void:
	var m := mind(); var hz := []
	for go in [0.0, 0.4, 1.0]:
		for k in 120: var N := story(0.0); N.atlas_go = go; m.tick(1.0 / 60.0, N, hz.size() * 2.0 + k / 60.0)
		hz.append(m.beds["atlas motor"].hz)
	var g := GameSound.new(); g._went["x"] = [-1.0, 0.0]; var turn := []
	for v in [-5.0, 5.0]:
		g._went["x"] = [-1.0, 0.0]; var gap := 10.0; var b := 1.0
		for k in 60: gap += v / 60.0; b = g.bend_("x", gap, 1.0 / 60.0, 1.0)
		turn.append(b)
	g._went["x"] = [-1.0, 0.0]; g.bend_("x", 2.0, 1.0 / 60.0, 1.0); var cut: float = g.bend_("x", 14.0, 1.0 / 60.0, 1.0); g.free()
	say("S10", hz[0] < hz[1] * 0.85 and hz[1] < hz[2] * 0.8 and turn[0] > 1.05 and turn[1] < 0.95 and absf(cut - 1.0) < 0.01, "the motor at rest %.0f, cruising %.0f, flat out %.0f Hz; coming %.2f, going %.2f times its pitch, over a cut %.2f" % [hz[0], hz[1], hz[2], turn[0], turn[1], cut])
func _music() -> void:
	var L := []; var words := []
	for loud in [0.0, 1.0]:
		var m := mind(); if fault == "deaf": loud = 0.0
		var N := story(3.0); N.music = loud
		for k in 600: m.tick(1.0 / 60.0, N, k / 60.0)
		var d := {}; for b: String in m.beds: d[b] = float(m.beds[b].db) + m.value(m.book.buses[m.book.beds[b].bus].get("db_by", 0.0))
		L.append(d); words.append(m.value(m.book.buses.atlas.get("db_by", 0.0)))
	var least := INF; var which := ""
	for b: String in L[0]: if L[0][b] > -50.0 and L[0][b] - L[1][b] < least: least = L[0][b] - L[1][b]; which = b
	say("S11", least >= 3.0 - 1e-3 and is_equal_approx(words[0], words[1]), "with music every bed steps back by %.1f dB or more (least: %s), Atlas's words stay" % [least, which])
func _picture() -> void:
	var e := SoundEar.new(); e.eye = Transform3D.IDENTITY; var R := []
	for q: Array in [[Vector3(0.3, 0, -1.4), Vector3(0, -0.5, -1.6)], [Vector3(0.3, 0, -7.0), Vector3(0, -0.5, -3.0)], [Vector3(0.3, 0, 1.4), Vector3(0, -0.5, -1.6)]]:      # beside the lens, far off, behind it
		e.numbers = {"atlas": 1.0, "atlas_scan": -1.0, "atlas_cast": -1.0}; e.her.atlas = q[0]; e.her.her = q[1]; e.her.head = q[1]
		for k in 120: e.look(1.0 / 60.0)
		R.append(e.numbers.duplicate())
	e.numbers.atlas_scan = 0.5; for k in 120: e.look(1.0 / 60.0)
	var m := mind(); var A := story(0.0); var B := story(0.0); A.atlas_leads = 0.0; B.atlas_leads = float(e.numbers.atlas_leads); A.her_big = R[0].her_big; B.her_big = R[1].her_big
	m.n = B; var sea_b := m.value(book.buses.sea.db_by); var breath_b := m.value(book.cues["breath in"].layers[0].db); m.n = A; var sea_a := m.value(book.buses.sea.db_by); var breath_a := m.value(book.cues["breath in"].layers[0].db)
	say("S12", R[0].atlas_seen > 0.8 and R[1].atlas_seen < 0.35 and R[2].atlas_seen < 0.01 and sea_a - sea_b > 2.5 and breath_a - breath_b > 3.0 and SoundEar.inside(Transform3D.IDENTITY, Vector3(9, 0, -2), 74.0) == 0.0,
		"Atlas near %.2f, far %.2f, behind %.2f; the sea steps back %.1f dB while he shows her something; her breath %.1f dB when she is half as large" % [R[0].atlas_seen, R[1].atlas_seen, R[2].atlas_seen, sea_a - sea_b, breath_a - breath_b])
func _rainy() -> void:
	var at := {"dry": {"rain": 0.0, "deep": -0.4}, "light": {"rain": 0.25, "deep": -0.4}, "hard": {"rain": 1.0, "deep": -0.4}, "under": {"rain": 1.0, "deep": 1.0}, "down": {"rain": 1.0, "deep": 10.0}, "seat": {"rain": 1.0, "deep": 0.4, "inside": 1.0, "ship": 1.0, "ship_up": -0.6}, "seat under": {"rain": 1.0, "deep": 4.0, "inside": 1.0, "ship": 1.0, "ship_up": -4.5}}; var R := {}
	for k: String in at:
		var m := mind(); var N := story(0.0); N.merge({"speed": 0.0, "jet": 0.0, "jet_want": 0.0, "inside": 0.0, "ship": 0.0, "ship_up": -9.0, "her_deep": at[k].deep, "her_up": 0.1 if at[k].deep < 0.0 else 0.0, "at_head": Vector3(0, 0, -2)}, true); N.merge(at[k], true); var many := {}; var sum := 0.0
		for i in 1200: m.tick(1.0 / 60.0, N, i / 60.0); for e: Dictionary in m.take(): if String(e.cue).begins_with("rain "): many[e.cue] = int(many.get(e.cue, 0)) + 1
		var loud := {}; for b: String in m.beds: if b.begins_with("rain "): var d := float(m.beds[b].db) + m.value(m.book.buses[m.book.beds[b].bus].get("db_by", 0.0)); if d > -48.0: loud[b] = d; sum += db_to_linear(d) ** 2
		R[k] = {"many": many, "loud": loud, "db": 10.0 * log(maxf(sum, 1e-9)) / log(10.0)}
	if fault == "drip": R.dry.many["rain drops"] = 1
	var ok: bool = R.dry.many.is_empty() and R.dry.loud.is_empty(); var step: float = R.hard.db - R.light.db; var in_: float = R.under.db - R.down.db
	var above: bool = R.hard.many.has("rain drops") and R.hard.many.has("rain on her") and not R.hard.many.has("rain plinks") and not R.hard.loud.has("rain from below"); var below: bool = R.under.many.has("rain plinks") and not R.under.many.has("rain drops") and not R.under.many.has("rain on her") and R.under.loud.keys() == ["rain from below"]
	var seat: bool = R.seat.loud.has("rain on the glass") and R.seat.many.has("rain taps") and not R["seat under"].loud.has("rain on the glass") and not R["seat under"].many.has("rain taps") and not R.hard.many.has("rain taps")
	say("S16", ok and above and below and seat and step > 6.0 and step < 16.0 and in_ > 10.0, "no rain: %s %s; hard is %.1f dB over light, above %s, below %s, %.1f dB softer 9 m further down; from the seat %s, dived %s" % [R.dry.many, R.dry.loud, step, R.hard.many, R.under.many, in_, R.seat.many, R["seat under"].loud])
class Cave: # a room 16 m square under a roof of rock, its one door 4 m wide at x = 8; the sea is open beyond its walls
	func water_y(_x: float, _z: float) -> float: return 12.0
	func _in(p: Vector3) -> bool: return absf(p.x) < 8.0 and absf(p.z) < 8.0
	func ray(a: Vector3, b: Vector3) -> Dictionary:
		if absf(b.y - a.y) > 1.0: return {"position": Vector3(a.x, 5, a.z)} if _in(a) and b.y > 5.0 else {}
		for k in 161: var p := a.lerp(b, k / 160.0); if _in(a) and not _in(p): return {} if p.x >= 8.0 and absf(p.z) < 2.0 else {"position": p}
		return {}
	var world = self
func _caves() -> void:
	var s2 := Cave.new(); var ask := func(at: Vector3, roof: float) -> Dictionary:
		var e := SoundEar.new(); e.roof_fn = func() -> float: return roof
		for k in 600: e._k = k; e._cave(1.0 / 60.0, s2, at)
		return {"cave": e.numbers.cave, "hall": e.numbers.hall, "door": e.numbers.door, "way": ((e.her.door as Vector3) - at).normalized()}
	var mid: Dictionary = ask.call(Vector3.ZERO, 0.97); var open: Dictionary = ask.call(Vector3(30, 0, 0), 0.0); var ledge: Dictionary = ask.call(Vector3(12, 0, 0), 0.97); var L := []; var room := []
	for c: float in [0.0, 1.0]:
		var m := mind(); var N := story(0.0); N.merge({"cave": c, "hall": 9.0 * c, "door": 9.0 * c, "deep": 15.0, "reef": 0.7, "night": 0.0, "inside": 0.0, "aboard": 0.0}, true)
		for k in 900: m.tick(1.0 / 60.0, N, k / 60.0); m.take()
		L.append([m.beds["reef crackle"].db, m.beds["the sea in a cave"].db if m.beds.has("the sea in a cave") else -60.0]); room.append(m.value(m.book.buses.sea.room))
	if fault == "roof": mid.cave = 0.2
	say("S17", mid.cave > 0.95 and mid.hall > 7.0 and mid.hall < 12.0 and (mid.way as Vector3).x > 0.85 and mid.door > 8.0 and open.cave == 0.0 and ledge.cave < 0.1 and L[0][0] - L[1][0] > 10.0 and L[0][1] < -55.0 and L[1][1] > -30.0 and room[1] - room[0] > 0.15 and absf(room[0] - 0.09) < 1e-3,
		"in the room %.2f, walls %.1f m off, the door %.1f m away by %s; in the open %.2f, under a ledge %.2f; inside the crackle is %.1f dB softer, the cave's sea %.0f dB, the echo %.2f (outside %.0f dB, %.2f)" % [mid.cave, mid.hall, mid.door, (mid.way as Vector3).snappedf(0.1), open.cave, ledge.cave, L[0][0] - L[1][0], L[1][1], room[1], L[0][1], room[0]])
class Ground: # flat sand at 0, a steep rock face at x = 5
	func nearest_surface(p: Vector3, reach: float) -> Dictionary:
		if absf(p.x - 5.0) < reach: return {"dist": absf(p.x - 5.0), "point": Vector3(5, p.y, p.z), "normal": Vector3.LEFT}
		return {"dist": maxf(p.y, 0.0), "point": Vector3(p.x, 0, p.z), "normal": Vector3.UP} if p.y < reach else {}
	func ray(_a: Vector3, _b: Vector3) -> Dictionary: return {}
class Leaves: # half a metre high, from z = 20 on
	func grass_top(p: Vector3, _r: float) -> Dictionary: return {"y": 0.5, "share": 1.0} if p.z > 20.0 else {}
func _touches() -> void:
	var g := RefCounted.new(); g.set_script(load("res://tests/sound_doll.gd")); var s2 := {"world": Ground.new()}
	var feel := func(hand: Callable, secs: float, leaves = null) -> Array:
		var e := SoundEar.new(); e.girl = g; e.grass = leaves; e.numbers = {"jet": 0.0}; var top := {"rub_sand": 0.0, "rub_rock": 0.0, "grass_go": 0.0}; var rest := 0.0
		for k in int(secs * 60.0): g.hold(hand.call(k / 60.0)); e.her.her = Vector3(0, 9, 0); e._touch(1.0 / 60.0, s2); _forget(e, k); for q: String in top: top[q] = maxf(top[q], e.numbers[q])
		return [e.said.map(func(q): return q[0]).filter(func(q): return q.begins_with("hand")), top, e.numbers]
	var lands: Array = feel.call(func(t: float): return Vector3(0, maxf(0.6 - t, 0.0) + (0.004 * (1.0 + sin(t * 40.0)) if t > 0.6 else 0.0), 0), 4.0)
	var slides: Array = feel.call(func(t: float): return Vector3(0, 0.01, t * 0.5), 3.0)
	var rock: Array = feel.call(func(t: float): return Vector3(minf(4.0 + t, 5.0), 2.0, 0), 2.0)
	var grass: Array = feel.call(func(t: float): return Vector3(0, 0.45, 19.0 + t), 3.0, Leaves.new())
	var air: Array = feel.call(func(t: float): return Vector3(0, 3.0 + 0.1 * sin(t), 0), 5.0, Leaves.new())
	say("S13", lands[0] == ["hand on sand"] and absf(slides[1].rub_sand - 0.5) < 0.05 and float(lands[2].rub_sand) < 0.05 and rock[0] == ["hand on rock"] and grass[0] == ["hand in grass"] and grass[1].grass_go > 0.5 and air[0].is_empty() and air[1].rub_sand + air[1].grass_go == 0.0,
		"comes down on sand %s, slides at %.2f of .50 m/s and falls silent at rest (%.2f), a steep face %s, into the leaves %s at %.1f m/s, hanging free %s" % [lands[0], slides[1].rub_sand, lands[2].rub_sand, rock[0], grass[0], grass[1].grass_go, air[0]])
func _ship() -> void:
	var v = load("res://tests/ship_doll.gd").new(); root.add_child(v); var e := SoundEar.new(); e.eye = Transform3D(Basis(), Vector3(0, -3.6, 3)); e.her.head = Vector3(0, -4, 0); e.ship.ships = [v]; var word := {}; var dt := 1.0 / 60.0; var t := 0.0
	var run := func(secs: float, each: Callable) -> Array:
		var from: int = e.said.size()
		for k in int(secs / dt): v.wake_did = []; each.call(k * dt); t += dt; e.ship.tick(dt, t, e); if fault == "hums on" and k % 50 == 0: e.said.append(["lever notch", Vector3.ZERO, {}])
		return e.said.slice(from).map(func(q): return q[0])
	var still: Array = run.call(6.0, func(_s): pass)
	var clock := {0: "relay", 18: "engine_l", 36: "engine_r", 60: "screen_l", 84: "screen_r", 114: "lines", 120: "bar", 162: "ready"}
	var wakes: Array = run.call(3.0, func(s: float): v.wake_t = s; var n := roundi(s / dt); if clock.has(n): v.wake_did = [clock[n]])
	var lever: Array = run.call(4.0, func(s: float): v.handles._was = 0 if s < 1.0 else 1 if s < 2.0 else 2; v.moves.spin = [minf(s / 2.0, 1.0), minf(s / 2.0, 1.0)]; v.sub.throttle = Vector3(0, 0, minf(s, 1.0)))
	var beat: float = e.numbers.ship_beat; v.queue_free()
	say("S14", still.is_empty() and wakes == ["ship relay", "ship engine", "ship engine", "ship screen", "ship screen", "ship lines", "ship bar", "ship ready"] and lever == ["lever notch", "lever notch"] and absf(beat - 7.16) < 0.1,
		"hovering says %s, starts up with %s, the lever %s, %.1f blades a second" % [still, wakes, lever, beat])
func _forget(e: SoundEar, k: int) -> void: # the planted fault: it does not remember that the hand was already down
	if fault == "forgets" and k % 40 == 0 and e._skin.has("handL"): e._skin.handL.on = false; e._skin.handL.off = 1.0
