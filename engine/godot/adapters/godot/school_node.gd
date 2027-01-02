## FishSchool 0.1.0 (Godot adapter for M31): one school in the world. Steps the engine-free sim (core/m31_school) at a
## fixed rate, on a worker thread by default, and draws every fish with one MultiMesh per LOD (fish/school_fish.gdshader
## carries the swim). Reads the world only through WorldQuery (floor, nearest surface) plus one swept ray per fish that
## is near rock, and the perceived actors (M08: the girl first) as {pos, vel, radius, kind}.
## Threading: world queries run on the main thread (physics), then the step runs on a WorkerThreadPool task while the
## frame renders, and the swept guard runs on the main thread when the task is collected. Drawing interpolates between
## the last two steps, so 30, 60 and 120 fps show the same school.
## Use: var s := FishSchool.new(); s.species_id = "trevally"; s.count = 160; s.home = Vector3(...); add_child(s)
##      s.actors = [{"pos": girl_pos, "vel": girl_vel, "radius": 0.3, "kind": "player"}]   (each frame, or set perceive)
class_name FishSchool
extends Node3D

const Sim := preload("res://core/m31_school/school_sim.gd")
const Species := preload("res://core/m31_school/school_species.gd")
const WorldQuery := preload("res://adapters/godot/world_query.gd")
const StandIn := preload("res://fish/standin_fish_mesh.gd")
const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const FarFish := preload("res://fish/far_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const Gait := preload("res://fish/gait.gd")
const Eats := preload("res://fish/eats.gd")
const Journey := preload("res://core/m31_school/journey.gd")
const NOTICE_M := 1.2                   # DEFAULT (m): a fish this close to her turns an eye on her
var notices := true                     # ... of its own accord (false: whoever thinks for these fish says when)
var thinks: Script = Sim                # who moves them: the school's own rules, or a script with the same state (blockout/family_sim.gd)
const Suction := preload("res://fish/suction.gd")
const SHADER := preload("res://fish/school_fish.gdshader")

@export var species_id := "lagoon_baitfish"
@export var wears := ""                 # an export's folder: this species' movement on another one's body (tools/fish_gaits.gd: one grey fish for all); "" = its own
@export var count := 0                  # 0 = the record's school_size
@export var seed_ := 1
@export var home := Vector3.ZERO        # metres, the school's home (its rock); the sim's origin
@export var tethered := true            # keep the record's home radius (false = roams, e.g. an open-water school)
@export var threaded := true
@export var body_m := -1.0              # metres; <= 0: the record's stand-in until the maker's glb gives it
@export var lod_dist := Vector2(12.0, 25.0)   # metres to the camera: LOD0 within x, LOD1 within y, LOD2 beyond (no shadow past 25 m, schoollab v47)
## LOD by the fish's length on screen in rendered pixels (perf thread, 28 Nov): LOD0 above x, LOD1 above y, LOD2 below, and never
## finer than lod_dist allows. A 52 cm trevally 12 m away is ~25 px long at fullscreen half-res, yet drew its 7.3k-triangle
## LOD0 (the key-frame school: 1.17 M triangles in the main pass and the pre-pass). Coarser LODs only past 10 % more (no flicker).
@export var lod_px := Vector2(120.0, 40.0)
## ... and longer than this on screen it draws the near level, when its export has one (maker cage/near.py: 58k triangles for 12k; a 52 cm
## trevally inside 1.3 m in a 1080 line frame, a 25 cm snapper inside 0.6 m): a handful of fish at most, whatever the school's size.
@export var near_px := 450.0
## Shadow by screen size (cost lever, 13 Dec 2026, cost line A24+A25: the arch juveniles added +23 % shadow triangles and their
## draws in every cascade): a fish shorter than this on screen (rendered px, the same measure as lod_px) casts no shadow. Its
## shadow is no bigger than the fish itself and falls further off under the soft 3.5 deg sun, so under ~16 px it can't read as a
## shape (schoollab v47 already dropped shadows past 25 m by distance; this is the same rule by what the screen can show).
@export var shadow_px := 16.0
@export var look := {}                  # shader overrides (back_colour, stripe, ...)
@export var collision_mask := 1
@export var overrides := {}             # record values replaced for this school only (e.g. depth_lo/depth_hi/R_home in a small tank)
@export var bank_gain := 1.0            # art multiplier on Thalassa's roll law (wildlife-ecosystem.js: 0.22 x yaw rate, cap 0.40 rad)
## D10 lead path (v8 life, 13 Dec 2026; core/m31_school/school_sim.gd): a closed path in world metres that a few informed fish
## follow; the school strings out behind them and bends where the path turns. [] = none (the school stays round its home).
@export var path := PackedVector3Array()
@export var path_speed_m := 0.0         # m/s of the path's travelling point; <= 0 = 0.9 x the record's cruise speed
@export var path_phase_m := 0.0         # metres along the path where the travelling point is at t = 0 (the school's head)
@export var lead_frac := 0.1            # share of informed fish (Couzin et al. 2005: ~5-10 % steer a school)
@export var home_radius_m := -1.0       # tether radius round home (or the path's travelling point), metres; < 0 = the record's
@export var spawn_len_m := -1.0         # a path school starts strung out over this length behind its head; <= 0 = from its count
@export var curious := -1.0             # calm-diver circling (Thalassa) gain; < 0 = the record's. A school on its way (a path) may set 0

var sim
var params: Dictionary
var actors: Array = []
var perceive: Array[Node3D] = []
var perceive_radius := 0.25             # metres: the girl's body radius (a capsule along her motion)
var perceive_half_len := 0.55           # metres: half her length less the radius (a swimming child is ~1.4-1.6 m)        # nodes perceived as actors (velocity from their motion), added to `actors`
var water_y = null                      # Callable(x, z, t) -> float, e.g. WorldRoot.water.water_y
var current = null                      # Callable(p, t) -> Vector3
var paused := false
var wq
var _seg: PhysicsRayQueryParameters3D  # the ray of segment_hit, kept
var seg_fn: Callable = segment_hit     # the swept guard's ray (tests may swap it)
var _acc := 0.0
var _shadow: MultiMeshInstance3D      # shadow-only LOD2 copy of the near fish
## What the water's mirror (SeaMirror, a quarter of the screen each way) and the map of the soft shadows (MoverShade, 3 cm a pixel) see in place of the
## four levels, which both of them drew as fine as the eye's camera does (Mac, 23 Dec 2026): every fish as FarFish, about 100 triangles, and one longer
## than MAPS_PX on screen (its mirror image a quarter of that) as the last level.
const MAPS_PX := 160.0
const MAPS_LAYERS := 1 << (SeaMirror.MIRROR_LAYER - 1) | 1 << (MoverShade.SHADE_LAYER - 1)
var _maps: Array[MultiMeshInstance3D] = []     # [the last level, FarFish]
## What the eye itself sees of a fish shorter than this on screen (rendered px; 23 Dec 2026): a simple fish made from the last level, about 250 triangles
## under x, 109 under y. In the lagoon's key view all 236 fish are 5 to 40 pixels long and had 694 triangles each, several to a pixel, and a pixel's
## painting is paid once for every triangle in it: 11 of 68 ms on the Mac. AO_FISH_FAR=0 or lever "fish_far" off = the last level however small.
const FAR_PX_ON := Vector2(70.0, 24.0)
static var FAR_PX := FAR_PX_ON if OS.get_environment("AO_FISH_FAR") != "0" else Vector2.ZERO
var _far: Array[MultiMeshInstance3D] = []      # the two of them, levels 4 and 5 of _place
var _place: Array[Slots] = []                  # one for each level (the 4 of _mm, the 2 of _far)
var _shown := PackedInt32Array()               # the level each fish was drawn from last frame, -1 = not drawn
## Which place of a level's MultiMesh a fish is drawn from. Godot keeps last frame's transform by place, not by fish, and TAA looks there for where a thing
## was: packed anew each frame, every fish behind one that left the view "came from" its neighbour, and blue smudges stood between them (found by the
## reef views thread, 23 Dec 2026). So a fish keeps its place while it stays in a level; an empty place is a fish of no size. Too many of those (`spare`
## triangles' worth, DEFAULT) and the last fish moves into the first of them, one a frame.
class Slots:
	const SPARE := 20000
	var of := PackedInt32Array(); var who := PackedInt32Array(); var top := 0; var fish := 0; var most := 0
	func _init(n: int, m: Mesh, all := n) -> void:      # room for n fish of a school of `all`
		of.resize(all); of.fill(-1); who.resize(n); who.fill(-1); var t := 0
		for q in m.get_surface_count(): t += maxi(m.surface_get_array_index_len(q), 3) / 3
		most = SPARE / maxi(t, 1)
	func start(mm: MultiMesh) -> void:
		if top - fish > most: leave(who[top - 1], mm)
		fish = 0
	func take(i: int) -> int:
		fish += 1
		if of[i] < 0: var k := who.find(-1); of[i] = k; who[k] = i; top = maxi(top, k + 1)
		return of[i]
	func leave(i: int, mm: MultiMesh) -> void:
		var k := of[i]
		if k < 0: return
		of[i] = -1; who[k] = -1; mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 1e-5), mm.get_instance_transform(k).origin))
	func drawn() -> int:
		while top > 0 and who[top - 1] < 0: top -= 1
		return top
## One body of the school and all that is drawn with it. The first is the species' own; each further one is another life of it (young, old, egg-full, rare, male), worn by the few fish that `forms` names.
## They swim, feel and look about as the others do: what a fish does is worked out by its number, and only what it is drawn with is another. Its levels hold its own fish alone, so nothing is drawn for the rest,
## and its words for the shader stand in a block of rows of their own (HeadMotion.page).
class Body:
	var asset := {}; var mm: Array[MultiMeshInstance3D] = []; var far: Array[MultiMeshInstance3D] = []; var place: Array[Slots] = []; var shadow: MultiMeshInstance3D; var maps: Array[MultiMeshInstance3D] = []
	var own: Array = []; var mms: Array[MultiMesh] = []      # the six levels in the order of `place`; null where the body has none
	var ns := 0; var nf := 0      # fish of this frame in the shadow's list, and in the simple one's
var forms := {}                         # {i: {form: "young", label: "Young longfin batfish", k: how long beside a grown one}}: fish i wears assets/creatures/<its species' folder>/<form>/. k unsaid = as the two exports are. Set before it enters the tree
var _bodies: Array[Body] = []
var _whose := PackedInt32Array()        # which body each fish wears; empty = all the first
var _grow := PackedFloat64Array()       # how long each is beside a grown one of its school (1 for all that wear the first body)
static var eye_plain := false          # a question for the bench, never the game: what would the eye's view cost with the maps' simple fish? (lever "eye_fish_coarse")
var _apart := false                    # the four levels are for the eye's camera alone now
var _lod := PackedByteArray()          # each fish's LOD last frame (hysteresis)
var _task := -1
var _prev := PackedVector3Array()
var _cur := PackedVector3Array()
var _eprev := PackedVector3Array()
var _ecur := PackedVector3Array()
var _bank := PackedFloat64Array()
var _mm: Array[MultiMeshInstance3D] = []
var _mat: ShaderMaterial
var _perceive_last := {}
var _actors_next: Array = []
var actor_fn = null                     # optional Callable(sim_t) -> actors, evaluated at the step's own time (tests, cutscenes)
# drawing reads only these snapshots, taken when a step is collected (never the sim's arrays mid-step)
var _ph_prev := PackedFloat64Array()
var _ph_cur := PackedFloat64Array()
var _d_v := PackedFloat64Array()
var _d_s := PackedFloat64Array()
var _d_yaw := PackedFloat64Array()
var step_ms := 0.0                      # last step's cost on its thread (ms)
var main_ms := 0.0                      # this frame's main-thread cost (queries + guard + drawing), ms

var use_asset := true                   # draw the creature maker's export when the species record names one and it is present
const WATCH_M := 2.5                    # DEFAULT: a fish follows a swimmer this near with its eyes
var watch: Node3D = null                # what every near fish looks at (a cutscene, a key frame); null = swimmers near it
var head = null                         # what each fish does with its mouth (fish/head_motion.gd; null = the export carries no head motion)
var gait: Gait = null                   # which fins carry this species and how it holds itself (fish/gait.gd, core/m31_school/gaits.json); null = one law for all, as to 28 Dec
var eats = null                         # how this species takes its food (fish/eats.gd); null = the one bite all shared to 28 Dec
var asset := {}                          # {meshes, swim, bl_m} of that export ({} = the stand-in)
var _swim_ph := PackedFloat64Array()     # drawing-side swim phase (the export's beat law), rad
var by_hand := {}                       # {i: {temper, build, coat}} what a level's record says of a fish by name (core/m36_individual); its number gives the rest
const HELD_PX := 60.0                    # px long: from here on a held fish has its moving face
var held := {}                          # {i: 0..1} how much of its own slow wander a fish keeps while it holds still for something (a guest at a cleaner); the picture alone wanders, its path never did
var vary_look := true                   # each fish its own size, beat rate, amplitude and slowly wandering pose
var _p_size := PackedFloat64Array()      # drawn size factor (on top of the sim's L), ~N(1, 0.10): ~11 % with L
var _p_rate := PackedFloat64Array()      # beat-rate factor, ~N(1, 0.06)
var _p_amp := PackedFloat64Array()       # swim amplitude factor, ~N(1, 0.10)
var _p_bc := PackedFloat64Array()        # where in its burst a phrase starts (0..1)
var _p_w := PackedFloat64Array()         # pose wander rates (curl, lean), rad/s
var _p_ph := PackedFloat64Array()        # pose wander phases
var _look_t := 0.0
var look_nose := PackedFloat64Array()   # drawn: how far its journey has it tipped (rad, + = nose up); empty = nobody has a journey
var look_pitch_off := PackedFloat64Array()  # drawn pitch offset (rad), each fish's own
var _noticed := {}                      # fish -> when it may turn an eye on her again
var suction = null                      # the water their bites draw in (fish/suction.gd; null = the export does not say where the mouth is)
var sits := PackedFloat32Array()       # 1 = fish i sits: its fins hold it up, its tail is still, it points where it points; between: it is about to land or to go (27 Dec, hawkfish); empty = nobody sits (blockout/blockout_dwell.gd sets it)
var seat_up := PackedVector3Array()    # ... and which way is up from its seat: it lies along it
var rolls := PackedFloat32Array()      # rad: how far fish i lies over because it wants to (a batfish that rubs its side on wood), its back toward its left when over 0; empty = nobody (blockout/blockout_round.gd)
var look_yaw_off := PackedFloat64Array()  # drawn heading offset about up (rad), each fish's own
var _k_bank_fast := 0.0; var _k_nose := 0.0; var _k_head := 0.0; var _k_yaw := 0.0; var _k_v := 0.0; var _k_bank := 0.0; var _k_bc_up := 0.0; var _k_bc_down := 0.0
var _cap := 2.5
var _u_min := 0.0; var _f_umin := 1.0; var _amp_flat := true
var _beat_tab_u := PackedFloat64Array(); var _beat_tab_f := PackedFloat64Array()
var smooth_look := true                 # zero-twitch drawing (Thalassa); false = the raw sim heading, speed and turn rate
var look_fwd := PackedVector3Array()     # drawn heading
var look_yaw := PackedFloat64Array()     # drawn turn rate about up (rad/s, + = left)
var look_v := PackedFloat64Array()       # drawn swim speed (BL/s)
var look_bend := PackedFloat64Array()    # drawn body bend
var look_rear := PackedFloat64Array()    # ... of its rear half, which comes to the turn later (fish/head_motion.gd trail)
var look_u := PackedFloat64Array()       # drawn wave speed (which swim table; BL/s)
var look_amp := PackedFloat64Array()     # drawn swim amplitude factor
var look_push := PackedFloat64Array()    # ... how hard its tail works for the change of speed it makes: 1 = it holds its speed (HeadMotion.push)
var look_coast := PackedByteArray()      # 1 while the fish swims burst-and-coast phrases (below U_min, with hysteresis)
var _bc_t := PackedFloat64Array()        # burst-and-coast: time into this fish's phrase (s); < 0 = steady swimming
var _bc_k := PackedFloat64Array()        # burst-and-coast: drawn amplitude factor (1 beating, eases to 0 in a glide)
const SLOW_BEND := 0.9                  # DEFAULT (BL/s): slower than this a turn bends the body no more than at this speed: a fish that hangs and turns slowly does it with its fins, not curled up
const BC_BEATS := 2.0                    # beats per burst (export r2: below U_min the engine swims beats then a glide)

func _ready() -> void:
	SeaFloorMap.mark_mover(self)   # moves: never frozen into the sea floor map (the water drew stale copies, Gary 28 Nov)
	var rec0 := Species.params(species_id)
	var aid: String = CreatureMesh.styled_id(rec0.get("asset", ""))   # the project style's export when shipped (fish/creature_school_mesh.gd)
	# the species record's own shader terms (school_species.json 'look'), and under a style whose candidate export this species
	# lacks, that style's light terms for today's coat ('look_in_style'.<style>: v8 life, the wrasse), then the node's own look
	var lk: Dictionary = (rec0.get("look", {}) as Dictionary).duplicate()
	var st: String = CreatureMesh.style()
	if st != "" and aid == String(rec0.get("asset", "")): lk.merge((rec0.get("look_in_style", {}) as Dictionary).get(st, {}), true)
	lk.merge(look, true)
	look = lk
	if wears != "": aid = wears
	if use_asset and CreatureMesh.available(aid):
		asset = CreatureMesh.load_species(aid, look)
		if not asset.is_empty() and body_m <= 0.0: body_m = asset.bl_m     # body length from the glb (agreed with the maker)
	params = Species.params(species_id, body_m, overrides)   # a place's own limits (a small tank's depth band, keys as the record: _m = metres)
	if home_radius_m >= 0.0: params.R_home = home_radius_m / params.bl_m
	if not tethered: params.R_home = 0.0
	var n: int = count if count > 0 else params.school_size
	Species.by_size(params, n, overrides)
	if curious >= 0.0: params.curious = curious
	if path.size() >= 3:
		var pts := []
		for q in path: pts.append((q - home) / params.bl_m)
		params.path = pts
		params.path_v = (path_speed_m if path_speed_m > 0.0 else 0.9 * params.v0 * params.bl_m) / params.bl_m
		params.path_phase = path_phase_m / params.bl_m
		params.lead_n = maxi(1, roundi(lead_frac * n))
	sim = thinks.new(); _beat_s = sim.dt
	sim.setup(params, n, seed_, params.bl_m, home)
	if sim.has_path():
		# strung out behind the head: a school of n at its spacing (d0 BL) about sqrt(n) fish long; width a third of that
		var ln: float = spawn_len_m / params.bl_m if spawn_len_m > 0.0 else sqrt(float(n)) * params.d0 * 1.6
		sim.spawn_on_path(ln, ln * 0.3)
	wq = WorldQuery.new(get_world_3d(), collision_mask)
	_mat = ShaderMaterial.new(); _mat.shader = SHADER
	for k in look: _mat.set_shader_parameter(k, look[k])
	_bodies.clear(); _whose.clear(); _grow.resize(n); _grow.fill(1.0); _bodies.append(_wear(asset, n, n)); _mm = _bodies[0].mm; _far = _bodies[0].far; _place = _bodies[0].place; _shadow = _bodies[0].shadow; _maps = _bodies[0].maps
	_take_forms(aid, n)
	_shown.resize(n); _shown.fill(-1)
	if asset.get("swim", {}).has("head_motion"):
		head = HeadMotion.new(asset.swim, n, seed_, _bodies.size())
		if head.has_water(): suction = Suction.new(); add_child(suction)
		var whos := PackedInt64Array(); for i in n: whos.append(CreatureMesh.Individual.of(seed_, i))
		var who_tex := CreatureMesh.who_table(whos, by_hand, 1.0 if vary_look else 0.0)
		for p in _bodies.size():
			var b := _bodies[p]; var at := p * HeadMotion.ALL_ROWS
			for m in b.asset.meshes: for q in CreatureMesh.materials(m): q.set_shader_parameter("head_tex", head.tex); q.set_shader_parameter("who_tex", who_tex)
			for lod in b.mm.size(): b.mm[lod].set_instance_shader_parameter("head_row", at + lod)
			for k in 2:      # the simple fish keep their own build and tint (who_tex), in a second block of rows: its mouth and fins stay at rest
				var fm: Mesh = b.far[k].multimesh.mesh; b.far[k].set_instance_shader_parameter("head_row", at + HeadMotion.FAR_ROW + k)
				for q in fm.get_surface_count(): fm.surface_get_material(q).set_shader_parameter("head_tex", head.tex); fm.surface_get_material(q).set_shader_parameter("who_tex", who_tex)
			b.shadow.set_instance_shader_parameter("head_row", at + 4); b.maps[0].set_instance_shader_parameter("head_row", at + 4)
	var moves: Dictionary = Journey.record(String(rec0.get("asset", ""))) if not asset.is_empty() else {}
	gait = Gait.new(moves.body, asset.swim, n, seed_) if moves.has("body") else null
	if head != null: head.gait = gait; if gait != null and gait.box > 0.0: head.shelled()
	if gait != null: _set_waves()
	eats = Eats.new(moves.eats, n, seed_) if moves.has("eats") and Eats.on and head != null else null
	if eats != null: head.feeds(eats)
	if head != null and OS.get_environment("AO_BREATH") != "0": head.breathes(moves.get("breath", {}))
	if gait != null and thinks == Sim and sim.go != null: _d_nose.resize(n); if sim.go.rolls_any: rolls.resize(n)
	if _d_nose.size() == n and sim.go.sits_any: sits.resize(n); seat_up.resize(n); seat_up.fill(Vector3.UP); sim.go.sit_h = _belly()
	if head != null: head.sits = sits
	for b in _bodies: if b.asset.get("meshes", []).size() > 3: CreatureMesh.through_from(b.asset.meshes[3], near_px)
	for c in get_children():      # their materials stand: each keeps only what it uses of the creature program (look/program_fit.gd)
		if c is MultiMeshInstance3D:
			ProgramFit.fit(c.material_override)
			if c.material_override == null and c.multimesh.mesh: for q in CreatureMesh.materials(c.multimesh.mesh): ProgramFit.fit(q)
	if label != "": add_to_group("observe_subjects")
	_spawn_outside_rock()
	_take_snapshot(); _take_snapshot()
	_bank.resize(n)
	_swim_ph.resize(n)
	for i in n: _swim_ph[i] = sim.phase[i]
	_bc_t.resize(n); _bc_k.resize(n)
	look_fwd.resize(n); look_yaw.resize(n); look_v.resize(n); look_bend.resize(n); look_rear.resize(n); look_u.resize(n); look_amp.resize(n); look_push.resize(n); look_push.fill(1.0)
	look_nose.resize(n if gait != null and thinks == Sim else 0); look_nose.fill(0.0)
	look_coast.resize(n)
	for i in n: look_fwd[i] = sim.e[i]; look_v[i] = sim.v[i]
	_vary_setup(n)
	_cap = params.get("bend_cap", 2.5)
	_swim_setup()
	var rb := RandomNumberGenerator.new(); rb.seed = seed_ * 31 + 5
	for i in n: _bc_t[i] = rb.randf() * 3.0; _bc_k[i] = 1.0      # staggered phrases, so the school doesn't pulse together

## The levels, the two simple fish, the shadow's copy and the maps' copies of one body, with room for n fish of the school's `all`.
func _wear(asset_: Dictionary, n: int, all: int) -> Body:
	var b := Body.new(); b.asset = asset_
	for lod in (3 if b.asset.is_empty() else b.asset.meshes.size()):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = b.asset.meshes[lod] if not b.asset.is_empty() else StandIn.build(lod)
		mm.instance_count = n
		mm.visible_instance_count = 0
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		if b.asset.is_empty(): mi.material_override = _mat     # an export carries its own materials per surface
		mi.top_level = true
		# near fish draw full detail but cast their shadow from the LOD2 mesh (shadow below): a shadow on sand 2 m down
		# can't show 8k-triangle fins, and every cascade drew it (key-frame view: ~7 M of 10.9 M triangles were fish shadows)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # far fish cast no shadow at all (schoollab v47, Gary 2 Nov)
		mi.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))   # fish roam; culled per fish below
		add_child(mi)
		b.mm.append(mi)
	for k in 2:
		var c := MultiMeshInstance3D.new(); var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true
		mm.mesh = _far_mesh(b.asset, b.mm[2].multimesh.mesh, FarFish.SOME if k == 0 else FarFish.FEW, false); mm.instance_count = n; mm.visible_instance_count = 0; c.multimesh = mm; c.top_level = true
		if b.asset.is_empty(): c.material_override = _mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.custom_aabb = b.mm[2].custom_aabb; add_child(c); b.far.append(c)
	for m in [b.mm[0], b.mm[1], b.mm[2], b.mm[3] if b.mm.size() > 3 else b.mm[2], b.far[0], b.far[1]]: b.place.append(Slots.new(n, m.multimesh.mesh, all))
	# shadow proxy: the LOD2 mesh, shadows only, for every fish nearer than lod_dist.y (the ones that cast shadows before)
	var smm := MultiMesh.new()
	smm.transform_format = MultiMesh.TRANSFORM_3D; smm.use_custom_data = true
	smm.mesh = b.asset.meshes[2] if not b.asset.is_empty() else StandIn.build(2)
	smm.instance_count = n; smm.visible_instance_count = 0
	b.shadow = MultiMeshInstance3D.new(); b.shadow.multimesh = smm; b.shadow.top_level = true
	if b.asset.is_empty(): b.shadow.material_override = _mat
	b.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	b.shadow.custom_aabb = AABB(Vector3(-1e4, -1e4, -1e4), Vector3(2e4, 2e4, 2e4))
	add_child(b.shadow)
	var fmm := MultiMesh.new()
	fmm.transform_format = MultiMesh.TRANSFORM_3D; fmm.use_custom_data = true; fmm.mesh = _far_mesh(b.asset, smm.mesh); fmm.instance_count = n; fmm.visible_instance_count = 0
	for mm in [smm, fmm]:      # (while the levels are apart the shadow copy throws none: its list is the mirror's then)
		var c := MultiMeshInstance3D.new(); c.multimesh = mm; c.top_level = true; c.visible = false
		if b.asset.is_empty(): c.material_override = _mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; c.custom_aabb = b.shadow.custom_aabb; c.layers = MAPS_LAYERS
		add_child(c); b.maps.append(c)
	b.own = [b.mm[0], b.mm[1], b.mm[2], b.mm[3] if b.mm.size() > 3 else null, b.far[0], b.far[1]]
	for m in b.own: b.mms.append(m.multimesh if m else null)
	return b

## The bodies of those that `forms` names. A form that is not in the store, or was made with other levels than the species' own, is left out: the fish wears the common body then.
func _take_forms(aid: String, n: int) -> void:
	var own := {}; for i in forms: own[int(i)] = forms[i]      # (a level's record has its numbers as words)
	forms = own; var by := {}
	for i in forms: if i < n: by.get_or_add(String(forms[i].form), []).append(i)
	if by.is_empty() or asset.is_empty(): return
	for f: String in by:
		var a: Dictionary = CreatureMesh.load_species(aid + "/" + f, look)
		if a.is_empty() or a.meshes.size() != asset.meshes.size() or a.swim.has("head_motion") != asset.swim.has("head_motion"): push_warning("%s has no body %s that fits" % [aid, f]); continue
		if _whose.is_empty(): _whose.resize(n)
		FirstPicture.rest(get_tree() if is_inside_tree() else null)      # each body goes to the graphics card in a picture of its own: what one picture may hand over is small
		for i: int in by[f]: _whose[i] = _bodies.size(); _grow[i] = float(forms[i].get("k", a.bl_m / asset.bl_m))
		_bodies.append(_wear(a, by[f].size(), n))

## A few fish of a place that swim by themselves can be filmed when the place has a name for them: the one nearest to where she looks.
var label := ""; var doing := "swimming about"
func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	var best := -1; var most := 0.0
	for i in _cur.size():
		var d := _cur[i] - eye; if d.length_squared() > 144.0: continue
		var c := fwd.dot(d.normalized()); if c > most: most = c; best = i
	if best < 0: return {}
	var long := grown(best, sim.bl * sim.L[best] * _p_size[best]); return {"id": "%s_%d" % [name, best], "species": species_id, "name": called(best, label), "pos": _cur[best], "head": drawn_heading(best), "long": long, "radius": long * 0.6, "calm": 1.0 - clampf(_d_s[best], 0.0, 0.9), "doing": doing}

## What a film calls fish i, and how long it is, when a place knows its kind by `label` and has it `long` m.
func called(i: int, label: String) -> String: return forms[i].get("label", label) if i < _whose.size() and _whose[i] > 0 else label
func grown(i: int, long: float) -> float: return long * _grow[i] if i < _grow.size() else long

## Fish spawned behind rock (the school's start cloud overlapping a reef) move to free spots of the cloud (seeded).
func _spawn_outside_rock() -> void:
	if not is_inside_tree(): return
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919 + 17
	for i in sim.N:
		var wp: Vector3 = sim.origin + sim.x[i] * sim.bl
		if segment_hit(home, wp).is_empty(): continue
		# a fish spawned behind rock moves to a free spot of the spawn cloud (not onto home: that packs them)
		var sp: float = sim.p.spread / 2.5
		for _try in 32:
			var q := Vector3(r.randf_range(-1, 1), r.randf_range(-0.3, 0.3), r.randf_range(-1, 1)) * sp * 2.0
			if segment_hit(home, sim.origin + q * sim.bl).is_empty():
				sim.x[i] = q
				break
	sim.x_prev = sim.x.duplicate()

func env() -> Dictionary:
	# floor rays start above the home but never more than 0.5 m over the water there: a fish is never above its
	# water, and a roof over the water (a tank's room, a cave ceiling over a pool) must not read as the floor
	wq.top = home.y + 40.0
	if water_y != null: wq.top = minf(wq.top, float(water_y.call(home.x, home.z, 0.0)) + 0.5)
	var d := {"floor_height": wq.floor_height, "floor_below": _floor_below, "nearest_surface": wq.nearest_surface, "segment_hit": seg_fn}
	if water_y != null: d["water_y"] = water_y
	if current != null: d["current"] = current
	return d

## The floor under a fish: the first face below its own position (floor_height starts at `top`, so a fish swimming under an arch
## lintel or a table coral's plate took that top face for its floor and the depth band lifted it into the rock; 13 Dec 2026).
## The ray from `top` is tried first: when its first face lies below the fish, nothing lies between the fish and that face, so it
## IS the floor under the fish (same ray, same answer as floor_height). Only when that face is above the fish is a second ray cast
## from the fish itself.
func _floor_below(x: float, y: float, z: float) -> float:
	var f: float = wq.floor_height(x, z)
	if f <= y: return f
	var h: Dictionary = wq.ray_down(x, z, y, 80.0)
	return h.position.y if not h.is_empty() else -INF

## The swept guard's ray (world metres): {point, normal, on = whose it is} of the first face from a to b, or {}.
func segment_hit(a: Vector3, b: Vector3) -> Dictionary:
	if _seg == null: _seg = PhysicsRayQueryParameters3D.new()
	_seg.collision_mask = collision_mask; _seg.from = a; _seg.to = b
	var h := get_world_3d().direct_space_state.intersect_ray(_seg)
	return {} if h.is_empty() else {"point": h.position, "normal": h.normal, "on": h.collider}

func _snapshot_x() -> PackedVector3Array:
	var out := PackedVector3Array(); out.resize(sim.N)
	for i in sim.N: out[i] = sim.origin + sim.x[i] * sim.bl
	return out

func _update_actors(delta: float) -> void:
	var list := actors.duplicate()
	for nd in perceive:
		if not is_instance_valid(nd): continue
		var pnow := nd.global_position
		var last: Vector3 = _perceive_last.get(nd.get_instance_id(), pnow)
		_perceive_last[nd.get_instance_id()] = pnow
		var vel := (pnow - last) / maxf(delta, 1e-4)
		var ax := vel.normalized() if vel.length() > 0.05 else nd.global_basis.x.normalized()
		list.append({"pos": pnow, "vel": vel, "radius": perceive_radius, "axis": ax, "half_len": perceive_half_len, "kind": "player"})
	_actors_next = list      # handed to the sim only when no step is in flight (no race with the worker)

func _step_actors() -> Array:
	var list := _actors_next.duplicate()
	if actor_fn != null: list.append_array(actor_fn.call(sim.t))
	return list

## What the world tells the school, given to it only between two of its steps. Written straight into the sim (until 28 Dec 2026) the light changed under the step in flight, now before and now after
## it was read, so the same moment was never swum twice the same way: the approved pictures (tests/look_check.py LC1) differed from run to run.
var light := 1.0; var water_c := 0.2
func _hand_over() -> void:
	if thinks == Sim or actor_fn != null: sim.actors = _step_actors()
	sim.light = light; sim.water_c = water_c

## Wait for the step in flight without collecting it, so sim.* can be read; what is drawn does not change.
var _joined := false
func _join() -> void:
	if _task >= 0 and not _joined: WorkerThreadPool.wait_for_task_completion(_task); _joined = true

func _collect() -> void:
	if _task >= 0:
		var tw := Time.get_ticks_usec()
		_join()
		wait_ms = (Time.get_ticks_usec() - tw) / 1000.0   # time the caller blocked on the worker (0 when it had a whole interval)
		_task = -1; _joined = false
		var t0 := Time.get_ticks_usec()
		sim.guard(seg_fn)
		main_ms += (Time.get_ticks_usec() - t0) / 1000.0
		_take_snapshot()

var _meal := []                         # who is at its food, as the journey last said: [bites, act, seconds in it, there, its length]
var _d_nose := PackedFloat64Array()     # how far each fish's journey has it tipped (rad, + = nose up)
func _take_snapshot() -> void:
	if _d_nose.size() == sim.N:
		var go = sim.go; _d_nose = go.pitch.duplicate()
		if go.rolls_any: for i in sim.N: rolls[i] = go.roll[i]
		if go.sits_any: for i in sim.N: sits[i] = go.seated[i]
		if go.spines_any: for i in sim.N: gait.raise[i] = int(go.spines(i))
	if eats != null and _d_nose.size() == sim.N: _meal = sim.go.meal(); sim.go.deeper = eats.deeper.duplicate()
	_prev = _cur; _eprev = _ecur; _ph_prev = _ph_cur
	_cur = _snapshot_x(); _ecur = sim.e.duplicate(); _ph_cur = sim.phase.duplicate()
	_d_v = sim.v.duplicate(); if eats != null and _d_nose.size() == sim.N: for i in sim.N: _d_v[i] = maxf(_d_v[i], sim.go.down_v[i])      # (what swims down to its food works for it)
	_d_s = sim.s.duplicate(); _d_yaw = sim.yaw_rate.duplicate()

## The first step of the whole game is thought here, not on another core: the schools' first steps start side by side, and a line that Godot 4.7 has never run must not be met by two cores at once
## (tools/core_ops.py; the thinking has about 150 such lines, it reads its numbers from a dictionary: 1 Jan 2027).
static var _thought := false
const ALONE := 1 << 40      # _task when nobody has to be waited for
func _threaded_step() -> void:
	var t0 := Time.get_ticks_usec()
	sim.step({})
	step_ms = (Time.get_ticks_usec() - t0) / 1000.0

## Advance by delta seconds (called from _process; tests call it directly with a fixed delta).
var _draw_dt := 1.0 / 60.0
var draw_ms := 0.0
var wait_ms := 0.0                      # last collect's block on the worker step (not in main_ms)

## Advance the school by delta seconds. draw=false steps only (for a fixed physics tick); then call draw_now() once per
## rendered frame from _process.
## A small group with a mind of its own (a family, a pair, a cleaner's guests) thinks half as often while the camera looks away from all of it, in steps twice as long: its story goes on at the same pace,
## and it is back at the full pace the moment one of them, or a place named in `also`, comes near the picture. Wide: 70 degrees off its middle, the corner of the widest picture lies 55 off. No camera (a test) = looked at
var also := PackedVector3Array(); var _beat_s := 1.0 / 30.0
func _behind_her() -> bool:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null; if c == null: return false
	var at := c.global_position; var fw := -c.global_basis.z
	for p in also: if _near_picture(p - at, fw): return false
	for q: Vector3 in sim.x: if _near_picture(q * sim.bl + sim.origin - at, fw): return false
	return true
## The one who ticks such a group asks this first: the seconds to work through now, or 0 = nobody can see it, its turn comes (once a thought, 15 times a second). `unseen`: she is too far off as well (its owner knows how far it is drawn).
## WHY: between two thoughts there is nothing to work out but the way the picture takes from one to the next, and there is no picture. A group cost .05 ms a tick behind her back, the garden has ten (2 Jan 2027).
var _due := 0.0; var _begun := false; var _gone := false
func due(delta: float, unseen := false) -> float:
	_due += delta; _gone = unseen
	if _begun and _due < (4.0 if unseen else 2.0) * _beat_s - 0.5 * delta and (unseen or not _by_her() and _behind_her()): return 0.0
	_begun = true; var all := _due; _due = 0.0; return all
## Farther off than a hundred of its lengths (seven pixels of a screen 1920 wide, blockout_dwell.gd): it thinks at half the pace, and is drawn between two thoughts as smoothly as before
func _tiny() -> bool:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null; if c == null: return false
	var at: Vector3 = (c.global_position - sim.origin) / sim.bl
	for i in sim.N: if at.distance_squared_to(sim.x[i]) < 1e4 * sim.L[i] * sim.L[i]: return false
	return true
## Someone is within a few steps of one of them, maybe with her back to it: it has to get out of the way at once (the snapper let a rushing visitor come to 9 cm instead of 21 when it was asked 15 times a second)
func _by_her() -> bool:
	for a in actors: for q: Vector3 in sim.x: if (q * sim.bl + sim.origin).distance_squared_to(a.pos) < 25.0: return true
	return false
func _near_picture(d: Vector3, fw: Vector3) -> bool: return d.length_squared() < 2.25 or fw.dot(d) > 0.34 * d.length()

func advance(delta: float, draw := true) -> void:
	_draw_dt = delta
	main_ms = 0.0
	wait_ms = 0.0
	if paused:
		if draw: _draw(1.0)
		return
	_update_actors(delta)
	_acc += delta
	if threaded:
		# pipelined: when a step's time is up, collect the step that ran during the last frame(s) and start the next,
		# so each step gets a whole sim interval on its worker; at most one in flight
		_acc = minf(_acc, 3.0 * sim.dt)
		if _acc >= sim.dt:
			_collect()
			_acc -= sim.dt
			# below 30 fps: one extra step here on the main thread keeps the school in real time (down to 15 fps)
			if _acc >= sim.dt:
				_hand_over()
				sim.step(env())
				_take_snapshot()
				_acc -= sim.dt
			_hand_over()
			var t0 := Time.get_ticks_usec()
			sim.world_queries(env())
			main_ms += (Time.get_ticks_usec() - t0) / 1000.0
			if _thought: _task = WorkerThreadPool.add_task(_threaded_step, true, "fish school step")
			else: _thought = true; _joined = true; _threaded_step(); _task = ALONE
		# drawn one step behind the sim (the step in flight), interpolated over its interval
		if draw: _draw(clampf(_acc / sim.dt, 0.0, 1.0))
	else:
		var guard := 0
		if thinks != Sim and _acc >= _beat_s: sim.dt = _beat_s * (4.0 if _gone else 2.0 if _tiny() or _behind_her() else 1.0)
		while _acc >= sim.dt and guard < 4:
			var t0 := Time.get_ticks_usec()
			_hand_over()
			sim.step(env() if thinks == Sim else {})      # (another mind asks the world itself)
			step_ms = (Time.get_ticks_usec() - t0) / 1000.0
			_take_snapshot()
			_acc -= sim.dt
			guard += 1
		if guard == 4: _acc = 0.0      # a hitch: drop time rather than spiral
		if draw: _draw(clampf(_acc / sim.dt, 0.0, 1.0))

## Draw once per rendered frame when advance() runs on a physics tick with draw=false. since_tick = render time since
## the last advance() (e.g. Engine.get_physics_interpolation_fraction() / Engine.physics_ticks_per_second).
func draw_now(since_tick := 0.0, frame_delta := 1.0 / 60.0) -> void:
	_draw_dt = frame_delta
	var keep := main_ms
	main_ms = 0.0
	_draw(clampf((_acc + since_tick) / sim.dt, 0.0, 1.0))
	draw_ms = main_ms
	main_ms = keep + draw_ms

## Finish any step in flight (tests, before reading the state).
func sync() -> void:
	_collect()

func _process(delta: float) -> void:
	advance(delta)

func _exit_tree() -> void:
	_join(); _task = -1; _joined = false

## The level a fish draws: by its length on screen (px) and no finer than its distance allows (by_dist). 3 = the near level (has_near), finest of
## all, whatever the distance says. A fish gives up the level it has (was) only 10 % under the size that won it (no flicker).
static func pick_level(px: float, was: int, by_dist: int, has_near: bool, at: Vector2, near_at: float) -> int:
	if has_near and px * (1.1 if was == 3 else 1.0) > near_at: return 3
	return maxi(by_dist, 0 if px * (1.1 if was == 0 or was == 3 else 1.0) > at.x else (1 if px * (1.1 if was != 2 else 1.0) > at.y else 2))

## The last level, or one of the two simple fish (4, 5) for a fish too short on screen for it; the same 10 % before it gives a finer one up.
static func pick_far(px: float, was: int, at: Vector2) -> int:
	if px * (1.1 if was >= 0 and was <= 3 else 1.0) > at.x: return 2
	return 4 if px * (1.1 if was >= 0 and was <= 4 else 1.0) > at.y else 5

## The eyes of the fish near the camera: on `watch` if a scene names one, else on whoever swims within WATCH_M, for a few seconds at a time.
func _watch(alpha: float) -> void:
	if watch == null and _actors_next.is_empty(): return
	for i in _lod.size():
		if _lod[i] != 0 and _lod[i] != 3: continue
		var pos := _prev[i].lerp(_cur[i], alpha); var to := Vector3.INF
		if watch != null and is_instance_valid(watch): to = watch.global_position - pos
		elif sin(TAU * (0.11 * _look_t + 0.37 * i)) > -0.2:      # (a fish that never looks away is a camera)
			for a in _actors_next: if (a.pos - pos).length() < minf(WATCH_M, to.length()): to = a.pos - pos
		if to != Vector3.INF:
			var way := fish_basis(drawn_heading(i), _bank[i]).inverse() * to; head.look(i, way)
			# close by it turns an eye on her, once in a while and not all together (its own clock); the curious ones do it more
			if notices and _lod[i] == 3 and to.length() < NOTICE_M and _look_t > _noticed.get(i, 0.0): _noticed[i] = _look_t + 9.0 + 14.0 * fposmod(0.618 * i + 0.37 * _look_t, 1.0); head.show(i, "her", 0.7, way)

## What each fish looks like this frame and where it stands is worked out apart from the drawing, CHUNK fish at a time on the processor's other cores
## (24 Dec 2026: it was a loop on the main thread, 5 to 7 of the Mac's 38 ms in the key view). _pose only touches fish i's own places in the arrays, so the
## answer is the same whoever works it out, and in what order.
# Which fish are drawn with all their fins' own strokes, and swung by them (fish/gait.gd): those whose face is drawn (level 0), and of the rest the FINE_MOST largest on screen, of all schools together, if
# they are at least FINE_PX long. The others keep their own tail, turns and ways. The limit follows how many there were in the last frame; a fish passes from one to the other over FINE_S.
const FINE_PX := 90.0          # DEFAULT (px on screen): its side fins are some 15 px long there
const FINE_MOST := 60          # speed thread, 28 Dec
const FINE_S := 0.4            # DEFAULT (s)
static var _fine_frame := -1; static var _fine_n := 0; static var _fine_px := FINE_PX
const CHUNK := 40                       # DEFAULT: fish a task takes; a school smaller than two of these stays on the main thread
var _want := PackedInt32Array()         # the level each fish asks for this frame, -1 = out of the view
var _size := PackedFloat32Array()       # its length, m ...
var _px := PackedFloat32Array()         # ... and on screen
var _near := PackedByteArray()          # 1 = drawn at the near level when last seen (its feelings show)
var _sharp := PackedByteArray()         # 2 = its face can be seen, 1 = drawn, too small for that, 0 = out of the view
var _xf: Array[Transform3D] = []
var _swung := PackedVector3Array()      # how its strokes turn it: how fast to its left (rad/s), how far its right side hangs down, how far to its left (rad)
var _cd := PackedColorArray()
var _bend_front := 1.0; var _bend_rear := 1.0; var _most_bend := 2.5; var _bend_k := 1.0; var _slow_bend := 0.3; var _turn_most := 2.15; var _yaw_most := 3.5; var _sway := 1.0; var _bank_k := 0.22; var _bank_most := 0.40; var _wings := false; var _waves := false; var _boxed := false      # how a turn's bend is shared out between the front of the body and the part behind the ribs
var _strokes := false                   # its strokes swing and lift the drawn fish (not one that a story moves: that keeps its mouth where the story put it)
var _at_alpha := 0.0; var _at_eye := Vector3.ZERO; var _at_planes: Array[Plane] = []; var _at_kpx := 1e9; var _at_cam := false

## (nothing in here, nor in what it calls, may leave a side of an operator open, `x != null` least of all: two cores that meet such a line for the very first time together can crash Godot 4.7: tools/core_ops.py, 1 Jan 2027)
func _pose(chunk: int) -> void:
	var lx: float = lod_dist.x * lod_dist.x; var ly: float = lod_dist.y * lod_dist.y; var bl: float = sim.bl; var L: PackedFloat64Array = sim.L
	var has_asset := not asset.is_empty(); var has_near := _at_cam and _mm.size() > 3; var alpha := _at_alpha; var air := WorldRoot.sea_air
	for i in range(chunk * CHUNK, mini((chunk + 1) * CHUNK, _want.size())):
		var pos := _prev[i].lerp(_cur[i], alpha)
		var r: float = bl * L[i] * _p_size[i] * _grow[i]
		# skip fish outside the view (plus a body length)
		var inside := true
		for pl: Plane in _at_planes:
			if pl.distance_to(pos) > r + air: inside = false; break
		_look(i, alpha, inside)
		if not inside: _want[i] = -1; _sharp[i] = 0; continue
		var d2 := pos.distance_squared_to(_at_eye)
		var px := r * _at_kpx / maxf(sqrt(d2), 1e-3)                 # the fish's length on screen, rendered px
		var lod := pick_level(px, _lod[i], 0 if d2 < lx else (1 if d2 < ly else 2), has_near, lod_px, near_px)
		if lod == 1 and px > HELD_PX and held.has(i): lod = 0
		_lod[i] = lod; _near[i] = 1 if lod == 3 else 0; _sharp[i] = 2 if lod == 0 or lod == 3 else 1      # (further off a mouth is under a few pixels)
		if lod == 2 and _at_cam: lod = pick_far(px, _shown[i], FAR_PX)
		_want[i] = lod; _size[i] = r; _px[i] = px
		var at := fish_basis(drawn_heading(i), _bank[i])
		if _strokes and gait.show[i] > 0.0: var sw: Vector4 = gait.thrown(i, _swim_ph[i]); at = at * Basis.from_euler(Vector3(sw.z, sw.x, sw.y)); pos += at.y * sw.w * r; _swung[i] = Vector3((sw.x - _swung[i].z) / maxf(_draw_dt, 1e-3), sw.z, sw.x)      # (its strokes carry the whole fish)
		_xf[i] = Transform3D(at.scaled(Vector3(r, r, r)), pos)
		_cd[i] = Color(_swim_ph[i], look_u[i], look_bend[i] * _bend_front, look_amp[i]) if has_asset else Color(_swim_ph[i], look_amp[i], look_bend[i], _d_s[i])

## All of them; `meanwhile` is what the main thread does with its time until the other cores are through (nothing of the poses may be in it).
func _pose_all(n: int, meanwhile: Callable) -> void:
	if _want.size() != n:
		_want.resize(n); _size.resize(n); _px.resize(n); _near.resize(n); _sharp.resize(n); _xf.resize(n); _cd.resize(n); _swung.resize(n)
	var chunks := ceili(float(n) / CHUNK)
	if not threaded or chunks < 2:
		for c in chunks: _pose(c)
		meanwhile.call(); return
	# an array that something else still holds is copied at its first write: that must happen here, once, and not in several tasks at a time
	if look_nose.size() == n: look_nose[0] = look_nose[0]
	_want[0] = _want[0]; _size[0] = _size[0]; _px[0] = _px[0]; _near[0] = _near[0]; _sharp[0] = _sharp[0]; _cd[0] = _cd[0]; _lod[0] = _lod[0]; _bank[0] = _bank[0]
	look_fwd[0] = look_fwd[0]; look_yaw[0] = look_yaw[0]; look_v[0] = look_v[0]; look_bend[0] = look_bend[0]; look_rear[0] = look_rear[0]; look_u[0] = look_u[0]; look_amp[0] = look_amp[0]; look_push[0] = look_push[0]; look_coast[0] = look_coast[0]
	look_yaw_off[0] = look_yaw_off[0]; look_pitch_off[0] = look_pitch_off[0]; _swim_ph[0] = _swim_ph[0]; _bc_t[0] = _bc_t[0]; _bc_k[0] = _bc_k[0]
	var job := WorkerThreadPool.add_group_task(_pose, chunks, -1, true, "fish poses")
	meanwhile.call()
	WorkerThreadPool.wait_for_group_task_completion(job)

func _draw(alpha: float) -> void:
	var t0 := Time.get_ticks_usec()
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var n: int = sim.N
	var dt := _draw_dt
	_frame_consts(dt)
	var has_asset := not asset.is_empty()
	if _lod.size() != n: _lod.resize(n); _lod.fill(0)
	if head != null:
		_watch(alpha)
		if _near.size() == n:
			head.close = _near.duplicate(); head.sharp = _sharp.duplicate()      # (as last drawn)
			for i in held: if _sharp[i] == 2: head.close[i] = 1      # (one that holds still for something shows its face from farther off: its open mouth is what the scene is about)
		else: head.close.resize(n)
		head.sits = sits
	# rendered pixels per metre at 1 m: the viewport's height at the 3D scale over the view's height at 1 m
	var vp := get_viewport() if is_inside_tree() else null
	_at_kpx = 1e9; _at_alpha = alpha; _at_cam = cam != null; _at_eye = cam.global_position if cam else home; _at_planes.assign(cam.get_frustum() if cam else [])
	if cam and vp and cam.projection == Camera3D.PROJECTION_PERSPECTIVE:
		_at_kpx = vp.get_visible_rect().size.y * vp.scaling_3d_scale / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	if gait != null and Engine.get_process_frames() != _fine_frame:      # (the first school of a frame)
		_fine_frame = Engine.get_process_frames(); _fine_px = minf(_fine_px * 1.06, 20.0 * FINE_PX) if _fine_n > FINE_MOST else (maxf(_fine_px * 0.97, FINE_PX) if _fine_n < 0.8 * FINE_MOST else _fine_px); _fine_n = 0
	_pose_all(n, func() -> void: if head != null: head.advance(0.0 if paused else dt, _d_s))
	if eats != null and not paused and _meal.size() == 5: eats.step(head, _meal, dt, _d_s, _sharp, _xf, segment_hit)
	var blo := PackedVector3Array(); var bhi := PackedVector3Array(); blo.resize(6); blo.fill(Vector3.INF); bhi.resize(6); bhi.fill(-Vector3.INF); var rmax := 0.0
	for w in _bodies:
		w.ns = 0; w.nf = 0
		for q in 6: if w.mms[q] != null: w.place[q].start(w.mms[q])
	_set_apart(SeaMirror.LIGHT and cam != null and cam.cull_mask & MAPS_LAYERS == 0)      # (both maps are there: each keeps its layer from the eye's camera)
	var flo := Vector3.INF; var fhi := -Vector3.INF
	var slo := Vector3.INF; var shi := -Vector3.INF; var b := _bodies[0]; var many := not _whose.is_empty()
	for i in n:
		var lod := _want[i]; var was := _shown[i]
		if many:
			b = _bodies[_whose[i]]
			if head != null: head.page(_whose[i])
		if gait != null and lod >= 0 and (_px[i] >= _fine_px or _sharp[i] == 2): _fine_n += 1
		if was != lod:
			if was >= 0: b.place[was].leave(i, b.mms[was])
			_shown[i] = lod
		if lod < 0: continue
		var mm := b.mms[lod]; var ns := b.ns
		var k: int = b.place[lod].take(i)
		var xf := _xf[i]; var cd := _cd[i]; var pos := xf.origin; var px := _px[i]
		if head != null and head.mood.feels(i) != "":      # what it feels turns the body too, and it swims with less or more
			xf.basis = _felt_turn(i, xf.basis)
			if has_asset: cd.a *= head.mood.stroke(i); cd.b = clampf(cd.b + head.mood.bend(i), -_cap, _cap)
		if eats != null: xf = eats.pose(i, xf)
		mm.set_instance_transform(k, xf)
		mm.set_instance_custom_data(k, cd)
		var acts: bool = head != null and _sharp[i] == 2
		if suction != null and acts: suction.follow(head, i, xf, (_cur[i] - _prev[i]) / sim.dt, eats.at.get(i, {}) if eats != null else {})
		if acts: head.turned(i, -look_yaw[i] - _swung[i].x, -_bank[i] + _swung[i].y); head.put_head(lod, k, i, lod == 3 or head.farther); head.put_gaze(lod, k, head.gaze(i), head.skin(i)); head.put_light(lod, k, head.light(i), i, head.pull(i), HeadMotion.seat(head.stand(i)) if lod == 3 else 0.0, head.corner(i)); head.put_unpaired(lod, k, head.unpaired_now(i, look_v[i], look_bend[i]))
		elif head != null: head.put_small(lod if lod < 4 else HeadMotion.FAR_ROW + lod - 4, k, i, look_v[i], look_bend[i])      # (nothing else is ever written to those levels' rows)
		if acts or (gait != null and head != null and lod == 1 and gait.show[i] > 0.0): head.put_fins(lod, k, head.fins(i, look_v[i], _swim_ph[i], look_bend[i]), head.curl(i), gait.wings(i) if _wings else 0.0); head.put_spine(lod, k, look_rear[i] * _bend_rear - look_bend[i] * _bend_front - (eats.tug(i) if eats != null and not _boxed else 0.0), head.fan_lean(i), gait.rays(i) if _waves else Vector2.ZERO)      # (what carries it is seen from further off than its face)
		blo[lod] = blo[lod].min(pos); bhi[lod] = bhi[lod].max(pos); rmax = maxf(rmax, _size[i])
		if _apart and px <= MAPS_PX and not KeptShade.holds(_size[i], pos.distance_squared_to(_at_eye)):
			b.maps[1].multimesh.set_instance_transform(b.nf, xf); b.maps[1].multimesh.set_instance_custom_data(b.nf, cd); b.nf += 1; flo = flo.min(pos); fhi = fhi.max(pos)
		elif _apart or (px >= shadow_px and pos.distance_squared_to(_at_eye) < lod_dist.y * lod_dist.y):
			b.shadow.multimesh.set_instance_transform(ns, xf); b.shadow.multimesh.set_instance_custom_data(ns, cd)
			if acts: head.put_shadow(lod, k, ns, i, head.pull(i))
			elif head != null: head.put(4, ns, Color(0, 0, 0, 0)); head.put_light(4, ns, 1.0, i); head.put_fins(4, ns, Color(0, 0, 0, 0)); head.put_unpaired(4, ns, head.unpaired_now(i, look_v[i], look_bend[i])); head.put_spine(4, ns, 0.0, head.fan_lean(i))
			b.ns += 1; slo = slo.min(pos); shi = shi.max(pos)
	if head != null: head.flush()
	if suction != null: suction.step(head, 0.0 if paused else dt)
	var m := Vector3.ONE * (rmax * 1.5 + 0.1)
	for w in _bodies:
		w.maps[1].multimesh.visible_instance_count = w.nf
		if w.nf > 0: w.maps[1].custom_aabb = AABB(flo, fhi - flo).grow(rmax * 1.5 + 0.1)
		for lod in 6:
			if w.mms[lod] == null: continue
			w.mms[lod].visible_instance_count = w.place[lod].drawn()
			# tight bounds of the fish drawn this frame: with the old +-10 km box every shadow cascade (and every other view) drew
			# every fish; with real bounds each cascade culls the school as a whole (key-frame view: ~9 M shadow triangles)
			if w.place[lod].fish > 0: w.own[lod].custom_aabb = AABB(blo[lod] - m, bhi[lod] - blo[lod] + m * 2.0)
		w.shadow.multimesh.visible_instance_count = w.ns
		if w.ns > 0: w.shadow.custom_aabb = AABB(slo - m, shi - slo + m * 2.0); w.maps[0].custom_aabb = w.shadow.custom_aabb
	main_ms += (Time.get_ticks_usec() - t0) / 1000.0

## FarFish of this export; a stand-in's last level is as plain already. Its coat is the level's own without the per-fish table and the moving mouth
## (fish/head_motion.gd is told of the eye's levels and the shadow's only).
func _far_mesh(asset_: Dictionary, m: Mesh, tris := FarFish.FEW, plain := true) -> Mesh:
	if asset_.is_empty(): return m
	var f := FarFish.of(m, tris)
	for k in f.get_surface_count():
		var mat: ShaderMaterial = f.surface_get_material(k).duplicate(); if plain: mat.set_shader_parameter("head_on", 0.0)
		f.surface_set_material(k, mat)
	return f

func _set_apart(on: bool) -> void:
	var eye := 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1); var plain := eye_plain and on
	var see := MAPS_LAYERS | eye if plain else MAPS_LAYERS
	if on == _apart and _maps[1].layers == see and _shadow.has_meta(MoverShade.OWN_CAST) == (on and MoverShade.ON): return
	_apart = on
	for b in _bodies:
		for c in b.maps: c.visible = on; c.layers = see
		if MoverShade.ON:      # the fish near the eye (b.maps[0]) throw their shadow into the sun's own map, fine enough for them; the others into the soft one
			if on: b.shadow.set_meta(MoverShade.OWN_CAST, true); b.shadow.add_to_group(MoverShade.OWN_CAST); b.shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; b.shadow.visible = true; b.maps[0].layers = see & ~(1 << (MoverShade.SHADE_LAYER - 1))
			elif b.shadow.has_meta(MoverShade.OWN_CAST): b.shadow.remove_meta(MoverShade.OWN_CAST); b.shadow.remove_from_group(MoverShade.OWN_CAST)
		for m in b.mm + b.far: m.layers = 0 if plain else eye if on else 1 << (SeaFloorMap.MOVER_LAYER - 1)

## Caches the export's swim numbers (U_min, beat table) for the per-frame drawing.
func _swim_setup() -> void:
	_strokes = gait != null and thinks == Sim and gait.sways; _boxed = gait != null and gait.box > 0.0; _bend_front = 0.0 if _boxed else gait.front if gait != null else 1.0; _bend_rear = 1.0 if _boxed else 2.0 - _bend_front; _most_bend = minf(gait.bend_most, _cap) if gait != null else _cap
	_wings = gait != null and gait.wing; _waves = gait != null and gait.waves > 0.0
	if gait != null: _turn_most = gait.turn_max; _yaw_most = gait.turn_max + 3.0; _sway = gait.sway; _bank_k = gait.bank; _bank_most = gait.bank_cap; _bend_k = gait.bend; _slow_bend = SLOW_BEND
	_beat_tab_u = PackedFloat64Array(); _beat_tab_f = PackedFloat64Array()
	if asset.is_empty(): return
	_u_min = CreatureMesh.u_min(asset.swim)
	_amp_flat = CreatureMesh.has_speed_envelopes(asset.swim)
	for e in asset.swim.get("wave", {}).get("envelopes_by_speed", []):
		_beat_tab_u.append(float(e.U_BLps)); _beat_tab_f.append(float(e.beat_Hz))
	_f_umin = _beat_u(_u_min) if _u_min > 0.0 else 1.0

## Per-frame easing constants (frame-rate independent), computed once a frame rather than once a fish.
func _frame_consts(dt: float) -> void:
	_look_t += dt; if gait != null: gait.tick(dt)
	_k_head = 1.0 - exp(-(gait.head if gait != null else 5.2) * dt); _k_yaw = 1.0 - exp(-maxf(6.5, 1.2 * gait.head if gait != null else 0.0) * dt); _k_v = 1.0 - exp(-(gait.speed if gait != null else 3.0) * dt); _k_bank = 1.0 - exp(-5.5 * dt); _k_bank_fast = 1.0 - exp(-14.0 * dt); _k_nose = _k_bank_fast
	_k_bc_up = 1.0 - exp(-dt / 0.1); _k_bc_down = 1.0 - exp(-dt / 0.15)

func _vary_setup(n: int) -> void:
	look_yaw_off.resize(n); look_pitch_off.resize(n)
	if _grow.size() != n: _grow.resize(n); _grow.fill(1.0)      # (a school that never came into the tree)
	_p_size.resize(n); _p_rate.resize(n); _p_amp.resize(n); _p_bc.resize(n); _p_w.resize(4 * n); _p_ph.resize(4 * n)
	var r := RandomNumberGenerator.new(); r.seed = seed_ * 7741 + 3
	for i in n:
		var on := vary_look; var pace := 1.0
		if on:      # its temperament (core/m36_individual), the same numbers its build and coat come from: the bold let her nearer, the curious come over, the lively beat and row faster
			var tp := CreatureMesh.Individual.temper(CreatureMesh.Individual.of(seed_, i), by_hand.get(i, {}))
			sim.nerve[i] = lerpf(1.35, 0.65, tp.bold); sim.keen[i] = 0.5 + tp.curious
			if head != null: head.temper(i, tp)
			pace = lerpf(0.93, 1.07, tp.lively)
		_p_size[i] = clampf(1.0 + 0.10 * r.randfn(), 0.8, 1.2) if on else 1.0
		_p_rate[i] = clampf(pace + 0.03 * r.randfn(), 0.88, 1.12) if on else 1.0
		_p_amp[i] = clampf(1.0 + 0.10 * r.randfn(), 0.8, 1.2) if on else 1.0
		if _grow[i] != 1.0: _p_rate[i] *= clampf(pow(_grow[i], -0.5), 0.7, 2.2)      # (a small fish beats faster than a large one to keep up with it: ESTIMATE, by the root of its length)
		_p_bc[i] = r.randf() * 0.9 if on else 0.0
		for j in 4:
			_p_w[4 * i + j] = r.randf_range(TAU / 10.0, TAU / 7.0) if j == 1 else r.randf_range(0.35, 1.0)   # sway period 7-10 s (v32)
			_p_ph[4 * i + j] = r.randf() * TAU

## What the viewer sees of fish i this frame (every fish, drawn or not, so filters never jump when a fish comes into view).
## Zero-twitch drawing, ported from Thalassa v20.19 wildlife-ecosystem.js ("speed deadband + slew-rate capped yaw +
## yawRate-based smooth banking"): the sim's heading carries the paper's per-step turning noise at 30 Hz, which drawn
## raw reads as twitching. The drawn heading follows it at 5.2/s, at most 2.15 rad/s (+3 when startled); the turn rate
## for bank and body bend comes from the drawn heading, clamped to 3.5 rad/s and eased at 6.5/s; the swim speed is eased
## at 3/s. The sim (positions, rules, checks) is untouched. smooth_look = false draws the raw sim (the old look).
## seen = false: it is out of the picture, so its fins may rest (its path, turn and speed go on, so nothing jumps when it comes in).
func _look(i: int, alpha: float, seen := true) -> void:
	var dt := _draw_dt
	var raw := _eprev[i].lerp(_ecur[i], alpha)
	if raw.length_squared() < 1e-12: raw = look_fwd[i] if look_fwd[i].length_squared() > 0.25 else Vector3.RIGHT
	raw = raw.normalized()
	var v: float = _d_v[i]
	var st: float = _d_s[i]
	var prev: Vector3 = look_fwd[i]
	var f := raw; var gain := 0.0
	if smooth_look and prev.length_squared() > 0.25:
		var ang := prev.angle_to(raw)
		if ang > 1e-5:
			var stp := minf(ang * _k_head, (_turn_most + 3.0 * st) * dt)
			f = prev.slerp(raw, stp / ang)
		else:
			f = prev
		var yaw_inst := 0.0 if dt > 0.0 else look_yaw[i]   # a stopped clock (pause, photo): the fish holds its turn (0 / 0 took every fish out of the picture for good, 22 Dec)
		var hp2 := prev.x * prev.x + prev.z * prev.z
		var hf2 := f.x * f.x + f.z * f.z
		if dt > 0.0 and hp2 > 1e-8 and hf2 > 1e-8:
			# signed angle about up from prev to f in the horizontal plane (+ = left)
			yaw_inst = clampf(atan2(prev.z * f.x - prev.x * f.z, prev.x * f.x + prev.z * f.z) / dt, -_yaw_most, _yaw_most)
		look_yaw[i] += (yaw_inst - look_yaw[i]) * _k_yaw
		gain = (v - look_v[i]) * _k_v / maxf(dt, 1e-4)
		look_push[i] += (HeadMotion.push(v, gain) - look_push[i]) * _k_v
		look_v[i] += (v - look_v[i]) * _k_v
	else:
		look_yaw[i] = _d_yaw[i]
		look_v[i] = v
	look_fwd[i] = f
	var yaw: float = look_yaw[i]
	var vv: float = look_v[i]
	# each fish's own pose: a slow personal curl and roll that wander (Fable critique 28 Nov: "clones, same pose")
	var curl := 0.0; var lean := 0.0
	if vary_look:
		var own := _sway * float(held.get(i, 1.0))
		curl = own * 0.35 * sin(_look_t * _p_w[4 * i] + _p_ph[4 * i])
		lean = own * 0.12 * sin(_look_t * _p_w[4 * i + 1] + _p_ph[4 * i + 1])     # ~7 deg sway (schoollab v32), so the far wall glints
		# heading spread (key frame v7c critique 28 Nov: "it still shares one heading"): each fish points up to 15 deg
		# (SD ~10 deg) off the school's heading and up to 6 deg in pitch, wandering slowly; drawn only, the path is the sim's
		look_yaw_off[i] = own * 0.26 * sin(_look_t * _p_w[4 * i + 2] + _p_ph[4 * i + 2])
		look_pitch_off[i] = own * 0.10 * sin(_look_t * _p_w[4 * i + 3] + _p_ph[4 * i + 3])
	var free := 1.0; var roll := 0.0
	if i < sits.size() and sits[i] > 0.0:
		free = 1.0 - sits[i]; curl *= free; lean *= free; look_yaw_off[i] *= free; look_pitch_off[i] *= free; var b := fish_basis(f, 0.0); roll = sits[i] * atan2(-seat_up[i].dot(b.z), seat_up[i].dot(b.y))
	var over: float = rolls[i] if i < rolls.size() else 0.0
	if over != 0.0: var own := 1.0 - minf(absf(over) * 4.0, 1.0); lean *= own; look_yaw_off[i] *= own; look_pitch_off[i] *= own; roll += over
	if i < _d_nose.size(): look_nose[i] += (_d_nose[i] - look_nose[i]) * _k_nose
	# bank into the turn: Thalassa roll = 0.22 x yaw rate, cap 0.40 rad, eased at 5.5/s
	# silver flash (schoollab v32, Gary 1 Nov "ripples of light that run across the school when it's alarmed"): a
	# startled or agitated fish rolls up to 60 deg toward its turn and back as the startle fades, so the alarm wave runs
	# across the school as flashes of flank (real silver schools flash because the fish roll, PLOS ONE 2023)
	var flash := (1.05 if yaw >= 0.0 else -1.05) * st
	var kb: float = _k_bank_fast if st > 0.2 or over != 0.0 else _k_bank
	_bank[i] += (clampf(yaw * _bank_k * bank_gain, -_bank_most, _bank_most) * free + lean + flash + roll - _bank[i]) * kb
	look_bend[i] = clampf(-yaw / maxf(vv, _slow_bend) * free * _bend_k + curl, -_most_bend, _most_bend); look_rear[i] = gait.rudder(i, yaw * free) if _boxed else HeadMotion.trail(look_rear[i], look_bend[i], vv, dt)
	if gait and not seen: pass
	elif gait and gait.show[i] == 0.0 and _sharp[i] != 2 and _px[i] < _fine_px:
		var q: Vector3 = gait.far(i, dt, vv, gain, _p_rate[i], st)
		_swim_ph[i] = fmod(_swim_ph[i] + q.x, TAU); look_u[i] = q.y; look_amp[i] = q.z * _p_amp[i]
	elif gait:
		gait.show[i] = move_toward(gait.show[i], 1.0 if _sharp[i] == 2 or _px[i] >= _fine_px else 0.0, dt / FINE_S)
		if not _boxed: gait.turns(i, yaw * free)
		var q: Vector3 = gait.move(i, dt, vv, gain, _p_rate[i], st, look_nose[i] if i < look_nose.size() else 0.0)
		_swim_ph[i] = fmod(_swim_ph[i] + q.x, TAU); look_u[i] = q.y; look_amp[i] = q.z * _p_amp[i]
	elif not asset.is_empty():
		look_u[i] = _swim_drive(i, vv)
		look_amp[i] = _bc_k[i] * _amp_scale_u(look_u[i]) * _p_amp[i] * look_push[i] * (1.0 + 0.5 * st)
		if head and head.rower: look_amp[i] *= lerpf(head.wave_left(vv), 1.0, clampf(2.0 * st, 0.0, 1.0))      # (a wrasse rows its way along with a quiet body; a startled one uses its tail)
	else:
		var fb := (4.0 * vv / float(sim.L[i]) + 4.0) / 3.0
		look_amp[i] = clampf(0.5 * 0.3 * vv / maxf(fb, 0.1), 0.02, 0.12) * _p_amp[i] * (1.0 + 0.8 * st)   # Strouhal 0.3
		if smooth_look:
			_swim_ph[i] = fmod(_swim_ph[i] + TAU * fb * _p_rate[i] * dt, TAU)   # phase advanced at the drawn rate
		else:
			_swim_ph[i] = _ph_prev[i] + wrapf(_ph_cur[i] - _ph_prev[i], -PI, PI) * alpha
		look_u[i] = vv
	look_amp[i] *= free

## Beat (Hz) at U from the export, cached at _ready (CreatureMesh.beat_hz walks dictionaries; this is per fish per frame).
func _beat_u(U: float) -> float:
	var n := _beat_tab_u.size()
	if n < 2: return CreatureMesh.beat_hz(asset.swim, U)
	var j := 1
	while j < n - 1 and U > _beat_tab_u[j]: j += 1
	return maxf(0.3, _beat_tab_f[j - 1] + (_beat_tab_f[j] - _beat_tab_f[j - 1]) * (U - _beat_tab_u[j - 1]) / maxf(_beat_tab_u[j] - _beat_tab_u[j - 1], 1e-5))

func _amp_scale_u(U: float) -> float:
	return 1.0 if _amp_flat else CreatureMesh.amp_scale(asset.swim, U)

## The export's playback rule (r2) for fish i at speed v (BL/s): at or above steady.U_min, a steady wave at v (tables
## blended at v, beat at f(v)); below it, burst-and-coast phrases: BC_BEATS beats at f(U_min) on the U_min table, then
## a glide (amplitude eases out, phase held, the body straightens), the glide lengthening as the fish slows (duty =
## v / U_min, at least 0.25). A startled fish always beats. Returns the drawn speed U (which table the shader uses).
func _swim_drive(i: int, v: float) -> float:
	var um: float = _u_min
	var dt := _draw_dt
	# steady or phrases: with smooth_look the switch has hysteresis (into phrases below 0.9 U_min, back at U_min), so a
	# fish cruising at the threshold (trevally v0 1.4 BL/s vs U_min 1.45) no longer flips mode frame to frame
	var coast: bool
	if not smooth_look: coast = um > 0.0 and v < um
	elif look_coast[i] == 1: coast = v < um
	else: coast = um > 0.0 and v < 0.9 * um
	if _d_s[i] > 0.05: coast = false
	var rate: float = _p_rate[i]
	var f: float = _f_umin * rate
	var tb: float = BC_BEATS / f                          # burst length (s)
	# a phrase starts inside its beats (no jump into a glide), at the fish's own offset so neighbours don't sync
	if smooth_look and coast and look_coast[i] == 0: _bc_t[i] = _p_bc[i] * tb
	look_coast[i] = 1 if coast else 0
	if not coast:
		_bc_k[i] += (1.0 - _bc_k[i]) * _k_bc_up
		_swim_ph[i] = fmod(_swim_ph[i] + TAU * _beat_u(v) * rate * dt, TAU)
		return maxf(v, um)
	var period: float = tb / clampf(v / um, 0.25, 1.0)     # burst + glide
	_bc_t[i] = fmod(_bc_t[i] + dt, period)
	if _bc_t[i] < tb:
		_bc_k[i] += (1.0 - _bc_k[i]) * _k_bc_up
		_swim_ph[i] = fmod(_swim_ph[i] + TAU * f * dt, TAU)
	else:
		_bc_k[i] -= _bc_k[i] * _k_bc_down
		if _bc_k[i] > 0.3: _swim_ph[i] = fmod(_swim_ph[i] + TAU * f * dt, TAU)   # finish the stroke, then hold
	return um

func _felt_turn(i: int, b: Basis) -> Basis:
	var tn: Vector3 = head.mood.body(i) * (PI / 180.0); return b * Basis(Vector3.UP, -tn.x) * Basis(Vector3.BACK, tn.y) * Basis(Vector3.RIGHT, tn.z)

## As fish i was last drawn, in the picture or not: [its place (one body length = 1), the wave's phase, its speed's table, its bend, its swing], for whatever must lie on its skin (fish/fish_skin.gd).
func drawn(i: int) -> Array:
	var out: bool = _want[i] < 0; var r: float = sim.bl * sim.L[i] * _p_size[i] * _grow[i]      # (outside the picture its pose is not worked out: where it swims then, without its strokes)
	var xf: Transform3D = Transform3D(fish_basis(drawn_heading(i), _bank[i]).scaled(Vector3(r, r, r)), _prev[i].lerp(_cur[i], _at_alpha)) if out else _xf[i]
	var cd: Color = Color(_swim_ph[i], look_u[i], look_bend[i] * _bend_front, look_amp[i]) if out else _cd[i]; var amp := cd.a; var bent := cd.b
	if head != null and head.mood.feels(i) != "": xf.basis = _felt_turn(i, xf.basis); amp *= head.mood.stroke(i); bent = 0.0 if _boxed else clampf(bent + head.mood.bend(i), -_cap, _cap)
	return [xf, cd.r, cd.g, bent, amp]

## How high a fish that sits stands over its seat (body lengths): its belly just off it, propped on its fins.
func _belly() -> float:
	var body := 0.0; var all := 0.0; var m: Mesh = asset.meshes[0]
	for k in m.get_surface_count():
		var q := m.surface_get_material(k) as ShaderMaterial; var fins: bool = q != null and float(q.get_shader_parameter("fan_on") if q.get_shader_parameter("fan_on") != null else 0.0) > 0.5
		for v: Vector3 in m.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]: all = maxf(all, -v.y); body = maxf(body, 0.0 if fins else -v.y)
	return lerpf(body, all, SIT_PROP)
const SIT_PROP := 0.8      # ESTIMATE: 0 = flat on its belly, 1 = up on the tips of its fins

func wing(i: int) -> float: return gait.wings(i) if gait != null else 0.0

## The fins that beat as wings, the rays that carry a wave: said once to the surfaces that have them.
func _set_waves() -> void:
	for b in _bodies: for m in b.asset.meshes: for q in CreatureMesh.materials(m): _wave_uniforms(q)
func _wave_uniforms(m: ShaderMaterial) -> void:
	if m == null: return
	if m.get_shader_parameter("fold_on") != null or m.get_shader_parameter("fan_on") != null: m.set_shader_parameter("fan_wing", 1.0 if gait.wing else 0.0); m.set_shader_parameter("ray_waves", gait.waves)
	if _box_uniforms(m) or gait.stiff == 1.0 or m.has_meta("stiff"): return      # (its skin, its eyes and its fins alike: until 28 Dec the fins alone, and their feet slid on the flank by up to a hundredth of its length)
	m.set_meta("stiff", gait.stiff)
	for w in ["wave_p0", "wave_p1", "wave_p2"]:      # (the points of the wave's curve, 15 steps from snout to tail: the front half keeps `stiff` of its swing)
		var ps = m.get_shader_parameter(w)
		if ps is PackedVector2Array: for j in ps.size(): ps[j] *= lerpf(gait.stiff, 1.0, smoothstep(0.35, 0.8, (j - 1) / 15.0))
		m.set_shader_parameter(w, ps)

## A fish in a hard shell: its swim is its stalk and tail turning on the shell's rear edge, no wave; no part of it before that bends, swells or lifts, in a turn as little as in a bite: the skull is a part of the
## shell, and the gill is a slit in it (its cover opens a crack: SLIT of what the maker gives any fish).
const SLIT := 0.12          # DEFAULT, ESTIMATE
const STALK := 0.075        # MEASURED on both exports: the stalk's skin lies within 0.06 of its own line, the shell's rear edge and a cowfish's horns more than 0.11 off it (body lengths)
func _box_uniforms(m: ShaderMaterial) -> bool:
	if gait.box <= 0.0: return false
	var ps := PackedVector2Array(); ps.resize(18); for j in 18: ps[j] = Vector2(tan(gait.flick) * maxf(j - 1 - 15.0 * gait.box - 1.0, 0.0) / 15.0, 0.0)
	for w in ["wave_p0", "wave_p1", "wave_p2"]: m.set_shader_parameter(w, ps)
	var bl: float = maxf(float(asset.swim.get("body_length_m", 1.0)), 1e-4)
	m.set_shader_parameter("box_at", Vector3(gait.box, float(asset.swim.get("fin_fold", {}).get("caudal", {}).get("middle_m", 0.0)) / bl, STALK)); m.set_shader_parameter("spine_at", Vector4(0.5, 0.5, gait.box, gait.box + Gait.JOINT)); m.set_shader_parameter("flesh", 0.0); m.set_shader_parameter("nape_swell", 0.0)
	var far = m.get_shader_parameter("head_far")
	if far is Vector4 and not m.has_meta("boxed"): m.set_meta("boxed", 1); m.set_shader_parameter("head_far", Vector4(far.x, far.y, far.z * SLIT, 0.0))
	return true

## The heading fish i is drawn with: the smoothed heading plus its own yaw and pitch offsets.
func drawn_heading(i: int) -> Vector3:
	var f: Vector3 = look_fwd[i].rotated(Vector3.UP, look_yaw_off[i])
	var side := Vector3.UP.cross(f)
	if side.length_squared() > 1e-8: f = f.rotated(side.normalized(), look_pitch_off[i] - (look_nose[i] if i < look_nose.size() else 0.0))
	return f

## A fish's drawn frame: x = heading (head toward +x in the mesh), y = its back, rolled by bank (positive rolls the back
## toward its left, into a left turn), z = x cross y. Upright for a level heading (check S15; it was upside down to 28 Nov).
static func fish_basis(fwd: Vector3, bank: float) -> Basis:
	var side := Vector3.UP.cross(fwd)
	if side.length() < 1e-4: side = Vector3.FORWARD
	side = side.normalized()
	var up := fwd.cross(side).normalized().rotated(fwd, -bank)
	return Basis(fwd, up, fwd.cross(up).normalized())

## The school's measures. Waits for the step in flight: sim.metrics() read during it can see half-written positions.
func metrics() -> Dictionary:
	_join()
	return sim.metrics()

## Start the school again from its seed, as at _ready, and step it t_s seconds at a fixed dt (drawn each step, so the drawn
## heading, bank and swim phrases are where they would be). The fish then stand exactly where they stood the last time the same
## school was restarted to the same time, whatever the frame rate and however long the program has run. perf_runner
## --school-t (fixed school clock, 14 Dec): the schools simulate on frame time from game start, so at a late station the 120-fish
## arch school was wherever the earlier stations' lavapipe frame times had put it, and one tree's cost line moved its fish
## triangles by ~10 % between runs. The actors the game last handed it (the girl) stay as they are.
func restart(t_s := 0.0, dt := 1.0 / 60.0) -> void:
	_join(); _task = -1; _joined = false
	for c in get_children():
		remove_child(c); c.free()      # the MultiMeshes and the shadow proxy: _ready builds them again
	_mm = []; _maps = []; _far = []; _place = []; _bodies.clear(); _apart = false
	_acc = 0.0; _look_t = 0.0; _lod = PackedByteArray(); _perceive_last = {}; _actors_next = []
	_bank = PackedFloat64Array(); _swim_ph = PackedFloat64Array(); _bc_t = PackedFloat64Array(); _bc_k = PackedFloat64Array()
	look_fwd = PackedVector3Array(); look_yaw = PackedFloat64Array(); look_v = PackedFloat64Array(); look_bend = PackedFloat64Array(); look_rear = PackedFloat64Array()
	look_u = PackedFloat64Array(); look_amp = PackedFloat64Array(); look_push = PackedFloat64Array(); look_coast = PackedByteArray()
	_cur = PackedVector3Array(); _ecur = PackedVector3Array(); _ph_cur = PackedFloat64Array()
	_ready()
	for k in roundi(t_s / dt): advance(dt)
	sync()
