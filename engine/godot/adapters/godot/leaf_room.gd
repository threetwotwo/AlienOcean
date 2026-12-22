## Leaf room 0.1.0 (thread "Rebuild the seagrass", 22 Dec 2026; Gary: "make sure the grass never clips"): what a rooted leaf has round it.
## A leaf used to know one thing, that its foot stands on sand; a metre of leaf then hung wherever the current laid it, through the rock beside
## it as well. Now each leaf is laid out once, where it is planted, in every way the water and a swimmer can turn it, against the level's own
## colliders. Where it would pass through something solid it gets a wall: the way there, and the furthest its tip may lean that way. The
## shader keeps the lean under it (look/ribbon_leaf.gdshaderinc lean), so the leaf rises beside the rock and lies along it, as a real one
## does, and nothing is tested while the game runs. A leaf with no room however it leans grows shorter, and a stub is not grown.
## The rise of the sand under the leaf is taken the same way, so its hanging end lies on the slope and not in it.
extends RefCounted

const SWAY := 13            # the ways the water turns a leaf that are tried: at rest and all round
const SWELL := 0.46         # rad: how far (tip), on top of the mean flow; the furthest the lagoon's 9 cm swell carries a long leaf
const FOOT := 0.025         # m: a shoot does not grow out of the sand closer to a rock than this
const TIP := 0.04           # m
const TOUCH := 1.15         # rad: how far a swimmer can press a leaf toward something it does not lean at by itself
const SEGS := 7
const MIN_L := 0.12         # m: below this a leaf is a stub
var space: PhysicsDirectSpaceState3D
var mask := 1
var rays := 0
var _ball := PhysicsShapeQueryParameters3D.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _sph := SphereShape3D.new()
var _soft: Array[RID] = []  # the sand's own bodies, once met: no leaf is asked about them again
var _sand := {}            # 0.1 m cell -> height of the sand there (NAN = none)

func _init(s: PhysicsDirectSpaceState3D, m: int) -> void:
	space = s; mask = m; _ball.shape = _sph; _ball.collision_mask = m
	_ray.collision_mask = m; _ray.hit_back_faces = true; _ray.hit_from_inside = true

func solid_near(root: Vector3, L: float) -> bool:
	## anything but sand where the leaf can reach, however it turns
	_sph.radius = L * 0.93; _ball.transform = Transform3D(Basis(), root + Vector3(0, L * 0.4, 0))
	for go in 40:
		var hs := space.intersect_shape(_ball, 4)      # a floor answers once for each of its triangles, so what is known as sand is left out of the next question
		if hs.is_empty(): return false
		for h in hs:
			if not Substrate.is_soft(h.collider, root) or _varies(h.collider): return true
			if not _soft.has(h.rid): _soft.append(h.rid)
		_ball.exclude = _soft
	return true

func _touches(p: Vector3, r: float) -> bool:
	_sph.radius = r; _ball.transform = Transform3D(Basis(), p); _ball.exclude = _soft
	for h in space.intersect_shape(_ball, 4): if not Substrate.is_soft(h.collider, p): return true
	return false

static func _varies(c: Object) -> bool:
	var n := c as Node
	while n != null:
		if n.has_meta("soft_at"): return true
		n = n.get_parent()
	return false

func sand(x: float, z: float, y: float) -> float:
	var k := Vector2i(roundi(x * 10.0), roundi(z * 10.0))
	if not _sand.has(k):
		_ray.exclude = []; _ray.from = Vector3(k.x * 0.1, y + 1.2, k.y * 0.1); _ray.to = Vector3(k.x * 0.1, y - 1.2, k.y * 0.1); rays += 1
		var h := space.intersect_ray(_ray); _sand[k] = h.position.y if not h.is_empty() and Substrate.is_soft(h.collider, h.position) else NAN
	return _sand[k]

func rise(root: Vector3, tip: Vector2, L: float) -> Vector2:
	## how the sand climbs along the way the leaf lies (m per m, as a vector)
	var d := tip.normalized() * clampf(L * 0.7, 0.12, 1.0); var a := sand(root.x, root.z, root.y); var s := 0.0
	if is_nan(a) or d == Vector2.ZERO: return Vector2.ZERO
	for q in [0.5, 1.0]:
		var b := sand(root.x + d.x * q, root.z + d.y * q, root.y)
		if not is_nan(b): s = (b - a) / (d.length() * q) if absf(b - a) / (d.length() * q) > absf(s) else s
	return d.normalized() * clampf(s, -0.6, 0.9)

func _hit(root: Vector3, foot: Vector2, tip: Vector2, wall: Vector2, up: Vector2, L: float) -> Dictionary:
	## the first solid thing the leaf passes through in this pose (its curve summed step by step, GrassField.leaf_curve's to a few mm)
	var w := wall.length(); var n := wall / w if w > 0.0 else Vector2.ZERO; var c := Vector3.ZERO; var p := root; var dl := L / SEGS
	for i in SEGS:
		var h := (i + 0.5) / SEGS; var s := lerpf(GrassField.RIBBON_FOOT, 1.0, h * h * h * (4.0 - 3.0 * h)); var b := foot.lerp(tip, s); var m := b.length()
		if m > 1.45: b *= (1.45 + 0.45 * tanh((m - 1.45) / 0.45)) / m
		if w > 0.0: var over := b.dot(n) - (w - 1.0) * s; b -= n * 0.5 * (over + sqrt(over * over + 0.004))
		m = b.length(); var k := sin(m) / m if m > 1e-5 else 1.0; c += Vector3(b.x * k, cos(m), b.y * k) * dl
		var q := root + GrassField.leaf_rest((i + 1.0) / SEGS, c, up); _ray.from = p; _ray.to = q; rays += 1; p = q
		if i == 0: _ray.from = root + Vector3(0, 0.03, 0)
		var r := space.intersect_ray(_ray)
		if not r.is_empty() and not Substrate.is_soft(r.collider, r.position): return r
	return {"normal": Vector3.ZERO} if _touches(p, TIP) else {}      # the end swings furthest and between the ways tried here: it keeps a little off a coral's branches

func fit(root: Vector3, foot: Vector2, tip: Vector2, L: float, drift: Vector2) -> Array:
	## [wall, rise, length]; length 0 = no room here. drift: how far the mean flow turns the tip (rad)
	var up := rise(root, tip, L); var wall := Vector2.ZERO
	if not solid_near(root, L): return [wall, up, L]
	if _touches(root + Vector3(0, FOOT * 1.6, 0), FOOT): return [wall, up, 0.0]
	var ways := []; var t0 := tip + drift; var n0 := t0.normalized() if t0.length() > 0.05 else Vector2.RIGHT
	for i in SWAY: ways.append(t0 + n0.rotated(TAU * i / 6.0 + (0.52 if i > 6 else 0.0)) * (0.0 if i == 0 else 0.5 * SWELL if i < 7 else SWELL))      # at rest, six ways half out, six ways all out
	for i in 6: ways.append(Vector2.from_angle(TAU * i / 6.0) * TOUCH)
	for go in 12:
		var first := {}; var by := Vector2.ZERO
		for w in ways:
			var h := _hit(root, foot, w, wall, up, L)
			if not h.is_empty(): first = h; by = w; break
		if first.is_empty(): return [wall, up, L]
		if wall != Vector2.ZERO:                     # one wall was not enough: a leaf with things on two sides, or under a brow. It grows shorter
			L *= 0.78
			if L < MIN_L: return [Vector2.ZERO, up, 0.0]
			if go % 3 == 1: wall = Vector2.ZERO
			continue
		var m: Vector3 = first.normal; var flat := Vector2(m.x, m.z); var n := (by.normalized() * maxf(m.y, 0.0) - flat).normalized()      # onto a low thing it is held up, against a tall one off
		if m == Vector3.ZERO or n.dot(by) <= 0.05: n = by.normalized()
		var lo := 0.0; var hi := maxf(by.dot(n), 0.1)
		for k in 5:
			var mid := (lo + hi) * 0.5; var clear := true
			for w in ways:
				if w.dot(n) > mid and not _hit(root, foot, w, n * (1.0 + mid), up, L).is_empty(): clear = false; break
			if clear: lo = mid
			else: hi = mid
		wall = n * (1.0 + maxf(lo * 0.95 - 0.02, 0.0))
	return [Vector2.ZERO, up, 0.0]      # no way to stand here
