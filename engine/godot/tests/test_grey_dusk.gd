## Grey dusk play test 0.1.0 (22 Dec 2026): a scripted visitor at the rim of the Blue Hole as the light goes, through the game's own input
## (tests/test_grey_cathedral.gd). calm: watches the reef go to bed, looks in on the ones that wait at the cave's door, then hangs still beside
## their way out. rushed: tears about in the door. Measured by tests/dusk_check.py (D12).
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_dusk.gd -- --who calm --secs 330 --out x.json
extends "res://tests/test_grey_cathedral.gd"

func _record() -> String: return "res://sandboxes/grey_dusk/profile.json"
func _shift(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("shift") != null)[0]
func _mins() -> float: return (fmod(g.clock.hours, 24.0) - 18.0) * 60.0       # game minutes from sunset
func _subject(sp: String) -> Dictionary:
	if sp != "soldierfish": return super._subject(sp)
	var eye: Vector3 = g.girl.eye_point(); var c := _crowd(); return _shift().observe_subject(eye, (c - eye).normalized())
func _crowd() -> Vector3:                     # where most of those are that are out of their beds: the ones nearest to her
	var s = _shift().shift; var eye: Vector3 = g.girl.eye_point(); var best := Vector3.ZERO; var bd := 1e9
	for k in s.n:
		if s.state[k] == s.HANG: continue
		var d: float = s.pos[k].distance_to(eye)
		if d < bd: bd = d; best = s.pos[k]
	return best if bd < 1e8 else s.way[0]

## --from m: begins m game minutes after sunset (for a film of one part; what lives there settles into that light in a few seconds)
func _initialize() -> void:
	super._initialize()
	var a := OS.get_cmdline_user_args(); var k := a.find("--from")
	if k < 0: return
	g.start_hour = 18.0 + float(a[k + 1]) / 60.0
	if "--seat" in a: plan = [["go", w(-17.9, -24.0, -2.2), 0.4, 0.8], ["wait", func(): return false, 400.0, func(): return w(-12.0, -17.6, -2.2)]]; return      # only the last part: she hangs still beside the notch
	if float(a[k + 1]) > 0.0: plan = plan.slice(plan.find(["mark", "down to the door"]))

func _calm() -> Array:
	see_m = 25.0; rider_sp = "manta"
	return [["mark", "the reef by day"], ["look", w(-20.8, -28.5, -3.2), 3.0], ["film", "chromis", 20.0], ["mark", "going to bed"],
		["wait", func(): return _mins() > 6.0, 200.0, func(): return w(-21, -31, -3.0)], ["mark", "down to the door"],
		["go", w(-12, -17, -4.5), 0.8, 1.5], ["go", w(-4.5, -7.5, -11.5), 0.8, 1.2], ["mark", "the door"],
		["wait", func(): return _shift().shift.count(1) > 60, 120.0, func(): return w(-12.6, -14.8, -14.6)], ["go", w(-7.2, -10.0, -13.0), 0.3, 1.0], ["film", "soldierfish", 30.0], ["mark", "back up"],
		["go", w(-9, -13, -5.0), 0.5, 1.5], ["go", w(-14.0, -19.8, -1.7), 0.5, 1.2], ["go", w(-18.0, -24.0, -2.2), 0.4, 0.8], ["mark", "the quiet"],
		["wait", func(): return _shift().shift.state_past(3) > 6, 150.0, func(): return w(-12.0, -17.6, -2.6)], ["mark", "they come"], ["film", "soldierfish", 40.0, 2], ["mark", "all out"], ["end"]]

func _rushed() -> Array:
	see_m = 25.0; rider_sp = "manta"
	var l: Array = [["mark", "start"], ["wait", func(): return _mins() > 15.0, 250.0, func(): return w(-21, -31, -3.0)], ["go", w(-12, -17, -4.5), 2.0, 2.0], ["mark", "the door"]]
	for k in 24: l.append_array([["go", w(-10.5, -13, -13.5), 2.0, 1.6], ["go", w(-6, -9, -9.5), 2.0, 1.6]] + ([["film", "soldierfish", 5.0]] if k % 4 == 3 else []))
	return l + [["end"]]

func _row() -> Array:
	var s = _shift().shift; return [snappedf(_mins(), 0.1), s.count(s.HANG), s.count(s.DOOR), s.state_past(3) + s.count(s.FEED), snappedf(s.trust, 0.01)]

func _live() -> Array:
	var l := super._live(); var s = _shift().shift
	for k in range(0, s.n, 4): l.append([s.pos[k], "soldierfish"])
	return l

## --lens x y z  lx ly lz  fov: the film is taken by a second camera that stands there (record frame); the visit itself stays the same. For showing only.
var lens: Camera3D = null
func _process(d: float) -> bool:
	var a := OS.get_cmdline_user_args(); var k := a.find("--lens")
	if k >= 0 and lens == null and g != null and g.ready_done and m.kit != null:
		lens = Camera3D.new(); lens.fov = float(a[k + 7]); lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens)
		lens.look_at_from_position(w(float(a[k + 1]), float(a[k + 2]), float(a[k + 3])), w(float(a[k + 4]), float(a[k + 5]), float(a[k + 6]))); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	return super._process(d)
