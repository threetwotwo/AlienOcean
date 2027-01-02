## Calm garden play test 0.1.0 (24 Dec 2026): a slow and a rushed visitor swim in, meet the snapper and the clownfish family, and leave for the Canyons, through the
## game's own input (tests/test_grey_family.gd: the same visitor, a longer plan). Measured against sandboxes/calm_garden/PASS.md by tests/calm_garden_check.py.
## Run: godot --headless --fixed-fps 10 --path . --script res://tests/test_calm_garden.gd -- --who calm|rushed --out x.json
extends "res://tests/test_grey_family.gd"

const STAND := [0.18, -0.95, -8.15]      # where she hangs before the clownfish (their thread's place)

func _record() -> String: return "res://sandboxes/calm_garden/profile.json"

func _way(name_: String, push: float, from := 0, to := 99) -> Array:
	var out := []; var l: Array = rec.ways[name_]
	for k in range(from, mini(to, l.size())): out.append(["go", w(l[k][0], l[k][1], l[k][2]), push, clampf(float(l[k][3]) * 0.6, 0.9, 2.0)])
	return out

func _calm() -> Array:
	return [["mark", "start"]] + _way("in", 0.6, 1, 4) + [["mark", "reef in sight"], ["go", w(0.1, -4.0, -8.0), 0.7, 0.9], ["mark", "garden"], ["stay", func(): return _told("greet"), 60.0], ["film", "snapper", 12.0], ["stay", func(): return _told("met"), 40.0], ["mark", "clownfish"], ["go2", 1.1, 0.25, 0.4], ["watch", func(): return _said(_p().family.last, "greet"), 60.0], ["mark", "the smallest"], ["watch", func(): return step_t > 20.0, 25.0], ["up", 1.0], ["mark", "clownfish done"], ["go", w(0.4, 3.1, -7.5), 0.5, 0.8], ["go", w(1.6, 9.0, -7.2), 0.6, 1.2], ["go", w(5, 17, -6.0), 0.7, 1.5], ["mark", "leave"], ["go", w(12, 23.5, -5.4), 0.8, 1.5]] + _way("out", 0.6) + [["mark", "door"], ["end"]]

func _rushed() -> Array:
	return [["mark", "start"]] + _way("in", 2.0, 1, 4) + [["mark", "reef in sight"], ["go", w(0.1, -4.0, -8.0), 2.0, 0.9], ["mark", "garden"], ["mark", "clownfish"], ["go2", 0.9, 2.0, 0.9], ["film", "clownfish", 5.0], ["mark", "clownfish done"],
		["go", w(0.4, 3.1, -7.5), 1.0, 0.8], ["go", w(1.6, 9.0, -7.2), 2.0, 1.2], ["go", w(5, 17, -6.0), 2.0, 1.5], ["mark", "leave"], ["go", w(12, 23.5, -5.4), 2.0, 1.5]] + _way("out", 2.0) + [["mark", "door"], ["end"]]

## The snappers: she hangs where she is and turns her eyes to the one that comes (tests/test_grey_meeting.gd).
var meet_ = null
func _meet():
	if meet_ == null: meet_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n.get("meeting") != null)[0]
	return meet_
func _one() -> Vector3: return _meet().meeting.fish[_meet().meeting.who].pos
func _told(what: String) -> bool: return _meet().meeting.events.any(func(e): return e[2] == what)
func _subject(sp: String) -> Dictionary: return _meet().observe_subject(g.girl.eye_point(), g.girl.eye_point().direction_to(_one())) if sp == "snapper" else super._subject(sp)
func _pad(t: float):
	if m.kit != null and g.ready_done and not done and i < plan.size() and plan[i][0] == "stay":
		var s: Array = plan[i]; var inp = Packet.new(); step_t += 1.0 / 60.0; _aim(inp, _one(), 0.4); _button("observe", step_t < 0.1 and m.kit.want_up)
		if step_t > 0.2 and s[1].call() or step_t > float(s[2]): _next()
		return inp
	return super._pad(t)

func _live() -> Array:
	var l := []; for f in _meet().meeting.fish: l.append([f.pos, "snapper"])
	for f in _p().family.fish: l.append([f.pos, "clownfish"])
	for n in g.level.plugs: if n.get("groups") is Array: for q in n.groups: l.append([q.mid, "far fish"])
	for s in g.school_nodes: l.append([s.sim.centroid() if s.sim != null and s.sim.has_method("centroid") else s.home, "school"])
	return l
## She comes to them by STAND; once her camera is up she stays on the side where she is (drawn back to STAND from the far side she swam round and round over them and never had one still in the picture).
func _before(m_: float) -> Vector3: return _mid() + ((g.girl.eye_point() if i < plan.size() and plan[i][0] == "watch" else w(STAND[0], STAND[1], STAND[2])) - _mid()).normalized() * m_

## Every coral and stone that should be solid: a line from above to its middle meets something before it gets there. -> [solid, asked]
func _solid() -> Array:
	var c = g.level.place.cell; var ok := 0; var n := 0; var seen := {}; var space := g.get_world_3d().direct_space_state
	for k in range(0, c.hard_xf.size(), 13):
		var at := Vector3(c.hard_xf[k + 9], c.hard_xf[k + 10], c.hard_xf[k + 11]); if seen.has(at): continue
		seen[at] = true; var up := Basis(Vector3(c.hard_xf[k], c.hard_xf[k + 1], c.hard_xf[k + 2]), Vector3(c.hard_xf[k + 3], c.hard_xf[k + 4], c.hard_xf[k + 5]), Vector3(c.hard_xf[k + 6], c.hard_xf[k + 7], c.hard_xf[k + 8])).y; var q := PhysicsRayQueryParameters3D.create(at + up.normalized() * 1.5, at - up.normalized() * 0.1, 1)
		n += 1; ok += int(not space.intersect_ray(q).is_empty())
	return [ok, n]
## The corals borrowed from the Canyons ("forest"): [how many, how many of them have no rock of a wall or a big stone within .6 m]. A wall was taken out and 904 of them stayed in the water (2 Jan 2027).
var where_bare := []      # the first of those without rock, x, y, height
func _borrowed() -> Array:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/profile.json")); if not rec.has("forest"): return [0, 0]
	var life: Array = load("res://blockout/blockout_level.gd")._borrowed(rec.forest).life; var sp := g.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); b.radius = 0.6; q.shape = b; q.collision_mask = 1; var bare := 0; where_bare = []
	for r: Array in life:
		q.transform.origin = Vector3(r[1][0], float(r[1][2]) + LagoonWaterField.SURFACE_Y, -float(r[1][1]))
		if not sp.intersect_shape(q, 256).any(func(h: Dictionary) -> bool: var n: CollisionObject3D = h.collider; return n.get_parent().has_meta("rock") or not n.has_meta("substrate") and n.shape_owner_get_shape(n.shape_find_owner(h.shape), 0).resource_path.begins_with(String(rec.ledges.dir))):
			bare += 1; if where_bare.size() < 5: where_bare.append(r[1].map(func(v: float) -> float: return snappedf(v, 0.1)))
	return [life.size(), bare]
var solid := []
var corals := PackedVector3Array()

## m to the nearest of the rocks that stand beside the garden (the big ones on the way out), in steps: 1, 2, 4, 8; far away = 1e9 (G3 tells it, and does not judge by it)
func _rock(p: Vector3) -> float:
	var sp := g.get_world_3d().direct_space_state; var q := PhysicsShapeQueryParameters3D.new(); var b := SphereShape3D.new(); q.shape = b; q.transform.origin = p; q.collision_mask = 1
	for m_ in [1.0, 2.0, 4.0, 8.0]:
		b.radius = m_
		for h in sp.intersect_shape(q, 2048): if (h.collider as Node).get_parent().has_meta("rock") and (g.level.beside as Array).has((h.collider as Node).get_parent().get_parent()): return m_
	return 1e9

## [m to the nearest coral, m to the nearest animal]; and beside it, row by row, m to the nearest big rock
var rocks := []
func _row() -> Array:
	if solid.is_empty():
		g.plug_us = {"all": 0}; solid = _solid(); marks.append([0.0, "solid %d of %d" % solid]); marks.append([0.0, "place %s" % JSON.stringify(g.level.place.stats)])
		var b2 := _borrowed(); marks.append([0.0, "borrowed %d %d %s" % [b2[0], b2[1], JSON.stringify(where_bare)]])
		for b in g.level.beside: marks.append([0.0, "beside %s" % JSON.stringify(b.stats)])
		for q in g.level.plugs: if q.has_signal("passed"): q.passed.connect(func(to: String) -> void: marks.append([snappedf(g.clock.t, 0.1), "through the door to " + to]))
	var p: Vector3 = g.girl.centre(); var c := 1e9; var a := 1e9
	if corals.is_empty():      # rubble and shells in the sand are no coral she comes to: they're told by the name of their file
		var seats: Array = g.level.place.cell.seat; var k := 0
		for r: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/calm_garden/scene.json")).reef:
			var bits: bool = String(r.file).get_file().begins_with("seam_") or String(r.file).get_file().begins_with("debris_")
			for m in r.at:
				if not bits: corals.append(seats[k])
				k += 1
		assert(k == seats.size())
	for s: Vector3 in corals: c = minf(c, s.distance_squared_to(p))
	for q in _live(): a = minf(a, p.distance_to(q[0]))
	rocks.append(_rock(p)); return [snappedf(sqrt(c), 0.1), snappedf(a, 0.1)]

func _cam_bad(c: Vector3) -> String:
	var hit: Dictionary = g.services.world.ray(g.girl.centre(), c)
	return "" if hit.is_empty() or c.distance_to(g.girl.centre()) < 0.3 else "something between her and the camera at %.1f %.1f %.1f" % [c.x, -c.z, c.y - Y0]

func _finish() -> void:
	if _over: return
	var ms := tick_ms / maxf(tick_n, 1); super._finish()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(out_path)); d.plugs_ms = ms; d.atlas_ms = 0.0
	for q in g.level.plugs: if q.get("used_us") != null: d.atlas_ms = q.used_us / 1000.0 / maxf(q.ticks, 1)
	d.rocks = rocks; d.parts = {}; for k: String in g.plug_us: if k != "all": d.parts[k] = g.plug_us[k] / 1000.0 / maxf(tick_n, 1)
	d.place_ms = lives_ms / maxf(tick_n, 1) - d.atlas_ms; d.game_ms = ms - lives_ms / maxf(tick_n, 1); d.meeting = _meet().meeting.events; var f := FileAccess.open(out_path, FileAccess.WRITE); f.store_string(JSON.stringify(d)); f.close()
