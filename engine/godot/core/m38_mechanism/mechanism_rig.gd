## M38 mechanisms 0.1.0 (companions thread, 25 Dec 2026): hinges, slides and pistons that move by a record, for ships, robots and Haven alike.
## Port of Gary's Thalassa v20.19 core/mechanism-rig.js (ParametricMechanismRig: joints run 0..1, a piston's barrel and rod aim at each other,
## the audit sweeps the whole stroke). tests/golden/mechanism_v20_19.json checks the numbers against the JavaScript.
## ADDED (ships thread's ask): a joint can be DRIVEN: `goal` 0..1, `speed` in its own units a second, `soft` seconds to get going and to stop;
## drive(dt) moves it there without a jerk, state() says "closed", "open", "opening", "closing" or "between".
## Plain data and maths, no nodes. A record (JSON): {"joints": [{id, space, kind: hinge|slider, origin, axis, min, max, t, speed, soft,
##   half, offset, ignore}], "pistons": [{id, joint, barrel, rod, barrel_len, rod_len, overlap}]}; angles in radians, lengths in metres,
##   `rod` = the pin's place at t = 0, carried by its joint. Bodies with nodes: use pose(id), the joint's Transform3D in its parent's space.
extends RefCounted

const EPS := 1e-3
var joints := {}
var pistons := {}

static func _v3(a, d := Vector3.ZERO) -> Vector3:
	if a is Vector3: return a
	return Vector3(a[0], a[1], a[2]) if a is Array and a.size() == 3 else d

## "" = the record is good, else what is wrong with it
func load_record(rec: Dictionary) -> String:
	for j in rec.get("joints", []):
		var e := add_joint(j)
		if e != "": return e
	for p in rec.get("pistons", []):
		var e := add_piston(p)
		if e != "": return e
	return ""

func add_joint(s: Dictionary) -> String:
	var id := String(s.get("id", ""))
	if id == "": return "a joint without id"
	if joints.has(id): return "joint %s twice" % id
	var kind := String(s.get("kind", "hinge"))
	if not kind in ["hinge", "slider"]: return "joint %s: kind %s" % [id, kind]
	var axis := _v3(s.get("axis"), Vector3.UP)
	if axis.length() < 1e-6: return "joint %s: axis of no length" % id
	var t := clampf(float(s.get("t", 0.0)), 0.0, 1.0)
	joints[id] = {"id": id, "space": String(s.get("space", "world")), "kind": kind, "origin": _v3(s.get("origin")), "axis": axis.normalized(),
		"min": float(s.get("min", 0.0)), "max": float(s.get("max", 1.0)), "t": t, "goal": t, "vel": 0.0, "speed": maxf(float(s.get("speed", 1.0)), 0.0),
		"soft": maxf(float(s.get("soft", 0.25)), 0.02), "half": _v3(s.half) if s.get("half") != null else null, "offset": _v3(s.get("offset")), "ignore": s.get("ignore", [])}
	return ""

func add_piston(s: Dictionary) -> String:
	var id := String(s.get("id", ""))
	if not joints.has(s.get("joint", "")): return "piston %s: no joint %s" % [id, s.get("joint", "")]
	pistons[id] = {"id": id, "joint": String(s.joint), "barrel": _v3(s.barrel), "rod": _v3(s.rod), "barrel_len": float(s.barrel_len), "rod_len": float(s.rod_len),
		"overlap": float(s.get("overlap", 0.04))}
	return ""

## Thalassa seek(t): put the joint there now
func seek(id: String, t: float) -> float:
	var j: Dictionary = joints[id]; j.t = clampf(t, 0.0, 1.0); j.goal = j.t; j.vel = 0.0
	return lerpf(j.min, j.max, j.t)

func value(id: String, t := -1.0) -> float:
	var j: Dictionary = joints[id]
	return lerpf(j.min, j.max, j.t if t < 0.0 else clampf(t, 0.0, 1.0))

func set_goal(id: String, goal: float) -> void: joints[id].goal = clampf(goal, 0.0, 1.0)
func open(id: String) -> void: set_goal(id, 1.0)
func close(id: String) -> void: set_goal(id, 0.0)

func state(id: String) -> String:
	var j: Dictionary = joints[id]
	if absf(j.goal - j.t) > EPS: return "opening" if j.goal > j.t else "closing"
	return "closed" if j.t < EPS else ("open" if j.t > 1.0 - EPS else "between")

## Every driven joint one tick on. It speeds up and slows down by the same steady push, so it starts and lands softly and never passes its goal.
func drive(dt: float) -> void:
	for id in joints:
		var j: Dictionary = joints[id]
		if j.t == j.goal and j.vel == 0.0: continue
		var span := absf(j.max - j.min)
		if span < 1e-9: j.t = j.goal; continue
		var top: float = j.speed / span; var acc: float = top / j.soft
		if acc <= 0.0 or dt <= 0.0: continue
		var left: float = j.goal - j.t; var dv := acc * dt
		# the fastest it may go and still stop in the ticks that are left (whole ticks: the same landing at 30, 60 and 120 a second)
		var brake := sqrt(dv * dv * 0.25 + 2.0 * acc * absf(left)) - dv * 0.5
		var want := signf(left) * minf(top, brake)
		j.vel = move_toward(j.vel, want, dv)
		var step: float = j.vel * dt
		if absf(left) < EPS * 0.02 or (signf(step) == signf(left) and absf(step) >= absf(left)): j.t = j.goal; j.vel = 0.0
		else: j.t = clampf(j.t + step, 0.0, 1.0)

## the joint's own movement as a transform in its parent's space: multiply a part's rest transform with it
func pose(id: String, t := -1.0) -> Transform3D:
	var j: Dictionary = joints[id]; var v := value(id, t)
	if j.kind == "slider": return Transform3D(Basis.IDENTITY, j.axis * v)
	var b := Basis(j.axis, v)
	return Transform3D(b, j.origin - b * j.origin)

## Thalassa solveActuator: both ends of a piston, aimed at each other
func piston(id: String, t := -1.0) -> Dictionary:
	var a: Dictionary = pistons[id]; var jt: float = joints[a.joint].t if t < 0.0 else clampf(t, 0.0, 1.0)
	return _solve(a, pose(a.joint, jt) * (a.rod as Vector3), jt)

static func _solve(a: Dictionary, pin: Vector3, t: float) -> Dictionary:
	var d: Vector3 = pin - a.barrel; var dist := maxf(d.length(), 1e-5); var dir := d / dist
	var over: float = a.barrel_len + a.rod_len - dist
	return {"id": a.id, "t": t, "barrel": a.barrel, "barrel_tip": a.barrel + dir * a.barrel_len, "pin": pin, "rod_tail": pin - dir * a.rod_len, "dir": dir, "length": dist,
		"overlap": over, "ok": over >= a.overlap and dist >= maxf(a.barrel_len, a.rod_len) * 0.62}

## Thalassa _getJointAABBAt: the moving part's box at t (the box keeps its size, only its middle turns)
func box_at(id: String, t: float) -> AABB:
	var j: Dictionary = joints[id]; var v := value(id, t); var o: Vector3 = j.offset
	var c: Vector3 = j.origin + (o + j.axis * v if j.kind == "slider" else o.rotated(j.axis, v))
	return AABB(c - j.half, j.half * 2.0)

## Thalassa auditSweep: over the whole stroke no rod may leave its barrel or bottom out, and no moving part may meet a still one of its space.
## still: [{id, space, min: Vector3, max: Vector3}] -> {passed, violations, overlap}
func audit(still: Array = [], steps := 10) -> Dictionary:
	var bad: Array = []; var least := INF
	for id in pistons:
		for s in steps + 1:
			var r := piston(id, float(s) / steps); least = minf(least, r.overlap)
			if not r.ok: bad.append({"type": "piston", "id": id, "t": r.t, "overlap": r.overlap, "length": r.length})
	for id in joints:
		var j: Dictionary = joints[id]
		if j.half == null: continue
		for s in steps + 1:
			var b := box_at(id, float(s) / steps)
			for q in still:
				if q.space != j.space or q.id == id or q.id in j.ignore: continue
				var o: Vector3 = b.end.min(_v3(q.max)) - b.position.max(_v3(q.min))
				if o.x > 0.008 and o.y > 0.008 and o.z > 0.008: bad.append({"type": "clash", "id": id, "still": q.id, "t": float(s) / steps, "overlap": o}); break
	return {"passed": bad.is_empty(), "violations": bad, "overlap": least}
