## Grey grotto play test 0.1.0 (23 Dec 2026): a scripted visitor in the black room on the way home, through the game's own input.
## calm: comes in slowly, hangs still, and films the flashlight fish when they come by. rushed: tears after them and lifts the camera.
## Measured by tests/grotto_check.py (L10b, L11, L12). For a film: --lens her (she and the fish round her) or --lens room (the whole room). --plan both: calm, then a rush, then still again.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_grey_grotto.gd -- --who calm --secs 200 --out x.json
extends "res://tests/test_grey_home_caves.gd"

func _record() -> String: return "res://sandboxes/grey_grotto/profile.json"
func _fish(): return _col("flashlight_fish")
func _near_n(r: float) -> int:
	var L = _fish().lamps; var c := 0; var h: Vector3 = g.girl.centre()
	for k in L.n: c += int(L.state[k] != 2 and L.pos[k].distance_to(h) < r)
	return c
func _heart() -> Vector3:      # where most of the light is
	var L = _fish().lamps; var c := Vector3.ZERO; var m_ := 0
	for k in L.n: if L.state[k] != 2: c += L.pos[k]; m_ += 1
	return c / m_ if m_ > 0 else L.rooms[2][0]
func _subject(sp: String) -> Dictionary:
	if sp != "flashlight_fish": return super._subject(sp)
	var eye: Vector3 = g.girl.eye_point(); return _fish().observe_subject(eye, (_heart() - eye).normalized())

func _calm() -> Array:
	see_m = 22.0; rider_sp = "turtle"; var l := [["mark", "black"], ["go", w(-9, -9, -22.5), 0.5, 1.5], ["go", w(-3, -16, -22), 0.35, 1.5], ["go", w(1, -19.5, -22), 0.3, 1.0], ["mark", "still"],
		["wait", func(): return _near_n(3.0) >= 5, 60.0, _heart], ["mark", "they come"], ["film", "flashlight_fish", 40.0, 2]]
	if "--plan" in OS.get_cmdline_user_args(): l = l.slice(0, 6) + [["wait", func(): return step_t > 14.0, 15.0, _heart], ["mark", "rush"], ["dash", 2.5], ["mark", "stop"], ["wait", func(): return false, 30.0, _heart], ["mark", "after"]]
	return l + [["wait", func(): return false, 25.0, _heart], ["end"]]
func _rushed() -> Array:
	see_m = 22.0; rider_sp = "turtle"; var l := [["mark", "black"], ["go", w(-9, -9, -22.5), 2.0, 1.5], ["go", w(-3, -16, -22), 2.0, 1.5]]
	for k in 12: l += [["dash", 6.0], ["film", "flashlight_fish", 6.0]]
	return l + [["end"]]

func _pad(t: float):
	if m.kit == null or not g.ready_done or done or i >= plan.size() or plan[i][0] != "dash": return super._pad(t)
	var inp = Packet.new(); step_t += 1.0 / 60.0; var e := _aim(inp, _heart()); inp.move = Vector2(0, 1.0 if e < 0.8 else 0.3); inp.thrust = 1.0
	if step_t > float(plan[i][1]): _next()
	return inp

func _live() -> Array:
	var l := super._live(); var L = _fish().lamps
	for k in range(0, L.n, 3): if L.state[k] != 2: l.append([L.pos[k], "flashlight_fish"])
	return l
func _row() -> Array: var L = _fish().lamps; return [L.open_count(), snappedf(L.dark_share(), 0.01), snappedf(L.warned, 0.01), snappedf(L.trust, 0.01), _near_n(1.6)]

func _finish() -> void:
	if _over: return
	super._finish(); var bad := []; var s := SphereShape3D.new(); var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; var sp := root.world_3d.direct_space_state
	for r in _fish().lamps.rooms: s.radius = r[1]; q.transform = Transform3D(Basis(), r[0]); for hit in sp.intersect_shape(q, 4): if hit.collider is StaticBody3D: bad.append("%s r %.1f" % [w_back(r[0]), r[1]]); break
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.rock_in_room = bad; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close(); print("  rock in the room: ", bad)
func w_back(p: Vector3) -> Vector3: return Vector3(p.x, -p.z, p.y - Y0)

## ---- the second camera, for films ----
var lens: Camera3D; var _la := Vector3.ZERO; var _lp := Vector3.ZERO
func _process(d: float) -> bool:
	if film != "" and "--lens" in OS.get_cmdline_user_args() and g != null and g.ready_done and m.kit != null: _shot(d)
	return super._process(d)
func _shot(d: float) -> void:
	var her: Vector3 = g.girl.centre(); var wide := "room" in OS.get_cmdline_user_args(); var first := lens == null
	if first:
		lens = Camera3D.new(); lens.fov = 62.0 if wide else 48.0; lens.near = 0.05; lens.environment = g.cam.environment; lens.attributes = g.cam.attributes; root.add_child(lens); lens.current = true
		RenderingServer.frame_pre_draw.connect(func(): g.girl.head_visible = true; g.girl.draw(1.0))
		for n in root.find_children("*", "CanvasLayer", true, false): n.visible = false
	var want := w(-8.5, -13.5, -19.6) if wide else her + Vector3(1.55, 1.0, 1.9); var at := w(6, -21, -22) if wide else her + (_heart() - her).limit_length(1.2) * 0.35
	want = _fish().lamps.inside(want, 0.5) if not wide else want
	_lp = want if first else _lp.lerp(want, 1.0 - exp(-1.2 * d)); _la = at if first else _la.lerp(at, 1.0 - exp(-1.5 * d)); lens.global_position = _lp; lens.look_at(_la)
