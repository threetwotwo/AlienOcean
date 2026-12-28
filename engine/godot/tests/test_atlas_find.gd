## Atlas finds a new species (core/m39_companion/atlas_find.gd): seven beats, each what it says, and never near the fish in his joy. No engine world.
## Run: godot --headless --path . --script res://tests/test_atlas_find.gd [-- --fault close|lifeless]     exit 0 = pass      close: he is glad beside the fish; lifeless: his head does not go with the light
extends SceneTree
const Find := preload("res://core/m39_companion/atlas_find.gd")
const PLACES := [[Vector3(-1.75, 0.28, 0.55), Vector3(-0.12, 0.10, 0.66), Vector3(-0.35, 0.10, 1.12), Vector3.INF], [Vector3(-0.79, 1.24, 0.22), Vector3(0.35, 0.68, 0.06), Vector3(-0.1, 0.65, 0.1), Vector3(-0.39, 1.24, 0.1)], [Vector3(-1.9, 0.3, 0.45), Vector3(-0.78, 0.12, 0.02), Vector3(-1.2, 0.10, 0.75), Vector3.INF]]      # his way: in open water, in the garden under the red plate, and right before its face
var bad := 0
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

func run(hz: int, w: Array, fault: String) -> Dictionary:
	var d := Find.new(); var fish := {"pos": Vector3.ZERO, "head": Vector3(-1, 0, 0), "long": 0.3}; var her := Vector3(-0.8, 0.0, 0.9); var place: Vector3 = w[1]; d.joy_at = w[3] if fault != "close" else place * 0.6
	var o := {"path": [], "near": INF, "aim": 0.0, "at_her": 0.0, "hold": 0.0, "off": 0.0, "pace": 0.0, "lo": Vector3.INF, "hi": -Vector3.INF, "cast": INF, "aimed": 0.0, "dart": 0.0, "joy": INF, "up": 0.0, "roll": 0.0, "hop": 0.0, "still": INF, "beats": {}}; var last := Transform3D.IDENTITY; var b0 := Vector2.ZERO; var win := []
	d.start(w[0], Vector3(0.3, 0, -1), fish, her, place, w[2]); last = d.xform; b0 = d.blade[0]
	for i in 16 * hz:
		d.step(1.0 / hz, fish, her); var x := d.xform; o.beats[d.beat] = true; o.near = minf(o.near, d.pos.length())
		var ease := (-x.basis.z).angle_to(Vector3.ZERO - d.pos)
		if d.beat == Find.SCAN:
			o.aim = maxf(o.aim, ease)
			var p: Vector3 = Find.Way.path(d.scan); var f: Dictionary = fish; var spot: Vector3 = f.pos + f.head * f.long * (0.5 - p.x) + Vector3.UP * p.y * f.long * 0.26; var fwd: Vector3 = -x.basis.z if fault != "lifeless" else (f.pos - d.pos).normalized()
			if d.t > 0.3: o.off = maxf(o.off, fwd.angle_to(spot - d.pos)); o.pace = maxf(o.pace, d.vel.length()); var at := Vector3(atan2(fwd.x, -fwd.z), asin(fwd.y), asin(clampf(x.basis.x.y, -1, 1)) if fault != "lifeless" else 0.0); o.lo = o.lo.min(at); o.hi = o.hi.max(at)
		if d.beat == Find.SHOW and d.cast > 0.0 and d.cast < 1.0: o.aimed = maxf(o.aimed, (-x.basis.z).angle_to(d.cast_at - d.pos) if d.t > 1.15 else 0.0); o.cast = minf(o.cast, d.arms)
		b0 = d.blade[0]
		if d.beat == Find.TELL: o.at_her = maxf(o.at_her, (-x.basis.z).dot((her - d.pos).normalized()))
		if d.beat == Find.HOLD and d.t > 0.25: o.hold = maxf(o.hold, d.vel.length() )
		if d.beat == Find.DART: o.dart = maxf(o.dart, d.vel.length())
		if d.beat == Find.JOY and d.t > 0.30 and d.t < 1.1: o.joy = minf(o.joy, d.pos.length()); o.roll = maxf(o.roll, x.basis.y.angle_to(Vector3.UP))
		if d.beat == Find.JOY: o.up = maxf(o.up, minf(d.blade[0].x, d.blade[1].x))
		o.hop = maxf(o.hop, x.basis.get_rotation_quaternion().angle_to(last.basis.get_rotation_quaternion()) * hz)
		if d.beat == Find.SHOW and d.t > 4.0:
			win.append(d.blade[0])
			if win.size() == hz:
				var s := 0.0
				for q in win: s = maxf(s, q.distance_to(win[0]))
				o.still = minf(o.still, s); win = []
		last = x
		if i % (hz / 10) == hz / 10 - 1: o.path.append([d.pos, d.blade[0], d.blade[1]])
	return o

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := a[1] if a.size() > 1 else ""
	for k in PLACES.size():
		var o := run(60, PLACES[k], fault); var n: String = ["open water", "under the plate", "before its face"][k]
		ok("D1 all seven beats, %s" % n, o.beats.size() == 7); ok("D2 he turns to her to tell her", o.at_her > 0.90, "%.2f (1 = right at her)" % o.at_her)
		ok("D3 swift on his way, still before the scan", o.dart > 1.8 and o.hold < 0.18, "%.1f m/s, then %.2f" % [o.dart, o.hold]); ok("D4 his nose stays on the fish while he scans", o.aim < 0.36, "%.0f degrees off its middle at most" % rad_to_deg(o.aim))
		ok("D5 near the fish he is careful", o.near > 0.55 and o.joy > 0.68, "%.2f m at the nearest, %.2f while he is glad" % [o.near, o.joy]); ok("D6 one whole roll, ears flung wide", o.roll > 2.3 and o.up > 66.0, "upside down by %.0f degrees, ears %.0f" % [rad_to_deg(o.roll), o.up])
		ok("D7 no jolt", o.hop < 14.0, "turns %.1f rad a second at most" % o.hop); ok("D8 never still while he shows her", o.still > 2.0, "%.1f degrees in the quietest second" % o.still)
		var went: Vector3 = (o.hi - o.lo) * 57.2958; ok("D10 the scan lives: his head goes with the light, along, up and to one side, and stays on it", went.x + went.y > 17.0 and went.z > 12.0 and o.off < 0.20 and o.pace < 0.6, "%.0f along, %.0f up, %.0f aside; %.0f degrees behind it at most, %.2f m/s" % [went.x, went.y, went.z, rad_to_deg(o.off), o.pace]); ok("D11 his eye is on the fish of light while its rays form it, hands out", o.aimed < 0.30 and o.cast > 0.45, "%.0f degrees off at most, hands %.2f out when it begins" % [rad_to_deg(o.aimed), o.cast])
		var worst := 0.0; var far := 0.0
		for hz in [30, 120]:
			var q := run(hz, PLACES[k], fault)
			for i in o.path.size(): worst = maxf(worst, maxf(q.path[i][1].distance_to(o.path[i][1]), q.path[i][2].distance_to(o.path[i][2]))); far = maxf(far, q.path[i][0].distance_to(o.path[i][0]))
		ok("D9 the same at 30 and 120 a second", worst < 1.0 and far < 0.005, "%.2f degrees, %.1f mm" % [worst, far * 1000])
	print("ATLAS FIND ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
