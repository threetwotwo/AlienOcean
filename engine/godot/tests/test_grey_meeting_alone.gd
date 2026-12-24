## The snapper's meeting without a game (sandboxes/grey_meeting/PASS.md M1 to M8). 24 Dec 2026.
## Run: godot --headless --path . --script res://tests/test_grey_meeting_alone.gd [-- --log 1]
extends SceneTree
const Meeting := preload("res://core/m35_lives/meeting.gd")
var bad := 0; var log_ := false
func ok(id: String, good: bool, what: String) -> void: print(("PASS " if good else "FAIL ") + id + "  " + what); bad += int(not good)
func span(a: Array) -> String: return "none" if a.is_empty() else "%.1f to %.1f" % [a.min(), a.max()]

func visit(seed_: int, who: String, hz := 30.0, secs := 110.0) -> Dictionary:
	var M = Meeting.new(); M.setup(Vector3(0, 2, 0), 7, Vector3(1, 0, 0.3), seed_, {}); var her := Vector3(0, 1e6, 0); var was := her; var o := {"see": -1.0, "come": -1.0, "greet": -1.0, "greets": 0.0, "met": [], "first": -1.0, "when": 0.0, "near_early": 9.0, "gap": 9.0, "far": 0.0, "jump": 0.0, "turn": 0.0, "path": 0.0, "line": 0.0, "hide": -1.0, "home": -1.0, "again": -1.0, "beside": 0.0, "nose": 9.0, "touch": 9.0, "face": [], "us": 0, "rushed": -1.0, "back": -1.0}
	var f = M.fish[M.who]; var pv := Vector3.ZERO; var pf: Vector3 = f.face; var every := int(round(hz / 30.0)); var start := Vector3.ZERO; var last: Vector3 = f.pos
	for i in int(secs * hz):
		var t := i / hz; was = her
		if who != "none" and t >= 5.0:
			if i == int(5.0 * hz): her = Vector3(9, 1.9, 1); was = her; M.look = Vector3(-1, 0, 0)
			if who == "calm" or who == "again": her = her.move_toward(Vector3(2.6, 1.9, 0.5), 0.6 / hz)
			if who == "pass": her += Vector3(-0.6, 0, 0.12).normalized() * 0.6 / hz
			if who == "rush":
				her = her.move_toward(Vector3(3.2, 1.9, 0.5), 0.6 / hz)
				if o.beside > 3.0 and o.rushed < 0.0: o.rushed = t
				if o.rushed > 0.0 and t < o.rushed + 1.3: her = was.move_toward(f.pos, 3.5 / hz)
		var v := her.distance_to(was) * hz if her.distance_to(was) < 1.0 else 0.0
		var u := Time.get_ticks_usec(); M.step(1.0 / hz, her, v); o.us += Time.get_ticks_usec() - u; var d: float = f.pos.distance_to(her)
		if log_ and i % int(hz * 2) == 0: print("%5.1f %-6s trust %.2f d %.2f v %.2f home %.2f" % [t, Meeting.State.find_key(f.state), M.trust, d, f.vel.length(), f.pos.distance_to(M.home)])
		for e in M.events:
			if e[2] == "see" and o.see < 0.0: o.see = t
			if e[2] == "see" and o.hide > 0.0 and o.again < 0.0: o.again = t
			if e[2] == "come" and o.come < 0.0: o.come = t; start = f.pos; last = f.pos
			if e[2] == "greet" and o.greet < 0.0: o.greet = t; o.line = start.distance_to(f.pos)
			if e[2] == "met": o.met.append(t)
			if e[2] == "hide" and o.hide < 0.0: o.hide = t
		M.events.clear()
		if o.come > 0.0 and o.greet < 0.0: o.path += f.pos.distance_to(last); o.near_early = minf(o.near_early, d - M.reach(v))
		last = f.pos
		if f.state == Meeting.State.GREET: if d > 0.35 and d < 0.7 and o.met.is_empty(): o.greets += 1.0 / hz; o.first = t if o.first < 0.0 else o.first
		if f.state == Meeting.State.BESIDE: o.beside += 1.0 / hz; o.nose = minf(o.nose, d if v > 0.3 and (f.pos - her).normalized().dot(M._way.normalized()) > 0.9 else 9.0)
		if o.hide > 0.0 and o.home < 0.0 and f.pos.distance_to(M.home) < 1.6: o.home = t
		if o.met.size() == 1 and o.back < 0.0 and f.state == Meeting.State.HANG: o.back = t
		if d < o.touch: o.touch = d; o.when = t
		for a in M.fish.size():
			if who == "none": o.far = maxf(o.far, M.fish[a].pos.distance_to(M.home))
			for b in a: o.gap = minf(o.gap, M.fish[a].pos.distance_to(M.fish[b].pos) / float(M.p.len))
		if i % every == 0:
			if f.state != Meeting.State.HIDE and i > every: o.jump = maxf(o.jump, (f.vel - pv).length()); o.turn = maxf(o.turn, rad_to_deg(f.face.angle_to(pf)) * 30.0)
			pv = f.vel; pf = f.face
	o.us /= secs * hz; return o

func _initialize() -> void:
	log_ = "--log" in OS.get_cmdline_user_args(); if log_: for w in ["calm", "rush", "pass"]: print("== ", w); print(visit(3, w))
	log_ = false
	var S := range(1, 9); var none := S.map(func(s): return visit(s, "none", 30.0, 300.0)); var calm := S.map(func(s): return visit(s, "calm")); var rush := S.map(func(s): return visit(s, "rush", 30.0, 90.0)); var by := S.map(func(s): return visit(s, "pass", 30.0, 40.0)); var long := S.map(func(s): return visit(s, "calm", 30.0, 260.0))
	var get_ := func(L: Array, k: String) -> Array: return L.map(func(o): return o[k])
	ok("M1", get_.call(none, "far").max() <= 1.6 and get_.call(none, "gap").min() >= 0.8, "farthest from their place %s m, nearest to each other %s bodies" % [span(get_.call(none, "far")), span(get_.call(none, "gap"))])
	var seen := calm.map(func(o): return o.come - o.see); var face := calm.map(func(o): return o.first - o.see)
	ok("M2", calm.all(func(o): return o.see > 0.0 and o.first > 0.0) and seen.max() <= 8.0 and face.min() >= 20.0 and face.max() <= 50.0 and get_.call(calm, "greets").min() >= 8.0 and get_.call(calm, "greets").max() <= 20.0, "sets out %s s after it saw her, at her face after %s s, stays %s s" % [span(seen), span(face), span(get_.call(calm, "greets"))])
	var bend := calm.map(func(o): return o.path / maxf(o.line, 0.1))
	ok("M3", bend.min() >= 1.15 and bend.max() <= 2.5 and get_.call(calm, "near_early").min() >= 0.0, "its way is %s times the straight line; %s m outside its reach at the nearest" % [span(bend), span(get_.call(calm, "near_early"))])
	var off := rush.map(func(o): return o.hide - o.rushed); var home := rush.map(func(o): return o.home - o.hide); var again := rush.map(func(o): return (o.again if o.again > 0.0 else 90.0) - o.hide)
	ok("M4", rush.all(func(o): return o.hide > 0.0 and o.home > 0.0) and off.max() <= 0.3 and home.max() <= 6.0 and again.min() >= 15.0 and get_.call(rush, "touch").min() > 0.2, "off after %s s, home in %s s, looks at her again after %s s; nearest to her %s m" % [span(off), span(home), span(again), span(get_.call(rush, "touch"))])
	ok("M5", get_.call(by, "beside").min() >= 6.0 and get_.call(by, "nose").min() >= 0.5, "beside her for %s s, nearest before her nose %s m" % [span(get_.call(by, "beside")), span(get_.call(by, "nose"))])
	var back := long.map(func(o): return o.back - o.met[0] if o.back > 0.0 else 99.0); var second := long.map(func(o): return o.met.size())
	ok("M6", back.max() <= 20.0 and second.min() >= 2, "back in %s s; meetings in 260 s: %s" % [span(back), second])
	var hz := [60.0, 120.0].map(func(h): return visit(3, "calm", h)); var ds := hz.map(func(o): return absf(o.see - calm[2].see)); var dg := hz.map(func(o): return absf(o.first - calm[2].first)); var all_ := none + calm + rush + by
	ok("M7", ds.max() <= 0.7 and dg.max() <= 3.0 and get_.call(all_, "jump").max() <= 0.35 and get_.call(all_, "turn").max() <= 200.0, "first look within %.2f s, meeting within %.2f s at 60 and 120 steps; most change of speed %.2f m/s, most turn %.0f degrees a second" % [ds.max(), dg.max(), get_.call(all_, "jump").max(), get_.call(all_, "turn").max()])
	ok("M8", get_.call(all_, "us").max() < 300.0, "%.2f ms a tick" % (get_.call(all_, "us").max() / 1000.0))
	print("   rush: ", rush.map(func(o): return "%.1f rushed, %.2f m at %.1f, again %.1f" % [o.rushed, o.touch, o.when, o.again]))
	print("ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(bad)
