## A school fish for small pictures 0.3.0 (60 fps thread, 23 Dec 2026; small fish thread, 1 Jan 2027; 0.3.0 its few corners look the way the whole skin does, 2 Jan): about 110 or 250 triangles from the export's last level (about 690), for what sees the schools a few
## pixels long: the water's mirror (SeaMirror), the map of the soft shadows (MoverShade, 3 cm a pixel), and the eye itself (FishSchool FAR_PX, FarLife).
## It is the same skin with fewer folds: corners that share a place are one corner whatever coat they wear, edges are taken away where the form loses least (meshoptimizer, by way of SurfaceTool), and then each
## corner gets the coat back from the piece of it that the face lies in. 0.1.0 joined corners box by box: the skin tore (a hole by the eye, a white slit under the belly, a fin in shards), which a mirror does
## not show, but on the Mac a fish of 24 drawn pixels is 57 on the screen. Left out: the dark lining of mouth and gills (one single point of the map): at this size it is a black speck.
## It keeps its own place in the coat, its sway and its normal: the shader and the swim are the same.
extends RefCounted

const FEW := Vector2i(68, 42)        # triangles at most: the body, all fins together
const SOME := Vector2i(150, 100)
const LEAST := Vector2i(24, 9)        # under 14 pixels (adapters/godot/far_life.gd)
const SMALL := 0.06                  # of the body's skin: a piece of coat smaller than this is an eye
const OVER := 0.004                  # body lengths
const FLAT := 0.5
const BETTER := 0.1                 # an edge is turned when the worse of its two faces then looks this much (a cosine) more the way the skin looks
const OFF := 0.1                    # of its size a body may come out smaller; else it gets half as many triangles more (a cowfish's horns, which carry little of its form)

static var turns := true; static var shuts := true      # (for the test's planted faults: tests/test_far_mesh.gd)

static func of(m: ArrayMesh, tris := FEW) -> ArrayMesh:
	var all := []; for s in m.get_surface_count(): all.append(m.surface_get_arrays(s))
	var key := "far fish %d %d %s" % [hash(all), all[0][Mesh.ARRAY_VERTEX].size(), tris]; var plain := turns and shuts
	if not (plain and _had.has(key)): _had[key] = Kept.thing(key, ["res://fish/far_mesh.gd"], _make.bind(all, tris)) if plain else _make(all, tris)      # (10 to 30 ms each: once a species, and kept on disk)
	var out := ArrayMesh.new()
	for s in all.size():
		if _had[key][s].is_empty(): continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _had[key][s], [], {}, m.surface_get_format(s) & ~(Mesh.ARRAY_FORMAT_INDEX | (Mesh.ARRAY_FORMAT_INDEX - 1)))
		out.surface_set_material(out.get_surface_count() - 1, m.surface_get_material(s))
	return out

static var _had := {}
static func _make(all: Array, tris: Vector2i) -> Array:      # the surfaces once more, each with its few triangles (empty: nothing left of it)
	var body := 0; var most := -1.0; var share := 0
	for s in all.size(): var holds := _holds(all[s]); if holds > most: most = holds; body = s      # (not the one with most triangles: a Moorish idol's banner has more than the idol)
	for s in all.size(): if s != body: share += all[s][Mesh.ARRAY_INDEX].size()
	var now := _fewer(all[body], tris.x, false); var out := []
	for s in all.size():
		var few := now if s == body else _fewer(all[s], maxi(roundi(float(tris.y) * all[s][Mesh.ARRAY_INDEX].size() / share), 4), true)
		if s != body and not few.is_empty(): _seat(few, all[body], now)
		out.append(few)
	return out

## The dark lining of mouth, gills and eye sockets: every face of it wears the same small spot of the map, as no piece of skin does.
static func _lining(ix: PackedInt32Array, uv: PackedVector2Array) -> Dictionary:
	var spots := {}; var out := {}; if uv.is_empty(): return out
	for t in range(0, ix.size(), 3):
		var k := Vector2i(((uv[ix[t]] + uv[ix[t + 1]] + uv[ix[t + 2]]) * 1365.0).round()); if not spots.has(k): spots[k] = PackedInt32Array()
		spots[k].append(t)
	for k in spots: if spots[k].size() >= 6: for t in spots[k]: out[t] = true
	return out

static func _holds(a: Array) -> float:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var sum := 0.0
	for t in range(0, ix.size(), 3): sum += v[ix[t]].dot(v[ix[t + 1]].cross(v[ix[t + 2]]))
	return absf(sum)

static func _skin(p: PackedVector3Array, w: PackedInt32Array, tris: int) -> PackedInt32Array:
	var flat := PackedVector3Array(); for q in p: flat.append(q * Vector3(1, 1, FLAT))      # (weighed as seen from the side: a low back shows, a slimmer flank does not)
	var plain := []; plain.resize(Mesh.ARRAY_MAX); plain[Mesh.ARRAY_VERTEX] = flat; plain[Mesh.ARRAY_INDEX] = w; var tool := SurfaceTool.new(); tool.create_from_arrays(plain); var whole := _size(p, w); var less := w
	var off := OFF if tris > LEAST.x else 2.0 * OFF      # (a tenth of a fish of 14 pixels is less than one)
	for k in 4:
		if w.size() <= 3 * tris: return w
		less = tool.generate_lod(1e6, 3 * tris); if less.is_empty(): return w      # (the count decides; what matters least to the form goes first)
		var left := _size(p, less) / whole; if off > OFF: left.z += OFF      # (of a speck's width nobody sees much)
		if left[left.min_axis_index()] > 1.0 - off: break
		tris += maxi(8, tris / 2 if tris > 50 else 0)
	_reach(p, w, less, off)
	if turns: _turn(p, w, less)
	_fill_out(p, w, less)
	return less
## What still comes out shorter or lower than the fish (a cowfish of 24 triangles: the horns took them all, its tail and keel were gone): on each side the corner nearest to the lost end goes there.
static func _reach(p: PackedVector3Array, w: PackedInt32Array, less: PackedInt32Array, off: float) -> void:
	for axis in 2:
		if _size(p, less)[axis] > (1.0 - off) * _size(p, w)[axis]: continue
		for way: float in [-1.0, 1.0]: for side: float in [-1.0, 1.0]:
			var end := -1; var far := -1e9; var near := -1; var gap := 1e9
			for q in w: if p[q].z * side >= -1e-4 and p[q][axis] * way > far: far = p[q][axis] * way; end = q
			if end < 0 or less.has(end): continue
			for q in less: if p[q].z * side >= -1e-4 and p[q].distance_squared_to(p[end]) < gap: gap = p[q].distance_squared_to(p[end]); near = q
			if near < 0: continue
			for k in less.size(): if less[k] == near: less[k] = end
## An edge may cut across a fold of the skin (under the belly: a thin face that hangs there and looks sideways, which the sun made a white line). Of the two ways to lay the edge between four corners
## the one stays whose faces look the way the whole skin looks at those corners.
static func _turn(p: PackedVector3Array, w: PackedInt32Array, less: PackedInt32Array) -> int:
	var n := {}; var turned := 0
	for t in range(0, w.size(), 3):
		var f := (p[w[t + 1]] - p[w[t]]).cross(p[w[t + 2]] - p[w[t]])
		for c in 3: n[w[t + c]] = n.get(w[t + c], Vector3.ZERO) + f
	for j in n: n[j] = n[j].normalized()
	var fits := func(a: int, b: int, c: int) -> float: var f := (p[b] - p[a]).cross(p[c] - p[a]); return f.normalized().dot((n[a] + n[b] + n[c]).normalized()) if f.length() > 1e-7 else -1.0
	for turn in 6:
		var at := {}; var had := {}; var now := 0
		for t in range(0, less.size(), 3): for c in 3: at[Vector2i(less[t + c], less[t + (c + 1) % 3])] = Vector2i(t, less[t + (c + 2) % 3])
		for e: Vector2i in at:
			var o := Vector2i(e.y, e.x); if e.x > e.y or not at.has(o): continue
			var l: Vector2i = at[e]; var r: Vector2i = at[o]; if had.has(l.x) or had.has(r.x) or l.y == r.y or at.has(Vector2i(l.y, r.y)) or at.has(Vector2i(r.y, l.y)): continue
			if minf(fits.call(l.y, e.x, r.y), fits.call(r.y, e.y, l.y)) < minf(fits.call(e.x, e.y, l.y), fits.call(e.y, e.x, r.y)) + BETTER: continue
			less[l.x] = l.y; less[l.x + 1] = e.x; less[l.x + 2] = r.y; less[r.x] = r.y; less[r.x + 1] = e.y; less[r.x + 2] = l.y; had[l.x] = true; had[r.x] = true; now += 1
		turned += now; if now == 0: break
	return turned
## Flat faces between corners that lie on the skin cut everything round away: the corners go out until the body holds as much as before. Else the fins' dark roots come out of the back and the belly parts from its fins.
static func _fill_out(p: PackedVector3Array, w: PackedInt32Array, less: PackedInt32Array) -> void:
	var out := {}; var skin := 0.0; var lost := 0.0
	for t in range(0, w.size(), 3): lost += p[w[t]].dot(p[w[t + 1]].cross(p[w[t + 2]]))
	for t in range(0, less.size(), 3):
		var n := (p[less[t + 1]] - p[less[t]]).cross(p[less[t + 2]] - p[less[t]]); skin += n.length(); lost -= p[less[t]].dot(p[less[t + 1]].cross(p[less[t + 2]]))
		for c in 3: out[less[t + c]] = out.get(less[t + c], Vector3.ZERO) + n
	var far := lost / (3.0 * maxf(skin, 1e-9))      # (twice the area times the way, over six times what it holds)
	for q in out: p[q] += out[q].normalized() * far
## The open mouth, the gill slits and the eye sockets are closed (their dark inside is gone). Else half the triangles go to the lips, whose edge the simplifier may not touch.
static func _shut(p: PackedVector3Array, w: PackedInt32Array) -> PackedInt32Array:
	if not shuts: return w
	for ring: Array in _rings(w): var lid := _fill(p, ring); for k in range(lid.size() - 1, -1, -1): w.append(lid[k])
	return w
## Every ring of open edges once (where two meet in one corner, each is its own).
static func _rings(w: PackedInt32Array) -> Array:
	var next := {}; var twin := {}; var out := []
	for t in range(0, w.size(), 3): for c in 3: twin[Vector2i(w[t + c], w[t + (c + 1) % 3])] = true
	for e: Vector2i in twin:
		if twin.has(Vector2i(e.y, e.x)): continue
		if not next.has(e.x): next[e.x] = []
		next[e.x].append(e.y)
	while not next.is_empty():
		var i: int = next.keys()[0]; var way := [i]
		while next.has(i):
			var j: int = next[i].pop_back(); if next[i].is_empty(): next.erase(i)
			var back := way.find(j); if back >= 0: if way.size() - back >= 3: out.append(way.slice(back))
			if back >= 0: way.resize(back + 1)
			else: way.append(j)
			i = j
	return out
## A ring of corners filled with triangles, which go round the way the ring does.
static func _fill(p: PackedVector3Array, ring: Array) -> PackedInt32Array:
	var out := PackedInt32Array(); var n := Vector3.ZERO; var mid := p[ring[0]]; for k in ring.size(): n += (p[ring[k]] - mid).cross(p[ring[(k + 1) % ring.size()]] - mid)
	if n.length() < 1e-9: return out
	n = n.normalized(); var e := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized(); var f := n.cross(e); var flat := PackedVector2Array(); for j in ring: flat.append(Vector2((p[j] - mid).dot(e), (p[j] - mid).dot(f)) * 100.0)
	for j in Geometry2D.triangulate_polygon(flat): out.append(ring[j])
	if out.is_empty(): for k in range(1, ring.size() - 1): out.append_array(PackedInt32Array([ring[0], ring[k], ring[k + 1]]))      # (a ring that crosses itself seen flat: lips)
	return out
static func _size(p: PackedVector3Array, w: PackedInt32Array) -> Vector3:
	var b := AABB(p[w[0]], Vector3.ZERO); for j in w: b = b.expand(p[j])
	return b.size.max(Vector3.ONE * 1e-4)

## A fin is a sheet: its outline with the corners taken out that it can best do without (the smallest corner of all fins first), filled anew. (meshoptimizer never touches an open edge, and a fin is little else.)
static func _fin_sheets(p: PackedVector3Array, w: PackedInt32Array, tris: int) -> PackedInt32Array:
	var out := PackedInt32Array(); var rings := _rings(w); var count := 0; for r: Array in rings: count += r.size() - 2
	var small := func(r: Array, k: int) -> float: return (p[r[k]] - p[r[k - 1]]).cross(p[r[(k + 1) % r.size()]] - p[r[k]]).length() if r.size() > 3 else 1e9
	var worth := rings.map(func(r): return range(r.size()).map(func(k): return small.call(r, k)))
	while count > tris:
		var least := 1e8; var at := Vector2i(-1, 0)
		for q in rings.size(): for k in rings[q].size(): if worth[q][k] < least: least = worth[q][k]; at = Vector2i(q, k)
		if at.x < 0: break
		var r: Array = rings[at.x]; r.remove_at(at.y); worth[at.x].remove_at(at.y); count -= 1
		for k in [posmod(at.y - 1, r.size()), at.y % r.size()]: worth[at.x][k] = small.call(r, k)
	for r: Array in rings: out.append_array(_fill(p, r))
	return out if not out.is_empty() else w

## A fin's foot goes with the skin it stands on, and a little under it: where the simple back runs lower than the real one the fin hung over the fish with water between them.
const FOOT := 0.02; const UNDER := 0.02      # body lengths
static func _seat(fin: Array, skin: Array, now: Array) -> void:
	var v: PackedVector3Array = fin[Mesh.ARRAY_VERTEX]
	for j in v.size():
		var q := v[j]; var mid := absf(q.z) < 0.012; var way := Vector3.UP if mid else Vector3.BACK * signf(q.z); var from := Vector3(q.x, 0.0, 0.0015) if mid else Vector3(q.x, q.y, 0.0); var high := q.dot(way)
		if mid and high < _out(skin, from, way) - 0.5 * (_out(skin, from, way) + _out(skin, from, -way)): way = -way; high = -high      # (over the fish's middle there, or under it)
		var was := _out(skin, from, way); var is_ := _out(now, from, way)
		if was > -1.0 and is_ > -1.0 and high < was + FOOT: v[j] = q + way * (minf(high, was) + is_ - was - UNDER - high)
	fin[Mesh.ARRAY_VERTEX] = v
## How far out along a way the skin lies from a place on the fish's middle plane (-9: none there)
static func _out(a: Array, from: Vector3, way: Vector3) -> float:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var far := -9.0
	for t in range(0, ix.size(), 3):
		var hit = Geometry3D.ray_intersects_triangle(from - way, way, v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]); if hit != null: far = maxf(far, (hit as Vector3).dot(way))
	return far

static func _root(p: PackedInt32Array, j: int) -> int:
	while p[j] != j: p[j] = p[p[j]]; j = p[j]
	return j

static func _fewer(a: Array, tris: int, fins: bool) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var place := {}; var at := PackedInt32Array(); var p := PackedVector3Array(); var wears := []      # every corner's place, and who stands there
	var patch := PackedInt32Array(); var same := {}
	for j in v.size():
		var k := Vector3i((v[j] * 8192.0).round()); var q: int = place.get(k, -1)
		if q < 0: q = p.size(); place[k] = q; p.append(v[j]); wears.append(PackedInt32Array())
		at.append(q); wears[q].append(j); var k2 := [q, Vector2i((uv[j] * 4096.0).round()) if not uv.is_empty() else Vector2i.ZERO]; patch.append(same.get(k2, j)); if not same.has(k2): same[k2] = j
	var w := PackedInt32Array(); var had := {}; var lined := _lining(ix, uv); var whole := 0.0; var covers := {}
	for t in range(0, ix.size(), 3):
		if lined.has(t): continue
		for c in 2: patch[_root(patch, ix[t + c])] = _root(patch, ix[t + c + 1])
	for t in range(0, ix.size(), 3):
		if lined.has(t): continue
		var k := _root(patch, ix[t]); var large := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length(); covers[k] = covers.get(k, 0.0) + large; whole += large
	var eyes := {}
	for t in range(0, ix.size(), 3):
		if lined.has(t): continue
		var q := [at[ix[t]], at[ix[t + 1]], at[ix[t + 2]]]; if q[0] == q[1] or q[1] == q[2] or q[0] == q[2]: continue
		var k := q.duplicate(); k.sort(); if had.has(k): continue      # (a fin's two faces are one sheet: its skin is drawn from both sides)
		had[k] = true; var piece := _root(patch, ix[t])
		if not fins and covers[piece] < SMALL * whole:
			if not eyes.has(piece): eyes[piece] = PackedInt32Array()
			eyes[piece].append_array(PackedInt32Array(q))
		else: w.append_array(PackedInt32Array(q))
	if w.is_empty(): return []
	var main := AABB(p[w[0]], Vector3.ZERO); for q in w: main = main.expand(p[q])
	for k in eyes.keys():      # a small piece that stands out of the rest is the tip of a horn, not an eye (a cowfish's horns were cut short by it until 1 Jan 2027)
		var all_ := main; for q in eyes[k]: all_ = all_.expand(p[q])
		if (all_.size - main.size)[(all_.size - main.size).max_axis_index()] > 0.02 * main.size.x: w.append_array(eyes[k]); eyes.erase(k)
	var on := PackedInt32Array()      # the eyes, each a plain round plate, a hair's breadth off the head that is closed under it
	for k in eyes:
		var e := _fin_sheets(p, eyes[k], clampi(tris / 25, 4, 6)); var n := Vector3.ZERO; for t in range(0, e.size(), 3): n += (p[e[t + 2]] - p[e[t]]).cross(p[e[t + 1]] - p[e[t]])
		var new_at := {}
		for q in e:
			if not new_at.has(q): new_at[q] = p.size(); p.append(p[q] + n.normalized() * OVER); wears.append(wears[q])
			on.append(new_at[q])
	if not fins: w = _skin(p, _shut(p, w), tris - on.size() / 3); w.append_array(on)
	elif w.size() > 3 * tris: w = _fin_sheets(p, w, tris)
	# the coat: the piece that most of a face's corners wear; a corner that has none of it takes that piece's nearest
	var new := {}; var from := PackedInt32Array(); var stand := PackedInt32Array(); var idx := PackedInt32Array(); var skin := 0
	var nrm: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var last := w.size() - on.size()
	for t in range(0, w.size(), 3):
		var votes := {}; var best := -1; var way := (p[w[t + 2]] - p[w[t]]).cross(p[w[t + 1]] - p[w[t]]); var large := way.length(); way = way.normalized()
		for c in 3:
			var mine := {}; for j in wears[w[t + c]]: if covers.has(_root(patch, j)): mine[_root(patch, j)] = true
			for k in mine:
				if (eyes.has(k)) != (t >= last): continue
				votes[k] = votes.get(k, 0) + 1; if best < 0 or votes[k] > votes[best] or votes[k] == votes[best] and covers[k] > covers[best]: best = k
		if best < 0: continue
		var mean := Vector3.ZERO
		for c in 3:
			var q := w[t + c]; var who := -1; for j in wears[q]: if _root(patch, j) == best: who = j; break
			if who < 0:
				var near := 1e9; for j in v.size(): if _root(patch, j) == best and v[j].distance_squared_to(p[q]) < near: near = v[j].distance_squared_to(p[q]); who = j
			var k := Vector3i(q, who, 0 if fins else signi(roundi(way.z)) if absf(way.z) > 0.5 else 2 * signi(roundi(2.0 * way.y))); if not new.has(k): new[k] = from.size(); from.append(who); stand.append(q)
			idx.append(new[k]); mean += nrm[who] / 3.0
		# (where the gill cover lies over the body the skin goes back under itself, and what is left of that fold may lie on top, its inside out: it is drawn from both sides, so it takes the side its corners look to)
		if not fins and way.dot(mean) < 0.0: way = -way; var l := idx.size() - 1; var x := idx[l]; idx[l] = idx[l - 1]; idx[l - 1] = x
		if t < last: skin = idx.size()
	var b := []; b.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX: continue
		var wide: int = a[k].size() / v.size(); var o = a[k].duplicate(); o.resize(from.size() * wide)
		for i in from.size(): for c in wide: o[i * wide + c] = a[k][from[i] * wide + c]
		b[k] = o
	for i in from.size():
		b[Mesh.ARRAY_VERTEX][i] = p[stand[i]]
		if not fins: b[Mesh.ARRAY_NORMAL][i] = nrm[from[i]]
	if not fins: b[Mesh.ARRAY_NORMAL] = _looks(b[Mesh.ARRAY_VERTEX], b[Mesh.ARRAY_NORMAL], idx, skin, v, nrm, ix, lined)
	b[Mesh.ARRAY_INDEX] = idx
	return b

## The way the few corners look, so that every point of the large faces between them looks the way the real skin does there (least squares over seven points of each face). A corner's own way is that of one
## point: at the keel straight down, and the lower flank shone white with the sand's light (1 Jan 2027); on the widest line of a trevally a quarter too far up, and its bright stripe lay along its middle (2 Jan).
const POINTS: Array[Vector3] = [Vector3(0.34, 0.33, 0.33), Vector3(0.8, 0.1, 0.1), Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.1, 0.8), Vector3(0.45, 0.45, 0.1), Vector3(0.1, 0.45, 0.45), Vector3(0.45, 0.1, 0.45)]
const NEAR := 0.02                   # body lengths: how far round a point the real skin is asked
static func _looks(p: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, skin: int, v: PackedVector3Array, nrm: PackedVector3Array, ix: PackedInt32Array, lined: Dictionary) -> PackedVector3Array:
	var cells := {}; var mid := PackedVector3Array(); var way_ := PackedVector3Array()      # the real skin: the middle of each of its faces, and the way that looks, as long as the face is large
	for t in range(0, ix.size(), 3):
		if lined.has(t): continue
		var a := v[ix[t]]; var b := v[ix[t + 1]]; var c := v[ix[t + 2]]; var k := floori((a.x + b.x + c.x) / 3.0 / NEAR); if not cells.has(k): cells[k] = PackedInt32Array()
		cells[k].append(mid.size()); mid.append((a + b + c) / 3.0); way_.append((nrm[ix[t]] + nrm[ix[t + 1]] + nrm[ix[t + 2]]).normalized() * (b - a).cross(c - a).length())
	var want := PackedVector3Array(); var large := PackedFloat32Array()
	for t in range(0, skin, 3):
		var a := p[idx[t]]; var b := p[idx[t + 1]]; var c := p[idx[t + 2]]; var way := (c - a).cross(b - a); large.append(way.length()); way = way.normalized(); if way.dot(n[idx[t]] + n[idx[t + 1]] + n[idx[t + 2]]) < 0.0: way = -way
		for w in POINTS:
			var q := a * w.x + b * w.y + c * w.z; var sum := Vector3.ZERO; var at := floori(q.x / NEAR)
			for k in range(at - 2, at + 3):
				if not cells.has(k): continue
				for j: int in cells[k]: if way_[j].dot(way) > 0.4 * way_[j].length(): sum += way_[j] * exp(-mid[j].distance_squared_to(q) / (NEAR * NEAR))
			want.append(sum.normalized() if sum.length() > 1e-12 else way)
	for turn in 16:
		var off := PackedVector3Array(); off.resize(n.size()); var all := PackedFloat32Array(); all.resize(n.size())
		for t in range(0, skin, 3):
			for s in 7:
				var w := POINTS[s]; var e := want[t / 3 * 7 + s] - (n[idx[t]] * w.x + n[idx[t + 1]] * w.y + n[idx[t + 2]] * w.z)
				for c in 3: var g := w[c] * large[t / 3]; off[idx[t + c]] += e * g; all[idx[t + c]] += g
		for i in n.size(): if all[i] > 0.0: n[i] += off[i] / all[i]
	for i in n.size(): n[i] = n[i].normalized()
	return n
