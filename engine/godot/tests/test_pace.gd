## Pace test 0.1.0 (29 Dec 2026): what an animal takes her speed for (core/m32_game/actor_registry.gd "pace"). Run: godot --headless --path . --script res://tests/test_pace.gd
extends SceneTree
var bad := 0
func say(id: String, ok: bool, what: String) -> void: bad += int(not ok); print("PASS " if ok else "FAIL ", id, "  ", what)
func run(v: Callable, secs: float) -> Array:
	var r := ActorRegistry.new(); r.add("girl", "player"); var out := []
	for k in int(secs * 60.0): r.begin(); r.move("girl", Vector3.ZERO, Vector3(v.call(k / 60.0), 0, 0)); r.commit(k); out.append(r.player().pace)
	return out
func _initialize() -> void:
	var stroke := func(t: float) -> float: return 1.15 + 0.45 * sin(TAU * t / 2.0) * (1.0 if t > 0.5 else 0.0)      # a slow kick as measured: peaks at 1.6
	var a := run(stroke, 20.0); say("P1", a.max() < 1.5, "gentle strokes that peak at 1.60 m/s are felt as %.2f at most (a snapper starts at 1.5)" % a.max())
	var b := run(func(t: float) -> float: return 0.0 if t < 2.0 else minf((t - 2.0) * 8.0, 3.4), 4.0); var at := b.find(b.filter(func(x): return x > 1.5)[0]) / 60.0 - 2.0; say("P2", at < 0.35, "a dash is felt after %.2f s" % at)
	var c := run(func(t: float) -> float: return 1.2 if t < 8.0 else 0.0, 14.0); var still := c.slice(480).filter(func(x): return x > 0.25).size() / 60.0; say("P3", still < 2.5, "still again to an animal %.1f s after she stopped" % still)
	var d := run(func(_t: float) -> float: return 2.0, 8.0); say("P4", absf(d[-1] - 2.0) < 0.01, "a steady 2.00 m/s is felt as %.2f" % d[-1])
	quit(bad)
