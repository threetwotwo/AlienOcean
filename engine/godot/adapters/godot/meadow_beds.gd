## Meadow beds 0.2.0 (thread "Rebuild the seagrass", 22 Dec 2026): the big seagrass beds between the lagoon's outer islands, grown by
## tools/lagoon_dress/grow_meadow.py --ground on a map of where grass may stand (assets/world/meadow/meadow_beds.bin, 16 bytes a leaf). The leaves are the
## garden bed's own (look/ribbon_grass.gdshader, same curve, sway, light, and what swims by), kept another way, because there are twenty times as many:
##   squares   2 m wide. Each holds its leaves once, in the order in which they may be left out, so "fewer leaves" is only a smaller count and
##             never a second copy, and a leaf's bends are one of four meshes by distance
##   distance  up to NEAR every leaf is drawn. Beyond, (NEAR / d)^2 of them, each wider: the same number of leaves on the same piece of screen however far
##             off, which is what the eye needs and what the picture can hold without shimmer
##   touch     a square something swims through, or did a few seconds ago, has a place in the leaves' memory (LeafChain)
##   ground    the level's own sand, asked every 25 cm once the level has its colliders, and LeafRoom for the leaves that have a rock or a coral
##             within reach; the bytes are read in worker threads, the nearest squares first, a millisecond or so of each tick (no hitch)
extends Node3D

const FILE := "res://assets/world/meadow/meadow_beds.bin"
const NEAR := 4.2                 # m; the shader's thin_start for these beds
const LEAST := 1.0 / 64.0         # the share of its leaves a square never goes under
const SLIM := 1.2                 # the shader draws this many times as many, the last of them narrower and narrower, so none blinks out
const CUTS := 18                  # counts are kept for shares 2^(-i/3)
const MESH_M := [0.4, 3.0, 7.0]   # m: smooth bends up to here, plain ones up to here, coarse ones up to here, then without the round end
const GRID := 0.25                # m between the places the sand is asked
const N := 9                      # of them along a square's side
const CELL := 4                   # LeafRoom's first question is asked once for each of 4 x 4 parts of a square
const SHADE_M := 17.0             # m: the shade map reaches this far (MoverShade.SIZE_M / 2)
var tick_us := 1500              # what planting may take of a tick (a check may give it more)
const FIRST_US := 5000            # while the beds first stand up
const SKY := 6.0
const STAY := 6.0                 # s after the last touch: by then every leaf is back
var field: GrassField             # whose meshes, current and movers these are
var xf := Transform3D.IDENTITY    # the layout's place in the world
var material: ShaderMaterial
var shade_mat: ShaderMaterial = null
var squares: Array[Dictionary] = []
var stats := {"leaves": 0, "squares": 0, "grown": 0, "not_sand": 0, "no_room": 0, "walled": 0, "shorter": 0, "ground_ms": 0.0, "ticks": 0, "worst_tick_ms": 0.0}
var room: GrassField.LeafRoom = null
var reach := AABB()               # all of them, and what swims a metre and a half above
var _held := []                   # the squares that have a place in LeafChain now
var _raw := PackedByteArray(); var _base := 0; var _q := []; var _made := 0; var _turn := 0; var _meshes: Array[Mesh] = []; var _over := {}      # cell -> its square
var keep := false                  # a check wants the leaves kept
var blind := false                 # the planted fault (tests/test_meadow_beds.gd): no leaf waits for its room
var head := {}; var _in := Transform3D.IDENTITY

## false = these beds were grown for another layout of the islands (they would stand where its rocks are)
func open(f: GrassField, place: Transform3D, layout: String, path := FILE) -> bool:
	field = f; xf = place; _in = place.affine_inverse(); _raw = FileAccess.get_file_as_bytes(path)
	var n := _raw.decode_u32(8); _base = 16 + n; head = JSON.parse_string(_raw.slice(16, _base).get_string_from_utf8())
	if String(head.layout) != layout and OS.get_environment("AO_MEADOW_BEDS") != "1": print("MEADOW BEDS grown for layout ", head.layout, ", this is ", layout); return false
	material = f.material.duplicate(); material.set_shader_parameter("thin_start", NEAR); material.set_shader_parameter("thin_pow", 2.0); material.set_shader_parameter("thin_min", LEAST)
	if f.shade_mat != null: shade_mat = f.shade_mat.duplicate()
	if f.flow_sway: for m in [material, shade_mat]: if m != null: WaterSway.join(m, float(f.style.get("tau", 3.0)))
	_meshes = [GrassField.ribbon_mesh(GrassField.RIBBON_CLOSE), GrassField.ribbon_mesh(GrassField.RIBBON_NEAR), GrassField.ribbon_mesh(GrassField.RIBBON_FAR), GrassField.ribbon_mesh(GrassField.RIBBON_LAST)]
	for s in head.squares:
		var at := Vector2(s[0], s[1]) * float(head.square); var c := xf * Vector3(at.x + 0.5 * head.square, 0.0, at.y + 0.5 * head.square)
		squares.append({"key": Vector2i(int(s[0]), int(s[1])), "at": at, "first": int(s[2]), "n": int(s[3]), "mid": c, "state": 0, "job": -1, "slip": {}, "level": -1, "form": -1})
		_over[Vector2i(int(s[0]), int(s[1]))] = squares[-1]; var r: float = head.square; var bx := AABB(c - Vector3(r, 3.0, r), Vector3(2.0 * r, 6.0, 2.0 * r)); reach = bx if squares.size() == 1 else reach.merge(bx)
	stats.leaves = int(head.leaves); stats.squares = squares.size(); return true

func _exit_tree() -> void:
	for s in squares: if s.job >= 0: WorkerThreadPool.wait_for_task_completion(s.job); s.job = -1

## Is there grass here, or within a metre? (asked for each fish near the eye)
func over(p: Vector3) -> bool:
	var q := _in * p
	for d in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]: if _over.has(Vector2i(floori((q.x + d.x) / float(head.square)), floori((q.z + d.y) / float(head.square)))): return true
	return false

static func _pack(o: PackedFloat32Array) -> PackedByteArray: return o.to_byte_array().compress(FileAccess.COMPRESSION_ZSTD)

## Once a drawn frame: the squares something swims through get a place in the leaves' memory, those it left some time ago give theirs back.
func touch(mv: GrassField.LeafMovers, t: float) -> void:
	for i in mv.count:
		if not mv.is_body(i) or mv.a[i].y > reach.end.y: continue
		var q := _in * Vector3(0.5 * (mv.a[i].x + mv.b[i].x), 0.0, 0.5 * (mv.a[i].z + mv.b[i].z)); var r: float = mv.c[i].w + 1.2
		for d in [Vector2.ZERO, Vector2(r, r), Vector2(-r, r), Vector2(r, -r), Vector2(-r, -r)]:
			var s = _over.get(Vector2i(floori((q.x + d.x) / float(head.square)), floori((q.z + d.y) / float(head.square))))
			if s == null or not s.has("mmi"): continue
			s.touched = t
			if s.get("place", -1) < 0: s.place = field.chain.take(s.rows.decompress(int(s.n) * 80, FileAccess.COMPRESSION_ZSTD).to_float32_array()); _tell(s); if s.place >= 0: _held.append(s)
	for s: Dictionary in _held.duplicate(): if t - float(s.touched) > STAY: _let_go(s)
func _let_go(s: Dictionary) -> void:
	if s.get("place", -1) < 0: return
	field.chain.give_back(s.place); s.place = -1; _tell(s); _held.erase(s)
func _tell(s: Dictionary) -> void:
	for k in ["mmi", "shade"]: if s.has(k): s[k].set_instance_shader_parameter("chain_at", s.place)

func done() -> bool: return _made == squares.size() and _q.is_empty()

## Two rounds. First every square, nearest first, is laid on its sand and drawn, but for the leaves a rock or a coral may be within reach of: a second or two, while the
## level comes up. Then those leaves, square by square, wherever the swimmer is now.
func _physics_process(_d: float) -> void:
	if squares.is_empty() or done() or not field.solid_ready(): return
	var t0 := Time.get_ticks_usec(); var space := get_world_3d().direct_space_state; var first := _made < squares.size(); stats.ticks += 1
	if room == null: room = GrassField.LeafRoom.new(space, field.seat_mask)
	room.space = space
	if _q.is_empty() and first: _q = squares.duplicate(); _sort()
	elif stats.ticks % 60 == 0 and not first: _sort()
	var end := t0 + (FIRST_US if first else tick_us); var busy := 0; var i := 0
	while i < _q.size() and busy < 16 and Time.get_ticks_usec() < end:
		var s: Dictionary = _q[i]; i += 1
		if s.job >= 0:
			if not WorkerThreadPool.is_task_completed(s.job): busy += 1; continue
			WorkerThreadPool.wait_for_task_completion(s.job); s.job = -1; s.state += 1; s.merge(s.slip, true); s.slip = {}
		match int(s.state):
			0: _ground(s); _send(s, _read, ["at", "first", "n", "h", "near"]); busy += 1
			1:
				_made += 1; stats.grown += s.n; stats.not_sand += s.lost
				if s.n > 0: _draw_square(s)
				s.erase("h"); s.erase("near"); s.state = 2 if s.ask.size() > 0 else 5
			2:
				if not first and _water(s, end): _send(s, _look, ["buf", "ask", "held", "water"]); busy += 1
			3: _fit(s, end)
		if s.state == 5: _q.remove_at(i - 1); i -= 1; s.erase("buf"); s.erase("ask"); s.erase("held"); s.erase("water")
	if first and _made == squares.size(): _sort(); print("MEADOW BEDS standing after ", stats.ticks, " ticks ", stats)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0; stats.ground_ms += ms; stats.worst_tick_ms = maxf(stats.worst_tick_ms, ms)
	if done(): _raw = PackedByteArray(); room = null; print("MEADOW BEDS ", stats)

## to a worker thread, with a slip of its own: it reads from it and writes on it, so no two threads ever hold the same dictionary
func _send(s: Dictionary, what: Callable, needs: Array) -> void:
	var slip := {}
	for k in needs: slip[k] = s[k]
	s.slip = slip; s.job = WorkerThreadPool.add_task(what.bind(slip))

func _sort() -> void:
	var cam := get_viewport().get_camera_3d(); var e := cam.global_position if cam != null else Vector3.ZERO
	_q.sort_custom(func(a, b): return a.mid.distance_squared_to(e) < b.mid.distance_squared_to(e))

## the sand under a square, every GRID m (NAN = not sand), and which of its parts have a solid within reach
func _ground(s: Dictionary) -> void:
	var space := get_world_3d().direct_space_state; var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = field.seat_mask; q.hit_back_faces = false
	var h := PackedFloat32Array(); h.resize(N * N); var lo := INF; var hi := -INF
	for i in N: for j in N:
		var p := xf * Vector3(s.at.x + i * GRID, 0.0, s.at.y + j * GRID); q.from = p + Vector3(0, SKY, 0); q.to = p - Vector3(0, SKY, 0); var r := space.intersect_ray(q)
		var ok: bool = not r.is_empty() and r.normal.y >= Substrate.MIN_UP and Substrate.is_soft(r.collider, r.position); h[i * N + j] = r.position.y if ok else NAN
		if ok: lo = minf(lo, r.position.y); hi = maxf(hi, r.position.y)
	s.h = h; s.lo = lo; s.hi = hi; var near := PackedByteArray(); near.resize(CELL * CELL); var w: float = float(head.square) / CELL
	if lo < INF: for i in CELL: for j in CELL: near[i * CELL + j] = 1 if room.solid_near(xf * Vector3(s.at.x + (i + 0.5) * w, 0.0, s.at.y + (j + 0.5) * w) + Vector3(0, 0.5 * (lo + hi), 0), 1.55 + 0.75 * w) else 0
	s.near = near

## ... and where in the water over it (false = the clock ran out first)
func _water(s: Dictionary, until: int) -> bool:
	var w: float = 0.7072 * head.square + 1.5; s.water = room.boxes(Vector3(s.mid.x - w, s.lo - 0.05, s.mid.z - w), Vector3(s.mid.x + w, s.hi + 1.65, s.mid.z + w), until); return not s.water.is_empty()

## a square's leaves out of the file, as a MultiMesh keeps them (GrassField.leaf_frame, colour, custom); in a worker thread
func _read(s: Dictionary) -> void:
	var n: int = s.n; var sq: float = head.square; var o := PackedFloat32Array(); o.resize(n * 20); var ask := PackedInt32Array(); var held := PackedFloat32Array(); var cut := PackedInt32Array(); cut.resize(CUTS + 1); cut.fill(0)
	var b := xf.basis; var c := field.comb.normalized(); var h: PackedFloat32Array = s.h; var kept := 0; var lost := 0; var part := sq / CELL; var at := _base + 16 * int(s.first)
	for i in n:
		var u := _raw.decode_u16(at) / 65535.0 * sq; var v := _raw.decode_u16(at + 2) / 65535.0 * sq; var ph := _raw.decode_u16(at + 4) / 65536.0 * TAU
		var fx := _raw.decode_s8(at + 6) / 127.0 * 0.85; var fz := _raw.decode_s8(at + 7) / 127.0 * 0.85; var ta := _raw.decode_s8(at + 8) / 127.0 * 2.65; var tc := _raw.decode_s8(at + 9) / 127.0 * 2.65
		var L := _raw[at + 10] / 255.0 * 1.6; var W := _raw[at + 11] / 255.0 * 0.04; var a := _raw[at + 12]; var up := _raw[at + 13] / 255.0 * 1.6; var gx := _raw.decode_s8(at + 14) / 127.0 * 1.2; var gz := _raw.decode_s8(at + 15) / 127.0 * 1.2; at += 16
		var iu := mini(int(u / GRID), N - 2); var iv := mini(int(v / GRID), N - 2); var du := u / GRID - iu; var dv := v / GRID - iv; var k := iu * N + iv
		var h0 := h[k]; var h1 := h[k + N]; var h2 := h[k + 1]; var h3 := h[k + N + 1]; var y := (h0 * (1.0 - du) + h1 * du) * (1.0 - dv) + (h2 * (1.0 - du) + h3 * du) * dv
		if is_nan(y): lost += 1; continue
		var p := xf * Vector3(s.at.x + u, 0.0, s.at.y + v); var f := b * Vector3(fx, 0.0, fz); var g := b * Vector3(gx, 0.0, gz); var r := b * Vector3(((h1 - h0) * (1.0 - dv) + (h3 - h2) * dv) / GRID, 0.0, ((h2 - h0) * (1.0 - du) + (h3 - h1) * du) / GRID)
		var j := kept * 20; o[j] = W; o[j + 2] = g.x; o[j + 3] = p.x; o[j + 4] = r.x; o[j + 5] = L; o[j + 6] = kept; o[j + 7] = y - 0.02; o[j + 8] = r.z; o[j + 10] = g.z; o[j + 11] = p.z
		o[j + 12] = f.x; o[j + 13] = f.z; o[j + 14] = c.x * ta - c.y * tc; o[j + 15] = c.y * ta + c.x * tc; o[j + 16] = ph; o[j + 17] = (a & 7) / 7.0; o[j + 18] = up; o[j + 19] = (a >> 3) / 31.0 * 4.0 - 2.0
		if not blind and s.near[mini(int(u / part), CELL - 1) * CELL + mini(int(v / part), CELL - 1)]: ask.append(kept); held.append(W); held.append(L); o[j] = 0.0; o[j + 5] = 0.0      # not seen until its room is known
		var rank := GrassField.rank(ph); kept += 1
		for q in CUTS + 1:
			if rank < pow(2.0, -q / 3.0): cut[q] = kept
			else: break
	o.resize(kept * 20); s.buf = o; s.rows = _pack(o); s.ask = ask; s.held = held; s.cut = cut; s.n = kept; s.lost = lost

## which of the leaves that wait have clear water round them however they lie; in a worker thread
func _look(s: Dictionary) -> void:
	var o: PackedFloat32Array = s.buf; var hard := PackedInt32Array(); var held: PackedFloat32Array = s.held; var c := field.comb.normalized() * field.drift
	for i in s.ask.size():
		var j: int = s.ask[i] * 20; var L := held[2 * i + 1]
		if GrassField.LeafRoom.roomy(s.water, Vector3(o[j + 3], o[j + 7], o[j + 11]), Vector2(o[j + 12], o[j + 13]), Vector2(o[j + 14], o[j + 15]), Vector2(o[j + 4], o[j + 8]), L, c * GrassField.leaf_give(L)): o[j] = held[2 * i]; o[j + 5] = L
		else: hard.append(i)
	s.buf = o; s.hard = hard; s.asked = 0

func _fit(s: Dictionary, end: int) -> void:
	var o: PackedFloat32Array = s.buf; var i: int = s.asked; var c := field.comb.normalized() * field.drift; var hard: PackedInt32Array = s.hard
	while i < hard.size():
		if Time.get_ticks_usec() > end: s.buf = o; s.asked = i; return
		var j: int = s.ask[hard[i]] * 20; var W: float = s.held[2 * hard[i]]; var L: float = s.held[2 * hard[i] + 1]; i += 1
		var f := room.fit(Vector3(o[j + 3], o[j + 7], o[j + 11]), Vector2(o[j + 12], o[j + 13]), Vector2(o[j + 14], o[j + 15]), L, c * GrassField.leaf_give(L))
		if f[2] <= 0.0: stats.no_room += 1; continue
		if f[0] != Vector2.ZERO: stats.walled += 1; o[j + 1] = f[0].x; o[j + 9] = f[0].y
		if f[2] < L: stats.shorter += 1
		o[j] = W * minf(f[2] / L * 1.15, 1.0); o[j + 5] = f[2]; o[j + 4] = f[1].x; o[j + 8] = f[1].y
	stats.asked = int(stats.get("asked", 0)) + s.ask.size(); stats.hard = int(stats.get("hard", 0)) + hard.size(); s.mm.buffer = o; s.rows = _pack(o); s.state = 5; _let_go(s)
	if keep: s.leaves = o

func _draw_square(s: Dictionary) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = _meshes[2]; mm.instance_count = s.n; mm.buffer = s.buf; mm.visible_instance_count = 0; s.mm = mm
	if keep: s.leaves = s.buf
	var r: float = float(head.square) * 0.7072 + 1.4; var box := AABB(Vector3(s.mid.x - r, s.lo - 0.2, s.mid.z - r), Vector3(2.0 * r, s.hi - s.lo + 1.9, 2.0 * r))
	s.mmi = _show(mm, material, box, SeaFloorMap.PLANT_LAYER)
	if shade_mat != null: s.shade = _show(mm, shade_mat, box, MoverShade.SHADE_LAYER)
	s.level = -1

func _show(mm: MultiMesh, m: Material, box: AABB, layer: int) -> MultiMeshInstance3D:
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = m; i.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; i.layers = 1 << (layer - 1); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = box; add_child(i); return i

## once a drawn frame: a quarter of the squares are asked how far off they are (a swimmer moves a few cm in that time). near: a lens that looks closer
## brings them nearer by that much (the shader does the same)
func frame(eye: Vector3, near := 1.0) -> void:
	_turn = (_turn + 1) % 4; var e := _in * eye; var half := 0.5 * float(head.square)
	for i in range(_turn, squares.size(), 4):
		var s: Dictionary = squares[i]
		if not s.has("mmi"): continue
		var dx := maxf(absf(e.x - s.at.x - half) - half, 0.0); var dz := maxf(absf(e.z - s.at.y - half) - half, 0.0); var dy := maxf(e.y - s.hi, 0.0); var d := (sqrt(dx * dx + dz * dz + dy * dy) - 0.1) / near
		var lv := clampi(floori(3.0 * log(minf(pow(maxf(d, NEAR) / NEAR, 2.0), 1.0 / LEAST) / SLIM) / log(2.0)), 0, CUTS); var form := 0 if d < MESH_M[0] else 1 if d < MESH_M[1] else 2 if d < MESH_M[2] else 3
		if lv == s.level and form == s.form: continue
		s.level = lv; s.form = form; s.drawn = s.cut[lv]; s.mm.mesh = _meshes[form]; s.mm.visible_instance_count = s.drawn; s.mmi.visible = s.drawn > 0
		if s.has("shade"): s.shade.visible = d < SHADE_M and s.drawn > 0; s.shade.set_instance_shader_parameter("share", pow(2.0, -lv / 3.0))
