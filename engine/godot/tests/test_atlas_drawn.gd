## Atlas as drawn at the Mac's own uneven frame times (tests/mac_frame_times.json: 28 Dec 2026, 18 to 38 ms, the time turns round at 80 of 100 frames; from the speed thread).
## The game steps 60 times a second and draws when it can. What is drawn must lie on the line between the last two steps, at the moment of the picture: body, ears, eye, eyelids and hands alike.
## Run: godot --headless --path . --script res://tests/test_atlas_drawn.gd [-- --fault steps]     exit 0 = pass      steps: his ears, eye and hands are drawn as the last step left them (as until 28 Dec 2026)
## Gary, 28 Dec 17:08Z: "during mac runs i still see snapping jittering.", "sometimes atlas too"
extends SceneTree
const Atlas := preload("res://adapters/godot/atlas.gd")
var bad := 0; var a: Atlas; var fault := ""
func ok(what: String, yes: bool, more := "") -> void: print(("PASS " if yes else "FAIL ") + what + " " + more); bad += int(not yes)

## She swims, turns, stops and looks at a fish, 24 s
func her(t: float) -> Dictionary:
	var v := 1.6 * smoothstep(0.0, 1.5, t) * (1.0 - smoothstep(11.0, 12.5, t)); var y := 0.9 * sin(t * 0.55); return {"v": Vector3(-sin(y), 0.12 * sin(t * 0.8), -cos(y)) * v, "y": y}

func parts(k: Dictionary) -> Dictionary:      # as numbers, in cm and degrees
	return {"body": k.at.origin * 100.0, "turn": k.at.basis.get_euler() * 57.3, "ears": Vector3(k.blade[0].x, k.blade[1].x, k.bend[0]) + k.live[0], "eye": Vector3(k.eye.x, k.eye.y, 0) * 57.3 + Vector3(0, 0, k.lids.x), "hands": Vector3(k.arms, k.work, k.show_) * 60.0}

func go() -> void:
	a = Atlas.new(); root.add_child(a); await process_frame; a.set_process(false); a.set_physics_process(false); a.smooth = fault != "steps"
	var ms: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tests/mac_frame_times.json")); var h := 1.0 / 60.0; var pos := Vector3(0, -4, 0); var n := 0; var real := 0.0; var kept := []; var worst := {}; var beat := {}; var last := {}; var step := {}
	a.start({"pos": pos, "vel": Vector3.ZERO, "yaw": 0.0, "look": Vector3(0, 0, -1), "cam": pos})
	for i in ms.size() + 200:
		real += float(ms[i % ms.size()]) / 1000.0
		while n < int(real / h):
			var q := her(n * h); pos += q.v * h; n += 1
			a.tick(h, {"pos": pos, "vel": q.v, "yaw": q.y, "look": Vector3(-sin(q.y), 0, -cos(q.y)), "cam": pos + Vector3(0, 0.7, 2.6), "busy": false}, null, INF, Vector3(0.1, 0, 0.05), [{"id": "coral", "pos": Vector3(1.9, -4.3, -12.2) if n < 700 else pos + Vector3(1.0, -0.3, -1.4), "study": true, "r": 0.1}])
			kept.append(parts(a.now_all()))
		if n < 120: continue
		var f := real / h - n; var shown := parts(a.between(f)); var was: Dictionary = kept[-2]; var now: Dictionary = kept[-1]
		for k: String in shown:
			var due: Vector3 = (was[k] as Vector3).lerp(now[k], f); if k == "turn" and (now[k] - was[k]).length() > 90.0: continue
			worst[k] = maxf(worst.get(k, 0.0), (shown[k] - due).length()); step[k] = maxf(step.get(k, 0.0), (now[k] - was[k]).length())
	for k: String in worst: ok("%s on the line between two steps" % k, worst[k] < 0.08, "%.2f off at most (one step moves it up to %.2f)" % [worst[k], step[k]])
	ok("no part leaps within one step", step.eye < 24.0 and step.ears < 12.0 and step.turn < 6.0, "eye and lids %.0f, ears %.0f, body %.1f degrees" % [step.eye, step.ears, step.turn])
	ok("it moved", step.body > 1.0 and step.ears > 1.0 and step.hands > 0.3)
	print("ATLAS DRAWN ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(bad)

func _initialize() -> void:
	var g := OS.get_cmdline_user_args(); if g.size() > 1: fault = g[1]
	go()
