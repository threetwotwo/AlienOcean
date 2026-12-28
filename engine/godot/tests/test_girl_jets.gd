## Her backpack's jets carry her, and strokes and jets run into one another (27 Dec 2026, Gary: "move on to how thrusters fit into swimming. Good seamless transitions").
##   J1 wherever in a stroke the button goes down, half a second later she is faster (0.05 m/s or more, even at the top of a pull), and at 4.4 m/s within 1.2 s      J2 no jerk, at either change: never pushed harder than 7.5 m/s2, never braked harder than 3.5
##   J3 while they carry her she runs evenly: 4.6 to 5.3 m/s, swinging by 5 % at most      J4 her hands never leap: at most 4.2 m/s against her chest, and no more than 1.0 m/s of change from one tick to the next
##   J5 button up, she glides on, her strokes are back within 1.6 s and she never falls under 2.2 m/s      J6 half pressed they help: she strokes on and swims 10 to 35 % faster than by herself
##   J7 out of a hover: 1 m/s after 0.6 s, 4 after 2.0      J8 the pack shows it: its petals are open before most of the push is there, and they close when she glides
##   J9 the water behind a jet is as long and as wide at 20, 60 and 144 pictures a second
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_jets.gd      planted fault: AO_GIRL_JETS=0 (the kick of 26 Dec): J2 and J3 must fail
extends "res://tools/girl_swim_speed.gd"

var bad := 0; var plan: Array = []; var at := 0.0; var was: Array = []; var seen: Array[Dictionary] = []
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

func _initialize() -> void:
	super()
	plan = [["set", 1.0, 0.0, 0.0], ["own", 5.0, 1.0, 0.0]]      # [name, s, stick, button]
	for i in 8: plan.append_array([["jets", 1.7, 1.0, 1.0], ["own", 3.6 + 0.23 * i, 1.0, 0.0]])
	plan.append_array([["help", 6.0, 1.0, 0.45], ["own", 5.4, 1.0, 0.0], ["jets", 5.0, 1.0, 1.0], ["stop", 6.0, 0.0, 0.0], ["hover", 3.0, 1.0, 1.0]])

func _physics_process(dt: float) -> bool:
	if wait > 0: wait -= 1; return false
	while not plan.is_empty() and at >= float(plan[0][1]) - 1e-6: at = 0.0; plan.pop_front()
	if plan.is_empty(): _done(); return true
	var c: Array = plan[0]; var k = Packet.new(); k.cam_yaw = 0.0; k.move = Vector2(0, c[2]); k.thrust = c[3]
	rig.tick(dt, k, water, t); rig.draw(1.0); t += dt; at += dt
	var q: Dictionary = rig.pose; var s = rig.body.motor.swimmer
	if q.is_empty(): return false
	var x := (q.chestMat as Transform3D).affine_inverse(); var hands := [x * (q.armL.eff as Vector3), x * (q.armR.eff as Vector3)]; var hv := 0.0
	if not was.is_empty(): hv = maxf(hands[0].distance_to(was[0]), hands[1].distance_to(was[1])) / dt
	was = hands; var pk = rig.mq.skin_body.pack if rig.mq.skin_body != null and "pack" in rig.mq.skin_body else null
	seen.append({"t": t, "c": c, "at": at, "v": s.get_speed(), "hv": hv, "w": rig.brig._as_w, "open": pk.open if pk != null else 0.0, "n": s.jet_n})
	return false

func _done() -> void:
	var hz := float(Engine.physics_ticks_per_second); var parts := []      # the ticks of each part of the plan
	for r in seen:
		if parts.is_empty() or parts[-1][-1].at > r.at: parts.append([])
		parts[-1].append(r)
	var push := 0.0; var brake := 0.0; var fast := 0.0; var leap := 0.0
	for i in range(1, seen.size()):
		var r: Dictionary = seen[i]; var p: Dictionary = seen[i - 1]
		if r.t < 5.0: continue
		push = maxf(push, (r.v - p.v) * hz); brake = maxf(brake, (p.v - r.v) * hz)
		if r.c[0] in ["jets", "own"]: fast = maxf(fast, r.hv); leap = maxf(leap, absf(r.hv - p.hv))
	var late := 0.0; var least := INF; var slow := 0.0; var low := INF; var even := Vector2(INF, 0.0); var help := 0.0; var own := 0.0; var strokes := 1.0; var opened := INF; var closed := 0.0; var up1 := INF; var up4 := INF
	for i in parts.size():
		var a: Array = parts[i]; var nm: String = a[0].c[0]; var from: Array = parts[maxi(i - 1, 0)]
		match nm:
			"jets":
				least = minf(least, a.filter(func(r): return r.at >= 0.5)[0].v - from[-1].v)
				var there := a.filter(func(r): return r.v >= 4.4); late = maxf(late, there[0].at if not there.is_empty() else INF)
				opened = minf(opened, a.filter(func(r): return r.at >= 0.25)[0].open)
				if a[-1].at > 4.0: for r in a: if r.at > 2.0: even = Vector2(minf(even.x, r.v), maxf(even.y, r.v))
			"own":
				if i < 2: own = _mean(a.filter(func(r): return r.at > 3.0 - 1e-6), "v"); continue
				var back := a.filter(func(r): return r.w >= 0.5 and r.at > 0.1); slow = maxf(slow, back[0].at if not back.is_empty() else INF); low = minf(low, _ends(a, "v").x)
				closed = maxf(closed, a.filter(func(r): return r.at >= 1.5)[0].open)
			"help": var b := a.filter(func(r): return r.at > 2.0); help = _mean(b, "v"); strokes = _ends(b, "w").x
			"hover":
				for r in a: if r.v >= 1.0: up1 = minf(up1, r.at)
				for r in a: if r.v >= 4.0: up4 = minf(up4, r.at)
	own = _mean(parts[1].filter(func(r): return r.at > 1.6), "v") if own <= 0.0 else own
	var alone := _mean(seen.filter(func(r): return r.c[0] == "own" and r.at > 3.0 and r.t > 6.5), "v")
	_say(least >= 0.05 and late <= 1.2, "J1 pressed anywhere in a stroke: %.2f m/s faster half a second later at least, 4.4 m/s after %.2f s at most" % [least, late])
	_say(push <= 7.5 and brake <= 3.5, "J2 pushed by %.1f m/s2 at most, braked by %.1f" % [push, brake])
	_say(even.x >= 4.6 and even.y <= 5.3 and (even.y - even.x) / even.y <= 0.05, "J3 carried she runs at %.2f to %.2f m/s" % [even.x, even.y])
	_say(fast <= 4.2 and leap <= 1.0, "J4 her hands: %.1f m/s against her chest at most, changing by %.2f from tick to tick" % [fast, leap])
	_say(slow <= 1.6 and low >= 2.2, "J5 button up: her strokes are back after %.2f s at most, never slower than %.2f m/s" % [slow, low])
	_say(strokes >= 0.95 and help / alone >= 1.10 and help / alone <= 1.35, "J6 half pressed: she strokes on (%.2f), %.2f m/s against %.2f by herself" % [strokes, help, alone])
	_say(up1 <= 0.6 and up4 <= 2.0, "J7 out of a hover: 1 m/s after %.2f s, 4 after %.2f" % [up1, up4])
	_say(opened >= 0.5 and closed <= 0.45, "J8 petals: open %.2f a quarter of a second after the button goes down, %.2f when she has glided 1.5 s" % [opened, closed])
	var reach := []; var wide := []      # the water behind them: as long and as wide at any picture rate
	for rate: float in [20.0, 60.0, 144.0]:
		var wash := JetWash.new(); root.add_child(wash); var z := 0.0
		for i in int(rate * 2.0): z -= 4.8 / rate; wash.step([[Vector3(0.05, 0, z), Vector3(0.5, 0, 0.85)]], Vector3(0, 0, -4.8), 1.0, 1.0 / rate)
		wash.shape(); var mat: ShaderMaterial = wash.tubes[0][0].material_override; var end: Vector4 = mat.get_shader_parameter("way")[JetWash.ROWS - 1]; reach.append(Vector3(end.x, end.y, end.z).distance_to(Vector3(0.05, 0, z))); wide.append(mat.get_shader_parameter("fat")[JetWash.ROWS - 1].x); wash.free()
	_say(reach.min() > 0.95 * reach.max() and wide.min() > 0.95 * wide.max() and reach.min() > 1.5, "J9 the water behind a jet: %s m long, %s m wide at 20, 60 and 144 pictures a second" % [reach, wide])
	print("girl jets: ", "all green" if bad == 0 else "%d red" % bad); quit(1 if bad > 0 else 0)

static func _mean(a: Array, k: String) -> float: return a.reduce(func(s, r): return s + float(r[k]), 0.0) / maxf(1.0, a.size())
static func _ends(a: Array, k: String) -> Vector2: return a.reduce(func(s, r): return Vector2(minf(s.x, r[k]), maxf(s.y, r[k])), Vector2(INF, -INF))
