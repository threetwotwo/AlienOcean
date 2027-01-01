## M12 World streaming: terrain cells 0.1.0 (Godot adapter; open world streaming thread, 4 Dec 2026). The ground of the open
## world for the stream loader (adapters/godot/stream_loader.gd), built from the ONE world height record
## (core/world/world_height.gd) by core/m12_streaming/terrain_mesher.gd on worker threads. Three tiers, each node a 33 x 33 grid
## (quadtree style: the node grows 4x per tier, so every tier costs the same per node and the draw count stays small):
##   LIVE     64 m cells, 2 m step, height-map collision; morphs to the FAR surface over live_band
##   FAR      256 m nodes, 8 m step; a hole under every drawn LIVE cell; morphs to the HORIZON surface over far_band
##   HORIZON  1024 m chunks, 32 m step, the whole 4 x 4 km, always drawn; a hole under every drawn FAR node
## Every point of the world is drawn by exactly one tier: a LIVE cell is drawn only once its FAR node is (the loader waits), and
## holes open and close in the same frame their cell or node appears or goes (set_covered + flush). Where two tiers meet the finer
## one is wholly morphed into the coarser one (CDLOD), so the edge is one surface: setup() checks the rings leave room for that.
## The main thread only turns finished arrays into meshes (and LIVE colliders) and cuts holes: a hole is the quads' triangles
## made degenerate in the index buffer, written in place for the rows that changed (RenderingServer.mesh_surface_update_index_region:
## a few kB, no new mesh, no vertex upload).
class_name TerrainCells
extends Node3D

const TerrainMesherScript := preload("res://core/m12_streaming/terrain_mesher.gd")
const SEABED := "res://look/seabed_surface.gdshader"

var world: WorldHeight
var painter := TerrainPaint.new()
var cell := 64.0                     # LIVE cell side (= the live streamer's cell_size)
var far_cell := 256.0                # FAR node side (= the far streamer's cell_size)
var chunk := 1024.0                  # HORIZON chunk side (16 chunks over 4 km)
var live_step := 2.0
var far_step := 8.0
var horizon_step := 32.0
var live_band := Vector2(56.0, 80.0) # metres from the eye, set by setup()
var far_band := Vector2(308.0, 368.0)
var collide := true
var mats := {}                       # tier -> ShaderMaterial
var stats := {"built": 0, "build_ms": 0.0, "max_build_ms": 0.0, "made": 0, "make_ms": 0.0, "max_make_ms": 0.0, "cut_ms": 0.0, "max_cut_ms": 0.0, "cuts": 0}
## overlap: keep one coarse quad under each finer edge (cut a quad only when all 8 around it are covered). OFF: it hides any
## crack from the rendered seam check (S4R), so it would mask a morph fault; with world-space vertices S4R finds no pinholes
## without it (4 Dec). Kept as a switch only for the Mac check if a GPU shows T-junction sparkles.
var overlap := false
var _holed := {}                     # "f:<key>" (far node) | "h:<key>" (horizon chunk) -> {mi, a, full, holes, x0, z0, step}
var _dirty := {}
var _mut := Mutex.new()

## w: a loaded WorldHeight; live / far: the loader's two CellStreamers (64 m cells, 256 m nodes). Sets their bounds and the
## morph bands, and checks the rings leave room for the morph (else seams would open: push_error).
func setup(w: WorldHeight, live: CellStreamer, far: CellStreamer) -> void:
	world = w
	painter.surface_y = w.surface_y
	painter.world = w
	cell = live.cell_size; far_cell = far.cell_size
	var b := Rect2(-WorldHeight.EXTENT, -WorldHeight.EXTENT, 2.0 * WorldHeight.EXTENT, 2.0 * WorldHeight.EXTENT)
	live.bounds = b; far.bounds = b
	live_band = Vector2(live.live_radius - live.hysteresis - 24.0, live.live_radius - live.hysteresis)
	far_band = Vector2(far.live_radius - far.hysteresis - 60.0, far.live_radius - far.hysteresis)
	# a LIVE cell morphs to the FAR base surface, so no point of a live cell may stand where the far tier itself morphs:
	# live ring + its capped look-ahead + hysteresis + the cell's diagonal must fall short of far_band.x
	var reach := live.live_radius + live.live_lookahead_max_m + live.hysteresis + cell * sqrt(2.0)
	if reach > far_band.x:
		push_error("TerrainCells: live cells reach %.0f m but the far morph starts at %.0f m: seams would open" % [reach, far_band.x])
	for tier in ["live", "far", "horizon"]:
		var m := ShaderMaterial.new(); m.shader = load(SEABED)
		if tier == "live": m.set_shader_parameter("morph_band", live_band); m.set_shader_parameter("morph_step", far_step)
		elif tier == "far": m.set_shader_parameter("morph_band", far_band); m.set_shader_parameter("morph_step", horizon_step)
		mats[tier] = m

## The LIVE tier in the game's ground material (look/ground_surface.gdshader: sand, reef rock, turf, crust, as the lagoon floor),
## a copy with this tier's morph; the FAR and HORIZON tiers keep the paint (look/seabed_surface), which the live detail fades to.
func use_ground(ground: ShaderMaterial) -> void:
	var m: ShaderMaterial = ground.duplicate()
	m.set_shader_parameter("morph_band", live_band); m.set_shader_parameter("morph_step", far_step)
	m.set_shader_parameter("share_vertex", 1.0)
	# ROOT (all-angles look r3, 5 Dec): the sand flow map (T_SandFlow: currents, dune troughs and crests) was grown from the
	# lagoon floor_v4's own shape, so on the atoll's streamed ground it drew that other floor's trough lines as dark veins over
	# the fore-reef. The streamed ground shows only where the drawn lagoon tiles are not, so it has no flow record yet: off
	# here until a flow is grown from the world height record (owner: this thread, PLAN.md Later).
	m.set_shader_parameter("flow_on", 0.0)
	m.set_shader_parameter("substrate_on", 1.0)   # CUSTOM2.xy = (hard, frame) from TerrainPaint.reef_cover (surfaces thread's WsGround fields)
	m.set_shader_parameter("morph_eye", (mats.live as ShaderMaterial).get_shader_parameter("morph_eye"))
	mats.live = m
	# called at game start, before the first cell is drawn (make_node takes mats[kind] as each node is made)

## The eye the morph is measured from (the camera, or the player): every tier's material, every frame.
func set_eye(p: Vector3) -> void:
	for t in mats: mats[t].set_shader_parameter("morph_eye", p)
	for m in _extra_mats: m.set_shader_parameter("morph_eye", p)

## Content that stands on the live ground (reef colonies, world_dress/reef_cell.gd) shares its morph: its material gets the same
## eye every frame and the live tier's band, so it rides the ground's CDLOD morph and never floats or sinks as the ground turns coarse.
var _extra_mats: Array = []
func add_morph_material(m: ShaderMaterial) -> void:
	if m in _extra_mats: return
	m.set_shader_parameter("morph_band", live_band)
	m.set_shader_parameter("morph_eye", (mats.live as ShaderMaterial).get_shader_parameter("morph_eye"))
	_extra_mats.append(m)

func origin_of(k: String, kind: String) -> Vector2:
	var c := CellStreamer.coords(k)
	var s := cell if kind == "live" else far_cell
	return Vector2(c.x * s, c.y * s)

## The FAR node holding LIVE cell k.
func parent_of(k: String) -> String:
	var c := CellStreamer.coords(k)
	var r := int(roundf(far_cell / cell))
	return CellStreamer.key(floori(float(c.x) / r), floori(float(c.y) / r))

## Worker-thread job: the arrays of LIVE cell k or FAR node k. Touches nothing shared but the stats (locked).
func build(k: String, kind: String) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var o := origin_of(k, kind)
	var a: Dictionary
	if kind == "live": a = TerrainMesherScript.build(world, o.x, o.y, cell, live_step, far_step, painter)
	else:
		a = TerrainMesherScript.build(world, o.x, o.y, far_cell, far_step, horizon_step, painter)
		a["full"] = a.indices
		a["bytes"] = TerrainMesherScript.index_bytes(a.full, _stride(a.n))
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_mut.lock(); stats.built = int(stats.built) + 1; stats.build_ms = float(stats.build_ms) + ms; stats.max_build_ms = maxf(stats.max_build_ms, ms); _mut.unlock()
	return a

## Main thread: the drawn LIVE cell (mesh + collider) or FAR node (mesh, holes registered) from finished arrays.
func make_node(k: String, kind: String, a: Dictionary) -> Node3D:
	var t0 := Time.get_ticks_usec()
	var o := origin_of(k, kind)
	var root := Node3D.new(); root.name = "T_%s_%s" % [k.replace(",", "_"), kind]
	# the root stays at the world origin: the mesh's vertices are in world space (TerrainMesher.build)
	var mi := MeshInstance3D.new(); mi.name = "Ground"; mi.mesh = _mesh(a, a.indices); mi.material_override = mats[kind]
	root.add_child(mi)
	if kind == "live" and collide:
		var hm := HeightMapShape3D.new(); hm.map_width = a.n; hm.map_depth = a.n; hm.map_data = a.heights
		var sb := StaticBody3D.new(); sb.name = "Collision"
		if world != null and not world.substrate.is_empty():   # what lives on sand asks the ground (adapters/godot/substrate.gd)
			var w := world; sb.set_meta("soft_at", func(p: Vector3) -> bool: return float(w.substrate_at(p.x, p.z).hard) < 0.5)
		var cs := CollisionShape3D.new(); cs.shape = hm
		cs.position = Vector3(o.x + cell * 0.5, 0.0, o.y + cell * 0.5); cs.scale = Vector3(live_step, 1.0, live_step)
		sb.add_child(cs); root.add_child(sb)
	if kind == "far":
		var holes := PackedByteArray(); holes.resize((a.n - 1) * (a.n - 1))
		_holed["f:" + k] = _holed_entry(mi, a, holes, o.x, o.y, far_step)
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	stats.made += 1; stats.make_ms += ms; stats.max_make_ms = maxf(stats.max_make_ms, ms)
	return root

## A FAR node is gone (the loader freed it): stop cutting its holes.
func forget(k: String) -> void:
	_holed.erase("f:" + k); _dirty.erase("f:" + k)

static func _stride(n: int) -> int:
	return 2 if n * n <= 65535 else 4      # Godot keeps 16-bit indices while the vertices fit

static func _mesh(a: Dictionary, idx: PackedInt32Array) -> ArrayMesh:
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = a.verts; arr[Mesh.ARRAY_NORMAL] = a.normals; arr[Mesh.ARRAY_COLOR] = a.colors; arr[Mesh.ARRAY_INDEX] = idx
	var flags := 0
	if a.has("morph"):
		arr[Mesh.ARRAY_CUSTOM0] = a.morph; arr[Mesh.ARRAY_CUSTOM1] = a.morph_col
		flags = (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	if a.has("substrate"):
		arr[Mesh.ARRAY_CUSTOM2] = a.substrate
		flags |= Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT
	var m := ArrayMesh.new()
	if idx.size() > 0: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, flags)
	return m

func _holed_entry(mi: MeshInstance3D, a: Dictionary, holes: PackedByteArray, x0: float, z0: float, step: float) -> Dictionary:
	var rid := mi.mesh.get_rid()
	var stride := _stride(a.n)
	var real := RenderingServer.mesh_surface_get_format_index_stride((mi.mesh as ArrayMesh).surface_get_format(0), a.n * a.n)
	if real != stride: push_error("TerrainCells: index stride %d, expected %d" % [real, stride])
	var full: PackedInt32Array = a.full
	var bytes: PackedByteArray = a.bytes if a.has("bytes") else TerrainMesherScript.index_bytes(full, stride)   # as the GPU holds it
	var zeros := PackedByteArray(); zeros.resize((a.n - 1) * 6 * stride)  # one row of degenerate quads
	var cnt := PackedByteArray(); cnt.resize(holes.size())   # covered quads in each quad's 3 x 3 (cut only at 9)
	return {"mi": mi, "a": a, "full": full, "bytes": bytes, "zeros": zeros, "holes": holes, "cnt": cnt, "x0": x0, "z0": z0, "step": step, "rid": rid, "stride": stride, "rows": Vector2i(1 << 30, -1)}

## The horizon: every chunk built once at game start (arrays kept; only holes change).
func build_horizon() -> void:
	var e := WorldHeight.EXTENT
	var nc := int(roundf(2.0 * e / chunk))
	for cj in nc:
		for ci in nc:
			var x0 := -e + ci * chunk; var z0 := -e + cj * chunk
			var a := TerrainMesherScript.build(world, x0, z0, chunk, horizon_step, 0.0, painter)
			var mi := MeshInstance3D.new(); mi.name = "Horizon_%d_%d" % [ci, cj]
			mi.material_override = mats.horizon      # vertices in world space
			mi.mesh = _mesh(a, a.indices)
			add_child(mi)
			var holes := PackedByteArray(); holes.resize((a.n - 1) * (a.n - 1))
			a["full"] = a.indices
			_holed["h:" + CellStreamer.key(ci, cj)] = _holed_entry(mi, a, holes, x0, z0, horizon_step)

## A LIVE cell (kind "live") or FAR node (kind "far") is drawn (on) or gone: the tier under it opens or closes the hole at the
## next flush(). LIVE cells cut their FAR node; FAR nodes cut their horizon chunk.
func set_covered(k: String, kind: String, on: bool) -> void:
	var o := origin_of(k, kind)
	var size := cell if kind == "live" else far_cell
	var id := ""
	if kind == "live": id = "f:" + parent_of(k)
	else: id = horizon_id(o.x, o.y)
	if not _holed.has(id): return
	var h: Dictionary = _holed[id]
	var per := int(roundf(size / h.step))
	var q: int = h.a.n - 1
	var qi := int(roundf((o.x - h.x0) / h.step)); var qj := int(roundf((o.y - h.z0) / h.step))
	## holes = covered flags. With overlap on (off by default, see `overlap`), cnt counts covered quads in each 3 x 3, so a
	## coarse quad is cut only when all 8 around it are covered too (quads past the node's border count as uncovered).
	var holes: PackedByteArray = h.holes
	var cnt: PackedByteArray = h.cnt
	var v := 1 if on else 0
	for j in per:
		for i in per:
			var qq := (qj + j) * q + qi + i
			if holes[qq] == v: continue
			holes[qq] = v
			if not overlap: continue
			for dj in range(-1, 2):
				var jj := qj + j + dj
				if jj < 0 or jj >= q: continue
				for di in range(-1, 2):
					var ii := qi + i + di
					if ii < 0 or ii >= q: continue
					cnt[jj * q + ii] += 1 if on else -1
	h.holes = holes; h.cnt = cnt
	h.rows = Vector2i(mini(h.rows.x, maxi(qj - 1, 0)), maxi(h.rows.y, mini(qj + per, q - 1)))
	_dirty[id] = true

## Cut the changed holes now (same frame as the cells that changed them): the changed rows of the index buffer, holed quads'
## triangles degenerate (all three corners on vertex 0: nothing is drawn).
func flush() -> void:
	if _dirty.is_empty(): return
	var t0 := Time.get_ticks_usec()
	for id in _dirty:
		var h: Dictionary = _holed[id]
		var q: int = h.a.n - 1
		var r: Vector2i = h.rows
		var bytes: PackedByteArray = h.bytes
		var zeros: PackedByteArray = h.zeros
		var holes: PackedByteArray = h.cnt if overlap else h.holes
		var full_at := 9 if overlap else 1               # cut at: all 9 around covered (overlap) / the quad itself covered
		var qb: int = 6 * h.stride                       # bytes per quad
		var data := PackedByteArray()
		for j in range(r.x, r.y + 1):                   # row by row, in runs of kept / cut quads (native slices)
			var i := 0
			while i < q:
				var s0 := i; var cut := holes[j * q + i] >= full_at
				while i < q and (holes[j * q + i] >= full_at) == cut: i += 1
				if cut: data.append_array(zeros.slice(0, (i - s0) * qb))
				else: data.append_array(bytes.slice((j * q + s0) * qb, (j * q + i) * qb))
		var st: int = h.stride
		RenderingServer.mesh_surface_update_index_region(h.rid, 0, r.x * q * 6 * st, data)
		h.rows = Vector2i(1 << 30, -1)
		stats.cuts += 1
	_dirty.clear()
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	stats.cut_ms += ms; stats.max_cut_ms = maxf(stats.max_cut_ms, ms)

## Is the ground of the quad at x, z (Godot) cut out of the far node / horizon chunk id? (tests)
func hole_at(id: String, x: float, z: float) -> bool:
	if not _holed.has(id): return false
	var h: Dictionary = _holed[id]
	var q: int = h.a.n - 1
	var i := clampi(int(floorf((x - h.x0) / h.step)), 0, q - 1); var j := clampi(int(floorf((z - h.z0) / h.step)), 0, q - 1)
	return h.holes[j * q + i] != 0

func horizon_id(x: float, z: float) -> String:
	var e := WorldHeight.EXTENT
	return "h:" + CellStreamer.key(floori((x + e) / chunk), floori((z + e) / chunk))
