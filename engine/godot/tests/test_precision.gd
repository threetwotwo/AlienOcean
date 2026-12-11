## 0.12.0 open world streaming, S6 precision (open world streaming thread, 4 Dec 2026): are the girl, her camera and a fish school
## as steady 2 km and 2.8 km from the origin as near it? Godot and Jolt here use 32-bit floats: one step of a position 2048-4096 m
## out is 0.24 mm, so the question is whether the game's sums (physics, springs, the school) magnify that past 1 mm.
## The same 9 s script (hover 2 s, swim forward 4 s, hover 3 s) runs at three places in open water with no ground in reach:
##   A (300, 300)      0.42 km out: the reference (one float step there is 0.03 mm)
##   B (2000, 0)       2 km
##   C (-1990, 1990)   the world's corner, 2.8 km
## The water's flow varies from place to place (core/world/lagoon_current.gd), so for this test it is read at the place's own
## local point (p - place), which is how a floating origin would see it; the sea is off (the waves are not translation-free either).
## Checks (S6 as revised 4 Dec, evidence below): STEADINESS at each place while she hovers (0.5-2 s and 7-9 s of the script): the
## 99th percentile of the frame-to-frame jerk |p(t+1) - 2 p(t) + p(t-1)| of the girl's position, the camera's offset from her, her
## head's offset from her body, and every fish, may exceed the reference's by at most 1 mm. (A 32-bit position 2-4 km out moves in 0.24-0.49 mm steps; jitter is what such steps would show.)
## Why not "the same path as the reference": the first run of this test compared whole paths and found 18 mm between two places
## only 50 m apart near the origin (0, 250 vs 0, 300: both precise to 0.02 mm), the same ~0.1 m at 0.4, 1, 2 and 4 km: the swim
## controller carries tiny differences into small path changes whatever the distance, so a path comparison cannot see precision.
## The path difference is still printed.
## Planted fault (-- --fault quantize): the girl snapped to a 2 mm grid each tick at the far places: must FAIL.
## Run: godot --headless --fixed-fps 60 --path . --script res://tests/test_precision.gd [-- --fault quantize]
extends SceneTree

const Packet := preload("res://core/m01_input/input_packet.gd")
const PLACES := [Vector3(300, 2.0, 300), Vector3(2000, 2.0, 0), Vector3(-1990, 2.0, 1990)]
const SECS := 9.0

class LocalCurrent extends LagoonCurrent:
	var place := Vector3.ZERO
	func velocity(p: Vector3, z_below: float, t: float, h := -1.0) -> Vector3:
		return super.velocity(p - Vector3(place.x, 0.0, place.z), z_below, t, h)

var fault := ""
var pi := -1
var g: GameRoot
var place := Vector3.ZERO
var rec := []          # per place: Array of per-tick {girl, cam, head, fish: PackedVector3Array}
var cur := []
var ticks := 0
var school: Node = null

var places := PLACES.duplicate()

func _init() -> void:
	if OS.get_environment("AO_PLACES") != "":     # x,z;x,z;... (first = the reference)
		places = []
		for q in OS.get_environment("AO_PLACES").split(";"): places.append(Vector3(float(q.split(",")[0]), 2.0, float(q.split(",")[1])))
	var a := OS.get_cmdline_user_args()
	for i in a.size():
		if a[i] == "--fault": fault = a[i + 1]
	_next()
	physics_frame.connect(_tick)

## The first GameRoot of a process runs differently (one-time set-up: 82 mm of camera jerk against 27 mm in every later run,
## found 4 Dec), so a warm-up run at the reference place goes first and is thrown away.
var warm := true

func _next() -> void:
	if g != null:
		if warm: warm = false; pi -= 1
		else: rec.append(cur)
		g.queue_free(); g = null
	pi += 1
	if pi >= places.size(): _report(); return
	place = places[pi]
	cur = []; ticks = 0
	g = GameRoot.new()
	g.use_sea = false
	g.bubbles_on = false
	g.spawn_feet = place
	g.spawn_swim = true
	g.schools = [] if OS.get_environment("AO_NOFISH") == "1" else [{"species": "trevally", "home": place + Vector3(3, 0.5, -4), "seed": 5}]
	g.input_source = func(t):
		var k = Packet.new()
		if t > 2.0 and t < 6.0: k.move = Vector2(0, 1.0)
		return k
	g.ready.connect(_configure)
	root.add_child(g)

func _configure() -> void:
	var lc := LocalCurrent.new(); lc.place = place
	g.world_root.water.flow = lc
	school = g.school_nodes[0] if not g.school_nodes.is_empty() else null

func _tick() -> void:
	if g == null or not g.ready_done: return
	ticks += 1
	if ticks < 3: return
	var c: Vector3 = g.girl.centre()
	if fault == "quantize" and pi > 0:       # what a coarse position would look like: 2 mm steps in what is drawn
		c = (c / 0.002).round() * 0.002
	var fish := PackedVector3Array()
	if school != null:
		for p in school._cur: fish.append(p - place)
	cur.append({"tick": g.clock.tick, "girl": c - place, "cam": (g.cam.global_position - c) if g.cam else Vector3.ZERO, "head": g.girl.eye_point() - c, "fish": fish})
	if g.clock.t >= SECS: _next()

func _report() -> void:
	var ok := true
	var a: Array = rec[0]
	var ja := _jerks(a)
	print("   reference %s: jerk girl %.4f mm, camera %.4f mm, head %.4f mm, fish %.4f mm" % [places[0], ja.girl * 1e3, ja.cam * 1e3, ja.head * 1e3, ja.fish * 1e3])
	for k in range(1, rec.size()):
		var b: Array = rec[k]
		var jb := _jerks(b)
		var at := {}
		for r in a: at[r.tick] = r
		var path := 0.0
		for r in b: if at.has(r.tick): path = maxf(path, (at[r.tick].girl - r.girl).length())
		var pass_: bool = true
		for f in ja: pass_ = pass_ and jb[f] <= ja[f] + 0.001
		ok = ok and pass_
		print("S6 %s  %s (%.2f km): jerk girl %.4f mm, camera %.4f mm, head %.4f mm, fish %.4f mm (each <= reference + 1 mm); path differs %.1f mm (not judged)" % [
			"PASS" if pass_ else "FAIL", places[k], Vector2(places[k].x, places[k].z).length() / 1000.0, jb.girl * 1e3, jb.cam * 1e3, jb.head * 1e3, jb.fish * 1e3, path * 1e3])
	print("   (the girl swam %.1f m in the script; fish per school %d; %d ticks a place)" % [a[-1].girl.length(), a[-1].fish.size(), a.size()])
	print("RESULT %s%s" % ["PASS" if ok else "FAIL", (" (fault " + fault + ")") if fault != "" else ""])
	quit(0 if ok else 1)

static func _hover(i: int) -> bool:
	var t := i / 60.0
	return (t > 0.5 and t < 2.0) or (t > 7.0 and t < 8.9)

static func _jerks(r: Array) -> Dictionary:
	var out := {"fish": _jerk(r)}
	for f in ["girl", "cam", "head"]:
		var v := []
		for i in range(1, r.size() - 1):
			if _hover(i): v.append((r[i + 1][f] - 2.0 * r[i][f] + r[i - 1][f]).length())
		v.sort()
		out[f] = v[int(v.size() * 0.99)]
	return out

## the 99th percentile of every fish's frame-to-frame jerk |p(t+1) - 2 p(t) + p(t-1)| over the hover windows (m)
static func _jerk(r: Array) -> float:
	var v := []
	for i in range(1, r.size() - 1):
		if not _hover(i): continue
		var f0: PackedVector3Array = r[i - 1].fish; var f1: PackedVector3Array = r[i].fish; var f2: PackedVector3Array = r[i + 1].fish
		for j in mini(f0.size(), mini(f1.size(), f2.size())):
			v.append((f2[j] - 2.0 * f1[j] + f0[j]).length())
	if v.is_empty(): return 0.0
	v.sort()
	return v[int(v.size() * 0.99)]
