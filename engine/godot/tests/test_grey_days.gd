## Grey days play test 0.1.0 (23 Dec 2026): a scripted visitor in sandboxes/grey_days through the game's own input: she comes in along the lane, keeps still for what comes to her,
## stays near the grouper, films it, looks into the coral it points at. The day she comes on can be chosen. Run:
## godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_days.gd -- --who calm --secs 240 [--day n] [--hour h] [--her 0..1] [--house 0..1] [--from seed] [--speed hours a second] --out x.json
extends "res://tests/test_grey_lives.gd"

func _arg(k: String, d: float) -> float: var a := OS.get_cmdline_user_args(); var j := a.find(k); return float(a[j + 1]) if j >= 0 else d
func _record() -> String:                   # the level itself, on the day asked for, and nothing kept from it
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/grey_days/profile.json")).days
	d.keep = ""; d.day = int(_arg("--day", d.day)); d.seed = int(_arg("--from", d.seed)); d.her = _arg("--her", 0.85)
	if _arg("--house", -1.0) >= 0.0: d.house = _arg("--house", 1.0)
	var r := {"schema": "sandbox-profile/1", "level": "kit-level/1", "id": "grey_days", "base": "res://sandboxes/grey_days/profile.json", "hour": _arg("--hour", 7.5), "hours_per_second": _arg("--speed", 0.01), "days": d}
	var p := "user://test_grey_days_%d.json" % OS.get_process_id(); var f := FileAccess.open(p, FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close(); return p

## She comes back to the hole she knows, looks in, and goes to find who lived there. (--at x y z of the old hole)
func _calm() -> Array:
	if not "--at" in OS.get_cmdline_user_args(): return super._calm()
	var a := OS.get_cmdline_user_args(); var j := a.find("--at"); var p := w(float(a[j + 1]), float(a[j + 2]), float(a[j + 3])); var o := w(float(a[j + 1]) - 3.2, float(a[j + 2]) + 1.2, float(a[j + 3]) + 0.7)
	return [["mark", "start"], ["go", o, 0.5, 0.8], ["look", p, 5.0], ["mark", "empty"], ["follow", secs - 5.0], ["end"]]

func _days(): return g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("species") == "days")[0]
func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "follow":
		var gr = _lives().lives.get_animal("grouper")
		if gr.state == "meet" and not gr.there and gr.doing != "coming to meet you" and g.girl.centre().distance_to(w(-6, -1.2, -7.0)) > 2.0:      # she swims in, slowly
			var inp = Packet.new(); step_t += 1.0 / 60.0; _aim(inp, w(-3, -1, -7.0)); inp.move = Vector2(0, 0.4); return inp
		if gr.state == "meet": var inp2 = Packet.new(); step_t += 1.0 / 60.0; _aim(inp2, gr.body.pos); _button("observe", not m.kit.want_up and fmod(step_t, 0.4) < 0.2); return inp2
	return super._pad(t)

func _row() -> Array: var r := super._row(); r.append(_days().days.who.grouper.act); return r

## For films: while she looks into the old hole, the second camera shows her and the hole, not the grouper that has left it.
var _eye_at := Vector3.ZERO; var _shown := ""
func _near(d: float) -> void:
	if "--view" in OS.get_cmdline_user_args(): 
		super._near(d)
		if lens != null: _view(OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--view") + 1], d)
		return
	var a := OS.get_cmdline_user_args(); var j := a.find("--at"); super._near(d)
	if j < 0 or lens == null or i >= plan.size() or plan[i][0] == "follow": return
	var p := w(float(a[j + 1]), float(a[j + 2]), float(a[j + 3])); var her: Vector3 = g.girl.centre(); var o := (her - p); o.y = 0.0; o = o.normalized()
	var want := p + o * 5.2 + o.cross(Vector3.UP) * 2.6; want.y = maxf(p.y + 1.5, Level.Kit.field_height(g.level.ground, want.x, want.z) + 0.6)
	lens.global_position = want; lens.look_at(p + o * 1.6 + Vector3.UP * 0.5)

## For films (--view station | hole | shark | turtle): the second camera stands by the cleaners, before the grouper's hole, or swims beside a big one.
func _view(list: String, d: float) -> void:      # "turtle:168,station": from one to the next at that second
	var what := ""
	for q in list.split(","):
		what = q.get_slice(":", 0)
		if not ":" in q or g.clock.t < float(q.get_slice(":", 1)): break
	if what != _shown: _shown = what; _eye_at = Vector3.ZERO
	var L = _lives().lives; var gr = L.get_animal("grouper"); var at: Vector3; var want: Vector3
	if what == "station": at = L.station + Vector3.DOWN * 0.1; want = at + Vector3(-2.0, 1.15, 3.9)
	elif what == "hole": var f: Vector3 = gr.home_face; at = gr.home + f * 1.1 + Vector3.UP * 0.1; want = gr.home + f * 2.2 + f.cross(Vector3.UP) * 2.7 + Vector3.UP * 0.6
	else: var b = _days().big[what].brain; at = b.body.back(b.length * 0.35) if b.state != 0 else L.station; var f2: Vector3 = b.fwd; f2.y = 0.0; f2 = f2.normalized(); want = at + f2 * 1.2 + f2.cross(Vector3.UP) * 4.2 + Vector3.UP * 0.9
	want.y = maxf(want.y, Level.Kit.field_height(g.level.ground, want.x, want.z) + 0.6)
	if _eye_at == Vector3.ZERO or _eye_at.distance_to(want) > 12.0: _eye_at = want; _la = at
	_eye_at = _eye_at.lerp(want, 1.0 - exp(-1.2 * d)); _la = _la.lerp(at, 1.0 - exp(-3.0 * d)); lens.global_position = _eye_at; lens.look_at(_la)
