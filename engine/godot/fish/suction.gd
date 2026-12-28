## Suction 0.1.0 (faces thread, 23 Dec 2026; Gary: "Fish also suck in water to feed"): the water a bite draws in, and what it carries.
## A fish does not bite its food off: it opens fast, its throat drops, and the water in front of the mouth rushes in with whatever floats there; the
## mouth shuts on it and the water leaves under the gill covers. Here that water is a sink at the mouth that has taken a volume V so far: what lay r0 from
## the mouth now lies at r with r^3 = r0^3 - V. So speed falls off steeply with distance (a quarter of the mouth's at half a gape, a twentieth at one:
## Day et al. 2005; Wainwright & Day 2007, PMC2373408), a speck two gapes off hardly stirs, and nothing is ever pushed through anything else.
##
## One node a school (adapters/godot/school_node.gd). It draws at most POOL bites at a time, each one draw of SPECKS small opaque discs, moved whole on the
## graphics card from a handful of numbers a frame; nothing is drawn when nobody feeds. `on` = false (AO_SUCTION=0) draws none: the lever for the timing run.
##
## Food: offer(id, where, size_m) gives a school something to eat; `where` is asked every frame, so it may move. Once a bite takes hold of it, drawn(id) is where the
## water has carried it (its owner draws it there), and `swallowed(fish, id, time)` is sent when it is in the mouth. Its owner removes it then, not before.
extends Node3D

signal swallowed(fish: int, id: int, time: float)

const POOL := 4                       # DEFAULT: bites drawn at a time, the nearest first come
const SPECKS := 260                   # DEFAULT: discs a bite (520 triangles); the last four tenths leave under the covers
const REACH := 1.15                   # DEFAULT: a whole bite empties this many gapes round the mouth (engulfed water reaches about one gape: Day et al. 2005)
const FIELD := 2.3                    # DEFAULT: specks are drawn out to this many gapes, so that one sees those further off stay
const FADE := 1.6                     # DEFAULT (s): what the gills let out sinks and is gone after about this long
const TAKES := {"sand": Color(0.90, 0.84, 0.71), "rock": Color(0.42, 0.43, 0.24)}      # what a bite off the ground stirs up: grains, or bits of turf (DEFAULT)
const SHADER := preload("res://fish/suction.gdshader")
const Cloud := preload("res://fish/sand_cloud.gd")
const CRUMBS := 0.45                  # DEFAULT: how much of a sand puff a bite off rock or coral lifts
const JET := 0.4                      # a jet of water in still water widens by this share of its way (a round turbulent jet opens 11.8 degrees to each side: Cushman-Roisin, Environmental Fluid Mechanics, ch. 9)
const SMOKE_S := 0.045                # DEFAULT (s): between two puffs from one gill while its cover stands open

var on := OS.get_environment("AO_SUCTION") != "0"
var floor_y := -INF                   # the sand under the fish (m); a bite within a gape or two of it takes sand too
var time := 0.0
var seen_to := 0                       # how many bites it has drawn so far
var cloud = null                      # the dust of a mouthful of sand (fish/sand_cloud.gd), made at the first
var _pool := []                       # {node, mat, fish, ...}
var _food := {}                       # id -> {where, size, at, fish}

func _bite_node(k: int) -> Dictionary:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; var q := QuadMesh.new(); q.size = Vector2(2, 2); mm.mesh = q; mm.instance_count = SPECKS
	var rng := RandomNumberGenerator.new(); rng.seed = 4021 + k
	for i in SPECKS: mm.set_instance_transform(i, Transform3D()); mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), (i + 0.5) / SPECKS))
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; n.top_level = true
	n.layers = SeaFloorMap.EYE_ONLY      # grains are the eye's: held at a pixel's width at least, they were metre wide discs in the map of movers' shadows, 40 m up and 3 cm a pixel, and each bite put the ground in the shade
	var m := ShaderMaterial.new(); m.shader = SHADER; n.material_override = m; n.visible = false; add_child(n)
	return {"node": n, "mat": m, "fish": -1, "seen": 0.0, "since_out": -1.0, "v": Vector3.ZERO, "sink": Vector3.ZERO, "took": 0.0, "far": 1.0, "id": -1, "dusty": false, "past": false}

func offer(id: int, where: Callable, size_m: float) -> void: _food[id] = {"where": where, "size": size_m, "at": Vector3.INF, "fish": -1}
func withdraw(id: int) -> void: _food.erase(id)
## Where the water has carried food `id`; Vector3.INF = nobody is at it, it is where its owner has it.
func drawn(id: int) -> Vector3: return _food[id].at if _food.has(id) else Vector3.INF

## Fish i is told to take food `id` now (it stands in front of it).
func take(head, i: int, id: int, far := 1.0, in_s := 0.45) -> bool:
	if not _food.has(id) or _food[id].fish >= 0 or not head.bite(i, far, in_s): return false
	_food[id].fish = i; return true

func _mouth(head, i: int, xf: Transform3D) -> Array:
	var m: Vector3 = head.mouth(head.now(i)); var top: Vector3 = head.mouth(Color(1, 0, 0, 0)); var r := xf.basis.x.length()
	return [xf * Vector3(m.x, m.y, 0.0), top.z * r]      # where it is, and its full height (m)

## Where fish i's mouth will be when it stands widest in a bite, if the fish stays as it is (xf): the head lifts, so that is well above where the shut mouth is. What it means to eat should lie here.
func aim(head, xf: Transform3D, far := 1.0) -> Vector3: var m: Vector3 = head.mouth(Color(far, far, 0.0, far)); return xf * Vector3(m.x, m.y, 0.0)

## Fish i as it is drawn this frame (near levels only). v = how it moves (m/s).
## food: what it is after, {p, n, takes, solid} (fish/eats.gd at); {} = a speck before its mouth, or what was offered.
func follow(head, i: int, xf: Transform3D, v: Vector3, food := {}) -> void:
	if not on or not head.has_water(): return
	var due: float = head.bite_in(i)
	var seen := false; var again: bool = due != INF and due > 0.0      # (a bite is drawn from the moment the fish sees it, never from the middle)
	for b in _pool:
		if b.fish != i: continue
		if again and b.since_out >= 0.0: b.past = true      # it goes for the next one: what the last one stirred up hangs on by itself. (It held its place for two and a half seconds, and of quick bites only every second or third was drawn)
		elif not b.past: seen = true
		b.xf = xf; b.v = v; b.now = true
	if seen or not again: return
	var free := {}
	for b in _pool: if b.fish < 0: free = b; break
	if free.is_empty() and _pool.size() >= POOL:
		for b in _pool: if b.past and (free.is_empty() or b.since_out > free.since_out): free = b      # (the oldest dust makes room)
		if free.is_empty(): return
	if free.is_empty():
		free = _bite_node(_pool.size()); _pool.append(free)
	seen_to += 1; var m := _mouth(head, i, xf); free.fish = i; free.past = false; free.xf = xf; free.v = v; free.now = true; free.seen = 0.0; free.since_out = -1.0; free.took = 0.0; free.gape = m[1]; free.id = -1
	for id in _food: if _food[id].fish == i: free.id = id
	# where the mouth will be when it is widest: what floats there is what it has seen
	free.home = aim(head, xf) + v * (due + 0.11) if free.id < 0 else _food[free.id].where.call(); free.sink = m[0]; free.food0 = free.home
	if not food.is_empty(): free.home = food.p
	free.mat.set_shader_parameter("home", free.home); free.mat.set_shader_parameter("ahead", xf.basis.x.normalized()); free.mat.set_shader_parameter("field", FIELD * m[1]); free.mat.set_shader_parameter("morsel", not food.is_empty() and not food.get("solid", false)); free.mat.set_shader_parameter("seed", fposmod(i * 0.618 + time, 1.0))
	var on_it: bool = food.get("solid", false); free.mat.set_shader_parameter("ground", food.p if on_it else Vector3(free.home.x, floor_y, free.home.z)); free.mat.set_shader_parameter("ground_n", food.n if on_it else Vector3.UP); free.mat.set_shader_parameter("sand_colour", TAKES.get(food.get("takes", "sand"), TAKES.sand))
	free.dusty = on_it; free.bed = (1.0 if food.get("takes", "sand") == "sand" else CRUMBS) * float(food.get("much", 1.0)); free.blown = float(food.get("much", 1.0)) > 1.0; free.food_n = food.get("n", Vector3.UP); free.struck = false; free.smoke = 0.0
	free.of_sand = food.get("takes", "sand") == "sand"
	if free.dusty and cloud == null: cloud = Cloud.new(); add_child(cloud)
	if on_it: free.mat.set_shader_parameter("sand", 0.85)
	else: free.mat.set_shader_parameter("sand", clampf(1.0 - (free.home.y - floor_y - m[1]) / (1.5 * m[1]), 0.0, 1.0) if floor_y > -INF else 0.0)

## Once a frame, after the fish have been followed.
func step(head, dt: float) -> void:
	time += dt
	for b in _pool:
		if b.fish < 0: continue
		var i: int = b.fish; b.seen += dt; var w: Vector3 = Vector3.ZERO if b.past else head.water(i); var was: float = b.took
		var full: float = pow(REACH * float(b.gape) * w.z, 3.0)
		if w.x > 0.0 and w.x < 1.0: b.sink = _mouth(head, i, b.xf)[0]      # (only while it draws: a bite is followed for up to twelve seconds, and draws for a moment)
		if w.x > 0.0: b.took = maxf(b.took, full * w.x)
		if w.y > 0.0 and b.since_out < 0.0:
			b.since_out = 0.0; b.out_xf = b.xf; b.out_v = b.v
			b.mat.set_shader_parameter("slit", b.xf * head.gill()); b.mat.set_shader_parameter("slit2", b.xf * (head.gill() * Vector3(1, 1, -1))); b.mat.set_shader_parameter("back", -b.xf.basis.x.normalized()); b.mat.set_shader_parameter("side", b.xf.basis.z.normalized()); b.mat.set_shader_parameter("upward", b.xf.basis.y.normalized()); b.mat.set_shader_parameter("swim", b.v)
		elif b.since_out >= 0.0: b.since_out += dt
		if b.dusty and b.now and not b.past: _dust(head, b, w, dt)
		_carry(head, b, w, dt)
		b.mat.set_shader_parameter("sink", b.sink); b.mat.set_shader_parameter("took", b.took); b.mat.set_shader_parameter("took_was", was); b.mat.set_shader_parameter("gape", b.gape); b.mat.set_shader_parameter("out_s", b.since_out)
		var gone: bool = b.since_out > FADE + 0.8 or (not b.now and b.seen > 3.0) or b.seen > 12.0; b.now = false
		b.mat.set_shader_parameter("shown", smoothstep(0.0, 0.3, b.seen) * (1.0 - smoothstep(FADE - 0.4, FADE + 0.8, b.since_out)))
		b.node.position = b.home; b.node.custom_aabb = AABB(-Vector3.ONE * b.gape * 12.0, Vector3.ONE * b.gape * 24.0); b.node.visible = not gone
		if gone: b.fish = -1
	if cloud != null: cloud.step(dt)

## A mouthful of sand: a puff where the mouth hits the bottom, then smoke from both gills whenever the covers stand open.
func _dust(head, b: Dictionary, w: Vector3, dt: float) -> void:
	if not b.struck and w.x > 0.7: b.struck = true; cloud.of(1.0 if b.of_sand else 0.0); cloud.strike(b.home, b.food_n, b.gape + (JET * b.sink.distance_to(b.home) if b.blown else 0.0), b.bed)      # (as the mouth shuts: what it opens on goes in, not up)
	if b.since_out < 0.0 or b.bed < 1.0 or b.blown: return      # (bits of turf are swallowed)
	var open: float = head.now(b.fish).b; b.smoke -= dt
	if b.smoke > 0.0 or open < 0.12: return
	b.smoke = SMOKE_S; var x: Transform3D = b.xf; var d := x.basis.orthonormalized(); var left := exp(-1.1 * b.since_out)      # (its mouthful runs out)
	for sg in [1.0, -1.0]:
		var r := Vector3(cloud._rng.randf() - 0.5, cloud._rng.randf() - 0.5, cloud._rng.randf() - 0.5)
		cloud.puff(x * (head.gill() * Vector3(1, 1, sg)) + r * 0.5 * b.gape, b.v + (-d.x * 3.0 + d.z * sg * 3.6 - d.y * 1.4 + r * 1.8) * b.gape * open * 2.0, b.gape, 0.4, clampf(open * 1.5, 0.0, 1.0) * left)

## The morsel goes with the water it lies in.
func _carry(head, b: Dictionary, w: Vector3, _dt: float) -> void:
	if b.id < 0 or not _food.has(b.id): return
	var f: Dictionary = _food[b.id]
	if w.x <= 0.0: b.food0 = f.where.call(); return
	var d: Vector3 = b.food0 - b.sink; var r3: float = pow(d.length(), 3.0) - float(b.took); var gulp: float = 0.35 * b.gape
	f.at = b.sink + d.normalized() * pow(maxf(r3, 0.0), 1.0 / 3.0)
	if r3 <= gulp * gulp * gulp: swallowed.emit(b.fish, b.id, time); f.fish = -1; b.id = -1; f.at = Vector3.INF
	elif w.y > 0.0: f.fish = -1; b.id = -1      # it was too far off: missed, and it stays where the water left it
