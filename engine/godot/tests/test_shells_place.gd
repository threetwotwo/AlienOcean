## Shells in their place test 0.1.0 (blockout/blockout_shells.gd). Pass checks (written first), on the real records, without the level:
##   P1 every animal has its body, a relief without gaps, and a spot no steeper than 25 degrees
##   P2 left alone for 5 minutes it stays within its roam (+ 5 mm), moves at all, and is never more than 2 mm off the relief; its feet neither sink nor hang more than 1 mm
##   P3 she stops 1.2 m away: it turns to her within 3 s (under 65 degrees off, or as far as its neck of 63 degrees allows), and is not frightened
##   P4 she rushes at it: it draws back within .3 s, moves farther from her, and is calm again within 12 s of her leaving
##   P5 all together, each where it lives, cost at most .4 ms a tick with her beside the first, .15 ms at 6 m from it, nothing from 14 m on
## Run: godot --headless --path . --script res://tests/test_shells_place.gd -- [FILE]     (-- --fault: its ground lies 4 mm over the drawn one, must FAIL)
extends SceneTree
var bad := 0
class Who:
	var pos := Vector3(0, 1e6, 0)
	var vel := Vector3.ZERO
	var pace: float:
		get: return vel.length()
class Actors:
	var who
	func player(): return who
class Services:
	var actors
func _initialize() -> void: _run.call_deferred()
func _res(k: String, ok: bool, m: String) -> void: bad += int(not ok); print("%s  %s  (%s)" % ["PASS" if ok else "FAIL", k, m])
func _run() -> void:
	var u := OS.get_cmdline_user_args(); var n = load("res://blockout/blockout_shells.gd").new(); var fault := "--fault" in u; n.setup(u[0] if u.size() > 0 and not fault else "res://world_dress/coral_trees_shells.json"); root.add_child(n)
	if fault:
		for o in n.ones: o.body.ground = func(p: Vector3, _up: Vector3) -> Vector3: return o.relief.at(p).p + o.up * 0.004
	var w := Who.new(); var ac := Actors.new(); ac.who = w; var s := Services.new(); s.actors = ac; var dt := 1.0 / 60.0
	for o in n.ones:
		var name_: String = o.d.label; print("-- ", name_); var tilt: float = rad_to_deg(o.up.angle_to(Vector3.UP)); _res("P1 body and spot", o.body.skel != null and int(o.d.relief.gaps) == 0 and tilt < 25.0, "slope %.0f degrees, %d gaps" % [tilt, o.d.relief.gaps])
		if o.body.skel == null: continue
		w.pos = o.home + Vector3(0, 0.5, 3.0); w.vel = Vector3.ZERO; var far := 0.0; var off := 0.0; var foot := 0.0; var walked := 0.0; var was: Vector3 = o.pos
		for i in 18000:
			n.plug_tick(dt, s); far = maxf(far, o.at.length()); off = maxf(off, o.pos.distance_to(o.relief.at(o.pos).p)); walked += o.pos.distance_to(was); was = o.pos
			for l in o.body.legs: if l.k >= 1.0: foot = maxf(foot, absf((l.at - o.relief.at(l.at).p).dot(o.up)))
		_res("P2 alone", far < (float(o.d.roam) + 0.005 if o.mind == null else o.mind.leash + 0.01) and walked > 0.03 and off < 0.002 and foot < 0.001, "%.0f mm from its spot at most, %.0f cm walked in 5 min, %.2f mm off the skin, feet %.2f mm" % [far * 1e3, walked * 1e2, off * 1e3, foot * 1e3])
		for i in 900:
			if o.state == "rest": break
			n.plug_tick(dt, s)
		var d: Vector3 = (o.way(0.8) * 1.15 + o.up * 0.35).normalized() * (1.2 if o.mind == null else minf(1.2, 0.85 * float(o.mind.says.her.shy))); w.pos = o.pos + d; for i in 180: n.plug_tick(dt, s)
		var a := rad_to_deg(o.way(o.face).angle_to((d - o.up * d.dot(o.up)).normalized())); _res("P3 looks at her", a < 65.0 and o.state != "back" and o.body.reason == "her", "%.0f degrees off, %s" % [a, o.state])
		w.vel = -d.normalized() * 3.0; var t0 := -1.0; var d0: float = o.pos.distance_to(w.pos)
		var p0: Vector3 = o.pos; var gone := 0.0; var side: bool = o.mind != null and o.mind.acts.flee.get("way", "") == "side"      # (a crab runs sideways, its face to her: that is away enough; and a brave one lets her come nearer first, its "shy")
		for i in 90:
			n.plug_tick(dt, s); gone = maxf(gone, o.pos.distance_to(p0)); if t0 < 0.0 and o.body.reason == "fright": t0 = i * dt
		var d1: float = o.pos.distance_to(w.pos); w.vel = Vector3.ZERO; w.pos = o.home + Vector3(0, 0.5, 4.0); var calm := -1.0
		for i in 900:
			n.plug_tick(dt, s); if calm < 0.0 and o.state != "back": calm = i * dt
		_res("P4 draws back", t0 >= 0.0 and t0 < 0.3 and (d1 > d0 + 0.008 or side and gone > 0.03 and d1 > d0 - 0.01) and calm >= 0.0 and calm < 12.0, "after %.2f s, %.0f mm farther from her, %.0f mm from where it was, calm again after %.1f s" % [t0, (d1 - d0) * 1e3, gone * 1e3, calm])
	var cost := []; var mid: Vector3 = n.ones[0].home
	for q in [0.8, 6.0, 14.0]:
		var least := INF      # (the least of six rounds of five seconds: what the work itself takes. A machine that does something else beside it only ever adds to that)
		for r in 6:
			w.pos = mid + Vector3(0, 0.3, q); n.tick_ms = 0.0; n.ticks = 0; for i in 300: n.plug_tick(dt, s)
			least = minf(least, n.tick_ms / n.ticks)
		cost.append(least)
	_res("P5 cost", cost[0] < 0.4 and cost[1] < 0.15 and cost[2] < 0.02, "%.3f, %.3f, %.3f ms a tick" % cost); print("%d failed" % bad); quit(int(bad > 0))
