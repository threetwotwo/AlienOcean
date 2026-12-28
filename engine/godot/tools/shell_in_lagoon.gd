## Shell in the lagoon 0.2.0: the shell animals (fish/shell_animal.gd) on the calm lagoon's own ground, to try them in a true place in a minute (the garden takes eight). Nothing of the level changes: it is tools/stage.gd's round piece of it.
##   SHELLS=file.json, read again before every order of LIVE:
##     {"stand": [{"kind": script in fish/, "at": [x, z] in the world, "from": height the ray falls from (3), "yaw": degrees, "size": 1, "mood": "calm", "walk": {"r": .12, "w": .28} round and round or {"side": .05}}, ...],
##      "cams": {"name": {"on": number of the animal or [x, y, z] (y -99 = the ground there), "way": [x, y, z] to the eye, "m": metres off, "up": metres over its feet, "fov": 26}}, "clip": seconds of film from every camera of this order (0)}      ask for them in CAMS beside the lagoon's own
##   SCAN=1: says every place within 4 m flatter than 20 degrees for five feet round, highest first, and leaves (works with --headless)
## Run: STAGE=key R=13 REEF=1 CAMS=... SHELLS=... OUT=dir xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/shell_in_lagoon.gd
extends "res://tools/stage.gd"
const Drawn := preload("res://blockout/drawn_skin.gd")
var _shells: Array = []      # [animal, its order, seconds]
var _order := {}

## The ground is the skin one SEES, as in the game (blockout_shells.gd): the one that stops bodies lies some millimetres off, and a crab stood in the air over its own shadow.
var _skins: Array = []       # a patch of it for every animal
func _seen(p: Vector3) -> Vector3:
	for r: Drawn.Relief in _skins: if r.holds(p): return r.at(p).p
	return p

func _down(p: Vector3, m := 4.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * m, 1); return root.world_3d.direct_space_state.intersect_ray(q)

func _place(what: String) -> void:
	await super._place(what)
	for k in 3: await physics_frame
	if _env("SCAN") == "1": _scan(); quit()

func _scan() -> void:
	var L: Array = []
	for i in range(-26, 27): for k in range(-26, 27):
		var h := _down(focus + Vector3(i * 0.15, 3.0 - focus.y, k * 0.15), 6.0); if h.is_empty() or h.normal.y < 0.94: continue
		var far := 0.0; for a in 8: var o := _down(h.position + Vector3(cos(a * PI / 4) * 0.05, 0.05, sin(a * PI / 4) * 0.05), 0.12); far = maxf(far, 9.0 if o.is_empty() else absf(o.position.y - h.position.y))
		if far < 0.02: L.append([snappedf(h.position.y, 0.01), "FLAT x %.2f z %.2f high %.2f rough %.0f mm on %s" % [h.position.x, h.position.z, h.position.y, far * 1000, h.collider.name]])
	L.sort_custom(func(a, b): return a[0] > b[0]); print("focus ", focus, "  ", L.size(), " places"); for q in L.slice(0, 60): print(q[1])

func _plan() -> void:
	super._plan(); if _env("SHELLS") == "" or not FileAccess.file_exists(_env("SHELLS")): return
	var o: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_env("SHELLS"))); if o.get("stand") != _order.get("stand"): _cast(o.stand)
	_order = o; if o.has("clip"): OS.set_environment("CLIP", str(o.clip))
	for cn in _env("CAMS").split(","):
		if not cn in o.cams: continue
		var c: Dictionary = o.cams[cn]; var at: Vector3 = Vector3(c.on[0], c.on[1], c.on[2]) if c.on is Array else (_shells[int(c.on)][0] as Node3D).global_position; if at.y < -50.0: at = _seen(_down(Vector3(at.x, 3.0, at.z), 6.0).get("position", at))      # y -99 = on the ground there
		at += Vector3.UP * float(c.get("up", 0.03))
		shots.append([cn, 0, 0, at + Vector3(c.way[0], c.way[1], c.way[2]).normalized() * float(c.m), at, float(c.get("fov", 26.0))])

func _cast(L: Array) -> void:
	for q in _shells: q[0].free()
	_shells.clear(); _skins.clear()
	for s in L:
		var c := _down(Vector3(s.at[0], float(s.get("from", 3.0)), s.at[1]), 6.0)
		if not c.is_empty():
			var up := Vector3.UP; for a in 6: var o := _down(c.position + Vector3(cos(a * PI / 3) * 0.04, 0.06, sin(a * PI / 3) * 0.04), 0.14); if not o.is_empty(): up += o.normal
			var g := Drawn.new(root, c.position, 0.4).relief(c.position, up.normalized(), Vector3.RIGHT, Vector2.ONE * float(s.get("patch", 0.16)), 0.005); _skins.append(Drawn.Relief.new(g)); print("GROUND %s: %d of %d points without a skin, %.1f mm over the hull at its middle" % [s.kind, g.gaps, g.h.size(), g.h[g.h.size() / 2] * 1000.0])
		var h: ShellAnimal = (load("res://fish/%s.gd" % s.kind) as GDScript).new(); root.add_child(h); h.dress(s.get("who", ""), _shells.size() + 1, float(s.get("size", 1.0)))
		h.ground = func(p: Vector3, _up: Vector3) -> Vector3: return _seen(p)
		_shells.append([h, s, 0.0]); _pose(_shells[-1], 0.0)

## its way: it stands, goes round, or to and fro sideways as crabs do, and always on what is under it
func _pose(q: Array, dt: float) -> void:
	q[2] += dt; var s: Dictionary = q[1]; var w: Dictionary = s.get("walk", {}); var yaw := deg_to_rad(float(s.get("yaw", 0.0))); var fwd := Vector3(sin(yaw), 0, cos(yaw)); var p := Vector3(s.at[0], float(s.get("from", 3.0)), s.at[1])
	if w.has("r"): var a := yaw + float(q[2]) * float(w.get("w", 0.28)); p += Vector3(cos(a), 0, sin(a)) * float(w.r); fwd = Vector3(-sin(a), 0, cos(a))
	if w.has("side"): p += fwd.cross(Vector3.UP) * sin(float(q[2]) * 0.9) * float(w.side)
	var h := _down(p, 6.0); if h.is_empty(): return
	var up := Vector3.UP; for a in 6: var o := _down(h.position + Vector3(cos(a * PI / 3) * 0.04, 0.06, sin(a * PI / 3) * 0.04), 0.14); if not o.is_empty(): up += o.normal
	if s.get("mood", "calm") != "calm": q[0].feel(s.mood, 1.0, cam.global_position)
	q[0].pose(_seen(h.position), fwd, up.normalized(), dt)

func _process(dt: float) -> bool:
	for q in _shells: _pose(q, dt)
	return false
