## Grass field 0.1.0 (test level thread, 28 Nov 2026): replaces the lagoon's seagrass tile meshes (150k triangles each, 6 mm
## blades drawn with the rock shader: no sway, no light through the blades, sub-pixel noise far away) with instanced blades
## (look/seagrass.gdshader) planted on the tiles' own blade roots, so the meadows keep the dressing thread's layout.
## Pushers (the girl with a fading trail, fish near the meadow) bend the grass away; the shader keeps blade length.
## The tiles' swim-through soft volumes stay; only their drawing is swapped (visible = false), so set_enabled(false) is the
## old picture again (A/B, the test level's "grass_v2" switch).
class_name GrassField
extends Node3D

const SHADER := "res://look/seagrass.gdshader"
const PUSHERS := 32
const TRAIL_N := 20                 # girl trail samples (the grass closes back in behind her)
const TRAIL_DT := 0.16              # seconds between trail samples
const TRAIL_TAU := 3.0              # trail fade (s)
const FISH_N := 10
const BLADE_W := 0.016              # 16 mm ribbons (Gary 28 Nov: "longer and slightly wider, more velvety, not short hair")
const LENGTH_GAIN := 1.6            # blades this much longer than the tiles' (Gary 28 Nov: longer, velvety)
const TIERS := [1.0, 0.5, 0.25, 0.125]   # blade sets by distance: share of the tile's blades each holds (perf thread, 29 Nov).
										# The shader keeps share k(dist) of blades, so past the distance where k <= share a set
										# holding only the blades that could still survive draws the same picture with less vertex work.
const FISH_R := 12.0                # metres from the camera: only fish this near push grass

var material: ShaderMaterial
var shade_mat: ShaderMaterial = null   # what draws the meadow into the soft shade map (style "shade")
var tiles: Array = []               # [{src: MeshInstance3D, mmi: MultiMeshInstance3D, aabb: AABB, blades: int}]
var stats := {"tiles": 0, "blades": 0, "src_tris": 0, "tris": 0, "build_ms": 0.0}
var girl_fn = null                  # Callable() -> Vector3 (her centre); null = no girl
var girl_capsule_fn = null          # Callable() -> [centre, axis, half_len] (her body capsule); pushes at head, middle and feet
var flow_sway := false              # the blades sway in the water's own current (WaterSway writes it), else on two fixed sines
const SWAY_TAU := 3.0               # s: how slowly a blade of stiffness 1 comes back to rest
var comb := Vector2(0.8, 0.6)       # the way the water runs over the meadow on average (GameRoot sets it from the lagoon's own current)
var bare: Array[String] = []      # meadow tiles with no leaves: all of their ground is a path of open sand (grow_meadow.py LANES)
var shares: Array = TIERS           # the sets this style draws (ribbon: two more, all leaves on smoother and on coarser ribbons)
var current_dir := Vector2(0.8, 0.6)  # the meadow's comb direction (matches the shader's current_dir)
var seat_mask := Substrate.GROUND_MASK   # physics layers the planting ray hits: the still world, never a swimmer
var schools: Array = []             # FishSchool nodes (their _cur positions are world space)
const LeafMovers := preload("res://adapters/godot/leaf_movers.gd")
const LeafChain := preload("res://adapters/godot/leaf_chain.gd")
const WaterSheet := preload("res://adapters/godot/water_sheet.gd")
var sheet: WaterSheet = null          # the water that what swims by sets going, at the height of the leaves' tops
static var stirs := OS.get_environment("AO_GRASS_STIR") != "0"      # AO_GRASS_STIR=0: the leaves answer a touch only and lie nearly still between, as until 29 Dec 2026
var chain: LeafChain = null           # the memory of the leaves something touches (null = nothing bends them: an older style, or no renderer)
const MeadowBeds := preload("res://adapters/godot/meadow_beds.gd")
var beds: MeadowBeds = null           # the big beds between the outer islands, drawn with this meadow's leaves (GameRoot opens them)
var movers: LeafMovers = null         # what swims through the ribbons (GameRoot fills it); the older styles' pushers below stay as they were
var bends := true                    # false = the planted fault: nothing that swims by moves a leaf
var enabled := true
var _blade_tris := 12
var _trail: Array = []              # [{p: Vector3, t: float}]
var _t := 0.0
var _last_sample := -1.0
var _rng := RandomNumberGenerator.new()
var _cap_prev := []; var _cap_cur := []        # girl capsule at the last two game ticks (drawn frames interpolate between them)
var frac_fn: Callable = func(): return Engine.get_physics_interpolation_fraction()   # where this frame sits between ticks
var jitter := {"frames": 0, "max_jerk_mm": 0.0, "p99_jerk_mm": 0.0}   # no-jitter check (see _measure_jitter)
var _jerks := PackedFloat32Array()
var _probe_hist := []               # last 2 frames of probe offsets
var _probe_be := []                 # how the nine probe ribbons are bent
var probe := false                  # the ribbons' probes are stepped in script (tests/test_grass_jitter.gd): not in the game
var interpolate := true             # false = the planted fault for tests/test_grass_jitter.gd (tick-stepped pushers)
var _probe_o := Vector3.INF          # world-fixed probe grid origin (snapped near her)
var _girl_s := Vector3.ZERO          # her interpolated centre
var _boxes: Array = []              # tile AABBs grown 0.3 m (fish test)
var _union := AABB()                # all of them

## Distance at which the shader's kept share k falls to share (look/seagrass.gdshader: k = mix(1, 0.125, smoothstep(thin_start, thin_end, d))).
func thin_dist(share: float) -> float:
	var a: float = material.get_shader_parameter("thin_start") if material.get_shader_parameter("thin_start") != null else 4.0
	var b: float = material.get_shader_parameter("thin_end") if material.get_shader_parameter("thin_end") != null else 20.0
	var want := clampf((1.0 - share) / 0.875, 0.0, 1.0)
	var lo := 0.0; var hi := 1.0
	for i in 30:
		var m := (lo + hi) * 0.5
		if m * m * (3.0 - 2.0 * m) < want: lo = m
		else: hi = m
	return a + (b - a) * hi

## A blade's survival rank 0..1 from its phase (INSTANCE_CUSTOM.x), the same sum look/seagrass.gdshader does (blade_rank):
## the shader keeps a blade while rank < k(dist), and each distance set holds the blades with rank < its share, so every set
## keeps the same blades. 29 Nov: the rank first rode in the instance colour's alpha, which never reached the shader's COLOR
## (it read 0, so every blade was kept and widened at any distance: a dark green carpet in the waterline look check).
static func rank(phase: float) -> float:
	return fposmod(phase * (61.8034 / TAU), 1.0)

static func _f32(x: float) -> float:   # the value as the MultiMesh stores it (float32), so CPU and GPU rank the same number
	return PackedFloat32Array([x])[0]

## Style candidates (plans/look/STYLE_AB.md; AO_STYLE=nemo = Gary's pick A, unset = today): blade width, clumping and palette.
## nemo: wider sage blades in clumps (fewer roots, 2-3 leaves each: the same blade count).
## Alpha-to-coverage needs MSAA, which the game does not run (FSR1 + TAA), so nemo relies on width + min_px for clean edges.
const STYLES := {
	# nemo = G2 (blind A11 13 Dec 07:07Z beat A1 grass: "lighter, yellower, nearer the target"); A1 values were w .024 keep .6 gap .010,
	# root (.17,.26,.14) mid (.32,.43,.25) tip (.47,.56,.34) old (.53,.54,.35). G2 = 20 % fewer, 25 % wider, darker roots, paler tips.
	"nemo": {"w": 0.030, "keep": 0.48, "n": [2, 3], "fan": 0.26, "gap": 0.012,
		"par": {"col_root": Color(0.11, 0.19, 0.10), "col_mid": Color(0.31, 0.43, 0.24), "col_tip": Color(0.55, 0.63, 0.39),
				"col_old": Color(0.58, 0.60, 0.40), "col_margin": Color(0.62, 0.68, 0.48), "tile_col_mix": 0.15, "saturation": 0.9, "min_px": 3.5,
				"thin_start": 2.5, "thin_end": 12.0}},
	# G3 trial (blind A11: G2 blade bases "card-cut squared" ending "in dark stubs on the sand"): nemo + root sheath taper and sand-dusted roots.
	"nemo_g3": {"w": 0.030, "keep": 0.48, "n": [2, 3], "fan": 0.26, "gap": 0.012, "root_taper": 0.55,
		"par": {"col_root": Color(0.11, 0.19, 0.10), "col_mid": Color(0.31, 0.43, 0.24), "col_tip": Color(0.55, 0.63, 0.39),
				"col_old": Color(0.50, 0.60, 0.38), "col_margin": Color(0.62, 0.68, 0.48), "tile_col_mix": 0.15, "saturation": 0.9, "min_px": 3.5,
				"thin_start": 2.5, "thin_end": 12.0, "root_dust": 0.65, "backlight_tint": Color(0.30, 0.62, 0.36),
				"col_brown": Color(0.36, 0.44, 0.24)}},   # A18 gate view (meadow tan-yellow against the sun): green transmission + olive-green ageing
	# tile (22 Dec, key frame parity): each blade as the dressing tile drew it (the Blender key frame's meadow): its own root, comb
	# direction, length, bend and width from BLADES, so the game's meadow and the key frame's are the same plants. Colours: the tiles'.
	"nemo_tile": {"tile_blades": true, "w": 0.014, "keep": 1.0, "n": [1, 1], "fan": 0.0, "gap": 0.0,
		"par": {"col_root": Color(0.506, 0.570, 0.473), "col_mid": Color(0.459, 0.594, 0.389), "col_tip": Color(0.519, 0.665, 0.414), "col_old": Color(0.519, 0.665, 0.414), "col_brown": Color(0.519, 0.665, 0.414), "col_margin": Color(0.50, 0.66, 0.46),
				"tile_col_mix": 0.5, "saturation": 1.0, "min_px": 1.2, "thin_start": 8.0, "thin_end": 30.0, "tile_blades": 1.0, "blade_w": 0.014,
				"up_mix": 0.5, "root_ao": 0.45, "backlight_tint": Color(0.30, 0.62, 0.36)}},
	# tile2 (22 Dec, both critics on nemo_tile: twice the density, a dark cool base mass, less yellow): the shoots' younger leaves + a cooler green;
	# seen from inside the meadow the blades stood on the sand on feet as wide as themselves: a sheath now narrows into it
	"nemo_tile2": {"tile_blades": true, "root_taper": 0.6, "young": 1, "young_shade": Color(0.45, 0.50, 0.58), "tint": Color(1.0, 1.3, 1.95), "w": 0.014, "keep": 1.0, "n": [1, 1], "fan": 0.0, "gap": 0.0,
		"par": {"col_root": Color(0.506, 0.570, 0.473), "col_mid": Color(0.459, 0.594, 0.389), "col_tip": Color(0.519, 0.665, 0.414), "col_old": Color(0.519, 0.665, 0.414), "col_brown": Color(0.519, 0.665, 0.414), "col_margin": Color(0.50, 0.66, 0.46),
				"tile_col_mix": 0.8, "saturation": 1.0, "min_px": 1.2, "thin_start": 8.0, "thin_end": 30.0, "tile_blades": 1.0, "blade_w": 0.014,
				"up_mix": 0.5, "root_ao": 0.35, "tile_lum": 1.0, "blade_var": 0.9, "backlight_tint": Color(0.30, 0.62, 0.36)}},
	# ribbon (22 Dec, rebuilt from scratch): tape seagrass grown as it grows, runner, sheaf, 3 to 5 broad ribbons
	# (tools/lagoon_dress/grow_meadow.py), each leaf a curve that leans over with the current (look/ribbon_grass.gdshader). The tiles give the
	# ground a meadow covers, nothing else.
	"ribbon": {"meadow": "res://world_dress/seagrass_meadow.json", "shader": "res://look/ribbon_grass.gdshader", "shade": "res://look/ribbon_shade.gdshader", "shade_share": 0.6, "tau": 5.0,
		"par": {"thin_start": 6.0, "thin_end": 26.0}},
}
const DEFAULT_OF := {"nemo": "ribbon"}   # style A: the meadow rebuilt from scratch (22 Dec); before it, the tiles' own blades (nemo_tile, the way back)
## AO_GRASS_STYLE names an entry of STYLES as it is: nemo = the straps before 22 Dec (the way back), or a trial variant judged blind
## before it replaces the style's own (nemo_g2 = nemo).
var style: Dictionary = STYLES.get(OS.get_environment("AO_GRASS_STYLE").replace("nemo_g2", "nemo") if OS.get_environment("AO_GRASS_STYLE") != "" else String(DEFAULT_OF.get(AoStyle.current(), AoStyle.current())), {})

const BLADES := "res://world_dress/grass_blades.json"   # tools/lagoon_dress/grass_blades.py
var _blade_table := {}

## The tile's own blades as [root (world), direction (world xz), length, bend, width, colour]; [] when the table has no such tile.
func _tile_blades(mi: MeshInstance3D) -> Array:
	if _blade_table.is_empty(): _blade_table = JSON.parse_string(FileAccess.get_file_as_string(BLADES)).tiles
	var nm := String(mi.name)
	var xf := mi.global_transform; var s := xf.basis.get_scale().y
	var out := []
	for r in _blade_table.get(nm, []):
		var d := xf.basis * Vector3(r[3], 0.0, r[4])
		out.append([xf * Vector3(r[0], r[1], r[2]) - Vector3(0, 0.02, 0), Vector2(d.x, d.z).normalized(), float(r[5]) * s, float(r[6]), float(r[7]) * s, Color(r[8], r[9], r[10])])
	return out

## The tile's grown leaves, [transform, (foot lean, tip lean), (phase, age, canopy height, tone)]: the leaf bows over by its own droop toward
## its side of the tuft and the way the water runs (comb), so the meadow lies with the current of the place it is in.
## What a leaf's instance carries in its three axes (no matrix; look/ribbon_leaf.gdshaderinc reads them by name): its width, the rise of the sand
## under it, its length, the wall it lies against, the slope of the bed's top.
static func leaf_frame(W: float, L: float, top: Vector2, rise := Vector2.ZERO, wall := Vector2.ZERO) -> Basis:
	return Basis(Vector3(W, rise.x, rise.y), Vector3(wall.x, L, wall.y), Vector3(top.x, 0.0, top.y))

func _meadow_leaves(mi: MeshInstance3D) -> Array:
	if _blade_table.is_empty(): _blade_table = JSON.parse_string(FileAccess.get_file_as_string(style.meadow)).tiles
	var xf := mi.global_transform; var s := xf.basis.get_scale().y; var out := []
	var c := comb.normalized(); var side := Vector2(-c.y, c.x)
	for r in _blade_table.get(String(mi.name), []):
		var f := xf.basis * Vector3(r[3], 0.0, r[4]) / s; var o := xf.basis * Vector3(r[5], 0.0, r[6]) / s
		var tip := (Vector2(o.x, o.z) + c * float(r[7]) + side * float(r[8])).normalized() * float(r[9])
		var g := xf.basis * Vector3(r[16], 0.0, r[17]) / s
		var b := leaf_frame(float(r[11]) * s, float(r[10]) * s, Vector2(g.x, g.z))
		out.append([Transform3D(b, xf * Vector3(r[0], r[1], r[2]) - Vector3(0, 0.02, 0)), Color(f.x, f.z, tip.x, tip.y), Color(_f32(r[15]), r[12], float(r[13]) * s, r[14])])
	return out

## A ribbon 1 m long and 1 m wide (scaled per leaf), flat: the shader bends it. Rows of [height share, width share], closer
## together where it turns over; a third number = that many leaf widths short of it: the round end.
const RIBBON_CLOSE := [[0.0, 0.45], [0.10, 0.62], [0.20, 0.80], [0.30, 0.93], [0.40, 1.0], [0.48, 1.0], [0.56, 0.98], [0.64, 0.94], [0.72, 0.88], [0.79, 0.81], [0.86, 0.74], [0.93, 0.66], [1.0, 0.58, 0.95], [1.0, 0.47, 0.45], [1.0, 0.30, 0.14], [1.0, 0.09]]
const RIBBON_NEAR := [[0.0, 0.45], [0.18, 0.77], [0.36, 0.98], [0.50, 1.0], [0.62, 0.95], [0.74, 0.86], [0.87, 0.73], [1.0, 0.58, 0.9], [1.0, 0.47, 0.42], [1.0, 0.30, 0.13], [1.0, 0.09]]
const RIBBON_FAR := [[0.0, 0.45], [0.40, 0.98], [0.60, 0.96], [0.76, 0.85], [1.0, 0.34]]      # its rows lie where a leaf bends: the sharpest corner is 28 degrees, evenly spread rows made it 47
const RIBBON_LAST := [[0.0, 0.45], [0.36, 0.96], [0.68, 0.92], [1.0, 0.36]]      # the same bends, no round end: from 7 m on it is under a pixel
const RIBBON_DIM := [[0.0, 0.45], [0.57, 0.97], [1.0, 0.36]]      # from 16 m on: two straight pieces lie within 3 px of the true curve there (1080p), as RIBBON_LAST's three do at 7 m
static func ribbon_mesh(rows: Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in rows.size() - 1:
		for q in [[i, 0.0], [i, 1.0], [i + 1, 0.0], [i, 1.0], [i + 1, 1.0], [i + 1, 0.0]]:
			var h: float = rows[q[0]][0]; var w: float = rows[q[0]][1]
			st.set_normal(Vector3(0, 0, -1)); st.set_uv(Vector2(q[1], h)); st.set_uv2(Vector2(w, rows[q[0]][2] if rows[q[0]].size() > 2 else 0.0)); st.add_vertex(Vector3((q[1] - 0.5) * w, h, 0.0))
	st.index()
	return st.commit()

static func blade_mesh(segments := 6, blade_w := BLADE_W, root_taper := 0.0) -> ArrayMesh:
	## one blade, 1 m tall (scaled per instance), BLADE_W wide at the root tapering to a point; a slight natural curl forward.
	## UV.y = 0 root .. 1 tip (the shader's height share); UV.x = 0 / 1 on the two edges (pale leaf margins).
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for i in segments + 1:
		var h := float(i) / segments
		var w := blade_w * (1.0 - 0.15 * h) * (1.0 if i < segments else 0.75)   # strap end, not a point: points read sharp and go sub-pixel
		if root_taper > 0.0 and i == 0: w *= 1.0 - root_taper   # a sheath narrowing into the sand (blind A11: "card-cut squared blade bases")
		rows.append([h, w, 0.16 * h * h])
	for i in segments:
		var a: Array = rows[i]; var b: Array = rows[i + 1]
		var p0 := Vector3(-a[1] * 0.5, a[0], a[2]); var p1 := Vector3(a[1] * 0.5, a[0], a[2])
		var p2 := Vector3(-b[1] * 0.5, b[0], b[2]); var p3 := Vector3(b[1] * 0.5, b[0], b[2])
		for q in [[p0, a[0], 0.0], [p1, a[0], 1.0], [p2, b[0], 0.0], [p1, a[0], 1.0], [p3, b[0], 1.0], [p2, b[0], 0.0]]:
			st.set_normal(Vector3(0, 0, -1)); st.set_uv(Vector2(q[2], q[1])); st.add_vertex(q[0])
	st.index()                         # shared vertices: 10 per blade instead of 24 (vertex work, run in the depth pre-pass too)
	return st.commit()

func _ready() -> void:
	_rng.seed = 2811
	process_priority = 1      # after WaterSway has written this frame's water

## The ribbons lie the way the water runs here (LagoonCurrent), and its mean flow leans them.
func lie_with(flow) -> void:
	var lie: Vector3 = flow.mean(maxf(flow.depth - PlantSway.HEIGHT, 0.0)); var v := Vector2(lie.x, lie.z)
	drift = v.length() * float(style.get("tau", 0.0)) + (LIFE_LEAN if stirs else 0.0)
	if v.length() > 1e-4: comb = v.normalized()

## Leaves kept in a file of their own (grow_meadow.py --ground, --clumps), after adopt(): place = where the file's frame lies in the world, layout = the level they were
## grown for. false = no such file, or grown for another level.
func open_beds(place: Transform3D, layout: String, path := MeadowBeds.FILE) -> bool:
	if not FileAccess.file_exists(path): return false
	var b := MeadowBeds.new(); b.name = "MeadowBeds"
	if not b.open(self, place, layout, path): b.free(); return false
	beds = b; add_child(b); return true

## Swap every seagrass tile under root for instanced blades.
func adopt(root: Node) -> void:
	var t0 := Time.get_ticks_usec()
	if material == null:
		material = ShaderMaterial.new(); material.shader = load(style.get("shader", SHADER))
	if flow_sway: WaterSway.join(material, float(style.get("tau", SWAY_TAU)))
	if style.has("shade") and shade_mat == null and MoverShade.ON:
		shade_mat = ShaderMaterial.new(); shade_mat.shader = load(style.shade)
		if flow_sway: WaterSway.join(shade_mat, float(style.get("tau", SWAY_TAU)))
	var segs := 8 if style.has("tile_blades") else 6   # the long bent blades need two more steps to read as a curve
	var ribbon: bool = style.has("meadow")
	if ribbon: segs = RIBBON_NEAR.size() - 1; shares = [1.0, 1.0] + TIERS   # all leaves three times: smooth, plain, coarse
	var blade := ribbon_mesh(RIBBON_CLOSE) if ribbon else blade_mesh(segs, float(style.get("w", BLADE_W)), float(style.get("root_taper", 0.0)))
	var blade_mid := ribbon_mesh(RIBBON_NEAR) if ribbon else blade
	var blade_far := ribbon_mesh(RIBBON_FAR) if ribbon else blade
	if ribbon and chain == null and bends:
		if stirs: sheet = WaterSheet.new()
		if sheet != null and not sheet.open(128, 0.08): sheet = null
		chain = LeafChain.new(); chain.sheet = sheet
		if not chain.start(): chain = null; sheet = null
		else: _push("chain_now", chain.now); _push("chain_was", chain.was)      # the outer beds' materials are copies of these
	for k in style.get("par", {}): material.set_shader_parameter(k, style.par[k])
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if not "seagrass" in String(mi.name).to_lower() or not mi.visible or mi.mesh == null: continue
		var own := _tile_blades(mi) if style.has("tile_blades") else []
		var leaves := _meadow_leaves(mi) if ribbon else []
		var roots := _roots(mi) if own.is_empty() and not ribbon else []
		if ribbon and leaves.is_empty() and _blade_table.has(String(mi.name)): mi.visible = false; bare.append(String(mi.name))
		if roots.is_empty() and own.is_empty() and leaves.is_empty(): continue
		if style.has("tile_blades") and own.is_empty(): print("GRASS no blade table for ", mi.name, " roots ", roots.size())
		# each root is a shoot of 1-2 leaves. Art direction (key frame v7c; Gary 28 Nov "too noisy"): the meadow reads as one
		# combed mass, every leaf facing and drooping down the current with small jitter, not a random criss-cross of spikes
		var cur := Vector2(current_dir.x, current_dir.y).normalized()
		var yaw_cur := atan2(cur.x, cur.y)             # the blade curls toward local +z; yaw so +z points down the current
		for r in own:
			var b := Basis(Vector3.UP, atan2(r[1].x, r[1].y)).scaled_local(Vector3(r[4] / float(style.w), r[2], 1.0))   # +z down the blade's own comb
			var tint: Color = style.get("tint", Color(1, 1, 1))
			var c0 := Color(r[5].r * tint.r, r[5].g * tint.g, r[5].b * tint.b)
			# the shoot's younger leaves (turtle grass carries 2-5 per shoot, the tile drew the longest): shorter, more upright, in the
			# older leaf's shade, so the meadow has a dark mass at its foot and no sand between the shoots
			for y in int(style.get("young", 0)):
				var yl: float = r[2] * _rng.randf_range(0.45, 0.75)
				var yd: Vector2 = r[1].rotated(_rng.randf_range(-0.5, 0.5))
				var yo := Vector3(_rng.randf_range(-0.035, 0.035), 0.0, _rng.randf_range(-0.035, 0.035))
				var yb := Basis(Vector3.UP, atan2(yd.x, yd.y)).scaled_local(Vector3(r[4] * 0.95 / float(style.w), yl, 1.0))
				var ys: Color = style.get("young_shade", Color(0.6, 0.6, 0.6))
				leaves.append([Transform3D(yb, r[0] + yo), Color(c0.r * ys.r, c0.g * ys.g, c0.b * ys.b), Color(_f32(_rng.randf() * TAU), _rng.randf_range(0.8, 1.25), r[3] * 0.8, yl)])
			leaves.append([Transform3D(b, r[0]), c0, Color(_f32(_rng.randf() * TAU), _rng.randf_range(0.8, 1.25), r[3], r[2])])
		for r in roots:
			if not style.is_empty() and _rng.randf() > float(style.keep): continue   # style clumps: fewer roots, more leaves each
			var p: Vector3 = r[0] + Vector3(_rng.randf_range(-0.015, 0.015), 0.0, _rng.randf_range(-0.015, 0.015))
			var L0: float = r[1] * (0.45 + 0.5 * pow(_rng.randf(), 0.6))  # skewed: many mid blades, few long, some short
			var yaw0 := yaw_cur + _rng.randf_range(-0.45, 0.45) + 0.35 * sin(p.x * 0.9 + 1.7 * sin(p.z * 0.7))   # slow swirls, no chaos
			var hue := clampf(0.5 + 0.35 * sin(p.x * 1.7 + 2.0 * sin(p.z * 1.3)) * cos(p.z * 1.1) + _rng.randf_range(-0.12, 0.12), 0.0, 1.0)
			var n := (1 if _rng.randf() < 0.55 else 2) if style.is_empty() else _rng.randi_range(int(style.n[0]), int(style.n[1]))
			var fan := float(style.get("fan", 0.18)); var gap := float(style.get("gap", 0.006))
			for k in n:
				var side := float(k) - (n - 1) * 0.5
				var L := L0 * (1.0 - 0.15 * absf(side)) * _rng.randf_range(0.9, 1.1)
				var b := Basis(Vector3.UP, yaw0 + side * fan + _rng.randf_range(-0.08, 0.08)) * Basis(Vector3.RIGHT, _rng.randf_range(0.04, 0.16))
				var tc: Color = r[2]
				leaves.append([Transform3D(b.scaled(Vector3(1.0, L, 1.0)), p + b.x * side * gap), tc, Color(_f32(_rng.randf() * TAU), _rng.randf_range(0.8, 1.25), clampf(hue + _rng.randf_range(-0.05, 0.05), 0.0, 1.0), L)])
		_lay(mi, leaves, [blade, blade_mid, blade_far], material, 0.5 if own.is_empty() and not ribbon else 1.4, ribbon, segs)
	if ribbon and kinds_on:      # what grows round this meadow
		var by: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KINDS_FILE)).kinds
		for t in tiles.duplicate(): for kind: String in by: if by[kind].has(String(t.src.name)): plant(kind, "%s_%s" % [t.src.name, kind], by[kind][String(t.src.name)], t.src.global_transform)
	set_mirror(SeaMirror.LIGHT)
	stats.build_ms = (Time.get_ticks_usec() - t0) / 1000.0
	stats["seated"] = 0; stats["seat_moved_cm"] = 0.0; stats["seat_miss"] = 0
	print("GRASS ", stats)

## one patch of leaves (a tile of the layout, or a patch of another kind), in all its sets, for the eye, the shade map and the mirror
func _lay(mi: MeshInstance3D, leaves: Array, blades: Array, mat: Material, reach: float, ribbon: bool, segs: int) -> void:
	var lo := Vector3.INF; var hi := -Vector3.INF
	for l in leaves:
		var o: Vector3 = (l[0] as Transform3D).origin
		lo = lo.min(o); hi = hi.max(o + Vector3(0, (l[0] as Transform3D).basis.y.y if ribbon else (l[2] as Color).a, 0))
	# a tile blade's tip rests up to its own length downstream
	var box := AABB(lo - Vector3(reach, 0.2, reach), hi - lo + Vector3(2.0 * reach, 0.4, 2.0 * reach))
	# one set per tier: tier i holds the blades whose rank < share_i (the ones the shader can still keep once every blade of the
	# tile is past the distance where k = share_i). Godot measures visibility range to the box centre, so each switch is pushed
	# out by the box's half diagonal. Every set keeps a blade by the same rank test, so a switch never changes the picture.
	var r_box := Vector2(box.size.x, box.size.z).length() * 0.5
	var sets := []
	for ti in shares.size():
		var share: float = shares[ti]
		var idx := _tier_idx(leaves, share)
		var m := _mmi(String(mi.name) + ("_blades" if ti == 0 else "_blades_t%d" % ti), leaves, idx, blades[mini(ti, 2)], mat, box)
		if ti > 0: m.visibility_range_begin = _set_end(ti - 1) + r_box
		if ti + 1 < shares.size(): m.visibility_range_end = _set_end(ti) + r_box
		sets.append({"mmi": m, "idx": idx})
	var shade: MultiMeshInstance3D = null
	if shade_mat != null:   # the leaves again, coarse and fewer (a leaf lets some light through), seen by the shade map's camera alone
		shade = _mmi(String(mi.name) + "_blades_shade", leaves, _tier_idx(leaves, float(style.shade_share)), blades[2], shade_mat, box)
		shade.layers = 1 << (MoverShade.SHADE_LAYER - 1)
	var mmi: MultiMeshInstance3D = sets[0].mmi
	mi.visible = false
	var src_tris: int = mi.mesh.get_faces().size() / 3 if mi.mesh != null else 0
	var twins := []       # the coarse sets once more, for the mirror alone, each from nearer on (set_mirror)
	if ribbon and SeaMirror.ON:
		for ti in range(2, shares.size()):
			var m := MultiMeshInstance3D.new(); m.name = String(mi.name) + "_blades_m%d" % ti; m.multimesh = sets[ti].mmi.multimesh; m.material_override = mat; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
			m.layers = 1 << (SeaMirror.MIRROR_LAYER - 1); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.custom_aabb = box; m.visible = false
			if ti > 2: m.visibility_range_begin = _set_end(ti - 1) / MIRROR_FAR + r_box
			if ti + 1 < shares.size(): m.visibility_range_end = _set_end(ti) / MIRROR_FAR + r_box
			add_child(m); twins.append(m)
	tiles.append({"src": mi, "twins": twins, "mmi": mmi, "sets": sets, "aabb": mmi.custom_aabb, "blades": leaves.size(), "leaves": leaves, "seated": false, "shade": shade})
	stats.tiles += 1; stats.blades += leaves.size(); stats.src_tris += src_tris; stats.tris += leaves.size() * segs * 2; _blade_tris = segs * 2
	var gb := mmi.custom_aabb.grow(1.2)   # wide enough that a fish arriving cannot reach a blade yet (no pop)
	_union = gb if _boxes.is_empty() else _union.merge(gb)
	_boxes.append(gb)

## The other kinds of seagrass (29 Dec 2026, Gary: "let's do more grass types"), one system with the ribbons: each kind is another outline laid on the same curve (UV: across, height
## share; UV2.x: how wide there), its own greens, and a table of leaves like the meadow's (tools/lagoon_dress/grow_kinds.py). Water, touch, rock, shade and mirror are the ribbons' own.
##   paddle  Halophila ovalis: small round leaves on stalks, in pairs, a low soft carpet      noodle  Syringodium isoetifolium: thin round strands, very close
## (a third, fern  Halophila spinulosa, was shown rough and dropped by Gary, 29 Dec)
const KINDS := {
	"paddle": {"par": {"vary": 0.0, "through_k": 1.0, "col_through": Color(0.40, 0.60, 0.33), "col_root": Color(0.16, 0.30, 0.18), "col_mid": Color(0.22, 0.41, 0.22), "col_tip": Color(0.30, 0.51, 0.26), "col_old": Color(0.50, 0.52, 0.27), "thin_start": 5.0, "thin_end": 18.0, "twist": 0.25, "fold": 0.22, "rib": 0.55, "canopy_k": 1.5, "body_mix": 0.35}},
	"noodle": {"par": {"rib": 0.0, "vary": 0.0, "through_k": 1.0, "col_through": Color(0.40, 0.60, 0.33), "twist": 0.45, "body_mix": 0.45, "col_root": Color(0.17, 0.32, 0.25), "col_mid": Color(0.27, 0.46, 0.30), "col_tip": Color(0.41, 0.62, 0.40), "col_old": Color(0.45, 0.52, 0.30), "thin_start": 4.0, "thin_end": 18.0, "edge_share": 1.0, "fold": 0.5, "min_px": 1.3, "canopy_k": 2.0}},
}
const KINDS_FILE := "res://world_dress/seagrass_kinds.json"      # grow_kinds.py --edge
static var kinds_on := OS.get_environment("AO_GRASS_KINDS") != "0"      # noodle and paddle grass round the meadows (Gary, 29 Dec: "Yes, put them in"); 0 = the long grass alone
var kind_mats := {}
static func kind_meshes(kind: String) -> Array:
	match kind:
		"paddle":
			var o := []
			for n: int in [9, 6, 3]:
				var r: Array = [[0.0, 0.15], [0.28, 0.12], [0.44, 0.13]]
				for i: int in range(n + 1): var t := float(i) / n; r.append([0.47 + 0.53 * t, maxf(sqrt(maxf(1.0 - pow(2.0 * pow(t, 0.92) - 1.0, 2.0), 0.0)), 0.13 if i == 0 else 0.04)])
				o.append(ribbon_mesh(r))
			return o
		"noodle": return [ribbon_mesh([[0.0, 0.8], [0.12, 0.95], [0.24, 1.0], [0.36, 1.0], [0.48, 1.0], [0.60, 0.97], [0.72, 0.92], [0.84, 0.86], [0.95, 0.78], [1.0, 0.45]]), ribbon_mesh([[0.0, 0.8], [0.25, 1.0], [0.45, 1.0], [0.65, 0.95], [0.85, 0.8], [1.0, 0.25]]), ribbon_mesh([[0.0, 0.8], [0.45, 1.0], [0.75, 0.9], [1.0, 0.3]])]
	return []
func plant(kind: String, nm: String, rows: Array, place: Transform3D) -> void:      # rows: grow_kinds.py's leaves, in metres round `place`. After adopt()
	if not kind_mats.has(kind):
		var m: ShaderMaterial = material.duplicate(); kind_mats[kind] = m
		if flow_sway: WaterSway.join(m, float(style.get("tau", SWAY_TAU)))
		for k in KINDS[kind].par: m.set_shader_parameter(k, KINDS[kind].par[k])
		m.set_meta("meshes", kind_meshes(kind))
	var src := MeshInstance3D.new(); src.name = nm; src.transform = place; add_child(src); _blade_table[nm] = rows
	_lay(src, _meadow_leaves(src), kind_mats[kind].get_meta("meshes"), kind_mats[kind], 0.7, true, 8)
	tiles[-1].lazy = true
func plant_file(path: String) -> void:      # patches of the other kinds in a place without meadow tiles (grow_kinds.py --patch), in the game's metres
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(path)).patches: plant(p.kind, p.name, p.leaves, Transform3D(Basis(), Vector3(p.at[0], p.at[1], p.at[2])))
## The other kinds are many leaves, more than the memory of the bent ones holds at once (LeafChain.CAP): like the outer beds' squares, a patch has a place in it only while something is in it and a while after
func _touch_kinds() -> void:
	for t in tiles:
		if not t.get("lazy", false) or not t.seated: continue
		var b: AABB = t.aabb; var here := false
		for i in movers.count:
			if not movers.is_body(i): continue
			var c: Vector4 = 0.5 * (movers.a[i] + movers.b[i]); var m := Vector3(c.x, c.y, c.z); var r: float = movers.c[i].w + 1.8
			if m.y < b.end.y + r and m.x > b.position.x - r and m.x < b.end.x + r and m.z > b.position.z - r and m.z < b.end.z + r: here = true; break
		if here: t.touched = _t
		if here and t.get("at", -1) < 0: _give_place(t, chain.take(t.sets[0].mmi.multimesh.buffer))
		elif t.get("at", -1) >= 0 and _t - float(t.touched) > MeadowBeds.STAY: chain.give_back(t.at); _give_place(t, -1)
func _give_place(t: Dictionary, at: int) -> void:
	t.at = at
	for m in t.sets.map(func(x): return x.mmi) + t.twins + ([t.shade] if t.get("shade") != null else []): m.set_instance_shader_parameter("chain_at", at)

func _mmi(nm: String, leaves: Array, idx: PackedInt32Array, blade: Mesh, mat: Material, box: AABB) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true; mm.mesh = blade
	_fill(mm, leaves, idx)
	var mmi := MultiMeshInstance3D.new(); mmi.name = nm; mmi.multimesh = mm
	mmi.material_override = mat
	mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED   # SDFGI must not voxelize the meadow as a solid (darkened the girl)
	mmi.layers = 1 << (SeaFloorMap.PLANT_LAYER - 1)     # nor may the reef light: the leaves work out their own shade
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # self-shade from the root AO; saves every shadow pass
	mmi.custom_aabb = box
	add_child(mmi)
	return mmi

## The tile's shoots: consecutive vertices further than 3 cm apart start a new piece (the tiles are written blade by blade);
## a piece's lowest vertex is a root, deduplicated on a 2.5 cm grid (a blade is often written as several pieces).
## Blade length comes from the tile as a whole (its 5th to 95th percentile height), since pieces are often only part of a blade.
## Returns [[root, length, colour]] (colour white when the tile has no vertex colours).
func _roots(mi: MeshInstance3D) -> Array:
	var out := []
	var xf := mi.global_transform
	var seen := {}
	for s in mi.mesh.get_surface_count():
		var arrs: Array = mi.mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arrs[Mesh.ARRAY_VERTEX]
		var cols = arrs[Mesh.ARRAY_COLOR]          # the dressing's per-blade vertex colour, if the tile has one
		var n := v.size()
		if n == 0: continue
		var ys := PackedFloat32Array()
		for i in range(0, n, 7): ys.append(v[i].y)
		ys.sort()
		var tile_h := LENGTH_GAIN * clampf((ys[int(ys.size() * 0.95)] - ys[int(ys.size() * 0.05)]) * xf.basis.get_scale().y, 0.15, 0.6)
		var start := 0
		for i in range(1, n + 1):
			if i < n and v[i].distance_squared_to(v[i - 1]) < 0.0009: continue
			var lo := v[start]
			var csum := Color(0, 0, 0, 0)
			for k in range(start, i):
				if v[k].y < lo.y: lo = v[k]
				if cols is PackedColorArray and cols.size() == n: csum += cols[k]
			var col := Color(1, 1, 1) if csum.a <= 0.0 else Color(csum.r / csum.a, csum.g / csum.a, csum.b / csum.a)
			start = i
			var w := xf * lo
			var key := Vector2i(int(floor(w.x / 0.025)), int(floor(w.z / 0.025)))
			if seen.has(key): continue
			seen[key] = true
			out.append([w, tile_h, col])
	# seat on the ground: a piece's lowest vertex is the root only if the piece reaches the sand; pieces that are the upper part
	# of a blade float (Gary 28 Nov: "they are floating"). The tiles' blades stand on the sand, so the lowest vertex within a
	# 30 cm cell and its 8 neighbours is the ground there. The physics ray in seat_on_ground() refines this once colliders exist.
	var gmin := {}
	for r in out:
		var c := Vector2i(int(floor(r[0].x / 0.3)), int(floor(r[0].z / 0.3)))
		gmin[c] = minf(gmin.get(c, INF), r[0].y)
	for r in out:
		var c := Vector2i(int(floor(r[0].x / 0.3)), int(floor(r[0].z / 0.3)))
		var g: float = r[0].y
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				g = minf(g, gmin.get(c + Vector2i(dx, dz), INF))
		r[0].y = maxf(g, r[0].y - 0.5) - 0.02            # 2 cm into the sand
	# local density on a 20 cm grid: blade length follows it (meadow edges short and sparse, the core tall), no flat hedge top
	var cnt := {}
	for r in out:
		var c := Vector2i(int(floor(r[0].x / 0.2)), int(floor(r[0].z / 0.2)))
		cnt[c] = cnt.get(c, 0) + 1
	var vals := cnt.values(); vals.sort()
	var med: float = max(1.0, float(vals[int(vals.size() * 0.75)])) if vals.size() > 0 else 1.0
	for r in out:
		var c := Vector2i(int(floor(r[0].x / 0.2)), int(floor(r[0].z / 0.2)))
		r[1] = r[1] * clampf(0.3 + 0.75 * float(cnt[c]) / med, 0.3, 1.05)
	return out

## Plant every shoot (one tile per physics frame, once). Seagrass roots in sand and needs the light: a ray from SKY_M above the shoot
## straight down must land on sand first (Substrate.is_soft, the rule the shell beds use), no steeper than sand lies. It then stands
## where the ray landed, 2 cm in. A shoot whose ray lands on rock, coral or a wall is not grown (22 Dec: the old ray started 40 cm
## above the root and took any collider for ground, so shoots stood on rock heads). No ground at all (a level without
## colliders) keeps the tile's own seat.
const SKY_M := 4.0
const LeafRoom := preload("res://adapters/godot/leaf_room.gd")
var room: LeafRoom = null
var room_on := true                 # false = the planted fault: a leaf knows only the sand it stands on (before 22 Dec)
var drift := 0.0                    # m: how far the water's mean flow carries a leaf (GameRoot: speed x the leaf's own slowness)
const LIFE_LEAN := 0.09             # m: and how far the meadow's own waves carry it beyond that
func _physics_process(_dt: float) -> void:
	if movers != null: movers.tick()
	else: _tick_capsule()
	_seat_step()

func _tick_capsule() -> void:
	if girl_capsule_fn == null: return
	var cap: Array = girl_capsule_fn.call()
	_cap_prev = _cap_cur if not _cap_cur.is_empty() else cap
	_cap_cur = cap

## A leaf is fitted once, to what is solid round it then; so nothing is fitted while a part of the reef is still putting its colliders in
## (ReefCell does over its first frames). Before 22 Dec the first beds were fitted to the rocks alone and hung through the corals beside them.
static var wait_solid := true       # false = the planted fault of tests/test_grass_in_level.gd
func solid_ready() -> bool: return not wait_solid or get_tree().get_first_node_in_group(ReefCell.FILLING) == null

func _seat_step() -> void:
	if not solid_ready(): return
	for t in tiles:
		if t.seated: continue
		t.seated = true
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = seat_mask; q.hit_back_faces = false
		var leaves: Array = t.leaves
		var moved := 0.0; var hits := 0; var dy := 0.0
		if room_on and style.has("meadow") and room == null: room = LeafRoom.new(space, seat_mask)
		var cache := {}      # 2 cm cell -> [height, sand] (height NAN = nothing below)
		var grown := []
		for l in leaves:
			var xf: Transform3D = l[0]
			var key := Vector2i(int(floor(xf.origin.x / 0.02)), int(floor(xf.origin.z / 0.02)))
			var y = cache.get(key)
			if y == null:
				q.from = xf.origin + Vector3(0, SKY_M, 0); q.to = xf.origin - Vector3(0, 1.0, 0)
				var h := space.intersect_ray(q)
				y = [NAN, true] if h.is_empty() else [h.position.y - 0.02, h.normal.y >= Substrate.MIN_UP and Substrate.is_soft(h.collider, h.position)]
				cache[key] = y
			if is_nan(y[0]): stats.seat_miss += 1; grown.append(l); continue
			if not y[1]: continue
			moved += absf(float(y[0]) - xf.origin.y); dy += float(y[0]) - xf.origin.y; hits += 1
			xf.origin.y = y[0]
			if room != null:
				var tip := Vector2(l[1].b, l[1].a); var L := xf.basis.y.y
				var f := room.fit(xf.origin, Vector2(l[1].r, l[1].g), tip, L, comb.normalized() * drift * leaf_give(L))
				if f[2] <= 0.0: stats["no_room"] = int(stats.get("no_room", 0)) + 1; continue
				if f[0] != Vector2.ZERO: stats["walled"] = int(stats.get("walled", 0)) + 1
				if f[2] < L: stats["shorter"] = int(stats.get("shorter", 0)) + 1
				xf.basis = leaf_frame(xf.basis.x.x * minf(f[2] / L * 1.15, 1.0), f[2], Vector2(xf.basis.z.x, xf.basis.z.z), f[1], f[0])
			l[0] = xf; grown.append(l)
		var gone := leaves.size() - grown.size()
		if gone > 0:
			t.leaves = grown; t.blades = grown.size()
			stats["not_sand"] = int(stats.get("not_sand", 0)) + gone; stats.blades -= gone; stats.tris -= gone * _blade_tris
		_rebuild(t)
		if style.has("meadow"): _note_tops(t.leaves)
		stats.seated += hits
		stats["seat_dy_cm"] = snappedf((float(stats.get("seat_dy_cm", 0.0)) * (stats.seated - hits) + dy * 100.0) / maxf(stats.seated, 1), 0.01)   # + = moved up
		stats.seat_moved_cm = snappedf((stats.seat_moved_cm * (stats.seated - hits) + moved * 100.0) / maxf(stats.seated, 1), 0.01)
		return

## Where the leaf tips are, for a hand that wants to comb them (Gary, 28 Dec: "She wants to touch. The water. The grass."): {"y": how high the top of the bed stands there, in the world,
## "share": 0 to 1, how close the leaves stand}, or {} where none grows within r of p. Out of a table filled once, as the leaves are planted: squares of a quarter of a metre with
## how many leaves stand in each and the sum of the tops round them (the bed's own top, bowed over as it lies in the current; the swaying is not in it). No leaf is looked at.
const TOP_M := 0.25
const TOP_FULL := 260.0             # leaves on a square metre where a meadow is at its closest
var _tops := {}                     # square (world x, z) -> Vector2(sum of the tops' heights, leaves)
func grass_top(p: Vector3, r: float) -> Dictionary:
	if not enabled: return {}
	var s := _tops_near(_tops, Vector2(p.x, p.z), r)
	if beds != null: s += beds.tops_near(p, r)
	return {} if s.y <= 0.0 else {"y": s.x / s.y, "share": minf(s.y / (TOP_FULL * _tops_area(r)), 1.0)}
static func _tops_area(r: float) -> float: return maxf(PI * r * r, TOP_M * TOP_M)
static func top_reach(q: Vector2, r: float) -> Rect2i:      # the squares whose middle lies within r, and always the one p is in
	var a := Vector2i(((q - Vector2(r, r)) / TOP_M).floor()); return Rect2i(a, Vector2i(((q + Vector2(r, r)) / TOP_M).floor()) - a + Vector2i.ONE)
static func top_in(q: Vector2, k: Vector2i, r: float) -> bool: return Vector2i((q / TOP_M).floor()) == k or q.distance_to((Vector2(k) + Vector2(0.5, 0.5)) * TOP_M) <= r
static func _tops_near(of: Dictionary, q: Vector2, r: float) -> Vector2:
	var o := Vector2.ZERO; var b := top_reach(q, r)
	for x in range(b.position.x, b.end.x): for z in range(b.position.y, b.end.y):
		var k := Vector2i(x, z)
		if of.has(k) and top_in(q, k, r): o += of[k]
	return o
func _note_tops(leaves: Array) -> void:
	for l in leaves: var x: Vector3 = l[0].origin; var k := Vector2i(floori(x.x / TOP_M), floori(x.z / TOP_M)); _tops[k] = _tops.get(k, Vector2.ZERO) + Vector2(x.y + 0.02 + minf(l[2].b, l[0].basis.y.y), 1.0)

func _rebuild(t: Dictionary) -> void:
	var leaves: Array = t.leaves
	for ti in t.sets.size():
		var st: Dictionary = t.sets[ti]
		st.idx = _tier_idx(leaves, shares[ti])
		_fill(st.mmi.multimesh, leaves, st.idx, chain != null)
	if chain != null:
		if t.get("at", -1) >= 0: chain.give_back(t.at)
		t.at = -1 if t.get("lazy", false) else chain.take(t.sets[0].mmi.multimesh.buffer); for m in t.sets.map(func(x): return x.mmi) + t.twins + ([t.shade] if t.get("shade") != null else []): m.set_instance_shader_parameter("chain_at", t.at)
	if t.get("shade") != null: _fill(t.shade.multimesh, leaves, _tier_idx(leaves, float(style.shade_share)), chain != null)

static func _tier_idx(leaves: Array, share: float) -> PackedInt32Array:
	var idx := PackedInt32Array()
	for i in leaves.size():
		if rank((leaves[i][2] as Color).r) < share: idx.append(i)
	return idx

static func _fill(mm: MultiMesh, leaves: Array, idx: PackedInt32Array, numbered := false) -> void:   # numbered: each leaf carries its place among all (LeafChain)
	if mm.instance_count != idx.size(): mm.instance_count = idx.size()
	for j in idx.size():
		var l: Array = leaves[idx[j]]
		var x: Transform3D = l[0]; x.basis.z.y = idx[j] if numbered else x.basis.z.y; mm.set_instance_transform(j, x); mm.set_instance_color(j, l[1]); mm.set_instance_custom_data(j, l[2])

## look/seagrass.gdshader's tile-blade curve on the CPU, for the jitter check (tests/test_grass_jitter.gd compares the two sources'
## numbers): the bend a blade has turned through at height share h, and where that puts a blade of length 1 (x, up, z).
const BEND_TURN := 0.6
static func bend_dir(b: Vector2, h: float) -> Vector3:
	var a := 1.0 - minf(h / BEND_TURN, 1.0)
	var m := b.length(); var t := m * (1.0 - a * a)
	var xz := b * (sin(t) / m) if m > 1e-5 else Vector2.ZERO
	return Vector3(xz.x, cos(t), xz.y)
static func bend_pos(b: Vector2, h: float) -> Vector3:
	return h * (0.173927 * (bend_dir(b, h * 0.069432) + bend_dir(b, h * 0.930568)) + 0.326073 * (bend_dir(b, h * 0.330009) + bend_dir(b, h * 0.669991)))
static func bend_limit(b: Vector2) -> Vector2:
	var m := b.length()
	return b * ((1.2 + 0.35 * tanh((m - 1.2) / 0.35)) / m) if m > 1.2 else b

## look/ribbon_leaf.gdshaderinc on the CPU, for what lays a leaf out before it is drawn (LeafRoom), for LeafChain.step and for the checks
## (tests/test_grass_jitter.gd holds the two sources together). q = the shader's Pose [foot, tip, d0, d1, wall, L]; the lean at height share h
## (rad), and where it is (m). be: how far what swims by has turned each of its LeafChain.N stretches.
const RIBBON_FOOT := 0.14
static func leaf_give(L: float) -> float: return 2.4 * L * L / (L * L + 0.2)
static func _cap(b: Vector2, a: float, c: float) -> Vector2:
	var m := b.length(); return b * ((a + (c - a) * tanh((m - a) / (c - a))) / m) if m > a else b
static func leaf_rise(h: float) -> float: return lerpf(RIBBON_FOOT, 1.0, h * h * h * (4.0 - 3.0 * h))
static func leaf_lean(h: float, q: Array) -> Vector2:
	var s := leaf_rise(h); var b := _cap((q[0] as Vector2).lerp(q[1], s) + ((q[2] as Vector2) * (1.0 - h) + (q[3] as Vector2) * h) * (h * leaf_give(q[5])), 1.45, 1.9)
	var w: float = (q[4] as Vector2).length()
	if w > 0.0 and w < 3.5: var n: Vector2 = q[4] / w; var over := b.dot(n) - (w - 1.0) * s; b -= n * 0.5 * (over + sqrt(over * over + 0.004))
	return b
static func leaf_dir(b: Vector2) -> Vector3:
	var m := b.length(); return Vector3(b.x * sin(m) / m, cos(m), b.y * sin(m) / m) if m > 1e-5 else Vector3.UP
static func leaf_bent(h: float, be: PackedVector2Array) -> Vector2:
	if be.is_empty(): return Vector2.ZERO
	var x := clampf(h * be.size(), 0.5, be.size() - 0.5) - 0.5; var i := mini(int(x), be.size() - 2); return be[i].lerp(be[i + 1], x - i)
static func leaf_curve(h: float, q: Array, be := PackedVector2Array()) -> Vector3:
	var s := Vector3.ZERO
	for g: Array in [[0.069432, 0.173927], [0.330009, 0.326073], [0.669991, 0.326073], [0.930568, 0.173927]]: s += float(g[1]) * leaf_dir(leaf_lean(h * g[0], q) + leaf_bent(h * g[0], be))
	return s * h * float(q[5])
static func leaf_rest(h: float, c: Vector3, rise: Vector2) -> Vector3:   # a leaf that hangs that low lies on the sand
	var r := 0.02 * smoothstep(0.0, 0.2, h) + rise.dot(Vector2(c.x, c.z)); var dy := c.y - r
	c.y = r + 0.5 * (dy + sqrt(dy * dy + 0.0025 * h * h)); return c

## No-jitter check (Gary 28 Nov, a rule for everywhere): the push the shader computes, replayed on the CPU at 9 probe points
## around the girl. Smooth motion has a small second difference frame to frame; a step (tick-rate stepping, a pusher popping
## in or out) shows as a spike. jitter.max_jerk_mm / p99_jerk_mm are the largest and 99th percentile second differences of
## the probes' bend offsets, scaled to 60 Hz frames (so 30/60/120 Hz read alike). The probes sit on a world-fixed 1 m grid
## near her (re-snapped, with the history reset, when she moves a metre away).
func _measure_jitter(arr: Array, delta: float, probe_rows := PackedVector4Array()) -> void:
	if girl_fn == null or delta <= 0.0: return
	var g: Vector3 = girl_fn.call() if movers != null or girl_capsule_fn == null else _girl_s
	var o := Vector3(round(g.x), g.y, round(g.z))
	if _probe_o == Vector3.INF or Vector2(o.x - _probe_o.x, o.z - _probe_o.z).length() > 0.5 or absf(g.y - _probe_o.y) > 0.5:
		_probe_o = o; _probe_hist.clear(); _probe_be.clear()
	var offs := PackedVector3Array()
	var tb := style.has("tile_blades")
	var L := 0.85 if tb else 0.6                 # the probe blade: a median tile blade or a strap
	var rest := current_dir.normalized() * 0.95 if tb else Vector2.ZERO   # a median tile blade's own bend (rad)
	for k in 9 if movers != null else 0:      # a median ribbon at each probe, the shader's own sum
		var foot := _probe_o + Vector3((k % 3 - 1) * 0.35, -0.3, (k / 3 - 1) * 0.35); var q := [comb.normalized() * 0.3, comb.normalized() * 1.3, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, 0.8]
		if _probe_be.size() < 9: var e := PackedVector2Array(); e.resize(LeafChain.N); _probe_be.append(e)
		var be: PackedVector2Array = _probe_be[k]; LeafChain.step(be, foot, q, 0.028, Vector2.ZERO, probe_rows, probe_rows.size() / 4, delta); _probe_be[k] = be; offs.append(leaf_curve(1.0, q, be))
	for k in 9 if movers == null else 0:
		var pr := _probe_o + Vector3((k % 3 - 1) * 0.35, -0.3, (k / 3 - 1) * 0.35)
		var tip := pr + (bend_pos(rest, 1.0) * L if tb else Vector3(0, L, 0))
		var off := Vector2.ZERO
		for v in arr:
			if v.w <= 0.0: continue
			var d: Vector3 = tip - Vector3(v.x, v.y, v.z)
			var r: float = v.w + 0.5 * L      # as the shader: radius w + L/2
			var sk := clampf(1.0 - d.length() / r, 0.0, 1.0)
			var dl := Vector2(d.x, d.z).length()
			if sk > 0.0: off += Vector2(d.x, d.z) / sqrt(dl * dl + 0.0225) * sk * sk * (3.0 - 2.0 * sk) * L * 1.6 * clampf(v.w / 0.3, 0.0, 1.0)
		if tb:
			offs.append(bend_pos(bend_limit(rest + off / (0.75 * L)), 1.0) * L)   # where the shader puts this blade's tip
			continue
		var ol := off.length(); var cap := 0.92 * L
		if ol > 1e-6: off *= cap * tanh(ol / cap) / ol
		offs.append(Vector3(off.x, 0.0, off.y))
	_probe_hist.push_back([offs, delta])
	if _probe_hist.size() > 3: _probe_hist.pop_front()
	if _probe_hist.size() == 3:
		# second derivative with uneven frame times, expressed per 60 Hz frame squared (so 30/60/120/144 Hz read alike)
		var d1: float = _probe_hist[1][1]; var d2: float = _probe_hist[2][1]
		var m := 0.0
		for k in 9:
			var o0: Vector3 = _probe_hist[0][0][k]; var o1: Vector3 = _probe_hist[1][0][k]; var o2: Vector3 = _probe_hist[2][0][k]
			var acc: Vector3 = 2.0 * ((o2 - o1) / d2 - (o1 - o0) / d1) / (d1 + d2)
			m = maxf(m, acc.length() * pow(1.0 / 60.0, 2.0) * 1000.0)
		_jerks.append(m)
		jitter.frames += 1
		jitter.max_jerk_mm = snappedf(maxf(jitter.max_jerk_mm, m), 0.01)
		if _jerks.size() % 30 == 0:
			var srt := _jerks.duplicate(); srt.sort()
			jitter.p99_jerk_mm = snappedf(srt[int(srt.size() * 0.99)], 0.01)

static func _still_water() -> Array:
	var k := PackedVector4Array(); k.resize(PlantSway.WAVES); k.fill(Vector4(0, 0, 1, 0)); var u := PackedVector4Array(); u.resize(PlantSway.WAVES); return [k, u, Vector2.ZERO, 0.0]

## How far out set ti is drawn (m, to the tile's near rim): as long as its leaves are all the shader keeps; the ribbons' first set, the one with
## smooth bends, only where a bend's steps could be seen (CLOSE_M).
const CLOSE_M := 2.0
func _set_end(ti: int) -> float: return CLOSE_M if ti == 0 and style.has("meadow") else thin_dist(shares[ti + 1])

## A/B switch for the perf runner ("grass_tiers"): off = the pre-29-Nov drawing (every blade out to thin_end, then the
## one-in-8 set), same blades, same shader.
var tiers_on := true
func set_tiers(on: bool) -> void:
	tiers_on = on
	for t in tiles:
		var sets: Array = t.sets
		var r_box := Vector2(t.aabb.size.x, t.aabb.size.z).length() * 0.5
		for ti in sets.size():
			var m: MultiMeshInstance3D = sets[ti].mmi
			if on:
				m.visible = enabled
				m.visibility_range_begin = 0.0 if ti == 0 else _set_end(ti - 1) + r_box
				m.visibility_range_end = _set_end(ti) + r_box if ti + 1 < sets.size() else 0.0
			else:
				m.visible = enabled and (ti == 0 or ti == sets.size() - 1)
				m.visibility_range_begin = 0.0 if ti == 0 else thin_dist(shares[-1]) + r_box
				m.visibility_range_end = thin_dist(shares[-1]) + r_box if ti == 0 else 0.0

## The water's mirror sees the bed at a quarter of the screen each way, where a leaf is far under a pixel and the shader widens it to one and a half:
## all of them at once cost it more triangles than any coral (23 Dec 2026, 155,000 in the key view). It draws the bed as if it lay MIRROR_FAR times
## as far off: fewer leaves, each wider (look/ribbon_leaf.gdshaderinc), from the coarse sets. Lever "mirror_light"; off = as the eye sees it.
const MIRROR_FAR := 2.0
var in_mirror := false
func set_mirror(on: bool) -> void:
	in_mirror = on; _push("mirror_far", MIRROR_FAR if on else 1.0)
	for t in tiles:
		if t.twins.is_empty(): continue
		for st in t.sets: st.mmi.layers = 1 << ((SeaFloorMap.FINE_PLANT_LAYER if on else SeaFloorMap.PLANT_LAYER) - 1)
		for m in t.twins: m.visible = on and enabled

func set_enabled(on: bool) -> void:
	enabled = on
	if beds != null: beds.visible = on
	for t in tiles:
		for st in t.sets: st.mmi.visible = on
		if t.get("shade") != null: t.shade.visible = on
		t.src.visible = not on
	if on: set_tiers(tiers_on)
	set_mirror(in_mirror)

## false = the meadow as until 29 Dec 2026 (it answers a touch only, comes back sooner, no waves of its own): for a film of both
var stir_on := true
func set_stir(on: bool) -> void:
	stir_on = on; _push("nap", 0.7 if on else 0.0); _push("hollow", 0.5 if on else 0.0)
	if chain != null: chain.rest = LeafChain.REST if on else 0.9; chain.lay_down()
	if sheet != null: sheet.settle()

func _push(what: String, v: Variant) -> void:
	for m: ShaderMaterial in [material, shade_mat] + kind_mats.values() + ([beds.material, beds.shade_mat] if beds != null else []): if m != null: m.set_shader_parameter(what, v)

## What swims by moves the water at the height of the leaves' tops: along with itself, and down under it (water is pressed away below a body that glides close over a bed). The nearer to the
## tops, the more; half a metre over them it is still felt. 29 Dec (Gary: "Maybe the force field is too big", then "Smaller still"): as strong under her, but little wider than herself (WIDE .70, LEAD_M .8, WASH .6, spread 1, WEAK 0 before; leaf_chain.glsl WEAK is what lets the grass beside her stand).
const OVER := 0.45                  # m
static var LEAD := 0.45                  # s: the water ahead of her head already makes way for where she will be this much later (a body pushes a wave before it)
static var LEAD_M := 0.25
static var WIDE := 0.14              # m: the water she moves reaches this far beyond her body at most
static var WASH := 0.4                  # how much of its speed goes down
func _stir(delta: float, rows: PackedVector4Array) -> void: stir(sheet, movers.ids, rows, delta, func(p): return grass_top(p, 0.4), girl_fn.call() if girl_fn != null else Vector3.ZERO)
static func stir(sheet: WaterSheet, ids: Array, rows: PackedVector4Array, delta: float, top_at: Callable, else_at: Vector3) -> void:
	var tops := {}; var mid := Vector3.INF
	for i in ids.size():
		var id = ids[i][0]
		if id is String and id == "lens": continue
		var p := rows[4 * i]; var q := rows[4 * i + 1]; var p0 := rows[4 * i + 2]; var q0 := rows[4 * i + 3]; var r := maxf(p.w, q.w); var A := Vector3(p.x, p.y, p.z); var B := Vector3(q.x, q.y, q.z)
		if id is String and id == "girl" and mid == Vector3.INF: mid = A
		var key = id if id is String else ids[i]
		if not tops.has(key): var g: Dictionary = top_at.call(0.5 * (A + B)); tops[key] = [float(g.y), float(g.share)] if not g.is_empty() else []
		if (tops[key] as Array).is_empty(): continue
		var gap := maxf(minf(A.y, B.y) - r - float(tops[key][0]), 0.0) / OVER; var v := (0.5 * (A + B) - 0.5 * Vector3(p0.x + q0.x, p0.y + q0.y, p0.z + q0.z)) / maxf(delta, 1e-4)
		if ids[i][1] is int and ids[i][1] == 0 and id is String: A += (v * LEAD).limit_length(LEAD_M)
		sheet.push(A, B, r, clampf(r * WIDE / 0.175, 0.10, maxf(WIDE, 0.10)), Vector3(v.x, WASH * Vector2(v.x, v.z).length() - 0.8 * v.y, v.z), exp(-gap * gap) * smoothstep(0.02, 0.14, r + 0.02))
	if mid == Vector3.INF: mid = else_at
	sheet.step(delta, Vector2(mid.x, mid.z))

func _process(delta: float) -> void:
	if not enabled or material == null: return
	var tp := Time.get_ticks_usec()
	_t += delta
	if movers != null:
		var eye := get_viewport().get_camera_3d()
		movers.frame(delta, float(frac_fn.call()), eye.global_position if eye != null else Vector3.ZERO, _boxes, _union if beds == null else _union.merge(beds.reach), Callable() if beds == null else beds.over)
		if beds != null and eye != null: beds.frame(eye.global_position, maxf(0.7 / tan(deg_to_rad(eye.fov) * 0.5), 1.0))
		if chain != null:
			var sway := WaterSway.now + [material.get_shader_parameter("sway_tau")] if flow_sway and not WaterSway.now.is_empty() else _still_water()
			if stirs and flow_sway and not WaterSway.now.is_empty(): sway.append(PlantSway.life(WaterSway.at_t, comb, 1.0 if stir_on else 0.0)); _push("life_k", sway[4][0]); _push("life_u", sway[4][1])
			var rows := movers.rows()
			if sheet != null and stir_on: _stir(delta, rows)
			if beds != null: beds.touch(movers, _t)
			if not kind_mats.is_empty(): _touch_kinds()
			chain.frame(delta, sway, movers, rows)
		if probe: _measure_jitter([], delta, movers.rows())
		stats["process_ms"] = snappedf(lerpf(float(stats.get("process_ms", 0.0)), (Time.get_ticks_usec() - tp) / 1000.0, 0.1), 0.001)
		return
	var arr := []
	# the girl now and her fading trail
	if girl_fn != null:
		var g: Vector3 = girl_fn.call()
		if _t - _last_sample >= TRAIL_DT:
			_trail.push_front({"p": g, "t": _t}); _last_sample = _t
			if _trail.size() > TRAIL_N: _trail.pop_back()
		if girl_capsule_fn != null:
			# her whole body bends the grass: head, middle and feet along her capsule (she lies flat when swimming). The capsule
			# moves once per game tick; drawn frames (30-144 Hz) take it interpolated between its last two ticks, or the bend
			# would step at the tick rate (Gary 28 Nov: "no jitter, a rule for everywhere")
			if _cap_cur.is_empty(): _tick_capsule()
			var a := clampf(float(frac_fn.call()), 0.0, 1.0) if interpolate else 1.0
			var c0: Vector3 = (_cap_prev[0] as Vector3).lerp(_cap_cur[0], a)
			_girl_s = c0
			var ax: Vector3 = (_cap_prev[1] as Vector3).lerp(_cap_cur[1], a).normalized()
			var hl: float = lerpf(_cap_prev[2], _cap_cur[2], a)
			for f in [-1.0, 0.0, 1.0]:
				var q: Vector3 = c0 + ax * hl * f
				arr.append(Vector4(q.x, q.y - 0.1, q.z, 0.5))
		else:
			arr.append(Vector4(g.x, g.y - 0.15, g.z, 0.5))
		for s in _trail:
			# eased settle (Gary 28 Nov: "rest back to its natural position in a slower, gentler way"): the blades let go slowly
			# at first and land softly, over TRAIL_TAU seconds, instead of an exponential snap
			var age := _t - float(s.t)
			var w := 0.45 * smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(0.25, TRAIL_TAU, age))   # eases in under her body, out slowly
			if w > 0.0: arr.append(Vector4(s.p.x, s.p.y - 0.15, s.p.z, w))   # reaches 0 smoothly: no cut-off pop
	# fish inside a meadow's box, nearest the camera first
	var cam := get_viewport().get_camera_3d()
	var cp := cam.global_position if cam else Vector3.ZERO
	# cheap tests first: near the camera (a pushed blade further than FISH_R is not seen moving), then the meadows' union box,
	# then each tile's box (precomputed, grown). The old loop tested every fish against every tile: thousands of AABB tests a frame.
	var fish := []
	var r2 := FISH_R * FISH_R
	for sc in schools:
		if not is_instance_valid(sc) or not "_cur" in sc or not "_prev" in sc: continue
		var cur: PackedVector3Array = sc._cur
		var prv: PackedVector3Array = sc._prev
		if cur.is_empty(): continue
		# the school steps per sim tick and draws its fish at _prev.lerp(_cur, _acc / sim.dt): take them exactly where it draws them
		var a: float = clampf(float(sc._acc) / float(sc.sim.dt), 0.0, 1.0) if "_acc" in sc and sc.sim != null else 1.0
		var same := prv.size() == cur.size()
		for i in cur.size():
			var p: Vector3 = prv[i].lerp(cur[i], a) if same else cur[i]
			if p.distance_squared_to(cp) > r2 or not _union.has_point(p): continue
			for b in _boxes:
				if (b as AABB).has_point(p):
					fish.append(p); break
	fish.sort_custom(func(a, b): return a.distance_squared_to(cp) < b.distance_squared_to(cp))
	# weights fade to 0 toward the FISH_N-th nearest (and toward FISH_R), so a fish entering or leaving the chosen set never pops
	var nf := mini(fish.size(), FISH_N)
	var d_cut: float = minf(FISH_R, fish[FISH_N].distance_to(cp)) if fish.size() > FISH_N else FISH_R
	for i in nf:
		var fw := 0.18 * (1.0 - smoothstep(d_cut * 0.6, d_cut, (fish[i] as Vector3).distance_to(cp)))
		if fw > 0.0: arr.append(Vector4(fish[i].x, fish[i].y, fish[i].z, fw))
	while arr.size() < PUSHERS: arr.append(Vector4.ZERO)
	arr.resize(PUSHERS)
	_push("pushers", PackedVector4Array(arr))
	# bounding sphere of the active pushers (most blades are far from all of them and skip the per-pusher loop)
	var lo := Vector3.INF; var hi := -Vector3.INF; var rmax := 0.0
	for v in arr:
		if v.w <= 0.0: continue
		lo = lo.min(Vector3(v.x, v.y, v.z)); hi = hi.max(Vector3(v.x, v.y, v.z)); rmax = maxf(rmax, v.w)
	if rmax > 0.0:
		var c := (lo + hi) * 0.5
		_push("push_bound", Vector4(c.x, c.y, c.z, (hi - lo).length() * 0.5 + rmax))
	else:
		_push("push_bound", Vector4(0, -1e6, 0, 0))
	_measure_jitter(arr, delta)
	stats["process_ms"] = snappedf(lerpf(float(stats.get("process_ms", 0.0)), (Time.get_ticks_usec() - tp) / 1000.0, 0.1), 0.001)
