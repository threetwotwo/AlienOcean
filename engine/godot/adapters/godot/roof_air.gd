## Air under a roof of rock 0.1.0 (bubble thread, 27 Dec 2026). What a diver's breath does in a cave: a bubble that meets the rock is pressed flat, slips along it up the slope, and the slopes lead to a few high
## places. There the air gathers in a pool: its underside is level, however rough the rock over it, so its outline is the rock's own; from below it is a mirror. When a pool stands as deep as the lip of its hollow
## the air spills over in big bubbles and goes on to the next, or out at an edge and up. The rock is not tight: a pool sinks back into it within minutes.
## Numbers: speed on a slope v = 2 sqrt(g a sin) (Dubois 2016, EPL 115 44001: 15 cm/s for 2.1 mm at 17 degrees); a breath at 20 m is 1.4 l and a pool as deep as the rock's own relief, about 2 cm over a hand's
## breadth, 10 over a metre (arXiv 2611.12895). A drawn bubble stands for SHARE times its own air, as our calm breath is some 40 ml of drawn bubbles.
## Bubbles gives it each bubble that will meet a roof (arrive) and ticks it. AO_ROOF_AIR=0: off, as before (it rests where it hit, then pops).
class_name RoofAir
extends Node3D
static var ON := OS.get_environment("AO_ROOF_AIR") != "0"
const LEAST := 0.0022    # m radius: smaller ones cling where they are, as before
const STEP := 0.22       # m of rock looked at in one go
const FLAT := 0.05       # sine of the slope under which nothing slips
const FASTEST := 0.36    # m/s
const LEGS := 70         # looks at the rock one bubble gets at most
const SHARE := 30.0
const RAYS := 32         # directions a pool's outline is felt in
const RIM := 64          # points its drawn outline has
const REACH := 1.8       # m
const THIN := 0.006      # m: air under rock lies at least as thick (its skin holds it so)
const DEEP := 0.16       # m
const SEEP := 0.00025    # m/s a pool sinks back into the rock
const NEAR := 12.0       # m
const RING_S := 2.2      # s (look/roof_air.gdshader draws a ring for 2)
const MOST := 10         # pools at one time
var bub: Bubbles
var due: Array = []      # [when, slot, its birth, rec or null, place, legs so far, radius, seed, way out]
var next := INF
var _tick := 0
var pools: Array = []    # of Pool

class Pool:
	var top := Vector3.ZERO; var deep := 0.0; var far := PackedFloat32Array(); var felt := -1.0; var over := 0.0; var lip := -1; var node: MeshInstance3D; var hits: Array = []; var area := 0.004; var at := Vector3.ZERO; var full := -1.0; var form := PackedFloat32Array(); var shown := PackedFloat32Array(); var turn := 0.0; var last := 0.0; var rings := true; var calm := false      # (calm: it is drawn in the form it has)

func _init(b: Bubbles) -> void: bub = b; top_level = true; name = "RoofAir"

func clear() -> void:
	for p: Pool in pools: p.node.queue_free()
	pools.clear(); due.clear(); next = INF

## a bubble is on its way to a roof: it meets it at that moment
func arrive(rec: Dictionary) -> void: _put([float(rec.t0) + float(rec.t_cap), rec.slot, rec.t0, rec, Vector3.ZERO, 0, float(rec.a_cap), rec.seed, false])

## kept in their order, the next one last (a breath has a hundred on their way, and one arrives at nearly every tick)
func _put(d: Array) -> void:
	var when: float = d[0]; var lo := 0; var hi := due.size()
	while lo < hi:
		var mid := (lo + hi) >> 1
		if due[mid][0] > when: lo = mid + 1
		else: hi = mid
	due.insert(lo, d); next = due[-1][0]

func step(dt: float, t: float) -> void:
	if t >= next:
		var now := []
		while not due.is_empty() and due[-1][0] <= t: now.append(due.pop_back())
		next = due[-1][0] if not due.is_empty() else INF
		for d in now:
			if absf(bub._rec_t0[d[1]] - d[2]) > 1e-4: continue      # its place was given away
			var at: Vector3 = d[4]
			if d[3] != null: at = Bubbles.BM.position(d[3], d[3].t_cap) + bub.drift_at(t) - (bub._xf[d[1]] as Transform3D).basis.y
			_on(d[1], at, d[0], d[5], d[6], d[7], d[8])
	_tick += 1
	for i in range(pools.size() - 1, -1, -1): _pool_step(pools[i], dt, t)

func _roof(p: Vector3, under := 0.30, over := 0.45) -> Dictionary: return bub.services.world.ray(p - Vector3(0, under, 0), p + Vector3(0, over, 0))

## where it goes from here: up the slope, into a pool, or out at the edge
func _on(slot: int, at: Vector3, when: float, legs: int, a: float, seed_: float, out: bool) -> void:
	if out: bub.end_slide(slot, when); bub.emit(at, Vector3(0, 0.12, 0), a * 1000.0, when, NAN, -1, "roof_edge"); return
	var pool := _pool_at(at)
	if pool != null: bub.end_slide(slot, when); _take(pool, a, at, when); return
	var h := _roof(at)
	if h.is_empty() or legs > LEGS: bub.end_slide(slot, when); bub.emit(at, Vector3.ZERO, a * 1000.0, when, NAN, -1, "roof_edge") if h.is_empty() else null; return
	var n: Vector3 = h.normal; var up := Vector3.UP - n * n.y; var s := up.length()
	if s < FLAT: bub.end_slide(slot, when); _gather(h.position, a, when); return
	var to := at + up / s * STEP; var q := _roof(to, 0.35, 0.60); var edge := q.is_empty()
	if not edge: to = (q.position as Vector3) - Vector3(0, a * 0.55, 0)
	if not edge and to.y < at.y + 0.004: bub.end_slide(slot, when); _gather(h.position, a, when); return      # over the top
	var close := pools.any(func(o: Pool) -> bool: return absf(o.top.x - at.x) < REACH + STEP and absf(o.top.z - at.z) < REACH + STEP and absf(o.top.y - at.y) < 1.0)
	for k in (3 if close else 0):      # a pool on the way takes it in
		var m := at.lerp(to, (k + 1) / 3.0)
		if not edge and _pool_at(m) != null: to = m; break
	var way := to - at; var l := way.length(); var v := clampf(2.0 * sqrt(9.81 * a * maxf(way.y / l, 0.02)), 0.05, FASTEST)
	bub.slide(slot, at, way / l * v, a, l / v, when, seed_); _put([when + l / v, slot, when, null, to, legs + 1, a, seed_, edge])

func _pool_at(p: Vector3) -> Pool:
	for q: Pool in pools:
		var up := p.y - q.top.y; if up > 0.4 or up < -0.4 or up <= -q.deep - 0.03: continue
		var d := Vector2(p.x - q.top.x, p.z - q.top.z); var l := d.length()
		if l < REACH and (l < 0.08 or l < q.form[posmod(roundi(atan2(d.y, d.x) / TAU * RIM), RIM)]): return q
	return null

## air that finds no way up from here: the pool of this hollow, or a new one at its highest point
## (The rock does not move: where a climb from each CELL ends is remembered. Felt afresh for every bubble, 32 to 112 rays each, it was two fifths of all that bubbles cost in a cave: 1 Jan 2027. A climb that comes to a known cell goes on from what is known, and every cell on its way is kept: 2 Jan)
const CELL := 0.05       # m
const KEPT := 3000
var _tops := {}          # cell -> [the highest place from there, whether the climb was done]
func _gather(p: Vector3, a: float, t: float) -> void:
	var cell := Vector3i((p / CELL).round()); var known = _tops.get(cell)
	var r := 0.12; var there := false; var way: Array[Vector3i] = [cell]
	if known != null: p = known[0]; there = known[1]
	for k in (14 if known == null else 0):
		var best := p
		for i in 8:
			var h := _roof(p + Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * r, 0.2, 0.3)
			if not h.is_empty() and h.position.y > best.y + 0.0005: best = h.position
		if best == p:
			r *= 0.5
			if r < 0.02: there = true; break
		p = best; var on := Vector3i((p / CELL).round()); var was = _tops.get(on)
		if was != null and was[1]: p = was[0]; there = true; break      # from here the way is known
		way.append(on)
	if known == null:
		if _tops.size() >= KEPT: _tops.clear()
		for c in (way if there else [cell]): _tops[c] = [p, there]      # (a climb cut short leads only from where it began: a cell that led to itself would send its bubble round for ever)
	if not there and _pool_at(p) == null:      # a long way up still: on it goes (a pool on a slope would run out at its lower side for ever)
		var at := p - Vector3(0, a * 0.55, 0); var slot := bub.slide(-1, at, Vector3.ZERO, a, 0.02, t, bub.rng.randf()); _put([t + 0.001, slot, t, null, at, 0, a, bub.rng.randf(), false]); return
	var pool := _pool_at(p)
	if pool == null:
		if pools.size() >= MOST:      # the thinnest gives way
			var thin: Pool = pools[0]
			for q: Pool in pools: if q.deep < thin.deep: thin = q
			_drop(thin)
		pool = Pool.new(); pool.top = p; pool.far.resize(RAYS); pool.far.fill(0.02); pool.form.resize(RIM); pool.form.fill(0.02); pool.shown = pool.form.duplicate(); pool.turn = bub.rng.randf() * TAU; pool.node = _sheet(); pools.append(pool)
	_take(pool, a, p, t)

func _take(q: Pool, a: float, p: Vector3, t: float) -> void:
	var v := 4.19 * a * a * a * SHARE; q.last = t
	if q.lip >= 0 and q.deep >= q.felt - 0.0005: q.over += v
	else: q.deep = minf(maxf(q.deep, THIN * 0.7) + v / maxf(q.area, 0.012), DEEP)
	q.rings = true; q.hits.push_front([p, t, clampf(a / 0.008, 0.3, 1.5)])
	if q.hits.size() > 4: q.hits.pop_back()

func _pool_step(q: Pool, dt: float, t: float) -> void:
	q.deep -= SEEP * dt
	if q.deep < THIN * 0.5: _drop(q); return
	if absf(q.deep - q.felt) > 0.003 and not (q.lip >= 0 and q.deep > q.felt): _feel(q)
	if q.lip >= 0:
		q.deep = minf(q.deep, q.felt); var a := 0.0125; var one := 4.19 * a * a * a * SHARE
		if q.over > one: q.over -= one; _spill(q, a, t)
	if _tick % 3 == 0 and not q.calm: _draw_form(q, 0.16)
	# its light and its rings: on every tick close by, on every fourth farther off (from there they are a glint). A ring is gone after RING_S: then there is nothing to hand over
	var fresh := not q.node.visible
	if not fresh and (_tick + q.get_instance_id()) % 4 != 0 and bub.girl != null and bub._prev_head.origin.distance_squared_to(q.top) > NEAR * NEAR: return
	var m := q.node.material_override as ShaderMaterial; var y := q.top.y - q.deep; var at := Vector3(q.top.x, y, q.top.z)
	if fresh or q.at.distance_squared_to(at) > 1e-8: q.at = at if fresh else q.at.lerp(at, 1.0 - exp(-dt * 6.0)); q.node.global_position = q.at; q.node.visible = true
	if fresh or q.rings:
		q.rings = false; var hits := PackedVector4Array(); for h in q.hits: hits.append(Vector4(h[0].x, h[0].z, t - h[1], h[2])); q.rings = q.rings or t - h[1] < RING_S
		while hits.size() < 4: hits.append(Vector4(0, 0, 99, 0))
		m.set_shader_parameter("hits", hits)
	m.set_shader_parameter("now", fposmod(t, 600.0)); var full := smoothstep(THIN * 0.5, THIN, q.deep) * smoothstep(0.006, 0.018, q.area)
	if fresh or absf(full - q.full) > 0.002: q.full = full; m.set_shader_parameter("full", full)

## the pool's outline at its level: how far it is to the rock on every side. Where there is none it runs over: that is its lip
func _feel(q: Pool) -> void:
	var from := q.top - Vector3(0, q.deep, 0); var far := PackedFloat32Array(); var lip := -1; var sum := 0.0
	for i in RAYS:
		var d := Vector3(cos(TAU * i / RAYS), 0, sin(TAU * i / RAYS)); var h: Dictionary = bub.services.world.ray(from, from + d * REACH); far.append(REACH if h.is_empty() else from.distance_to(h.position)); if h.is_empty(): lip = i
	if lip >= 0 and q.felt > 0.0 and q.deep > q.felt: q.lip = lip; return      # it keeps the outline it had
	if lip >= 0: for i in RAYS: far[i] = minf(far[i], 0.12)      # hardly a hollow at all: a small flat pool
	q.lip = lip; q.far = far; q.felt = q.deep; q.form = _round(far, q.turn); q.calm = false
	for i in RIM: sum += 0.5 * q.form[i] * q.form[(i + 1) % RIM] * sin(TAU / RIM)
	q.area = sum
	for o: Pool in pools:      # two that have grown into one another at one level are one: the wider keeps it
		if o == q or o.deep <= 0.0 or absf((o.top.y - o.deep) - (q.top.y - q.deep)) > 0.06: continue
		var big := q if q.area >= o.area else o; var small := o if big == q else q; var d := Vector2(small.top.x - big.top.x, small.top.z - big.top.z)
		if d.length() < big.form[posmod(roundi(atan2(d.y, d.x) / TAU * RIM), RIM)]:
			big.deep = minf(big.deep + small.deep * small.area / big.area, DEEP); small.deep = 0.0
			if small == q: return

## The outline as the water's skin leaves it: no spike into a crack, every corner round. Where the rock gives it none (a flat roof) it lies as an uneven puddle, not a disc
func _round(far: PackedFloat32Array, turn: float) -> PackedFloat32Array:
	var r := far.duplicate()
	for i in RAYS:
		var near := 0.0
		for k in range(-4, 5): near += far[posmod(i + k, RAYS)] / 9.0
		r[i] = minf(far[i], near * 1.3)
	var out := PackedFloat32Array(); out.resize(RIM)
	for i in RIM:
		var a := float(i) / RIM * RAYS; var sum := 0.0; var all := 0.0
		for k in range(-4, 5): var j := floori(a) + k; var w := exp(-pow((a - j) / 1.8, 2.0)); sum += w * r[posmod(j, RAYS)]; all += w
		var t := TAU * i / RIM + turn; out[i] = minf(sum / all, REACH) * (1.0 + 0.13 * sin(2.0 * t) + 0.07 * sin(3.0 * t + 1.7))
	return out

static var _round_it := PackedVector3Array(); static var _fan := PackedInt32Array()      # the same for every pool
## what is drawn follows its outline without a jump
func _draw_form(q: Pool, k: float) -> void:
	var off := 0.0
	for i in RIM: off = maxf(off, absf(q.form[i] - q.shown[i]))
	if off < 0.002 and q.node.mesh != null: q.calm = true; return
	if _round_it.is_empty(): for i in RIM: _round_it.append(Vector3(cos(TAU * i / RIM), 0, sin(TAU * i / RIM))); _fan.append_array([0, i + 1, (i + 1) % RIM + 1])
	var v := PackedVector3Array(); v.resize(RIM + 1); var uv := PackedVector2Array(); uv.resize(RIM + 1); var x := _fan; var mean := 0.0; var shown := q.shown; var form := q.form
	for i in RIM:
		var r := lerpf(shown[i], form[i], k); shown[i] = r; mean += r; v[i + 1] = _round_it[i] * r; uv[i + 1] = Vector2(1, r)
	q.shown = shown; uv[0].y = mean / RIM; var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = x
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); q.node.mesh = mesh

func _spill(q: Pool, a: float, t: float) -> void:
	var d := Vector3(cos(TAU * q.lip / RAYS), 0, sin(TAU * q.lip / RAYS)); var level := q.top.y - q.deep; var p := q.top + d * 0.1
	for k in range(2, 24):
		p = q.top + d * 0.08 * k; p.y = level - 0.01; var h := _roof(p, 0.2, 0.6)
		if h.is_empty(): bub.emit(p, d * 0.12, a * 1000.0, t, NAN, -1, "roof_spill"); return
		if h.position.y > level + 0.012 and k * 0.08 > q.far[q.lip]: break
	var slot := bub.slide(-1, p, Vector3.ZERO, a, 0.02, t, bub.rng.randf()); _put([t + 0.001, slot, t, null, p, 0, a, bub.rng.randf(), false])

func _drop(q: Pool) -> void: q.node.queue_free(); pools.erase(q)

func _sheet() -> MeshInstance3D:
	var n := MeshInstance3D.new(); var m := ShaderMaterial.new(); m.shader = load("res://look/roof_air.gdshader"); m.render_priority = 1; n.layers = 1 << 3; n.material_override = m; n.custom_aabb = AABB(Vector3(-REACH, -0.2, -REACH), Vector3(REACH, 0.2, REACH) * 2.0); n.visible = false; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(n); return n
