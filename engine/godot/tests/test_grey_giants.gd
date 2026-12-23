## Grey giants play test 0.1.0 (23 Dec 2026): a scripted visitor to the four giant coral trees and who lives in them, through the game's own input. calm: waits beside the Sisters' gate until the batfish know her, swims a stretch of their
## round among them, then the Grandmother's hollow, the root tent and the shade of the Fallen One. rushed: the same way at full speed. Measured by tests/giants_check.py.
## For a film: --lens round (behind her and them) | --lens side (from the side, all of them). --at MARK --record FILE: start the visit at that mark.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_giants.gd -- --who calm --secs 400 --out x.json
extends "res://tests/test_grey_east_caves.gd"

var plug_ = null
var with_s := 0.0                                 # s she was among them, three or more within 3 m
func _arg(a: String, d: String) -> String: var l := OS.get_cmdline_user_args(); return l[l.find(a) + 1] if a in l else d
func _record() -> String: return _arg("--record", "res://sandboxes/grey_giants/profile.json")
func _r():
	if plug_ == null: plug_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("round_") != null)[0]
	return plug_
func _turtle(): return self
var brain: Dictionary:
	get: return {"state": 0, "trust": _r().round_.trust, "pos": _mid(), "fwd": Vector3.FORWARD}
func _mid() -> Vector3: return _r().round_.mid() if _r()._set else w(38, 7, -19)
func _live() -> Array: return super._live() + ([[_mid(), "longfin_batfish"]] if _r()._set else [])
func _subject(sp: String) -> Dictionary: return _r().observe_subject(g.girl.eye_point(), Vector3.FORWARD) if sp == "longfin_batfish" else super._subject(sp)
func _near(d: float) -> bool: return _mid().distance_to(g.girl.centre()) < d

func _calm() -> Array:
	see_m = 20.0
	var all := [["mark", "in"], ["go", w(42.5, 9.5, -18.6), 0.35, 1.2], ["go", w(38.4, 9.6, -18.8), 0.22, 0.8], ["mark", "gate"],
		["wait", func(): return _r().round_.trust > 0.6 and _near(4.0), 150.0, _mid], ["film", "longfin_batfish", 25.0], ["mark", "along"], ["along", 45.0], ["mark", "along done"],
		["go", w(20, 2, -17.5), 0.8, 2.0], ["go", w(6.5, -5.8, -20.2), 0.6, 1.2], ["go", w(8.0, -6.7, -20.3), 0.3, 0.8], ["mark", "hollow"], ["film", "golden_sweeper", 45.0], ["film", "tasselled_wobbegong", 30.0], ["mark", "hollow done"],
		["go", w(4, -3.5, -18), 0.6, 1.5], ["go", w(-8, 14, -17.5), 0.8, 2.0], ["go", w(-18.5, 11.8, -20.2), 0.6, 1.2], ["go", w(-21.6, 12.8, -20.3), 0.3, 0.8], ["mark", "tent"], ["film", "young_batfish", 45.0], ["film", "young_sweetlips", 30.0], ["mark", "tent done"],
		["go", w(-19, 10, -18.5), 0.6, 1.5], ["go", w(-32, 6, -19), 0.8, 2.0], ["go", w(-41.5, 6, -22.0), 0.4, 1.2], ["go", w(-43.4, 6, -22.2), 0.25, 0.8], ["mark", "shade"], ["film", "spotted_sweetlips", 45.0], ["mark", "shade done"], ["end"]]
	var k := all.find(["mark", _arg("--at", "in")]); return all.slice(k)          # --at hollow | tent | shade, with a --record that starts her there
func _rushed() -> Array:
	see_m = 20.0
	return [["mark", "in"], ["wait", func(): return _near(9.0), 60.0, _mid], ["go", w(38, 8, -18.8), 2.0, 1.5], ["film", "longfin_batfish", 6.0], ["go", w(20, 2, -17.5), 2.0, 2.0], ["go", w(8.0, -6.7, -20.3), 2.0, 1.2], ["film", "golden_sweeper", 5.0], ["go", w(4, -3.5, -18), 2.0, 1.5],
		["go", w(-8, 14, -17.5), 2.0, 2.0], ["go", w(-21.6, 12.8, -20.3), 2.0, 1.2], ["film", "young_batfish", 5.0], ["go", w(-19, 10, -18.5), 2.0, 1.5], ["go", w(-32, 6, -19), 2.0, 2.0], ["go", w(-43.4, 6, -22.2), 2.0, 1.2], ["film", "spotted_sweetlips", 5.0], ["end"]]

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or plan[i][0] != "along": return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0; var R = _r().round_; var to: Vector3 = R.at(R.c + 1.8) - Vector3.UP * 0.1          # a little ahead of their middle, at their pace
	var e := _aim(inp, to, 0.7); var on: float = (R.at(R.c + 0.2) - g.girl.centre()).dot(R._dir(R.c)); inp.move = Vector2(0, clampf(0.17 + 0.25 * on, 0.0, 0.4) * (1.0 if e < 0.8 else 0.4))
	if R.fish.filter(func(f): return f.pos.distance_to(g.girl.centre()) < 3.0).size() >= 3: with_s += 1.0 / 60.0
	if step_t > float(plan[i][1]): _next("through the gate with them %d" % R.rounds)
	return inp

func _row() -> Array: var R = _r().round_; return [R.state, snappedf(R.trust, 0.01), snappedf(_mid().distance_to(g.girl.centre()), 0.1), R.rounds, snappedf(_col("golden_sweeper").sim.out_share(), 0.01), snappedf(_col("spotted_sweetlips").sim.out_share(), 0.01)]
func _finish() -> void:
	if _over: return
	super._finish(); var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.with_s = with_s; d.acts = _r().round_.events; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
	print("with them %.0f s; %s" % [with_s, d.acts])

## ---- the second camera, for films ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO
func _process(d: float) -> bool:
	if film != "" and "--lens" in OS.get_cmdline_user_args() and g != null and g.ready_done and m.kit != null and _r()._set: _shot(d)
	return super._process(d)
func _shot(d: float) -> void:
	var args := OS.get_cmdline_user_args(); var her: Vector3 = g.girl.centre(); var first := lens == null; var R = _r().round_
	if first:
		lens = Camera3D.new(); lens.fov = 52.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var fw: Vector3 = R._dir(R.c); var at := her.lerp(_mid(), 0.5) if her.distance_to(_mid()) < 7.0 else her; var want: Vector3
	if "side" in args: want = at + fw.cross(Vector3.UP).normalized() * 3.3 + Vector3.UP * 0.3 + fw * 1.2
	else: want = at - fw * 2.5 + Vector3.UP * 0.6 + fw.cross(Vector3.UP) * 2.0; at += fw * 0.7
	var hit: Dictionary = g.services.world.ray(at, want)
	if not hit.is_empty(): want = at.lerp(want, 0.8 * at.distance_to(hit.get("pos", hit.get("position", want))) / at.distance_to(want))
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-1.6 * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-2.0 * d)); lens.global_position = _lp; lens.look_at(_la)
