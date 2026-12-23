## M37 Days, the checks of core/m37_days/PASS.md. No picture: godot --headless --path . -s tests/test_days.gd [-- --read SEED]
extends SceneTree

const Days := preload("res://core/m37_days/days.gd")
const SEEDS := 24
var rec: Dictionary
var place: Dictionary
var bad := 0

static func place_of(path: String) -> Dictionary:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for id in d.places: var q: Array = d.places[id].pos; d.places[id].pos = Vector3(q[0], q[1], q[2])
	return d
func _new(sd: int):
	var w = Days.new(); w.setup(rec, place, sd, 6.0); return w
func _say(id: String, ok: bool, text: String) -> void:
	if not ok: bad += 1
	print("  %s %s %s" % ["PASS" if ok else "FAIL", id, text])
func _count(w, who: String, verb: String, from := 0.0, to := 1e9) -> int: return w.events.filter(func(e): return e[1] == who and e[2] == verb and e[0] >= from and e[0] < to).size()

func _init() -> void:
	rec = JSON.parse_string(FileAccess.get_file_as_string("res://core/m37_days/days.json")); place = place_of("res://core/m37_days/place_test.json")
	var arg := OS.get_cmdline_user_args(); var r := arg.find("--read")
	if r >= 0:
		var w = _new(int(arg[r + 1])); w.run_to(24.0 * 30)
		for e in (w.events if arg.has("--all") else w.tale(0.0)): print("day %2d %05.2f  %s %s %s  (%s)" % [int(e[0] / 24.0), fmod(e[0], 24.0), e[1], e[2], e[3], e[4]])
		quit(); return
	var end := 6.0 + 24.0 * 30
	var a = _new(3); var t0 := Time.get_ticks_usec(); a.run_to(end); var ms := (Time.get_ticks_usec() - t0) / 1000.0
	var b = _new(3); var x := 6.0
	while x < end: x += 1.0 / 60.0; b.run_to(minf(x, end))
	b.run_to(end)
	_say("D1", str(a.events) == str(b.events), "%d lines in one jump, %d by the minute" % [a.events.size(), b.events.size()])
	var c = _new(3); c.run_to(24.0 * 11 + 3.3); var file := JSON.stringify(c.save(), "", false, true); var d = Days.new(); d.load_from(JSON.parse_string(file), rec, place); d.run_to(end)
	_say("D2", str(d.events) == str(a.events), "saved on day 11 (%d KB), loaded and run on" % (file.length() / 1024))
	var dark := {}; var dark_n := 0; var ate_max := 0.0; var top := {}; var top_max := 0.0; var top_who := ""; var clash := 0; var hunts := {"half": 0, "day": 0}; var hours := {"half": 0.0, "day": 0.0}
	var moved := 0; var made := 0; var most := 0; var clean := 0; var days_n := 0; var same := 0; var waits := 0; var waits_rush := 0; var mv := []; var fall := []
	for sd in SEEDS:
		var w = _new(sd + 1); top = {}; var seen := 0; var sheets := {}
		while w.t < end - 0.01:
			w.run_to(w.t + 0.084)
			var l: String = w.light()
			if l == "dark": dark_n += 1
			else: hours[l] += 1.0 / 12.0
			for id in w.who:
				var q: Dictionary = w.who[id]
				if l == "dark" and q.act in ["sleeps", "rests"]: dark[id] = int(dark.get(id, 0)) + 1
				if id in ["grouper", "moray"]: ate_max = maxf(ate_max, w.t - float(q.ate))
				for k in ["hunger", "itch", "tired"]:
					var key: String = id + k; top[key] = float(top.get(key, 0.0)) + 1.0 / 12.0 if float(q[k]) > 0.995 else 0.0; if top[key] > top_max: top_max = top[key]; top_who = key
				for o in w.who:
					if o != id and w.who[o].home == q.home: clash += 1
			while seen < w.events.size():
				var e: Array = w.events[seen]; seen += 1
				if e[1] == "grouper":
					if e[2] in ["hunts", "hunts with"] and l != "dark": hunts[l] += 1
					var dn := int(e[0] / 24.0); sheets[dn] = str(sheets.get(dn, "")) + "%d%s " % [int(fmod(e[0], 24.0)), e[2]]
		var m: int = _count(w, "grouper", "moves house") + _count(w, "moray", "moves house"); var f: int = _count(w, "moray", "is friends again with")
		moved += int(m > 0); made += int(f > 0); most = maxi(most, maxi(m, f)); mv.append(m); fall.append(f)
		for dn in range(1, 30): days_n += 1; clean += int(w.events.any(func(e): return e[1] == "grouper" and e[2] == "is cleaned" and e[0] >= dn * 24.0 and e[0] < dn * 24.0 + 12.0))
		var set_ := {}
		for dn in range(1, 30): same += int(set_.has(sheets.get(dn, ""))); set_[sheets.get(dn, "")] = true
		for kind in ["helped", "rushed"]:
			var v = _new(sd + 1)
			for k in 6: v.run_to(24.0 * k + 9.5); v.report(kind, "grouper")
			v.run_to(24.0 * 6 + 12.0); var n := _count(v, "grouper", "waits for", 24.0 * 6)
			if kind == "helped": waits += int(n > 0)
			else: waits_rush += int(n > 0)
	var sh := {}
	for id in ["grouper", "moray", "turtle", "shark"]: sh[id] = snappedf(100.0 * int(dark.get(id, 0)) / dark_n, 1)
	_say("D3", sh.grouper >= 70 and sh.turtle >= 70 and sh.moray <= 50 and sh.shark <= 50, "asleep in the dark hours, %%: %s" % sh)
	var rate: float = (hunts.half / hours.half) / (hunts.day / hours.day)
	_say("D4", rate >= 1.5, "hunts an hour, half light over day: %.1f" % rate)
	_say("D5", clean >= 0.5 * days_n and clean <= 0.9 * days_n and same == 0, "cleaned before noon on %d %% of days, %d days alike" % [100 * clean / days_n, same])
	_say("D6", moved >= 0.6 * SEEDS and made >= 0.4 * SEEDS and most <= 6, "moved in %d of %d, fell out and made up in %d, most in one month %d; moves %s, peace %s" % [moved, SEEDS, made, most, mv, fall])
	_say("D7", waits >= 0.8 * SEEDS and waits_rush == 0, "waits for her on day 7: helped %d of %d, rushed %d" % [waits, SEEDS, waits_rush])
	_say("D8", ate_max <= 96.0 and top_max <= 24.0, "longest without food %.0f h, longest with a want at its top %.0f h (%s)" % [ate_max, top_max, top_who])
	_say("D9", clash == 0, "two in one hole: %d" % clash)
	var g = _new(3); g.run_to(24.0 * 4 + 9.0); g.take_over("grouper"); g.run_to(24.0 * 4 + 10.0); g.report("eats", "grouper"); g.hand_back("grouper", "food_1"); var h = _new(3); h.run_to(24.0 * 4 + 10.0)
	var others := func(w): return str(w.events.filter(func(e): return e[1] in ["turtle", "shark"] and e[0] < 24.0 * 4 + 10.0))
	var n0: int = g.events.size(); g.run_to(24.0 * 6)
	_say("D10", others.call(g) == others.call(h) and g.events.slice(n0).any(func(e): return e[1] == "grouper"), "handed back after an hour: %d lines in the day after" % (g.events.size() - n0))
	var one := 0.0; var z = _new(9)
	for i in 2000: t0 = Time.get_ticks_usec(); z.run_to(6.0 + (i + 1) / 12.0 + 0.001); one = one + (Time.get_ticks_usec() - t0) / 1000.0
	_say("D11", ms < 1500.0 and one / 2000 < 0.05, "30 days in %.0f ms, a step %.3f ms" % [ms, one / 2000])
	print("test_days: %s" % ("ALL PASS" if bad == 0 else "%d FAILED" % bad)); quit(bad)
