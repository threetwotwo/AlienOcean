## Lever, stick and lamp switch have weight and answer at once (core/m09_vessel/ship_handles.gd; thread "Design and build the ships", 28 Dec 2026). Gary: "real life handles/sticks that carry weight and are responsive".
## Run: godot --headless --path . --script res://tests/test_ship_handles.gd [-- --fault slow|weightless|open|smooth|stuck|limp]     exit 0 = all pass
##   slow: the lever is so heavy that it trails behind her hand; weightless: it stops dead where it is sent; open: no gate before full power; smooth: no notch in the middle; stuck: the switch stays half way; limp: the stick runs through its stop.
extends SceneTree
const FAULTS := {"slow": ["const LEVER := [17.0, 0.62]", "const LEVER := [5.0, 0.62]"], "weightless": ["0.62]; const HAND := [23.0, 0.66]", "1.4]; const HAND := [23.0, 1.4]"], "open": ["const GATE := 0.275", "const GATE := 0.20"], "smooth": ["* PI) * 9.0      # the notch", "* PI) * 0.0      # the notch"],
	"stuck": ["if lamp * wants < 0.05: f += wants * SWITCH * SWITCH * 0.75", "if lamp * wants < 0.05: f += wants * SWITCH * SWITCH * 0.10"], "limp": ["var over := stick.length() - STICK * 1.12", "var over := stick.length() - STICK * 9.0"]}
var fails := 0; var Handles: GDScript
func ok(b: bool, s: String) -> void: print(("PASS " if b else "FAIL ") + s); if not b: fails += 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault: String = a[a.find("--fault") + 1] if a.has("--fault") else ""; Handles = load("res://core/m09_vessel/ship_handles.gd")
	if fault != "":
		var src := FileAccess.get_file_as_string("res://core/m09_vessel/ship_handles.gd"); if not src.contains(FAULTS[fault][0]): print("FAIL the planted fault finds nothing to change"); quit(2); return
		Handles = GDScript.new(); Handles.source_code = src.replace(FAULTS[fault][0], FAULTS[fault][1]); Handles.reload()
	var AHEAD: float = Handles.AHEAD; var STICK: float = Handles.STICK
	# the lever, pushed ahead and let go
	var r := _run({"push": Vector3(0, 0, 1)}, 1.0, func(h) -> float: return h.lever.x)
	ok(r.first > 0.0, "the lever moves in the same tick (%.4f rad)" % r.first)
	ok(r.half < 0.11, "it is half way after %.3f s (under 0.11)" % r.half)
	ok(r.top > AHEAD * 1.02 and r.top < AHEAD * 1.18, "it runs %.0f %% past where it is sent: it has weight (2 to 18)" % ((r.top / AHEAD - 1.0) * 100.0))
	ok(r.still < 0.60, "and stands still after %.2f s (under 0.60)" % r.still); ok(absf(r.end - AHEAD) < 0.004, "where it is sent (%.3f rad)" % r.end)
	ok(r.gates == 0, "without a boost it does not go over the gate")
	var b := _run({"push": Vector3(0, 0, 1), "boost": true}, 1.0, func(h) -> float: return h.lever.x)
	ok(b.end > Handles.GATE + 0.02 and b.gates == 1, "a boost takes it over the gate, felt once (%.3f rad, %d times)" % [b.end, b.gates])
	var n := _run({"push": Vector3(0, 0, 0.09)}, 1.0, func(h) -> float: return h.lever.x)
	ok(n.end < 0.014, "a breath of push leaves it in its notch (%.4f rad, asked %.4f)" % [n.end, 0.09 * AHEAD])
	var h = Handles.new(); for i in 60: h.step(1.0 / 60.0, {"push": Vector3(0, 0, 1)})
	h.felt.clear(); var back := 0.0; for i in 90: h.step(1.0 / 60.0, {}); back = (i + 1) / 60.0 if absf(h.lever.x) > 0.003 else back
	ok(back < 0.65, "let go it is back in the middle after %.2f s (under 0.65)" % back); ok(h.felt.any(func(q) -> bool: return q[0] == "hold_tick"), "and she feels the notch")
	# the stick
	var s := _run({"turn": Vector2(1, 0)}, 1.0, func(q) -> float: return q.stick.y)
	ok(s.first > 0.0 and s.half < 0.08, "the stick starts at once and is half way after %.3f s (under 0.08)" % s.half); ok(s.top > STICK * 1.02 and s.top <= STICK * 1.121, "it runs %.0f %% past, never through its stop (2 to 12)" % ((s.top / STICK - 1.0) * 100.0)); ok(absf(s.end - STICK) < 0.004, "and leans where it is asked")
	h = Handles.new(); var far := 0.0; for i in 40: h.step(1.0 / 60.0, {"turn": Vector2(1, 0), "knock": Vector3(-0.5 if i % 9 == 0 else 0.0, 0, 0)}); far = maxf(far, h.stick.length())
	ok(far <= STICK * 1.125, "shaken by knocks it stays inside its stop (%.3f of %.3f rad)" % [far, STICK * 1.12])
	# the switch
	h = Handles.new(); var hit := 0; var half := 0.0; var there := 0.0
	for i in 60:
		h.step(1.0 / 60.0, {"lamps": false}); if half == 0.0 and h.lamp < 0.0: half = (i + 1) / 60.0
		if absf(h.lamp + 1.0) > 0.02: there = (i + 1) / 60.0
	for q in h.felt: hit += int(q[0] == "interact")
	ok(half > 0.0 and half < 0.12 and there < 0.40, "the switch is over its middle after %.2f s and lies still after %.2f s (0.12, 0.40)" % [half, there]); ok(hit >= 1, "it is felt as it hits its stop (%d)" % hit)
	# the same whatever the game's step
	var ends := []
	for hz in [30, 60, 120]:
		h = Handles.new(); for i in hz / 5: h.step(1.0 / hz, {"push": Vector3(0, 0, 1), "turn": Vector2(0.5, 0.5)})
		ends.append(h.lever.x)
	ok((ends.max() - ends.min()) / AHEAD < 0.05, "at 30, 60 and 120 steps a second the lever is at the same place after 0.2 s (%.1f %% apart)" % ((ends.max() - ends.min()) / AHEAD * 100.0))
	h = Handles.new(); for i in 120: h.step(1.0 / 60.0, {})
	ok(h.lever.length() < 1e-5 and h.stick.length() < 1e-5 and h.felt.is_empty(), "with nobody at it everything is still")
	print("%d FAILED" % fails if fails else "ALL PASS"); quit(1 if fails else 0)

func _run(q: Dictionary, s: float, get_: Callable) -> Dictionary:
	var h = Handles.new(); var dt := 1.0 / 60.0; var o := {"first": 0.0, "half": INF, "top": 0.0, "still": 0.0, "end": 0.0, "gates": 0}; var seen := []
	for i in int(s / dt): h.step(dt, q); seen.append(get_.call(h))
	o.first = seen[0]; o.end = seen[-1]; o.top = seen.max(); for i in seen.size(): if seen[i] >= o.end * 0.5: o.half = (i + 1) * dt; break
	for i in seen.size(): if absf(seen[i] - o.end) > 0.01 * maxf(absf(o.end), 0.05): o.still = (i + 2) * dt
	for f in h.felt: o.gates += int(f[0] == "hold_tick" and f[1] >= 1.0)
	return o
