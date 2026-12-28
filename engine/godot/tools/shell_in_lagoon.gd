## Shell in the lagoon 0.1.0: the shell animals (fish/shell_animal.gd) on the calm lagoon's own ground, to try them in a true place in a minute (the garden takes eight). Nothing of the level changes: it is tools/stage.gd's round piece of it.
##   SHELLS=file.json, read again before every order of LIVE:
##     {"stand": [{"kind": script in fish/, "at": [x, z] in the world, "from": height the ray falls from (3), "yaw": degrees, "size": 1, "mood": "calm", "walk": {"r": .12, "w": .28} round and round or {"side": .05}}, ...],
##      "cams": {"name": {"on": number of the animal or [x, y, z], "way": [x, y, z] to the eye, "m": metres off, "up": metres over its feet, "fov": 26}}, "clip": seconds of film from every camera of this order (0)}      ask for them in CAMS beside the lagoon's own
##   "ways": true = it lives by its own movement (fish/shell_mind.gd) from there, "roam": m, "rush": [s, s] = she darts at it then, "near": s = she has come near from then on;   "today": true = as the game's levels move it without that (blockout/blockout_shells.gd)
##   SCAN=1: says every place within 4 m flatter than 20 degrees for five feet round, highest first, and leaves (works with --headless)
## Run: STAGE=key R=13 REEF=1 CAMS=... SHELLS=... OUT=dir xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/shell_in_lagoon.gd
extends "res://tools/stage.gd"
const Shells := preload("res://blockout/blockout_shells.gd")
class Ground:
	extends Shells.Drawn.Relief
	var of
	func _init(of_) -> void: super({"p": [0, 0, 0], "up": [0, 1, 0], "u": [1, 0, 0], "step": 1.0, "nu": 1, "h": [0]}); of = of_
	func at(q: Vector3, _wide := 0.01) -> Dictionary: var g: Dictionary = of._down(q + Vector3.UP * 0.06, 0.4); return {"p": g.position if not g.is_empty() else q, "n": of._up_at(q)}
var _shells: Array = []      # [animal, its order, seconds]
var _order := {}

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
		var c: Dictionary = o.cams[cn]; var at: Vector3 = Vector3(c.on[0], c.on[1], c.on[2]) if c.on is Array else (_shells[int(c.on)][0] as Node3D).global_position; at += Vector3.UP * float(c.get("up", 0.03))
		shots.append([cn, 0, 0, at + Vector3(c.way[0], c.way[1], c.way[2]).normalized() * float(c.m), at, float(c.get("fov", 26.0))])

func _cast(L: Array) -> void:
	for q in _shells: q[0].free()
	_shells.clear()
	for s in L:
		var h: ShellAnimal = (load("res://fish/%s.gd" % s.kind) as GDScript).new(); root.add_child(h); h.dress(s.get("who", ""), _shells.size() + 1, float(s.get("size", 1.0)))
		var m = null
		if s.get("ways", false) and h.move_as(s.kind, int(s.get("seed", 1))):
			m = ShellMind.new(h, int(s.get("seed", 1))); m.roam = float(s.get("roam", 0.12)); m.leash = 0.4; var last := [Vector3(s.at[0], float(s.get("from", 3.0)), s.at[1])]
			m.floor_at = func(p: Vector3) -> Vector3: var q := _down(p + Vector3.UP * (0.12 if last.size() > 1 else 0.0), 0.5 if last.size() > 1 else 6.0); last.resize(2); return q.position if not q.is_empty() else p
			m.up_at = _up_at; h.ground = func(p: Vector3, _u: Vector3) -> Vector3: var q := _down(p + Vector3.UP * 0.06, 0.2); return q.position if not q.is_empty() else p
			var yaw := deg_to_rad(float(s.get("yaw", 0.0))); m.start(last[0], Vector3(sin(yaw), 0, cos(yaw)))
		if s.get("today", false):
			var o := Shells.One.new(); var yaw := deg_to_rad(float(s.get("yaw", 0.0))); o.d = {"roam": minf(float(s.get("roam", 0.12)), 0.05), "seed": s.get("seed", 1), "side": s.kind.ends_with("crab")}; o.body = h; o.relief = Ground.new(self); o.rng.seed = int(s.get("seed", 1)) * 77 + 5
			o.home = _down(Vector3(s.at[0], float(s.get("from", 3.0)), s.at[1]), 6.0).position; o.up = _up_at(o.home); o.u = Vector3(sin(yaw), 0, cos(yaw)); o.u = (o.u - o.up * o.u.dot(o.up)).normalized(); o.w = o.up.cross(o.u); o.pos = o.home; h.ground = func(p: Vector3, _u: Vector3) -> Vector3: return o.relief.at(p).p
			m = o
		_shells.append([h, s, 0.0, m]); _pose(_shells[-1], 0.0)

func _up_at(p: Vector3) -> Vector3:
	var up := Vector3.UP; for a in 6: var o := _down(p + Vector3(cos(a * PI / 3) * 0.04, 0.06, sin(a * PI / 3) * 0.04), 0.14); if not o.is_empty(): up += o.normal
	return up.normalized()
## its way: it stands, goes round, or to and fro sideways as crabs do, and always on what is under it
func _pose(q: Array, dt: float) -> void:
	q[2] += dt; var s: Dictionary = q[1]
	if q[3] != null:
		var m = q[3]; var on: float = q[2]; var darts: bool = s.has("rush") and on > float(s.rush[0]) and on < float(s.rush[1]); var eye := cam.global_position if s.has("near") and on > float(s.near) or darts else Vector3(0, 1e6, 0); var v := 3.0 if darts else 0.0
		for i in 3:
			if m is ShellMind: m.her = eye; m.her_v = v; m.step(dt / 3.0); m.pose(dt / 3.0)
			else: m.think(dt / 3.0, eye, v); m.body.pose(m.pos, m.way(m.face), m.relief.at(m.pos).n, dt / 3.0)      # (springs and tail flips need small steps)
		return
	var w: Dictionary = s.get("walk", {}); var yaw := deg_to_rad(float(s.get("yaw", 0.0))); var fwd := Vector3(sin(yaw), 0, cos(yaw)); var p := Vector3(s.at[0], float(s.get("from", 3.0)), s.at[1])
	if w.has("r"): var a := yaw + float(q[2]) * float(w.get("w", 0.28)); p += Vector3(cos(a), 0, sin(a)) * float(w.r); fwd = Vector3(-sin(a), 0, cos(a))
	if w.has("side"): p += fwd.cross(Vector3.UP) * sin(float(q[2]) * 0.9) * float(w.side)
	var h := _down(p, 6.0); if h.is_empty(): return
	var up := Vector3.UP; for a in 6: var o := _down(h.position + Vector3(cos(a * PI / 3) * 0.04, 0.06, sin(a * PI / 3) * 0.04), 0.14); if not o.is_empty(): up += o.normal
	if s.get("mood", "calm") != "calm": q[0].feel(s.mood, 1.0, cam.global_position)
	q[0].pose(h.position, fwd, up.normalized(), dt)

func _process(dt: float) -> bool:
	for q in _shells: _pose(q, dt)
	return false
