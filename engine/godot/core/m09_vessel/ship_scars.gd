## What the ship has been through stays on it (thread "Design and build the ships", 27 Dec 2026; plans/ships/SHIP_CHARACTER.md, "it keeps its scars").
## Built as it happens to a real painted hull: a blow breaks the brittle lacquer off in chips, dragging along rock ploughs long scratches that all run the way it was dragged, the reef's lime rubs off on the paint and the sea washes it away in some minutes.
## This part only keeps WHERE paint was taken, how much, and which way: a coarse box of points round the hull (7 cm apart). The fine edges of chips and scratches grow in the shader (look/ship_scars.gdshaderinc) from the paint's own grain, so a second knock at
## the same place makes the first one's chips wider instead of laying a second picture on it.
extends RefCounted
const CELL := 0.07; const LO := Vector3(-2.24, -1.54, -0.56); const N := Vector3i(64, 44, 52)      # m; the box: the lowest corner in the hull's own axes, and how many points
const SOFT := 0.45; const HARD := 4.0      # m/s straight into the rock: below, the rubber and the slow water take it; above, it can't get worse
const DRAG := 0.6      # m/s along the rock from which it scratches
const LONG := 0.52      # m: half a scratch
## DEGREES OF DAMAGE (Gary, 28 Dec: "Use them together for varying degrees of damage"): how much paint is gone says how it looks, from scuffed lacquer (0.2) over a few fine lines (0.4) to torn paint and bare metal (0.7 and more). A blow counts by its speed, a scrape by its speed too, and what comes again to the same place adds up.
const LIGHT := 0.22; const CRASH := 0.95      # paint gone after one blow just felt, and after one at HARD
const MOST := 48      # places; when all are taken a worse one takes the place of the faintest: the crash you remember stays, the scuff you never saw goes
const WORN := 2.40      # m2 of coat, about: the nearer it comes to that, the less a new knock takes. An hour of careless driving must still leave a painted ship
const PANE := 8; const PANE_MOST := 0.6      # places on the glass, which never take one from the hull; and how deep its worst line may get: acrylic is soft, but it is polished again at the yard
const WASH := 70.0; const FRESH := 4      # s in which the sea takes the lime down to a third; how many places can carry it at once
var marks: Array[Dictionary] = []      # at, along (unit; the way it was dragged, zero = a straight blow), r (m), a (0..1, how much paint is gone)
var fresh: Array[Dictionary] = []      # at, along, r, k (0..1), side: which way the hull looks there
var sheets: Array[Image] = []; var sides: Array[Image] = []; var changed := false      # the box as pictures, one for each step back; the drawing side takes them when changed. sides: which way the hull looks where it was knocked (29 Dec 2026): the teeth of a rock cut planes that hold the way it went and the way it pressed, so scratches cross every bulge without bending, and nothing is torn on a side that the rock never saw
var _wait := 0.0; var _calm := 0.0      # s until dragging takes off more; s until the same blow counts again

func step(dt: float) -> void:
	_wait = maxf(0.0, _wait - dt); _calm = maxf(0.0, _calm - dt)
	for f in fresh: f.k *= exp(-dt / WASH)
	while not fresh.is_empty() and fresh[0].k < 0.02: fresh.pop_front()

## is a touch like that worth looking where it was? (finding the place on the skin costs more than all the rest)
func feels(into: float, along: float) -> bool: return into > SOFT and _calm <= 0.0 or along > DRAG and _wait <= 0.0
## what the hull touches in this tick: where on its skin, how fast straight in, how fast along (all in the hull's own axes)
func touch(at: Vector3, into: float, along: Vector3, side := Vector3.ZERO, room := Vector3(0.1, 1.0, 0.0), glass := Vector3.INF, glass_along := Vector3.ZERO) -> bool:      # side: which way the hull looks there, zero = not known; room: m behind the skin until the next wall, and beside it until the next stiff ring; 1 = a lip, the front or back of an engine, whose two walls go in as one. glass: where on the clear ball, in the ball's own axes (it turns in the hull), with glass_along the way it was dragged there; INF = not on it. at may be INF: only glass was touched
	var s := along.length()
	if into > SOFT and _calm <= 0.0:
		var a := lerpf(LIGHT, CRASH, clampf((into - SOFT) / (HARD - SOFT), 0.0, 1.0)); _wait = 0.2; _calm = 0.3
		if glass != Vector3.INF: _scratch(glass, glass_along, 0.45 * a, 0.45 * a)
		if at == Vector3.INF: return true
		_add(at, along / s if s > into * 0.7 and s > DRAG else Vector3.ZERO, 0.10 + 0.17 * a, a, 1.0, side, room); _lime(at, along / maxf(s, 1e-3) * clampf(s / 2.0, 0.0, 1.0), 0.14 + 0.18 * a, 0.3 + 0.7 * a, side); return true
	if s > DRAG and _wait <= 0.0:
		_wait = 0.2; var most := clampf(0.22 + 0.10 * s, 0.30, 0.72)
		if glass != Vector3.INF: _scratch(glass, glass_along, 0.22 * most, most * 0.8)
		if at == Vector3.INF: return true
		_add(at, along / s, 0.10 + 0.10 * most, 0.22 * most, most, side, room); _lime(at, along / s, 0.12 + 0.12 * most, 0.3 + 0.6 * most, side); return true
	return false

## the glass takes fine lines, the way it slid; a straight blow leaves a short one, for a rock never comes quite straight
func _scratch(at: Vector3, along: Vector3, a: float, most: float) -> void:
	var n := at.normalized(); var w := along - n * along.dot(n); if w.length() < 0.05: w = n.cross(Vector3(0.31, 0.93, 0.17))
	w = w.normalized(); var r := 0.10 + 0.10 * most; var own := marks.filter(func(q) -> bool: return q.glass); most = minf(most, PANE_MOST)
	for q in own: if (q.at as Vector3).distance_to(at) < 0.6 * r and absf((q.along as Vector3).dot(w)) > 0.8: q.a = maxf(q.a, minf(1.0 - (1.0 - float(q.a)) * (1.0 - a), most)); q.r = maxf(q.r, r); changed = true; return
	if own.size() >= PANE:
		var f: Dictionary = own[0]; for q in own: if float(q.a) * float(q.r) < float(f.a) * float(f.r): f = q
		if float(f.a) * float(f.r) > minf(a, most) * r: return
		marks.erase(f)
	marks.append({"at": at, "along": w, "r": r, "a": minf(a, most), "side": n, "room": Vector3(0.1, 1.0, 0.0), "glass": true}); changed = true
## for the glass's shader: [places + reach (m), way + how deep]
func pane() -> Array:
	var at := PackedVector4Array(); var way := PackedVector4Array()
	for q in marks: if q.glass: at.append(Vector4(q.at.x, q.at.y, q.at.z, q.r)); way.append(Vector4(q.along.x, q.along.y, q.along.z, q.a))
	return [at, way]

func _add(at: Vector3, along: Vector3, r: float, a: float, most: float, side := Vector3.ZERO, room := Vector3(0.1, 1.0, 0.0)) -> void:
	var m := {}; var best := INF; var worn := 0.0
	var held := 0
	for q in marks:
		if q.glass: continue
		held += 1; worn += float(q.a) * float(q.r) * float(q.r) * (3.0 if q.along != Vector3.ZERO else 1.0)
		var d: float = (q.at as Vector3).distance_to(at) + (1.0 if (q.along == Vector3.ZERO) != (along == Vector3.ZERO) or absf((q.along as Vector3).dot(along)) < 0.8 and along != Vector3.ZERO else 0.0)
		if d < best: best = d; m = q
	a *= clampf(1.0 - worn / WORN, 0.08, 1.0)
	if best < 0.6 * r:
		var was: float = m.a; m.a = maxf(m.a, minf(1.0 - (1.0 - float(m.a)) * (1.0 - a), most)); if m.a - was < 0.004 and m.r >= r: return
		m.r = maxf(m.r, r)
	else:
		m = {"at": at, "along": along, "r": r, "a": minf(a, most), "side": side, "room": room, "glass": false}
		if held >= MOST:
			var w: Dictionary = marks.filter(func(q) -> bool: return not q.glass)[0]
			for q in marks: if not q.glass and float(q.a) * float(q.r) < float(w.a) * float(w.r): w = q
			if float(w.a) * float(w.r) >= float(m.a) * float(m.r): return
			_wipe(w)
		marks.append(m)
	_stamp(m)

func _lime(at: Vector3, along: Vector3, r: float, k: float, side: Vector3) -> void:
	for f in fresh:
		if (f.at as Vector3).distance_to(at) < r: f.k = maxf(f.k, k); f.along = along; f.r = maxf(f.r, r); f.side = side; return
	if fresh.size() >= FRESH: fresh.pop_front()
	fresh.append({"at": at, "along": along, "r": r, "k": k, "side": side})

## half its size in the hull's own axes, and the points of the box it reaches
func _far(m: Dictionary) -> float: return maxf(m.r, minf((1.8 + 1.6 * float(m.a)) * float(m.r), LONG)) if m.along != Vector3.ZERO else float(m.r)
func _span(m: Dictionary) -> Array: var h: Vector3 = Vector3.ONE * float(m.r) + (m.along as Vector3).abs() * (_far(m) - float(m.r)); return [Vector3i(((m.at - h - LO) / CELL).ceil()).clamp(Vector3i.ZERO, N - Vector3i.ONE), Vector3i(((m.at + h - LO) / CELL).floor()).clamp(Vector3i.ZERO, N - Vector3i.ONE)]
func _wipe(m: Dictionary) -> void:
	marks.erase(m); var s := _span(m); var lo: Vector3i = s[0]; var hi: Vector3i = s[1]
	for z in range(lo.z, hi.z + 1): sheets[z].fill_rect(Rect2i(lo.x, lo.y, hi.x - lo.x + 1, hi.y - lo.y + 1), Color(0.5, 0.5, 0.5, 0.0))
	for q in marks: _stamp(q, lo, hi)      # what lay beside it stays

func _stamp(m: Dictionary, from := Vector3i.ZERO, to := N) -> void:
	if m.glass: changed = true; return
	if sheets.is_empty():
		for z in N.z: var im := Image.create(N.x, N.y, false, Image.FORMAT_RGBA8); im.fill(Color(0.5, 0.5, 0.5, 0.0)); sheets.append(im); sides.append(im.duplicate())
	var r: float = m.r; var way: Vector3 = m.along; var far := _far(m); var span := _span(m); var lo: Vector3i = span[0].max(from); var hi: Vector3i = span[1].min(to); if lo.x > hi.x or lo.y > hi.y or lo.z > hi.z: return
	var c := Color(way.x * 0.5 + 0.5, way.y * 0.5 + 0.5, way.z * 0.5 + 0.5)
	var n: Vector3 = m.side; var e := Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5)
	if way.z < 0.0: c = Color(0.5 - way.x * 0.5, 0.5 - way.y * 0.5, 0.5 - way.z * 0.5)      # to and fro is the same scratch
	for z in range(lo.z, hi.z + 1):
		for y in range(lo.y, hi.y + 1):
			for x in range(lo.x, hi.x + 1):
				var d := LO + Vector3(x, y, z) * CELL - (m.at as Vector3); var u := d.dot(way); var k := sqrt((d.length_squared() - u * u) / (r * r) + u * u / (far * far)); if k >= 1.0: continue
				var a: float = float(m.a) * (1.0 - k * k * (3.0 - 2.0 * k)); if a <= sheets[z].get_pixel(x, y).a: continue
				c.a = a; sheets[z].set_pixel(x, y, c); sides[z].set_pixel(x, y, e)
	changed = true

## Where the metal gave way (29 Dec 2026): under the hardest blows, and as a shallow furrow under the hardest scrapes. The worst eight, as real hollows (look/ship_scars.gdshaderinc moves the skin itself): the harder the blow the wider and deeper, but never deeper than the room behind the skin allows, and it ends before the next stiff ring. [places + reach, way + depth (m), which way the hull looks + how the folds lie]
const AXLE := Vector4(1.8, -0.3, -0.36, 1.15); const LIP := 0.20; const LIP_IN := 0.042      # m: where an engine's axle lies, its front and its back; how near to an end a dent bends the whole lip, and how far at most
const DENTS := 8; const GIVES := 0.34; const STEEP := 0.30; const ROOM := 0.6      # how much paint must be gone before the metal gives way; depth of the worst dent in parts of its reach; how much of the room behind it may take
func dents() -> Array:
	var worst := marks.filter(func(m) -> bool: return not m.glass and float(m.a) > GIVES and m.side != Vector3.ZERO); worst.sort_custom(func(p, q) -> bool: return float(p.a) * float(p.r) > float(q.a) * float(q.r)); var at := PackedVector4Array(); var way := PackedVector4Array(); var out := PackedVector4Array()
	for i in mini(DENTS, worst.size()):
		var m: Dictionary = worst[i]; var w: Vector3 = m.along; var p: Vector3 = m.at; var dragged := w != Vector3.ZERO; var r := minf(float(m.r) * (0.45 if dragged else 0.72), maxf((m.room as Vector3).y * (0.5 if dragged else 0.85), 0.05)); var n: Vector3 = m.side; var lip: bool = (m.room as Vector3).z > 0.5
		at.append(Vector4(p.x, p.y, p.z, r)); way.append(Vector4(w.x, w.y, w.z, minf(STEEP * r * clampf((float(m.a) - GIVES) / (CRASH - GIVES), 0.12, 1.0) * (0.6 if dragged else 1.0), LIP_IN if lip else ROOM * (m.room as Vector3).x))); out.append(Vector4(n.x, n.y, n.z, fposmod(p.x * 37.0 + p.y * 53.0 + p.z * 71.0, TAU) * (0.0 if dragged else 1.0) + (10.0 if lip else 0.0)))
	return [at, way, out]

## What dragging leaves (2 Jan 2027; the catalogue: "a jagged tangle, like a stamped picture"): a few long gouges for each scrape. A rock that drags along knocks at a new place five times a second; what runs the same way on the same side of the hull is ONE scrape, however many places it has, and keeps the place where it
## first caught, so its gouges only grow longer while she drags on. The worst eight. [where it first caught + half its width (m), the way + how bad (0..1), which way the hull looks + its own number (0..1), from and to along the way (m)]
const GOUGES := 8; const BITES := 0.28      # how much paint must be gone before the rock's teeth go through it
func gouges() -> Array:
	var groups := []
	for m in marks:
		if m.glass or m.along == Vector3.ZERO or m.side == Vector3.ZERO or float(m.a) < BITES: continue
		var w: Vector3 = m.along; var n: Vector3 = m.side; w = w - n * w.dot(n); if w.length() < 0.2: continue
		w = w.normalized(); var far := _far(m); var held := false
		for q in groups:
			var d: Vector3 = (m.at as Vector3) - (q.at as Vector3); var u := d.dot(q.w); var aside := (d - (q.w as Vector3) * u); if absf(w.dot(q.w)) < 0.9 or n.dot(q.n) < 0.75 or absf(aside.dot((q.w as Vector3).cross(q.n))) > 0.6 * maxf(q.r, m.r) or absf(aside.dot(q.n)) > 0.22 or u - far > float(q.to) or u + far < float(q.from): continue
			q.from = minf(q.from, u - far); q.to = maxf(q.to, u + far); q.a = maxf(q.a, m.a); q.r = maxf(q.r, m.r); held = true; break
		if not held: groups.append({"at": m.at, "w": w, "n": n, "r": float(m.r), "a": float(m.a), "from": -far, "to": far})
	groups.sort_custom(func(p, q) -> bool: return float(p.a) * (float(p.to) - float(p.from)) > float(q.a) * (float(q.to) - float(q.from)))
	var at := PackedVector4Array(); var way := PackedVector4Array(); var out := PackedVector4Array(); var ends := PackedVector2Array()
	for i in mini(GOUGES, groups.size()):
		var q: Dictionary = groups[i]; var p: Vector3 = q.at; at.append(Vector4(p.x, p.y, p.z, q.r)); way.append(Vector4(q.w.x, q.w.y, q.w.z, q.a)); out.append(Vector4(q.n.x, q.n.y, q.n.z, fposmod(p.x * 3.7 + p.y * 5.3 + p.z * 7.1, 1.0))); ends.append(Vector2(q.from, q.to))
	return [at, way, out, ends]

## a new coat of paint
func clean() -> void:
	marks.clear(); fresh.clear(); changed = not sheets.is_empty()
	for im in sheets: im.fill(Color(0.5, 0.5, 0.5, 0.0))

## for the next place, and for a saved game: only the places, the box is drawn again from them
func told() -> Array: return marks.map(func(m) -> Array: return [m.at, m.along, m.r, m.a, m.side, m.room, m.glass])
func retold(a: Array) -> void: marks.clear(); sheets.clear(); sides.clear(); for q in a: var m := {"at": q[0], "along": q[1], "r": q[2], "a": q[3], "side": q[4] if q.size() > 4 else Vector3.ZERO, "room": q[5] if q.size() > 5 else Vector3(0.1, 1.0, 0.0), "glass": q[6] if q.size() > 6 else false}; marks.append(m); _stamp(m)
