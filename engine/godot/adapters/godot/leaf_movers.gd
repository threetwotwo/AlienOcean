## Leaf movers 0.2.0 (thread "Rebuild the seagrass", 22 Dec 2026; Gary: "make sure the grass never clips and reacts to things swimming/moving
## through it"): everything that swims or walks through a meadow, as round cones. Each thing is its own size:
## the girl by her limbs, the lens, any other actor by its capsule, a fish from nose to tail. A cone of the first kind is a body (no leaf may be inside
## it). A leaf remembers how it lies (look/leaf_chain.glsl), so the seagrass needs only the bodies: rows(). Plants without a memory
## (look/soft_life.gdshader) also read the wake behind each, the way it came in the last REST seconds, along which they come back (a, b, c).
extends RefCounted

const MAX := 64            # MOVERS in look/soft_life.gdshader
const BODIES := 40         # of them bodies, as look/leaf_chain.glsl is sent them
const FISH := 14           # the nearest fish that count; the last of them fades in and out
const RANGE := 12.0        # m from the camera: a leaf that moves further off is not seen moving
const REST := 2.6          # s: how long the leaves take to be at rest again behind the girl
const FISH_REST := 1.8     # s: behind a fish
const SAMPLE := 0.12       # s between the places a wake remembers
const CLOSE := 0.4         # m: further than a fish swims between two samples
const JUMP := 1.0          # m in one tick: it was put there and did not swim, so it has no way behind it

var parts_fn := {}         # actor id -> Callable() -> Array of [a: Vector3, b: Vector3, radius: float] (the girl's limbs); others are one capsule
var actors = null          # ActorRegistry
var schools: Array = []    # FishSchool nodes
var smooth := true         # false = the planted fault: bodies step at the tick rate
var a := PackedVector4Array(); var b := PackedVector4Array(); var c := PackedVector4Array(); var run := PackedVector2Array()
var count := 0
var _who := []             # for each cone the name it keeps from frame to frame; null = a wake
var ids := []              # whose each body of rows() is: [id, limb]
var _last := {}            # name -> its two ends in the frame before
var bound := Vector4(0, -1e6, 0, 0)
var _t := 0.0
var _bodies := {}          # id -> {prev, cur: parts, trail: [[t, p], ...] newest first}
var _close := {}           # school instance id -> the fish near enough to matter until the next sample
var _shoals := {}          # school instance id -> [[t, PackedVector3Array], ...] newest first

func tick() -> void:
	## once a game tick, after everything has moved
	var seen := {}
	for id in parts_fn: seen[id] = parts_fn[id].call()
	if actors != null:
		for ac in actors.order:
			if seen.has(ac.id) or ac.kind == "fish": continue
			var h: Vector3 = ac.axis * ac.half_len
			seen[ac.id] = [[ac.pos + h, ac.pos - h, ac.radius]]
	for id in seen:
		if (seen[id] as Array).is_empty(): continue
		var o: Dictionary = _bodies.get(id, {}); var mid := _middle(seen[id])
		if o.is_empty() or (o.cur as Array).size() != (seen[id] as Array).size() or (o.mid as Vector3).distance_to(mid) > JUMP: _bodies[id] = {"prev": seen[id], "cur": seen[id], "mid0": mid, "mid": mid, "trail": []}
		else: o.prev = o.cur; o.cur = seen[id]; o.mid0 = o.mid; o.mid = mid
	for id in _bodies.keys(): if not seen.has(id): _bodies.erase(id)

static func _middle(ps: Array) -> Vector3:
	var s := Vector3.ZERO; var w := 0.0
	for q in ps: var m: float = q[2] * q[2]; s += (q[0] + q[1]) * (0.5 * m); w += m
	return s / maxf(w, 1e-9)

static func _lies(ps: Array) -> Vector2:
	## the way a body lies, seen from above, by its longest part (0 for one that stands)
	var o := Vector3.ZERO
	for q in ps: if (q[0] as Vector3).distance_to(q[1]) > o.length(): o = q[0] - q[1]
	return Vector2(o.x, o.z) / maxf(o.length(), 0.05)

static func _left(ps: Array, mid: Vector3, go: Vector2, speed: float) -> float:
	## how long ago (s) its middle was where its rear end is now: there its wake begins
	var h := 0.0
	for q in ps: for i in 2: h = maxf(h, -Vector2(q[i].x - mid.x, q[i].z - mid.z).dot(go))
	return minf(h / (speed + 0.15), 1.0)

static func _way(d: Vector3, dt: float, lies: Vector2) -> Vector2:
	## the way it goes; one that stands still, the way it lies
	var v := Vector2(d.x, d.z) / dt; var s := v.length(); return (v / (s + 0.15) + lies * 0.15 / (s + 0.15)).limit_length(1.0)

static func _was(trail: Array, now: Vector3, t: float, ago: float, i := -1) -> Vector3:
	## where it was `ago` seconds back (i: which fish of a shoal)
	# the places lie SAMPLE or more apart, so the one wanted is known at once, or stands a step or two before
	var last := trail.size() - 1; var j := mini(ceili(ago / SAMPLE) + 1, last)
	if j < 0 or t - trail[j][0] < ago: return now if j < 0 else (trail[j][1] if i < 0 else (trail[j][1][i] if i < trail[j][1].size() else now))
	while j > 0 and t - trail[j - 1][0] >= ago: j -= 1
	var s: Array = trail[j]; var t0: float = s[0]; var p0: Vector3 = s[1] if i < 0 else (s[1][i] if i < s[1].size() else now); var t1 := t; var p1 := now
	if j > 0: s = trail[j - 1]; t1 = s[0]; p1 = s[1] if i < 0 else (s[1][i] if i < s[1].size() else now)
	return p1.lerp(p0, clampf((t1 - (t - ago)) / maxf(t1 - t0, 1e-6), 0.0, 1.0))

func _cone(p: Vector3, q: Vector3, r: float, r2: float, s0: float, s1: float, w: float, go: Vector2, who: Variant = null) -> void:
	if count >= MAX or absf(w) < 1e-3: return
	_who.append(who)
	a[count] = Vector4(p.x, p.y, p.z, r); b[count] = Vector4(q.x, q.y, q.z, r2); c[count] = Vector4(s0, s1, w, 0.5 * p.distance_to(q) + maxf(r, r2)); run[count] = go; count += 1

func frame(delta: float, frac: float, eye: Vector3, boxes: Array, union: AABB, over := Callable()) -> void:
	## once a drawn frame. frac: where the frame stands between the last two ticks. boxes: the meadows, grown by the reach of their leaves; over(p):
	## is there a bed here that is not one of the boxes (MeadowBeds)?
	_t += delta; count = 0; _who.clear()
	if a.size() != MAX: a.resize(MAX); b.resize(MAX); c.resize(MAX); run.resize(MAX)
	var k := clampf(frac, 0.0, 1.0) if smooth else 1.0
	for id in _bodies:
		var o: Dictionary = _bodies[id]; var mid: Vector3 = (o.mid0 as Vector3).lerp(o.mid, k); var trail: Array = o.trail
		if trail.is_empty() or _t - trail[0][0] >= SAMPLE: trail.push_front([_t, mid])
		while trail.size() > 2 and _t - trail[-2][0] > REST + 1.0: trail.pop_back()
		if not union.has_point(mid): continue
		var now := []; var r := 0.0      # (limb by limb only for a body that is in a bed)
		for i in o.cur.size():
			var u: Array = o.prev[i]; var v: Array = o.cur[i]
			now.append([(u[0] as Vector3).lerp(v[0], k), (u[1] as Vector3).lerp(v[1], k), lerpf(u[2], v[2], k)]); r = maxf(r, v[2])
		var go := _way(mid - _was(trail, mid, _t, 0.3), 0.3, _lies(now))
		for i in now.size(): _cone(now[i][0], now[i][1], now[i][2], now[i][2], 0.0, 0.0, 1.0, go, [id, i])
		var late := _left(now, mid, go, mid.distance_to(_was(trail, mid, _t, 0.3)) / 0.3); var p1: Vector3 = _was(trail, mid, _t, late); var s1 := 0.0
		for s: float in [0.16, 0.36, 0.62, 1.0]:
			var p2: Vector3 = _was(trail, mid, _t, late + s * REST); _cone(p1, p2, r, r, s1, s, -1.0, _way(p1 - p2, 0.2 * REST, go)); p1 = p2; s1 = s
	var near := []
	for sc in schools:
		if not is_instance_valid(sc) or not "_cur" in sc or (sc._cur as PackedVector3Array).is_empty(): continue
		var id: int = sc.get_instance_id(); var cur: PackedVector3Array = sc._cur; var prv: PackedVector3Array = sc._prev
		var f: float = clampf(float(sc._acc) / float(sc.sim.dt), 0.0, 1.0) if "_acc" in sc and sc.sim != null else 1.0     # as the school draws them
		var same := prv.size() == cur.size(); var hist: Array = _shoals.get_or_add(id, [])
		if hist.is_empty() or _t - hist[0][0] >= SAMPLE:
			var all := PackedVector3Array(); all.resize(cur.size())
			var close := PackedInt32Array(); var wide := union.grow(CLOSE); var r2 := (RANGE + CLOSE) * (RANGE + CLOSE)
			for i in cur.size():
				all[i] = prv[i].lerp(cur[i], f) if same else cur[i]
				if wide.has_point(all[i]) and all[i].distance_squared_to(eye) < r2: close.append(i)
			hist.push_front([_t, all]); _close[id] = close
		while hist.size() > 2 and _t - hist[-2][0] > FISH_REST + 0.6: hist.pop_back()
		var bl: float = float(sc.params.get("bl_m", 0.25)) if "params" in sc and sc.params is Dictionary else 0.25
		for i in _close[id]:
			if i >= cur.size(): continue
			var p: Vector3 = prv[i].lerp(cur[i], f) if same else cur[i]
			if not union.has_point(p) or p.distance_squared_to(eye) > RANGE * RANGE: continue
			var grass := over.is_valid() and bool(over.call(p))
			if not grass: for bx in boxes: if (bx as AABB).has_point(p): grass = true; break
			if grass: near.append([p.distance_to(eye), p, sc, i, bl, hist])
	near.sort_custom(func(x, y): return x[0] < y[0])
	var cut: float = minf(RANGE, near[FISH][0]) if near.size() > FISH else RANGE      # the furthest that counts weighs nothing: none pops in or out
	for n in mini(near.size(), FISH):
		var e: Array = near[n]; var w := 1.0 - smoothstep(cut * 0.7, cut, e[0]); var p: Vector3 = e[1]; var bl: float = e[4]
		var sc: Object = e[2]; var i: int = e[3]; var hist: Array = e[5]
		var fwd: Vector3 = sc.drawn_heading(i) if sc.has_method("drawn_heading") else Vector3.ZERO
		var size: float = sc._p_size[i] if "_p_size" in sc and i < sc._p_size.size() else 1.0
		var go := Vector2(fwd.x, fwd.z); var half := 0.36 * bl * size; var r := 0.16 * bl * size
		_cone(p + fwd * half, p - fwd * half, r, 0.6 * r, 0.0, 0.0, w, go, [sc.get_instance_id(), i])
		var late := minf(half / (p.distance_to(_was(hist, p, _t, 0.3, i)) / 0.3 + 0.1), 0.6); var p1 := _was(hist, p, _t, late, i); var s1 := 0.0
		for s: float in [0.35, 1.0]:
			var p2 := _was(hist, p, _t, late + s * FISH_REST, i); _cone(p1, p2, r, r, s1, s, -w, go); p1 = p2; s1 = s
	var lo := Vector3.INF; var hi := -Vector3.INF; var far := 0.0
	for i in count:
		var m := Vector3(a[i].x + b[i].x, a[i].y + b[i].y, a[i].z + b[i].z) * 0.5; lo = lo.min(m); hi = hi.max(m); far = maxf(far, c[i].w)
	for i in range(count, MAX): a[i] = Vector4.ZERO; b[i] = Vector4.ZERO; c[i] = Vector4.ZERO
	var mm := (lo + hi) * 0.5
	bound = Vector4(mm.x, mm.y, mm.z, (hi - lo).length() * 0.5 + far + 0.4) if count > 0 else Vector4(0, -1e6, 0, 0)

func is_body(i: int) -> bool: return _who[i] != null

## The bodies as they are now and as they were when this was last asked, for LeafChain (once a frame, after frame()): four rows each, the front end with
## its radius, the back end with its radius, and the two ends before. One that comes into the count, or leaves it, grows and shrinks.
func rows() -> PackedVector4Array:
	var o := PackedVector4Array(); var seen := {}; ids.clear()
	for i in count:
		if _who[i] == null or o.size() >= 4 * BODIES: continue
		var A := a[i]; var B := b[i]; var l: Array = _last.get(_who[i], [A, B]); seen[_who[i]] = [A, B]
		if absf(l[0].x - A.x) + absf(l[0].y - A.y) + absf(l[0].z - A.z) > JUMP: l = [A, B]
		o.append(Vector4(A.x, A.y, A.z, A.w * c[i].z)); o.append(Vector4(B.x, B.y, B.z, B.w * c[i].z)); o.append(l[0]); o.append(l[1]); ids.append(_who[i])
	_last = seen; return o
