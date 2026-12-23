## Grey family test 0.1.0 (24 Dec 2026): core/m35_lives/family.gd without a game. Measured by tests/family_check.py.
## Run: godot --headless --path . --script res://tests/test_grey_family_alone.gd -- [--from seed] [--secs s] [--hz h] [--who none|calm|rush] [--log 1]
extends SceneTree
const Family := preload("res://core/m35_lives/family.gd")
var o := {"from": 5.0, "secs": 600.0, "hz": 30.0, "who": "none", "log": 0.0}
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2): o[a[i].substr(2)] = a[i + 1] if a[i] == "--who" else float(a[i + 1])
	print("RES ", JSON.stringify(_run())); quit()

func _run() -> Dictionary:
	var F = Family.new(); var mid := Vector3(0, 1.0, 0); F.setup(mid, 0.28, Vector3(0.36, 0.62, 0.0), Vector3(-1, 0, 0.2), int(o.from))
	var dt := 1.0 / float(o.hz); var n := int(float(o.secs) / dt); var every := maxi(1, int(round(1.0 / 30.0 / dt))); var her := Vector3(0, 1e6, 0); var hv := 0.0; var us := 0
	var sum := [0.0, 0.0, 0.0, 0.0]; var cnt := [0, 0, 0, 0]; var k := 0; var inorder := 0; var looks := 0; var eggs := 0; var gap := 9.0; var far := 0.0; var low := 0; var jump := 0.0; var was := []; var felt := {}; var small := 9.0; var side := 9.0; var hid := -1.0; var came := 0.0; var at_h := []
	for f in F.fish: was.append(f.vel)
	for i in n:
		var t := i * dt; hv = 0.0
		if o.who != "none" and t > 60.0:              # calm: from 5 m to 1.25 m at half a metre a second, and stays; rush: the same, and at 150 s off and back at 3.5 m/s
			var x := maxf(1.25, 5.0 - 0.5 * (t - 60.0)); hv = 0.5 if x > 1.25 else 0.0
			if o.who == "rush" and t > 70.0: x = 5.0 if t < 80.0 else maxf(0.6, 5.0 - 3.5 * (t - 80.0)); hv = 3.5 if t >= 80.0 and x > 0.6 else 0.0
			her = Vector3(x, 1.25, 0.2)
			if came == 0.0 and her.distance_to(mid) < 2.6: came = t
		var u0 := Time.get_ticks_usec(); F.step(dt, her, hv); us += Time.get_ticks_usec() - u0
		for e in F.feels: if e[1] != "": felt["%d %s" % [e[0], e[1]]] = felt.get("%d %s" % [e[0], e[1]], 0) + 1
		k += 1; var all_in := true
		for a in 4:
			var f = F.fish[a]; far = maxf(far, f.pos.distance_to(mid)); all_in = all_in and f.pos.distance_to(mid) < 0.22
			if f.state == Family.State.HANG and f.t > 4.0: sum[a] += f.pos.distance_to(mid); cnt[a] += 1
			if f.pos.y < mid.y - 0.01 and not (a == 1 and f.pos.distance_to(F.eggs) < 0.65) : low += 1
			if i % every == 0:
				if i > every and not f.state in [Family.State.HIDE, Family.State.CHASE, Family.State.MEET]: jump = maxf(jump, (f.vel - was[a]).length())
				was[a] = f.vel
			for b in a: gap = minf(gap, f.pos.distance_to(F.fish[b].pos) / (0.5 * F.fish[b].len))
		if F.fish[1].state == Family.State.EGGS: eggs += 1
		if F.fish[3].state == Family.State.GREET:
			var q: float = F.fish[3].pos.distance_to(her); if q < 0.6: side = minf(side, F.fish[3].pos.distance_to(F.fish[0].pos))
			small = minf(small, q)
		if o.who == "rush" and t > 80.0 and hid < 0.0 and all_in: hid = t
		if k * dt >= 30.0:
			var m := []; for a in 4: if cnt[a] > 0: m.append(snappedf(sum[a] / cnt[a], 0.01))
			var ok := true; for a in range(1, m.size()): ok = ok and m[a] < m[a - 1]
			looks += 1; inorder += int(ok); at_h.append(m); sum = [0.0, 0.0, 0.0, 0.0]; cnt = [0, 0, 0, 0]; k = 0
		if o.log > 0.0 and i % int(o.hz * 2) == 0: print("%5.0f trust %.2f  %s" % [t, F.trust, F.fish.map(func(f): return "%s %.2f %.2f" % [Family.State.find_key(f.state), Vector2(f.pos.x, f.pos.z).length(), f.pos.y - mid.y])])
	return {"who": o.who, "from": o.from, "hz": o.hz, "order": float(inorder) / maxi(1, looks), "at": at_h, "eggs": float(eggs) / n, "gap": gap, "far": far, "low": low * dt, "jump": jump, "felt": felt, "small": small, "side": side, "hid": hid, "came": came, "events": F.events, "ms": us / 1000.0 / n}
