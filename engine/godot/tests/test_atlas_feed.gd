## What Atlas's camera shows on the ship's display (core/m39_companion/atlas_feed.gd, atlas_mind.gd BACKS), on a made-up drive. No engine world.
## Run: godot --headless --path . --script res://tests/test_atlas_feed.gd [-- --fault mirror|always|stare|outside|loose]     exit 0 = pass
##   mirror: he never turns round for the way back; always: the docked display never rests; stare: she sees herself; outside: it is drawn while nobody sits before it; loose: the lens leans with his body
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd")
const Mind := preload("res://core/m39_companion/atlas_mind.gd")
const Perch := preload("res://core/m39_companion/atlas_perch.gd")
const Feed := preload("res://core/m39_companion/atlas_feed.gd")
const R := 2.45; const LID := Vector3(0, 1.303, 0.745)
const FREE := [19, 29, 29, 66, 38, 66, 29, 29]      # as in core/m09_vessel/small_sub.json
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

## 50 s: ahead at 3 m/s, from 20 s back at 1.5 m/s in a bend, from 27 s she stands, from 36 s ahead again. docks: he is called at 2 s. fish: one swims beside the ship.
func drive(hz: int, docks: bool, fish: bool, aboard: bool, fault := "") -> Dictionary:
	var f = Flight.new(); var m = Mind.new(); var p = Perch.new(); var fd = Feed.new(); var dt := 1.0 / hz; var c := Vector3(0, -8, 0); var y := 0.0
	var o := {"lit": 0.0, "live": 0.0, "sat": 0.0, "her_live": 0.0, "her": 0.0, "back_at": 0.0, "gone_at": 0.0, "aim": 0.0, "shut": 0.0, "far": [], "rest_live": 0.0, "rest": 0.0, "jump": 0.0, "wide": [99.0, 0.0], "dark_out": 0.0, "roof": 0.0, "pitch": [90.0, -90.0], "roll": 0.0, "body": 0.0, "off": 0.0}
	f.place(f.seat({"pos": c, "yaw": 0.0, "hull": R}, 1.0)); var was := 0.0; var still := 0.0
	for i in 50 * hz:
		var t := i * dt; var goes := 3.0 * smoothstep(0.0, 2.0, t) if t < 18.0 else (lerpf(3.0, -1.5, smoothstep(18.0, 20.0, t)) if t < 25.5 else (lerpf(-1.5, 0.0, smoothstep(25.5, 27.0, t)) if t < 36.0 else 2.0 * smoothstep(36.0, 38.0, t)))
		y += (0.25 if t > 20.0 and t < 25.0 else 0.0) * dt; var look := Vector3(-sin(y), 0, -cos(y)); var v := look * goes; c += v * dt
		var at := Transform3D(Basis(Vector3.UP, y), c) * Transform3D(Basis(), LID); var her := {"pos": c, "vel": v if fault != "mirror" else v * maxf(0.0, signf(goes)), "yaw": y, "look": look, "busy": true, "hull": R}
		var finds := [{"id": "fish", "pos": c + (look * 3.0 + Vector3(5.0, 0.8, 0.6 * sin(t)) if docks else look * 11.0 + Vector3(3.0, 0.8, 0.6 * sin(t))), "study": false}] if fish else []
		m.step(dt, f, her, finds)
		var pad := {"at": at, "vel": v, "turn": 0.0, "wants": docks and t > 2.0, "lean": at.basis, "free": FREE}
		var mine: bool = p.step(dt, f, m, pad)
		if mine and not p.own: f.face(dt, her, v, p.share())
		elif not mine: f.step(dt, her)
		var eye := Transform3D((f.basis() as Basis) * Basis(Vector3.UP, m.eye.x) * Basis(Vector3.RIGHT, m.eye.y), f.pos)
		var q: Dictionary = fd.step(dt, eye, m, aboard)
		if fault == "always": q.live = true; q.lit = 1.0
		if fault == "stare" and q.looks == "her": q.live = q.lit > 0.0
		if fault == "outside": q.live = true
		if fault == "loose": q.eye = eye
		still = still + dt if q.looks == "ahead" else 0.0
		if q.live and t > 1.5:
			var z := rad_to_deg(asin(-q.eye.basis.z.y)); o.roll = maxf(o.roll, absf(rad_to_deg(q.eye.basis.x.y))); o.body = maxf(o.body, rad_to_deg(asin(-eye.basis.z.y)))
			if still > 0.8: o.pitch = [minf(o.pitch[0], z), maxf(o.pitch[1], z)]
			if q.looks == "find" and q.lit >= 1.0: o.off += dt * float((-q.eye.basis.z as Vector3).angle_to(q.at - q.eye.origin) < 0.10)
		o.jump = maxf(o.jump, absf(q.lit - was) / dt); was = q.lit; o.shut = maxf(o.shut, q.shut); o.live += dt * float(q.live)
		if q.live: o.wide = [minf(o.wide[0], q.wide), maxf(o.wide[1], q.wide)]
		if q.looks == "her": o.her += dt; o.her_live += dt * float(q.live)
		if not docks and t > 1.0: o.dark_out += dt * float(q.lit < 1.0)
		if q.looks == "find" and q.far > 0.0: o.far.append(absf(q.far - eye.origin.distance_to(finds[0].pos)))
		if p.state != "sits": continue
		o.sat += dt
		var off := rad_to_deg(Vector2(-eye.basis.z.x, -eye.basis.z.z).angle_to(Vector2(-look.x, -look.z)))
		if t > 18.0 and t < 27.0:
			if goes < -Mind.BACKS and o.back_at == 0.0: o.back_at = -t
			if o.back_at < 0.0 and q.lit > 0.9 and absf(off) < 12.0: o.back_at = t + o.back_at
			if t > 21.5 and t < 25.0: o.aim = maxf(o.aim, absf(off)); o.roof = maxf(o.roof, rad_to_deg(asin(eye.basis.z.y)))
		if t > 27.0 and t < 36.0 and q.lit <= 0.0 and o.gone_at == 0.0: o.gone_at = t - 27.0
		if not fish and (t > 8.0 and t < 18.0 or t > 31.0): o.rest += dt; o.rest_live += dt * float(q.live or q.lit > 0.0)
	return o

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	for hz in [30, 60, 120]:
		var n := ", %d a second" % hz; var d := drive(hz, true, false, true, fault)
		ok("F1 docked with nothing to see it rests" + n, d.rest > 15.0 and d.rest_live == 0.0, "on %.1f of %.1f s" % [d.rest_live, d.rest])
		ok("F2 the ship backs up: he shows what is behind it" + n, d.back_at > 0.0 and d.back_at < 1.6 and d.aim < 12.0 and d.roof > 5.0 and d.roof < 22.0, "%.2f s after it starts back, at most %.0f degrees off, %.0f degrees down" % [d.back_at, d.aim, d.roof])
		ok("F2 and rests again when it stands" + n, d.gone_at > 0.5 and d.gone_at < 4.0, "%.1f s later" % d.gone_at)
		var e := drive(hz, true, true, true, fault)
		ok("F3 docked it wakes for a find and says how far it is" + n, e.live > 8.0 and not e.far.is_empty() and e.far.max() < 0.02 and e.wide[0] < 32.0, "on %.0f s, %.0f degrees across at the closest" % [e.live, e.wide[0]])
		var w := drive(hz, false, true, true, fault)
		ok("F4 out it stays on" + n, w.dark_out == 0.0 and w.live > 40.0, "%.0f of 50 s, dark %.1f s" % [w.live, w.dark_out])
		ok("F5 she never sees herself flash up" + n, w.her > 1.0 and w.her_live < 0.05, "he looks at her for %.1f s, %.2f s of it drawn" % [w.her, w.her_live])
		ok("F6 it shuts with his eyelids, and never leaps on or off" + n, w.shut > 0.9 and maxf(w.jump, d.jump) < 1.01 / Feed.WAKES, "%.2f" % w.shut)
		ok("F8 he leans and brakes, his picture stays level" + n, w.roll < 0.1 and w.pitch[1] < 2.0 and w.pitch[0] > -12.0 and w.off > 8.0, "tilted %.1f degrees at most, %.0f to %.0f degrees up while he himself goes up to %.0f; on what he looks at for %.0f s" % [w.roll, w.pitch[0], w.pitch[1], w.body, w.off])
		var u := drive(hz, false, true, false, fault); ok("F7 nobody before it: nothing is drawn" + n, u.live == 0.0, "%.1f s" % u.live)
	var cam := Transform3D(Basis(Vector3.UP, 0.3), Vector3(1, -3, 2)); var f := {"mark_at": cam * Vector3(0, 0, -4), "mark_r": 0.3, "marks": 1.0}; var c := Feed.mark(f, cam, 56.0, Vector2(400, 222)); f.mark_at = cam * (Vector3(tan(deg_to_rad(28.0)), tan(deg_to_rad(28.0)) * 222.0 / 400.0, -1) * 4.0); var e := Feed.mark(f, cam, 56.0, Vector2(400, 222)); f.mark_at = cam * Vector3(0, 0, 4); var b := Feed.mark(f, cam, 56.0, Vector2(400, 222))
	ok("F9 the light lies on what he looks at", Vector2(c.x, c.y).distance_to(Vector2(0.5, 0.5)) < 0.001 and Vector2(e.x, e.y).distance_to(Vector2(1, 0)) < 0.001 and b.w == 0.0, "middle %.2f %.2f, upper right corner %.2f %.2f, %.2f wide; behind him none" % [c.x, c.y, e.x, e.y, c.z * 2.0])
	print("ATLAS FEED ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
