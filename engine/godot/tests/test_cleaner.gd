## The cleaner by itself (sandboxes/grey_cleaner/PASS.md K1 to K8, K10): the plug as the game runs it, at 60 ticks and 60 pictures a second, without the garden. godot --headless --path . --script res://tests/test_cleaner.gd [-- --who alone|day|calm|rushed]
##   alone: 6 minutes, every foot looked at; day: an hour of the mind alone; calm: she comes to 1.6 m, then .8 m; rushed: she dashes at it while it works; far: 14 m off, then she comes to 8
extends SceneTree
const Dwell := preload("res://blockout/blockout_dwell.gd"); const Clean := preload("res://core/m35_lives/clean.gd")
class Someone:
	extends RefCounted
	var pos := Vector3(0, 1e4, 0); var vel := Vector3.ZERO
	var pace: float:
		get: return vel.length()
class Actors:
	extends RefCounted
	var p = Someone.new()
	func player(): return p
class Services:
	extends RefCounted
	var actors = Actors.new()
var bad := 0; var file := "res://world_dress/calm_garden_cleaner.json"
func say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += int(not ok)
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var who := a[a.find("--who") + 1] if "--who" in a else "alone"
	if who == "day": day()
	else: await run(who)
	print("ALL PASS" if bad == 0 else "FAILED %d" % bad); quit(bad)

func day() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file)); var m = Clean.new(); m.setup(d.spots.map(func(q): return {"p": Vector3(q[0], q[1], q[2]), "open": float(q[3]), "out": Vector3(q[4], 0, q[5]), "front": q[6] == 1}), 5, 1, {"most": float(d.dark)})
	m.open_house(Dwell._v(d.hold.p), Dwell._v(d.hold.face), Dwell._v(d.hold.before), d.hold.side); var seen := {}; var most := 0.0
	for i in 3600 * 30: m.step(1.0 / 30.0, Vector3(0, 1e4, 0), 0.0); if m.guest >= 0 and m.fish[m.guest].state == m.State.POSE: most = maxf(most, m.fish[m.guest].pos.distance_to(m.hold))
	print("  ", m.events.filter(func(e): return e[1] is String or e[2] in ["come", "pose"]).slice(0, 40))
	var s: Array = m.stays.map(func(q): return q[1]); for q in m.stays: seen[q[0]] = seen.get(q[0], 0) + 1
	print("  stays ", s, "  who ", seen); say(s.size() >= 8 and s.size() <= 60 and seen.size() == 5 and s.min() >= 8.0 and s.max() <= 70.0, "K6 an hour: %d guests, all five of them, %.0f to %.0f s" % [s.size(), s.min(), s.max()]); say(most < 0.05, "K4 a guest's middle at most %.1f cm from its place" % (most * 100.0))

func run(who: String) -> void:
	var n := Dwell.new(); n.setup({"mind": "clean", "species": "squirrelfish", "count": 5, "seed": 1, "file": file}, 0.0); root.add_child(n); await process_frame
	var sv := Services.new(); var her: Someone = sv.actors.p; var m = n.mind; var c = n.cleaner; var b: ShellAnimal = c.body; var dt := 1.0 / 60.0; var cam: Vector3 = m.hold + Vector3(0, 0, 0)
	c.always = who != "far"; c.body.eye_at = func() -> Vector3: return m.hold + Vector3(0, 0.3, 1.2)      # (posed as from near by, whoever is there)
	var open_ := 0.0; var slip := []; var off := []; var jump := 0.0; var fast := 0.0; var drift := 0.0; var quick := 0.0; var stand := {}; var last := Vector3.INF; var lasts := -1; var was := Vector3.INF; var lp := Vector3.INF; var secs := 360.0 if who == "alone" else 120.0; var kinds := {}; var t := 0.0; var from := -1.0; var ended := false; var order := true; var let := -1.0; var back := -1.0; var turned := 0.0; var ld := Vector3.ZERO; var steep := 0.0
	var S = m.Shrimp; var picks := []
	if b.ways != null: b.ways.bit.connect(func(at: Vector3) -> void:
		if c.host < 0: return
		var gap := INF; for h in ["hand_l", "hand_r"]: gap = minf(gap, (b.ways._here() * (b.ways.limb[h].end as Vector3)).distance_to(at))
		picks.append([gap, c.skin.frame(c.host, c.hx).affine_inverse() * at, at]))
	var away_ms := 0.0
	while t < secs:
		if t < secs * 0.6: away_ms = c.tick_ms / maxf(n.ticks, 1)
		t += dt; her.pos = Vector3(0, 1e4, 0); n._eye = her.pos
		if who in ["alone", "far"]: her.pos = m.hold + Vector3(0, 0, 14.0 if who == "far" and t < secs * 0.6 else 8.0)
		else:
			her.pos = m.hold + Vector3(0, 0, 8.0)
			if from < 0.0 and m.s == S.PICK: from = t; var out: Vector3 = -m.look.cross(Vector3.UP) * m.side
			if from >= 0.0:
				var out: Vector3 = (m.look.cross(Vector3.UP) * m.side + m.look * 0.5).normalized(); var u := t - from
				if who == "calm": her.pos = m.hold + out * (1.6 if u < 12.0 else maxf(1.6 - 0.15 * (u - 12.0), 0.8)); her.vel = out * -0.3
				else: her.pos = m.hold + out * maxf(4.0 - 2.4 * u, 0.7); her.vel = out * (-2.4 if u < 1.4 else 0.0)
		var g0: int = m.guest; var s0: int = m.s
		n.school.head.close.fill(1); n.plug_tick(dt, sv); n._process(dt); if n.school.head.mood.feels(maxi(m.guest, 0)) == "content": open_ = maxf(open_, n.school.head.now(m.guest).b)      # (its face plays only where one is near enough to see it)
		if who == "rushed" and from >= 0.0:
			if let < 0.0 and m.s == S.LET_GO: let = t; order = m.fish.any(func(f): return f.state == m.State.FLEE and f.quiet < 0.1)
			if let >= 0.0 and back < 0.0 and m.s == S.HIDE: back = t
		if who == "calm" and from >= 0.0 and g0 >= 0 and m.guest < 0 and not ended: ended = true; order = s0 in [S.CALL, S.HOME]; print("  it ended %.1f s after she came, she at %.2f m, the shrimp was %s" % [t - from, her.pos.distance_to(m.hold), m.SHRIMP_DOING[s0]])
		kinds[m.s] = kinds.get(m.s, 0.0) + dt; var p := b.global_position; var fly: bool = m.s in [S.HOP, S.HOME, S.LET_GO]
		if last != Vector3.INF and fly and m.s != S.LET_GO: fast = maxf(fast, p.distance_to(last) / dt)
		if m.guest >= 0 and m.fish[m.guest].state == m.State.POSE and m.still > 1.0: var f = m.fish[m.guest]; drift = maxf(drift, f.pos.distance_to(m.hold)); quick = maxf(quick, f.vel.length())
		if c.host >= 0 and not b.afloat and m.s in [S.WALK, S.PICK]:
			var fr: Transform3D = c.skin.frame(c.host, c.hx); var inv := fr.affine_inverse(); var r := fr.basis.x.length(); var l := inv * p
			if lasts == m.guest and lp != Vector3.INF: jump = maxf(jump, l.distance_to(lp) * r)
			lp = l; lasts = m.guest; steep = maxf(steep, rad_to_deg(b.global_basis.y.angle_to(c.n)))
			for i in b.legs.size():
				var g: Dictionary = b.legs[i]; var q: Vector3 = inv * (g.at as Vector3)
				if g.k >= 1.0:
					var at: Vector2 = c.skin.find(c.host, q); var wide := Vector2(1.0, Vector2(q.y - c.skin._axis(q.x), q.z).length())      # along the skin: with the flesh it may go out and in
					if stand.has(i) and ((at - stand[i]) * wide).length() * r > 0.0005: print("  foot %d slips %.2f mm at %s from %s, %s, cover %.2f, the shrimp at %s" % [i, ((at - stand[i]) * wide).length() * r * 1000.0, at, stand[i], S.find_key(m.s), n.school.head.now(c.host).b, m.q])
					if stand.has(i): slip.append(((at - stand[i]) * wide).length() * r)
					stand[i] = at; off.append(q.distance_to(c.skin.point(c.host, c.skin.find(c.host, q))) * r)
				else: stand.erase(i)
		else: lp = Vector3.INF; stand.clear()
		last = p
	print("  time spent ", kinds.keys().map(func(k): return "%s %.0f s" % [S.find_key(k), kinds[k]])); slip.sort(); off.sort()
	if slip.size() > 100: say(slip[-1] < 0.0005 and off[int(off.size() * 0.99)] < 0.001, "K2 a standing foot slips %.2f mm a picture at most, stands %.2f mm off the skin (99 of 100: %.2f), %d looks" % [slip[-1] * 1000.0, off[-1] * 1000.0, off[int(off.size() * 0.99)] * 1000.0, slip.size()])
	say(jump < 0.002 and fast < 0.5, "K3 the shrimp moves %.2f mm a picture at most on its guest, hops at %.2f m/s at most, leans %.0f degrees off the skin's way out at most" % [jump * 1000.0, fast, steep]); say(drift < 0.02 and quick < 0.03, "K4 its guest drifts %.1f cm at most, %.1f cm/s" % [drift * 100.0, quick * 100.0])
	if picks.size() > 20: picks.sort_custom(func(x, y): return x[0] < y[0]); say(picks[int(picks.size() * 0.9)][0] < 0.002, "K12 its own hands: %d picks on the fish, a claw within %.1f mm of the place on the skin in 90 of 100 (half: %.1f)" % [picks.size(), picks[int(picks.size() * 0.9)][0] * 1000.0, picks[picks.size() / 2][0] * 1000.0])
	if who == "calm": say(ended and order, "K7 a calm visitor: it went on at 1.6 m, ended in order when she came to .8 m")
	if who == "rushed": say(let >= 0.0 and order and back - let < 1.0, "K8 a rush: the shrimp let go as its guest fled, and was on its ledge %.2f s later" % (back - let))
	say(open_ > 0.6, "K4 its gill covers stand open to %.2f of their reach for the shrimp" % open_)
	if who == "far": say(away_ms < 0.05, "K10 while she is farther off than it is drawn, the shrimp takes %.3f ms a tick" % away_ms)
	print("  a tick %.3f ms, of it the shrimp %.3f" % [n.tick_ms / maxf(n.ticks, 1), c.tick_ms / maxf(n.ticks, 1)]); n.queue_free()
