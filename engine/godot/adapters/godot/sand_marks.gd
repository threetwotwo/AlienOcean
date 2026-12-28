## Sand marks 0.1.0 (28 Dec 2026, sand thread; Gary: "Good time to revisit unreal era plan of having good sand simulation"): sand that gives, heaps, runs out and heals where it is touched.
## The Unreal era's sand lab again (project files plans/better_sand/DESIGN.md, seabed/held/sand_lab_v31.py): one field for whoever touches the sand, which stores only the difference from the
## floor as it was grown. Two verbs so far, both of which give back what they take:
##   press(who, p, r, sink, floor_y)   something round lies on the sand or is drawn through it: hand, foot, knee, a crab's toe, a hull
##   blow(p, dir, r, pit, lifted)      water digs a pit and lifts sand that comes down again: a jet, a feeding strike, a landing
## The sand is worked out in tiles of 0.6 m that stand still in the world (look/sand_marks_step.gdshader); 32 at most, the oldest is smoothed away for a new one. What is drawn is
## a fine piece of ground 0.3 m wide wherever something was touched (look/sand_marks.gdshaderinc says why the floor needs no hole). Untouched sand: nothing worked out, nothing drawn.
## In the game since 28 Dec 2026 (Gary's card: "Yes, put it in"); AO_SAND_MARKS=0 = off, for a speed test. Use: join(floor mesh, its material) for each sand; prepare() while the place loads; tick(dt) once a tick.
class_name SandMarks
extends Node3D

static var FACES := bool(ProjectSettings.get_setting("physics/jolt_physics_3d/queries/enable_ray_cast_face_index", false))
static var ON := OS.get_environment("AO_SAND_MARKS") != "0"
const ATLAS := Vector2i(2048, 1024); const COLS := 8; const ROWS := 4; const TILE := 256; const GUTTER := 8; const CELL := 0.0025; const REST := 32; const REST_M := 0.0375      # look/sand_marks_layout.gdshaderinc
const TILE_M := 0.6; const BLOCK := 0.3; const SLOTS := 32; const MOST := 32
const AWAKE_S := 2.5         # s after the last touch until the sand lies still
const BEAT_S := 0.5          # s between two steps of healing
const LIFE_S := 720.0        # s after the last touch: then nothing is left to see
const GO_S := 3.0            # s a tile takes to be smoothed away
const RAYS := 24             # floor samples a tick at most (under a quarter of a millisecond)
const NEAR_M := 1.6          # m: nearer blocks are drawn at 6 mm, the others at 19
const SPREAD_M := 0.06      # m round all that was touched in a tile that is worked out with it: as far as pushed sand and a slumping rim get
const REACH := 0.07          # m round a touch that is drawn with it
const FAR_M := 14.0          # m: not drawn beyond, nor touched

var tiles := {}              # Vector2i -> {slot, at, seen, stamps, beat, fresh, amount, going, blocks, seat}
var grounds := {}            # collider id -> [mesh instance, its corners' numbers, arrays, where it stands]
var touching := {}           # who presses -> {p, deep, t}
var touches := 0             # since the start; the tests and the lab ask
var cells := 0               # cells worked out since the start: what it costs
var steps := 0               # passes drawn since the start
var _free: Array = range(SLOTS)
var _t := 0.0; var _vp: Array[RID] = []; var _items := []; var _mats := []; var _keep := []
var _noise: ImageTexture; var _rest: Image; var _paint: Image; var _rest_tex: ImageTexture; var _paint_tex: ImageTexture; var _rest_new := false
var _mm: Array[MultiMeshInstance3D] = []; var _mat: ShaderMaterial = null; var _look: ShaderMaterial = null
var _q := PhysicsRayQueryParameters3D.new(); var _laid := true; var _beats := 0; var _due := 0.0; var _pulse := 0.0

func _init() -> void:
	name = "SandMarks"; top_level = true
	_rest = Image.create_empty(REST * COLS, REST * ROWS, false, Image.FORMAT_RGBAF); _paint = Image.create_empty(REST * COLS, REST * ROWS, false, Image.FORMAT_RGBA8)
	_rest_tex = ImageTexture.create_from_image(_rest); _paint_tex = ImageTexture.create_from_image(_paint)
	var rs := RenderingServer; var sh := load("res://look/sand_marks_step.gdshader") as Shader; _keep.append(sh)
	var dice := RandomNumberGenerator.new(); dice.seed = 28; var nz := Image.create_empty(64, 64, false, Image.FORMAT_R8)
	for i in 4096: nz.set_pixel(i % 64, i / 64, Color(dice.randf(), 0, 0))
	_noise = ImageTexture.create_from_image(nz)
	for k in 2:
		var vp := rs.viewport_create(); rs.viewport_set_size(vp, ATLAS.x, ATLAS.y); rs.viewport_set_disable_3d(vp, true); rs.viewport_set_use_hdr_2d(vp, true); rs.viewport_set_transparent_background(vp, true)
		rs.viewport_set_clear_mode(vp, RenderingServer.VIEWPORT_CLEAR_NEVER); rs.viewport_set_update_mode(vp, RenderingServer.VIEWPORT_UPDATE_DISABLED); rs.viewport_set_active(vp, true)
		_vp.append(vp)
	for k in 2:
		var canvas := rs.canvas_create(); rs.viewport_attach_canvas(_vp[k], canvas); _keep.append(canvas); var its := []; var ms := []
		for s in SLOTS:
			var it := rs.canvas_item_create(); var m := rs.material_create(); var c := Vector2i(s % COLS, s / COLS) * TILE
			rs.canvas_item_set_parent(it, canvas); rs.material_set_shader(m, sh.get_rid()); rs.canvas_item_set_material(it, m); rs.canvas_item_add_rect(it, Rect2(c, Vector2(TILE, TILE)), Color.WHITE); rs.canvas_item_set_visible(it, false)
			rs.material_set_param(m, "was", rs.viewport_get_texture(_vp[1 - k])); rs.material_set_param(m, "corner", c); rs.material_set_param(m, "noise", _noise.get_rid()); its.append(it); ms.append(m)
		_items.append(its); _mats.append(ms)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for k in 2:
		for s in SLOTS: RenderingServer.free_rid(_items[k][s]); RenderingServer.free_rid(_mats[k][s])
	for c in _keep: if c is RID: RenderingServer.free_rid(c)
	for v in _vp: RenderingServer.free_rid(v)

func _enter_tree() -> void:      # the first of the two is drawn first: it reads what the second drew a picture ago
	for v in _vp: RenderingServer.viewport_set_parent_viewport(v, get_viewport().get_viewport_rid())

## A sand that can be marked: its mesh, which its collider must follow triangle by triangle, and the ground material it wears. One look for all: the first that comes
func join(mi: MeshInstance3D, look: ShaderMaterial) -> void:
	if _look == null: _look = look; _dress()
	for b in mi.get_children(): if b is CollisionObject3D: grounds[b.get_instance_id()] = [mi, null, null, Transform3D.IDENTITY]

func _dress() -> void:
	var sh := Shader.new(); sh.code = _look.shader.code.replace("shader_type spatial;\n", "shader_type spatial;\n#define SAND_MARKS\n#define WS_SAND_ONLY\n"); _mat = _look.duplicate(); _mat.shader = sh; _tell()
	for n in [48, 16]:
		var pm := PlaneMesh.new(); pm.size = Vector2(BLOCK, BLOCK); pm.subdivide_width = n - 1; pm.subdivide_depth = n - 1; pm.center_offset = Vector3(BLOCK, 0, BLOCK) * 0.5
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = pm; mm.instance_count = SLOTS * 4; mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = _mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); mi.visible = false; add_child(mi); _mm.append(mi)      # the eye's alone: the maps and the mirror keep the floor

func _tell() -> void:
	_mat.set_shader_parameter("sm_rest", _rest_tex); _mat.set_shader_parameter("sm_paint", _paint_tex)
	RenderingServer.material_set_param(_mat.get_rid(), "sm_marks", RenderingServer.viewport_get_texture(_vp[1]))

## What the ground was told since (its light, its bake) is told to the marks too
func same() -> void:
	if _look == null: return
	for u in _look.shader.get_shader_uniform_list():
		var v = _look.get_shader_parameter(u.name)
		if _mat.get_shader_parameter(u.name) != v: _mat.set_shader_parameter(u.name, v)
	_tell()

# ---- the floor under a touch ----
func _learn(g: Array) -> void: var a: Array = (g[0].get_meta("whole", g[0].mesh) as Mesh).surface_get_arrays(0); g[1] = a[Mesh.ARRAY_INDEX]; g[2] = a; g[3] = g[0].global_transform
## [y, normal, paint] of the sand at x z, or [] where the first thing below `from` is no sand
func floor_at(x: float, z: float, from: float, deep := 1.5) -> Array:
	_q.from = Vector3(x, from, z); _q.to = Vector3(x, from - deep, z); _q.collision_mask = 1
	var h := get_world_3d().direct_space_state.intersect_ray(_q)
	if h.is_empty() or not grounds.has(h.collider_id): return []
	var g: Array = grounds[h.collider_id]
	var f: int = h.face_index      # (-1 unless the project asks Jolt for it, physics/jolt_physics_3d/queries/enable_ray_cast_face_index: then the flat height and slope, no paint; _ridges makes the slope smooth)
	if f < 0: return [h.position.y, h.normal, Color.WHITE]
	if g[1] == null: _learn(g)
	if g[1] == null or f * 3 + 2 >= g[1].size(): return [h.position.y, h.normal, Color.WHITE]
	var i: int = g[1][f * 3]; var j: int = g[1][f * 3 + 1]; var k: int = g[1][f * 3 + 2]; var v: PackedVector3Array = g[2][Mesh.ARRAY_VERTEX]; var n: PackedVector3Array = g[2][Mesh.ARRAY_NORMAL]
	var xf: Transform3D = g[3]; var b := Geometry3D.get_triangle_barycentric_coords(xf.affine_inverse() * (h.position as Vector3), v[i], v[j], v[k]); var c := Color.WHITE
	if g[2][Mesh.ARRAY_COLOR] != null: var cs: PackedColorArray = g[2][Mesh.ARRAY_COLOR]; c = cs[i] * b.x + cs[j] * b.y + cs[k] * b.z
	return [h.position.y, (xf.basis * (n[i] * b.x + n[j] * b.y + n[k] * b.z)).normalized(), c]

## Samples the floor under the blocks that wait for it, some each tick
func _seat() -> void:
	var left := RAYS
	for key: Vector2i in tiles:
		var tl: Dictionary = tiles[key]
		while left > 0 and not tl.seat.is_empty():
			var i: Vector2i = tl.seat[-1]; tl.seat.pop_back()
			if tl.done.has(i): continue
			left -= 1; var o := Vector2i(tl.slot % COLS, tl.slot / COLS) * REST + i; var w: Vector2 = tl.at + Vector2(i) * REST_M
			var f := floor_at(w.x, w.y, tl.y + 0.35)
			tl.done[i] = NAN if f.is_empty() else f[0]
			if f.is_empty(): _rest.set_pixelv(o, Color(tl.y, 0, 0, 0))
			else: _rest.set_pixelv(o, Color(f[0], f[1].x, f[1].z, 1.0)); _paint.set_pixelv(o, f[2])
			_rest_new = true
		if tl.seat.is_empty() and not tl.wait.is_empty(): _ridges(tl); for b in tl.wait: tl.blocks[b] = true
		if tl.seat.is_empty() and not tl.wait.is_empty(): tl.wait.clear(); _laid = false
	if _rest_new: _rest_new = false; _rest_tex.update(_rest); _paint_tex.update(_paint)

## Where the floor's own triangles meet in a ridge or a dip, a straight line between two looks runs under it or over it, and the piece would show there as a thin line along each such edge. So it is raised or let down by what it lacks
func _ridges(tl: Dictionary) -> void:
	var base := Vector2i(tl.slot % COLS, tl.slot / COLS) * REST
	for i: Vector2i in tl.done:
		var h: float = tl.done[i]; if is_nan(h): continue
		var up := 0.0; var c := _rest.get_pixelv(base + i); var n := Vector3(c.g, sqrt(maxf(1.0 - c.g * c.g - c.b * c.b, 0.01)), c.b); var dip := Vector2(-n.x, -n.z) / n.y
		for k in 2:
			var e := Vector2i(1 - k, k); var a: float = tl.done.get(i + e, NAN); var b: float = tl.done.get(i - e, NAN)
			if not is_nan(a + b): up += h - 0.5 * (a + b); if not FACES: dip[k] = (a - b) / (2.0 * REST_M)
		n = Vector3(-dip.x, 1.0, -dip.y).normalized(); _rest.set_pixelv(base + i, Color(h + clampf(up, -0.004, 0.004), n.x, n.z, c.a))
	_rest_new = true

## The floor under a hand that comes near is looked up before it lands
func near(p: Vector3, y: float, r := 0.0) -> void: _open(Vector2(p.x, p.z), r + REACH, y)

func _open(p: Vector2, r: float, y: float, sharp := false) -> Array:
	var out := []; var g := GUTTER * CELL; var lo := ((p - Vector2.ONE * (r + g)) / TILE_M).floor(); var hi := ((p + Vector2.ONE * (r + g)) / TILE_M).floor()
	for i in range(int(lo.x), int(hi.x) + 1):
		for j in range(int(lo.y), int(hi.y) + 1):
			var key := Vector2i(i, j); var tl = tiles.get(key)
			if tl == null:
				tl = _tile(key, y)
				if tl == null: continue
			out.append(tl); var q: Vector2 = p - tl.at
			for a in 2:
				for b in 2:
					var bl := Vector2i(a, b)
					if tl.blocks.has(bl) or tl.wait.has(bl) or Rect2(Vector2(bl) * BLOCK, Vector2.ONE * BLOCK).grow(r).has_point(q) == false: continue
					tl.wait[bl] = true; for m in range(b * 8, b * 8 + 9): for n in range(a * 8, a * 8 + 9): tl.seat.append(Vector2i(n, m))
	return out

func _tile(key: Vector2i, y: float):
	if _free.is_empty():      # the one that was touched longest ago makes room
		var old = null
		for k in tiles: if old == null or tiles[k].seen < tiles[old].seen: old = k
		if tiles[old].going == 0.0: tiles[old].going = 1.0
		return null
	var s: int = _free.pop_back(); var o := Vector2i(s % COLS, s / COLS) * REST; _rest.fill_rect(Rect2i(o, Vector2i(REST, REST)), Color(y, 0, 0, 0))
	tiles[key] = {"slot": s, "at": Vector2(key) * TILE_M, "seen": _t, "stamps": {}, "beat": 0.0, "fresh": true, "amount": 1.0, "going": 0.0, "blocks": {}, "wait": {}, "seat": [], "done": {}, "y": y, "awake": _t + 0.1, "touched": false, "box": Rect2(), "drawn": Rect2i()}
	return tiles[key]

# ---- touching ----
## who: the same one again before the last was drawn (two ticks to a picture) goes on from where that one began
func _stamp(who, p: Vector2, r: float, y: float, a: Vector4, b: Vector4, c: Vector4, wake := true) -> void:
	touches += 1
	for tl in _open(p, r, y):
		var o: Vector2 = tl.at; var q := [Vector4(a.x - o.x, a.y - o.y, a.z - o.x, a.w - o.y), b, c]; var had = tl.stamps.get(who) if who != null else null
		if had != null and c.w < 0.5: q[0].x = had[0].x; q[0].y = had[0].y; q[1].y = maxf(b.y, had[1].y); q[2].x += had[2].x
		elif tl.stamps.size() >= MOST: continue
		var spot := Rect2(p - o, Vector2.ZERO).grow(r + SPREAD_M); tl.box = spot if tl.box.size.x == 0.0 else tl.box.merge(spot)
		tl.stamps[who if who != null else touches] = q; tl.seen = _t; tl.touched = true; tl.going = 0.0
		if wake: tl.awake = _t + AWAKE_S

## Something round of radius r lies at p, sinking its underside `sink` m under where it touches. floor_y: the sand's height under it. Called every tick while it touches; who = the same name each time.
## The sand it displaces is passed outward from under it and heaps up round it (look/sand_marks_step.gdshader).
func press(who, p: Vector3, r: float, sink: float, floor_y: float) -> void:
	var mid := p.y - sink - floor_y      # m, its middle over the floor
	if mid >= r: lift(who); return
	mid = maxf(mid, r * 0.15); var was: Dictionary = touching.get(who, {})
	if was.is_empty() or (was.p as Vector3).distance_to(p) > 0.4: was = {"p": p, "mid": r}
	var a := Vector2(was.p.x, was.p.z); var b := Vector2(p.x, p.z); var go := b - a; var l := go.length(); var half := sqrt(maxf(r * r - mid * mid, 0.0))
	touching[who] = {"p": p, "mid": mid}
	var still := l < 1e-4 and absf(mid - was.mid) < 1e-5      # it lies still, and so does the sand once it has settled
	_stamp(who, (a + b) * 0.5, l * 0.5 + half + 0.03, floor_y, Vector4(a.x, a.y, b.x, b.y), Vector4(r, (minf(was.mid, r) if l > 1e-4 else mid) * 1000.0, mid * 1000.0, 0.0), Vector4.ZERO, not still)

## ... and a finger, round and long, from a to b, its middle so many m over the floor at each end
func bar(who, a: Vector3, b: Vector3, r: float, mid_a: float, mid_b: float, floor_y: float) -> void:
	if minf(mid_a, mid_b) >= r: lift(who); return
	mid_a = maxf(mid_a, r * 0.15); mid_b = maxf(mid_b, r * 0.15); var was: Dictionary = touching.get(who, {}); var still: bool = was.has("b") and was.p.distance_to(a) + was.b.distance_to(b) < 2e-4 and absf(was.mid - mid_a) + absf(was.mid_b - mid_b) < 2e-5
	touching[who] = {"p": a, "b": b, "mid": mid_a, "mid_b": mid_b}
	_stamp(who, Vector2(a.x + b.x, a.z + b.z) * 0.5, Vector2(a.x - b.x, a.z - b.z).length() * 0.5 + r + 0.03, floor_y, Vector4(a.x, a.z, b.x, b.z), Vector4(r, mid_a * 1000.0, mid_b * 1000.0, 0.0), Vector4(0, 0, 0, 1), not still)

func lift(who) -> void:
	if not touching.has(who): return
	var p: Vector3 = touching[who].p; touching.erase(who)
	for tl in tiles.values():
		if not tl.stamps.has(who) and not Rect2(tl.at, Vector2.ONE * TILE_M).grow(0.1).has_point(Vector2(p.x, p.z)): continue
		if _t >= tl.awake: tl.stamps.erase(who)
		tl.awake = _t + AWAKE_S; tl.seen = _t      # what stood against it runs in now

## Water strikes the sand at p: a pit r wide and `pit` m deep with its heap round it, and `lifted` m more taken up, which comes down over a wider spot, further along dir
func blow(p: Vector3, dir: Vector3, r: float, pit: float, lifted: float) -> void:
	var wide := r * 2.2; var off := Vector2(dir.x, dir.z) * r * 1.6
	_stamp(null, Vector2(p.x, p.z), wide * 2.2 + off.length(), p.y, Vector4(p.x, p.z, p.x, p.z), Vector4(r, pit * 1000.0, lifted * 1000.0, 1.0), Vector4(wide, off.x, off.y, 0.0))

## Sand that comes from elsewhere (off somebody's back) sinks down here: r m wide, so many cubic metres
func put(p: Vector3, r: float, m3: float) -> void: _stamp(null, Vector2(p.x, p.z), r * 2.2, p.y, Vector4(p.x, p.z, p.x, p.z), Vector4(r, 0.0, m3 / (PI * r * r) * 1000.0, 2.0), Vector4(r, 0.0, 0.0, 0.0))
## ... and this much is taken up from here by one who carries it
func take(p: Vector3, r: float, m3: float) -> void: _stamp(null, Vector2(p.x, p.z), r * 2.2, p.y, Vector4(p.x, p.z, p.x, p.z), Vector4(r, 0.0, m3 / (PI * r * r) * 1000.0, 3.0), Vector4(r, 0.0, 0.0, 0.0))

# ---- each tick, and each picture ----
func tick(dt: float) -> void:
	_t += dt; _due += dt
	if not tiles.is_empty(): _seat()

## one step for all the ticks since the last picture
func _step() -> void:
	var dt := _due; _due = 0.0
	if dt <= 0.0 or tiles.is_empty(): return
	var rs := RenderingServer; var draw := false; _pulse += dt; var pulse := _pulse >= BEAT_S      # one heartbeat for all: they heal in the same picture
	if pulse: _pulse = 0.0
	for key: Vector2i in tiles.keys():
		var tl: Dictionary = tiles[key]; var s: int = tl.slot
		if tl.going == 0.0 and _t - tl.seen > (LIFE_S if tl.touched else 4.0): tl.going = 1.0
		if tl.going > 0.0:
			tl.amount = maxf(tl.amount - dt / GO_S, 0.0) if tl.touched else 0.0; _laid = false
			if tl.amount <= 0.0: tiles.erase(key); _free.append(s); for k in 2: rs.canvas_item_set_visible(_items[k][s], false)
			if tl.amount <= 0.0: continue
		elif tl.amount < 1.0: tl.amount = minf(tl.amount + dt / GO_S, 1.0); _laid = false
		tl.beat += dt; var on: bool = tl.fresh or _t < tl.awake or (tl.touched and pulse)
		var round_it := PackedInt32Array()
		if on: for j in range(-1, 2): for i in range(-1, 2): var nb = tiles.get(key + Vector2i(i, j)); round_it.append_array([-1, -1] if nb == null or nb.fresh and nb != tl else [nb.slot % COLS * TILE, nb.slot / COLS * TILE])
		if on:      # only the touched part of a tile is worked out: the rest is still as it was, and that is untouched
			var all := Rect2i(0, 0, TILE, TILE); var lo := Vector2i((tl.box.position / CELL).floor()) + Vector2i.ONE * GUTTER; var hi := Vector2i((tl.box.end / CELL).ceil()) + Vector2i.ONE * GUTTER
			var box := all if tl.fresh else Rect2i(lo, hi - lo).intersection(all)
			if not tl.fresh and box.size.x * box.size.y == 0: on = false; tl.stamps.clear()
			elif box != tl.drawn: tl.drawn = box; for k in 2: rs.canvas_item_clear(_items[k][s]); rs.canvas_item_add_rect(_items[k][s], Rect2(Vector2(s % COLS, s / COLS) * TILE + Vector2(box.position), box.size), Color.WHITE)
		if on: cells += 2 * tl.drawn.size.x * tl.drawn.size.y
		for k in 2:
			rs.canvas_item_set_visible(_items[k][s], on)
			if not on: continue
			var m: RID = _mats[k][s]; var st: Array = tl.stamps.values() if k == 0 else tl.stamps.values().filter(func(q): return q[1].w == 0.0); var n := st.size()      # a body lies there in both, a blow falls once
			rs.material_set_param(m, "at0", tl.at); rs.material_set_param(m, "dt", dt * 0.5 if _t < tl.awake else 0.0); rs.material_set_param(m, "beat", tl.beat if pulse and k == 0 else 0.0)
			rs.material_set_param(m, "fresh_start", 1.0 if tl.fresh and k == 0 else 0.0); rs.material_set_param(m, "count", n); rs.material_set_param(m, "when", float((steps + k) % 1024)); rs.material_set_param(m, "round_it", round_it)
			if n > 0: for i in 3: var v := PackedVector4Array(st.map(func(q): return q[i])); v.resize(MOST); rs.material_set_param(m, ["pa", "pb", "pc"][i], v)
		if on: draw = true; tl.fresh = false; tl.stamps.clear(); if pulse: tl.beat = 0.0
	if draw: steps += 2; for v in _vp: rs.viewport_set_update_mode(v, RenderingServer.VIEWPORT_UPDATE_ONCE)

func _process(_dt: float) -> void:
	if _mm.is_empty(): return
	_step()
	_beats += 1
	if tiles.is_empty() and _mm[0].multimesh.visible_instance_count + _mm[1].multimesh.visible_instance_count == 0: return
	if _beats % 60 == 0: same()
	if _laid and _beats % 6 != 0: return
	_laid = true; var cam := get_viewport().get_camera_3d(); var e := cam.global_position if cam else Vector3.ZERO; var n := [0, 0]; var lo := Vector3.INF; var hi := -lo
	for key: Vector2i in tiles:
		var tl: Dictionary = tiles[key]
		if not tl.touched: continue
		for b: Vector2i in tl.blocks:
			var o := Vector3(tl.at.x + b.x * BLOCK, 0.0, tl.at.y + b.y * BLOCK); var c := Vector3(o.x + BLOCK * 0.5, tl.y, o.z + BLOCK * 0.5); var d := c.distance_to(e)
			if d > FAR_M: continue
			var k := 0 if d < NEAR_M else 1; var mm := _mm[k].multimesh
			mm.set_instance_transform(n[k], Transform3D(Basis.IDENTITY, o)); mm.set_instance_custom_data(n[k], Color(tl.slot % COLS, tl.slot / COLS, b.x * BLOCK, b.y * BLOCK)); mm.set_instance_color(n[k], Color(1, 1, 1, tl.amount)); n[k] += 1
			lo = lo.min(c - Vector3(0.4, 0.6, 0.4)); hi = hi.max(c + Vector3(0.4, 0.6, 0.4))
	for k in 2: _mm[k].multimesh.visible_instance_count = n[k]; _mm[k].visible = n[k] > 0; if n[k] > 0: _mm[k].custom_aabb = AABB(lo, hi - lo)

## both pictures' programs, and the marks' own, are built while the place loads: rest = a way to wait for a drawn picture (FirstPicture.rest)
func prepare(at: Vector3, rest: Callable) -> void:
	if FACES: for g in grounds.values(): if g[1] == null and is_instance_valid(g[0]): _learn(g)      # (a big floor's corners take a while to fetch: now, not at the first touch)
	near(at, at.y); tick(1.0 / 60.0); _step()
	for k in _mm.size(): _mm[k].multimesh.visible_instance_count = 1; _mm[k].multimesh.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at)); _mm[k].visible = true
	rest.call(); _laid = false

## the marks as numbers (tests): one tile's 256 x 256 as an image
func read(key: Vector2i) -> Image:
	var tl = tiles.get(key)
	if tl == null: return null
	var img := RenderingServer.texture_2d_get(RenderingServer.viewport_get_texture(_vp[1])); return img.get_region(Rect2i(Vector2i(tl.slot % COLS, tl.slot / COLS) * TILE, Vector2i(TILE, TILE)))
