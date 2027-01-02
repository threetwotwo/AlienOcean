## Reef cell 0.1.0 (Grow reef life across the atoll thread, 5 Dec 2026): the reef life of one streamed 64 m cell, as the stream loader
## loads it (assets/world/reef/cells/<x>_<z>.scn, built offline by tools/reef/build_cells.gd from colonies GROWN on the drawn ground by
## tools/reef/grow_cells.js). The scene holds everything already made: MultiMeshes per (chunk, mesh, detail tier, size band) and the
## collision as data, so instancing it costs the main thread little.
## - Draw: look/seabed_surface.gdshader (reef_tier path) picks each colony's detail by its size and distance and rides the ground's
##   CDLOD morph; this script keeps the shared material told where the eye is (the eye the ground morphs from).
## - Collision: hard colonies (convex hull of their own far mesh, scaled) on static bodies, soft ones (fans, whips, black coral
##   trees: swim through, as DressCell's grass) as spheres on areas, one of each per 8 m chunk, made straight on the physics server
##   (no nodes), one chunk a frame nearest the eye first, so a cell arriving costs no frame spike. Ray hits report this node.
class_name ReefCell
extends Node3D
const BrainSenses := preload("res://adapters/godot/brain_senses.gd")

const LIB := "res://assets/world/reef/lib/reef.tres"
static var MATS := [LIB]   # one material (a loader may point it at its own lib before the first cell: test_level AO_REEF_LIB): each MultiMesh carries its own detail window (instance uniform reef_win)
const BUDGET_MS := 0.3
const FILLING := &"solid_filling"   # the group of what is still putting its colliders in: whoever fits itself to the still world waits for it (GrassField, MeadowBeds)
@export var shapes: Array[Shape3D] = []            # shared hull shapes (mesh frame) + one unit sphere
@export var hard_xf: PackedFloat32Array            # 13 floats a hard colony: basis columns (9, scaled), origin (3), shape index
@export var soft_xf: PackedFloat32Array            # 5 floats a soft colony: centre (3), radius, shape index (the unit sphere)
@export var fill_chunks: PackedFloat32Array        # 4 floats an 8 m chunk: centre x z, end of its hard rows, end of its soft rows
@export var seen_from: PackedInt32Array            # per colony 24 bits: from which sides the rock does NOT hide it (tools/reef/garden_reef.py; empty = never hidden)
@export var seat_n: PackedVector3Array             # round 5: every colony's seat normal (world; faces down under a rock bulge)
@export var seat: PackedVector3Array               # every colony's seat (world) and radius: the worker picks what each tier draws
@export var radius: PackedFloat32Array
@export var foot: PackedVector2Array               # per colony: radius and depth (m) of the foot its mesh stands on, 0 = unknown (tests R1f)
@export var kind: PackedInt32Array                  # per colony: kind index in this cell, and its kind's fuse share (a clonal stand may overlap that much; tests R2)
@export var fuse: PackedFloat32Array
@export var ol_mesh: PackedInt32Array               # per colony: its mesh (index into ol_names), SurfGrow-frame basis (9 floats) and draw scale: the outline checks (tests R2)
@export var ol_rs: PackedFloat32Array
@export var ol_s: PackedFloat32Array
@export var ol_names: PackedStringArray
# what it draws, as data (no nodes: a node per MultiMesh cost 3 ms to add a cell at 1,104 of them, round 2): one entry per
# (detail level, mesh) of the whole cell; ReefCell makes their rendering-server instances a few a frame, as it fills collision
@export var draw_mm: Array[MultiMesh] = []
@export var draw_ids: Array[PackedInt32Array] = []
@export var draw_src: Array[PackedFloat32Array] = []
@export var draw_win: PackedVector3Array             # per entry: its detail window per metre of radius, 1 = last level (= reef_win)
@export var draw_tier: PackedInt32Array
@export var draw_tsq: PackedVector2Array            # per entry: sqrt(triangles) of its level and of the next (0 = last); the shading floor (build_cells 19 Dec)
@export var centre := Vector3.ZERO                   # every entry's rows are relative to this (cell centre at sea level)
var ladder: Array[Dictionary] = []                   # per entry: detail level -> mesh of its kind, for meshes with no file of their own (else found by name: _other)
var lens := 0.0                                      # tan of half the picture's height for which draw_win was set by eye (a key picture's lens): the windows then follow the camera's own lens, so a coral is as fine as it is wide on the screen. 0 = SHADE_K alone
const DRAW_BUDGET_MS := 0.25
## Corals behind a stone (26 Dec 2026): at the calm garden's ledge a tenth of the coral triangles in view lay behind its stones, at her start a third, all worked through by the GPU for nothing. A place hands over its
## stones (`screen`) and a box round each coral (`corners`, 8 a coral, all alike = never asked). A job of its own on a worker looks from the eye to each box, and again from an eye moved BEHIND_M to each side and aslant: stone on every one
## of those lines = the eye is not given the coral, for as long as she is within HOLD_M of where the job looked from (farther, and all are given until the next job is done). Its sun shadow, the mirror and the maps keep it:
## they see it from elsewhere. AO_REEF_BEHIND=0 = all are given, as before.
const BEHIND_M := 1.0
const LOOK_M := 0.35       # a new job after this much of her way
const LOOK_PARTS := 8     # the job in pieces, so that up to three threads share it: swimming fast, the next answer must be there before she is HOLD_M away
const DEAR := 300          # while she swims only the corals drawn with this many triangles or more are asked (nine tenths of the gain at the ledge for two fifths of the work); once she is still, all
const HOLD_M := 0.7       # shorter than BEHIND_M: between the lines looked along a rim can peep out (up to 11 pixels of 578,000 at .98 m, 2 in one picture of 133 at .7; tests/test_reef_behind.gd)
var screen: TriangleMesh = null
var corners := PackedVector3Array()
static var behind := OS.get_environment("AO_REEF_BEHIND") != "0"
var _alone := PackedByteArray()                      # per entry: only the eye sees its batch (its shadow and the mirror's picture come from copies), so rows may be left out
var _hid := PackedByteArray()                        # per colony: 1 = behind a stone. The picks read it, so it is only changed while none runs
var _aside := PackedByteArray()                      # worker only: per colony 1 = beside the picture, 3 = its shadow too (_set_aside)
var _no_glass := PackedByteArray(); var _glass_rows: Array[PackedInt32Array] = []      # the same for the picture the water's mirror takes, and what it was given
var _eye_rows: Array[PackedInt32Array] = []          # worker only: per entry the rows the eye was given
var _lit_rows: Array[PackedInt32Array] = []          # worker only: per entry the rows whose light copies throw a shadow
var _look_task := -1; var _look_parts := []; var _look_us := []; var _look_eye := Vector3(1e9, 1e9, 1e9); var _look_fwd := Vector3.ZERO; var _hid_eye := Vector3(1e9, 1e9, 1e9)
var _look_all := false; var _still_eye := Vector3(1e9, 1e9, 1e9); var _dear := PackedFloat32Array()      # per colony: the distance (squared) within which it is drawn with DEAR triangles or more; empty = to be worked out again
var behind_ms := 0.0      # what the last job took on all its threads together (checks)

## Is coral i behind the stones for an eye anywhere within HOLD_M of this one?
func _is_behind(i: int, eye: Vector3, right: Vector3, up: Vector3) -> bool:
	var a := i * 8; var lo := corners[a]; var hi := corners[a + 7]; if lo == hi: return false
	var mid := (lo + hi) * 0.5; if mid.distance_to(eye) < 2.0 * BEHIND_M + lo.distance_to(hi) * 0.5: return false
	for k: int in [7, 3, 6, 2, 5, 1, 4, 0]: if screen.intersect_segment(eye, corners[a + k]).is_empty(): return false      # (the upper ones first: they are seen most often)
	if screen.intersect_segment(eye, mid).is_empty() or screen.intersect_segment(eye, (corners[a + 2] + corners[a + 7]) * 0.5).is_empty(): return false
	for way: Vector3 in [up, right, -right, -up, (up + right) * 0.7071, (up - right) * 0.7071, (right - up) * 0.7071, (-up - right) * 0.7071]:      # the box's outermost corner to each side, from an eye gone that way and the other
		var c := lo; var most := -1e9
		for k in 8: var o := (corners[a + k] - mid).dot(way); if o > most: most = o; c = corners[a + k]
		if screen.intersect_segment(eye - way * BEHIND_M, c).is_empty() or screen.intersect_segment(eye + way * BEHIND_M, c).is_empty(): return false
		if way.dot(up) < 0.5: continue
		for q: Vector3 in [(corners[a + 2] + corners[a + 7]) * 0.5, (corners[a + 2] + corners[a + 3]) * 0.5, (corners[a + 6] + corners[a + 7]) * 0.5, (corners[a + 2] + corners[a + 6]) * 0.5, (corners[a + 3] + corners[a + 7]) * 0.5]:      # its top between the corners: over a dip in the stone's rim that is what comes up first
			if screen.intersect_segment(eye + way * BEHIND_M, q).is_empty(): return false
	return true

func _may_show(i: int, eye: Vector3, view: Array) -> bool:      # the picks' own frustum (_pick)
	var v := seat[i] - eye; var z := v.dot(view[2]); var g := 2.4 * radius[i]; var th: float = view[3]; var tv: float = view[4]
	return z > -g and absf(v.dot(view[0])) <= th * maxf(z, 0.0) + g * sqrt(1.0 + th * th) and absf(v.dot(view[1])) <= tv * maxf(z, 0.0) + g * sqrt(1.0 + tv * tv)

func _look_part(k: int, eye: Vector3, view: Array, near: PackedFloat32Array) -> void:      # worker thread: every LOOK_PARTS-th colony. Reads only what never changes, writes its own part
	var t0 := Time.get_ticks_usec(); var out := PackedInt32Array()
	for i in range(k, seat.size(), LOOK_PARTS): if corners[i * 8] != corners[i * 8 + 7] and (near.is_empty() or seat[i].distance_squared_to(eye) < near[i]) and _may_show(i, eye, view) and _is_behind(i, eye, view[0], view[1]): out.append(i)
	_look_parts[k] = out; _look_us[k] = Time.get_ticks_usec() - t0

func _look_taken() -> PackedByteArray:
	var out := PackedByteArray(); out.resize(seat.size()); behind_ms = 0.0
	for k in LOOK_PARTS:
		behind_ms += _look_us[k] / 1000.0
		for i: int in _look_parts[k]: out[i] = 1
	return out

## The whole look at once, on this thread (checks)
func look_behind(eye: Vector3, view: Array) -> PackedByteArray:
	for k in LOOK_PARTS: _look_part(k, eye, view, PackedFloat32Array())
	return _look_taken()

func _dear_within() -> PackedFloat32Array:
	var out := PackedFloat32Array(); out.resize(seat.size())
	for m in draw_mm.size():
		if draw_mm[m].mesh == null or _tris(draw_mm[m].mesh) < DEAR: continue
		var far: float = _win[m].y if m < _win.size() else draw_win[m].y
		for i in draw_ids[m]: out[i] = maxf(out[i], pow(minf(far * radius[i], END), 2.0))
	return out

static func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count(): n += (m as ArrayMesh).surface_get_array_index_len(s) / 3
	return n

## Main thread, each frame: starts the job when she has moved or turned, takes its answer over between two picks. true = the corals to give have changed
func _looks(eye: Vector3, v: Array) -> bool:
	if screen == null or v.size() < 5: return false
	var new := false
	if _look_task >= 0 and _task < 0 and WorkerThreadPool.is_group_task_completed(_look_task):
		WorkerThreadPool.wait_for_group_task_completion(_look_task); _look_task = -1; var got := _look_taken(); new = _look_all and _hid != got; _hid = got;      # (swimming, the next pick takes it along, a few cm on)
		_hid_eye = _look_eye
	if _task < 0 and not _hid.is_empty() and (eye.distance_to(_hid_eye) > HOLD_M or WorldRoot.sea_air > 0.0 or pick_all or not behind): _hid = PackedByteArray(); new = true      # (from the air light bends down to a coral: a straight line is not its way)
	if _look_task >= 0 or WorldRoot.sea_air > 0.0 or pick_all or not behind: return new
	var gone: bool = eye.distance_to(_look_eye) > LOOK_M or v[2].dot(_look_fwd) < cos(deg_to_rad(TURN_DEG * 0.5))
	if gone or not _look_all and eye.distance_to(_still_eye) < 0.005:
		_look_all = not gone; _look_eye = eye; _look_fwd = v[2]; if _dear.is_empty(): _dear = _dear_within()
		_look_task = WorkerThreadPool.add_group_task(_look_part.bind(eye, v, PackedFloat32Array() if _look_all else _dear), LOOK_PARTS, 3, false, "reef behind stones")
	_still_eye = eye
	return new

const END := 80.0
const PICK_MARGIN := 0.5                          # the worker picks with this slack, so it reruns only every MOVE_M of eye travel (round 3: 1.5/1.0 gave the 20k close level 3x its drawn share)
const MOVE_M := 0.35
## Two passes (60 fps thread, 23 Dec 2026). The shader folds away every colony outside its level's window, but the GPU still works through all
## its corners, in the picture and again in each shadow split: with the 17,000 coral reef and PICK_MARGIN alone that was half of the reef's triangles.
## So the wide pass (view, hidden sides, PICK_MARGIN) runs as before every MOVE_M or turn, and a fine pass goes over its few survivors every
## FINE_M with only the slack the eye needs until the next one lands. Same picture: the shader's window still decides. AO_REEF_FINE=0 = the wide pass only.
const FINE_M := 0.06
const FINE_SLACK := 0.09                           # m past FINE_M; a faster eye gets the way it swims in FINE_LAG s instead, at most what PICK_MARGIN leaves
const FINE_LAG := 0.08
static var fine_pick := OS.get_environment("AO_REEF_FINE") != "0"
const SEA_LIFT_DEG := 30.0
const TURN_DEG := 12.0                             # ... or every TURN_DEG/2 of view turn: the pick keeps a frustum this much wider than the camera's on every side
const NEAR_KEEP := 2.0
const HID_FROM := 4.0
const ALL_ROUND := 0xffffff
## 19 Dec (in-game critic gc087: a 1 m leather on the gate wall drew as crumpled paper with flat facets): the measured windows bound the
## SILHOUETTE error (<= 1 px at the lib's measuring view, 1920 px / 90 deg); a coarse level's normals and flat planes show long before
## its outline does (leather_t45_c3_v1 level 2: p95 shape error 0.3 % of its size, yet 15-20 px facets at 9 m). So a level also may
## not draw a colony wider on screen than SHADE_K x sqrt(its triangles) px (once it is over SHADE_MIN_PX wide), with the camera's own fov (a narrow key frame lens gets finer levels), in
## pixels of a 540 px screen. Windows stay linear
## in r, so it is one floor per MultiMesh (reef_win), recomputed when the camera's pixels per radian change.
const SHADE_K := 1.0
const SHADE_REF_H := 540.0                         # ... in pixels of a 540 px tall screen (screen fractions: a 1696 px screen at 1 px gave 3.3M drawn
                                                   # triangles; at 540 px the floor costs 2.4x the outline windows, drawn 328k <= 400k)
static var detail := 1.0                           # the drawn picture's lines beside Quality's on the Mac (Graphics.canvas): where the windows follow the lens, corals change to a coarser level that much
                                                   # sooner, so Performance has no more triangles a pixel than Quality. Not the sea fans: their fingers grew thick and they shaded themselves (25 Dec)
const SHADE_MIN_PX := 48.0                         # ... only while it is wider than this on screen (small colonies' coarse levels read fine: budget)
const DRAW_R := 1.17                               # drawn radius / grown r (library "draw")                             # colonies nearer than this are kept whatever the view (a fast turn never shows a hole)
static var _registered := false
static var _eye_owner := 0
static var _mats := []
var _chunk_order := PackedInt32Array()             # fill chunks, nearest the eye first
var _next := 0                                     # next chunk to fill
var _tsq := PackedFloat32Array()                   # per entry: sqrt(its mesh's triangles), and its next level's (0 = last level)
var _tsqn := PackedFloat32Array()
var _win := PackedVector3Array()                   # per entry: draw_win with the shading floor for the current camera (= shader reef_win)
var _detail := 1.0                                 # ... and for which `detail`
var _fpx := 0.0                                    # the camera's pixels per radian the windows were made for
var _rids: Array[RID] = []                         # rendering-server instance per draw_mm entry (RID() until made); round 5: one typed array, not an
                                                    # [rid, level, ids, src, win, mm] array per MultiMesh (1,400 of them cost ~1 ms of the main-thread add)
var _sh_rids: Array[RID] = []                      # the light copies that throw the sun shadow of a near entry (SHADOW_FROM), BANDS an entry (entry x BANDS + band), RID() where the drawn one throws its own
var _sh_mm := {}                                   # entry x BANDS + band -> that copy's MultiMesh
var _sh_sent := {}                                 # entry x BANDS + band -> the rows that copy holds: a coral seldom changes its band, so most of them need no new buffer
var _mi_rids: Array[RID] = []                      # the coarser copy only the water's mirror sees (MIRROR_DOWN), RID() where the mirror draws the entry itself
var _mi_mm := {}                                   # entry -> that copy's MultiMesh
## Coral life (look/coral_life.gdshaderinc): each colony its own tone, one coat from heart to edge, calm from afar, relief up close. "" = off; a place turns it on before its first cell (scene_place.gd).
static var life := ""
## a colony's own light and lean of hue over its place's (as INSTANCE_CUSTOM.zw: 10 + .4 x lean, light), from where it stands: no two neighbours alike, and never so dark that a lit branch goes black
static func own_light(at: Vector3, light: float, on := life != "") -> Vector2:
	if not on: return Vector2(10.0, light)
	var r := RandomNumberGenerator.new(); r.seed = hash(Vector3i((at * 50.0).round())); return Vector2(10.0 + 0.4 * r.randf_range(-1.0, 1.0), clampf(light * (1.0 + 0.2 * r.randf_range(-1.0, 1.0)), 0.6, 1.25))
## what that does to a paint, for bodies that grow on the colony (polyp_field.gd)
static func tint_of(own: Vector2) -> Color: var b := (own.x - 10.0) / 0.4; var k := lerpf(1.0, own.y, 0.35); return Color(k * (1.0 + 0.10 * b), k, k * (1.0 - 0.10 * b))
static var _lives := {}                            # a kind's coarsest mesh -> [life_mean, life_form]

## what a kind is like, read once from its coarsest mesh: mean paint by area, reach, whether it is a mass of arms
static func life_of(m: Mesh, name: String) -> Array:
	if _lives.has(m): return _lives[m]
	var sum := Vector3.ZERO; var area := 0.0; var reach := 0.0; var high := 0.0
	for k in m.get_surface_count():
		var q := m.surface_get_arrays(k); var v: PackedVector3Array = q[Mesh.ARRAY_VERTEX]; if q[Mesh.ARRAY_COLOR] == null: continue
		var c: PackedColorArray = q[Mesh.ARRAY_COLOR]; var ix: PackedInt32Array = q[Mesh.ARRAY_INDEX] if q[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, ix.size() - 2, 3):
			var a := v[ix[t]]; var b := v[ix[t + 1]]; var d := v[ix[t + 2]]; var w := (b - a).cross(d - a).length(); area += w;
			for i in 3: var p := c[ix[t + i]]; sum += w / 3.0 * Vector3(p.r, p.g, p.b); reach = maxf(reach, v[ix[t + i]].length()); high = maxf(high, v[ix[t + i]].y)
	if area > 0.0: sum /= area
	var n := name.trim_prefix("kf_").trim_prefix("kit_").trim_prefix("pic_h").trim_prefix("pic_"); var ridged := n.begins_with("brain") or n.begins_with("moon"); var mass := 1.0 if n.begins_with("bush") or n.begins_with("thicket") or n.begins_with("staghorn") else 0.0
	if n.begins_with("creeper"): reach = high      # a crust is ten times as wide as high: measured by its width it is all root, and its lobes lay in the root's shade (small sea life thread, 27 Dec)
	if n.begins_with("star"): reach = 0.12 * high      # living cups down to the stone: only a finger's width of it is root (a third of it went plum, and glowed red where that began)
	_lives[m] = [Vector4(sum.x, sum.y, sum.z, reach if area > 0.0 else 0.0), Vector4(mass, 0.75 if n.begins_with("bush") else mass if mass > 0.0 else 0.6 if n.begins_with("plate") or n.begins_with("tiers") or n.begins_with("table") else 0.0, 0.0 if n.begins_with("fan") else 0.15 if ridged else 1.0, 0.2 if ridged else 1.0)]      # (the bushes' files carry part of their coat: reef thread, 25 Dec; a plate has an edge, a dome has none)
	return _lives[m]

func _life(rid: RID, i: int) -> void:
	if life == "" or i >= ladder.size() or draw_mm[i].mesh == null: return
	var l: Dictionary = ladder[i]; var name: String = draw_mm[i].mesh.resource_name; if CoralSkin.of(name) <= 0.0 or name.contains("whip"): return      # (shells and broken bits keep their own paint; a bunch of free rods has no dark heart)
	var q := life_of(l[l.keys().max()], name); RenderingServer.instance_geometry_set_shader_parameter(rid, "life_mean", q[0]); RenderingServer.instance_geometry_set_shader_parameter(rid, "life_form", q[1])

var _ma_rids: Array[RID] = []                      # the coarsest copy of every colony that only the maps from above and along the sun see (_map_draw), RID() but for a kind's last level
var _ma_mm := {}                                   # entry -> that copy's MultiMesh
var _made := 0                                     # entries with an instance so far
var _last_eye := Vector3(1e9, 1e9, 1e9)
var _last_fwd := Vector3.ZERO
var _fine_eye := Vector3(1e9, 1e9, 1e9)            # the eye of the last fine pass (_last_eye = of the last wide one)
var _seen_eye := Vector3.ZERO                      # the eye last frame: its speed sets the fine pass's slack
var _wide: Array[PackedInt32Array] = []            # worker only: per entry the rows the wide pass kept
var _rows: Array[PackedInt32Array] = []            # worker only: per entry the rows last given to the GPU (an entry whose rows did not change is not sent again)
var _task := -1                                    # the picking job (WorkerThreadPool)
var _fresh := []                                   # the picking job's own result; _apply takes it over on the main thread once the job is done (make_draws reads _picked while a job runs: a rare crash of one draw, 22 Dec)
var _fresh_new := PackedInt32Array()               # ... and which entries it changed
var _picked := []                                  # its result: per MultiMesh [buffer, count, aabb, rows, the shadow's batches, [buffer, count, aabb] for the eye]
var picks := 0                                     # pick jobs applied (checks)
var pick_all := false                              # planted fault (tests/test_reef_cell.gd --fault no_pick): give the GPU every instance

## Another material for the cells to come (a place whose corals wear their own: adapters/godot/scene_place.gd); before the first of them.
static func wear(path: String) -> void:
	if MATS == [path]: return
	MATS = [path]; _mats.clear(); _bend.clear(); _cast.clear(); _cast_wide.clear(); _cast_solid.clear(); _far.clear(); _knob_mats.clear(); _own.clear(); _registered = false; _eye_owner = 0

## Its larger corals are worth a look of the girl's (adapters/godot/brain_senses.gd).
func sights() -> Array: return BrainSenses.of_seats("%s_%d" % [name, get_instance_id()], "coral", global_transform * seat, radius)

func _ready() -> void:
	add_to_group(&"her_sights")
	add_to_group(&"sea_view")
	if _mats.is_empty():
		if OS.get_environment("AO_REEF_LIB") != "": MATS = [OS.get_environment("AO_REEF_LIB").path_join("reef.tres")]
		for p in MATS: _mats.append(load(p))
		# style A: one caustic net strength on every surface, the ground's (look thread, blind pair gcaus won 19 Dec; the reef lib carries 1.0).
		# AO_CAUS_ONE=0 = the lib's own value (test)
		if AoStyle.current() == "nemo" and OS.get_environment("AO_CAUS_ONE") != "0":
			for m in _mats: (m as ShaderMaterial).set_shader_parameter("caustic_strength", WorldTextures.CAUS_ONE)
		if AoStyle.current() == "nemo" and OS.get_environment("AO_SUN_WARM_SAND") != "0":   # style A: the warm sun tint stays on the sand (sun_under sun_tint_k; blind pair gsunw won 19 Dec); =0 old (test)
			for m in _mats: (m as ShaderMaterial).set_shader_parameter("sun_tint_k", 0.0)
		if life != "": _mats = _mats.map(func(m): var own: ShaderMaterial = m.duplicate(); own.set_shader_parameter("life_k", 1.0); own.set_shader_parameter("velvet_k", 1.0); return own)
		var hard: ShaderMaterial = _mats[0].duplicate(); hard.set_shader_parameter("skin_slime", 0.0); _mats.append(hard)      # the last one: for every coral without slime (mat_of)
		if swing > 0.0 and life != "": _bending(BEND_FAN); _bending(BEND_WHIP)
		var drawn := _mats.duplicate()
		if far_side: for m in drawn: _cast_mat(m); _cast_mat(m, true); _cast_mat(m, false, true)
		if far_program and life != "": for m in drawn: _far_mat(m)
		for m in _mats: ProgramFit.fit(m as ShaderMaterial)
	var t := _terrain()
	if t != null:
		if not _registered:
			for m in _mats: t.add_morph_material(m)
			_registered = true
	elif _eye_owner == 0:
		_eye_owner = get_instance_id()     # no streamed ground (a test scene): one cell drives the eye from the camera
	_rids.resize(draw_mm.size()); _rids.fill(RID()); _sh_rids.resize(_rids.size() * BANDS); _sh_rids.fill(RID()); _mi_rids.resize(_rids.size()); _mi_rids.fill(RID()); _ma_rids.resize(_rids.size()); _ma_rids.fill(RID())
	_sort(_eye())
	if _next < _chunk_order.size(): add_to_group(FILLING)
	_shade_init()
	var v0 := _view()
	_set_fpx(v0)
	if not _far.is_empty():
		_far_now.resize(draw_mm.size()); _far_now.fill(0); _far_worn = _far_now.duplicate(); _fine_m.resize(draw_mm.size()); _look_far()
		for i in draw_mm.size(): _fine_m[i] = kept_of(draw_mm[i].mesh, "fine %s" % (WorldRoot.of_level("coral_grain", 0.0) > 0.0), _fine_of.bind(draw_mm[i].mesh))
	_look_parts.resize(LOOK_PARTS); _look_us.resize(LOOK_PARTS); _alone.resize(draw_mm.size() if screen != null and behind else 0)
	for i in _alone.size(): _alone[i] = 1 if draw_mm[i].mesh != null and (_light_copy(i) != null or not _casts(i)) else 0
	_last_eye = _eye(); _fine_eye = _last_eye; _seen_eye = _last_eye; _last_fwd = v0[2] if v0.size() >= 5 else Vector3.ZERO
	_task = WorkerThreadPool.add_task(_pick.bind(_last_eye, v0), true, "reef pick")   # drawn when it is done (no main-thread spike)

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	if _look_task >= 0: WorkerThreadPool.wait_for_group_task_completion(_look_task); _look_task = -1
	for i in _rids.size():
		if _rids[i].is_valid(): RenderingServer.free_rid(_rids[i])
		_rids[i] = RID()
		if _mi_rids[i].is_valid(): RenderingServer.free_rid(_mi_rids[i])
		_mi_rids[i] = RID()
		if _ma_rids[i].is_valid(): RenderingServer.free_rid(_ma_rids[i])
		_ma_rids[i] = RID()
	for k in _sh_rids.size():
		if _sh_rids[k].is_valid(): RenderingServer.free_rid(_sh_rids[k])
		_sh_rids[k] = RID()
	_sh_mm.clear(); _sh_sent.clear(); _mi_mm.clear(); _ma_mm.clear()
	_made = 0
	if _eye_owner == get_instance_id(): _eye_owner = 0
	for r in _bodies: PhysicsServer3D.free_rid(r)
	_bodies.clear()

## The eye in this cell's own frame (the frame its seats and rows were built in): the material's morph_eye is in world space, and a
## cell placed under a moved parent (an aquarium tank 20 m up in the sandbox hall) picked against the world eye and drew nothing.
func _eye() -> Vector3:
	if not _mats.is_empty() and _mats[0]:
		var e: Vector3 = (_mats[0] as ShaderMaterial).get_shader_parameter("morph_eye")
		return global_transform.affine_inverse() * e if is_inside_tree() else e
	return Vector3.ZERO

## The pick view: the camera's frustum widened by margin_deg on every side, as [right, up, forward, tan half-width, tan half-height]
## ([] = everything round the eye). A frustum, not a cone: a cone round the screen's diagonal gave the GPU 2x what it drew.
## Its last two numbers are a tighter frustum, for what the eye alone is given (eye_margin).
static func view_of(cam: Camera3D, margin_deg: float, shrink := 1.0) -> Array:
	if cam == null: return []
	var vp := cam.get_viewport().get_visible_rect().size
	var hv := deg_to_rad(cam.fov * 0.5) * shrink
	var hh := atan(tan(hv) * vp.x / maxf(1.0, vp.y))
	var m := deg_to_rad(margin_deg)
	if WorldRoot.sea_air > 0.0: hv += deg_to_rad(SEA_LIFT_DEG)      # from the air: the sea's bend lifts what stands under it into the picture
	var b := cam.global_transform.basis; var e := minf(m, deg_to_rad(eye_margin(cam.fov)))
	return [b.x, b.y, -b.z, tan(minf(hh + m, 1.5)), tan(minf(hv + m, 1.5)), SHADE_REF_H * 0.5 / tan(deg_to_rad(cam.fov * 0.5)), tan(minf(hh + e, 1.5)), tan(minf(hv + e, 1.5))]

## Through the glass she holds up the picture narrows to 32 degrees and she turns slower by as much (ObserveCamera.look_scale), but the corals within TURN_DEG round it were still given to the eye, at the
## fine levels of a long lens: at full zoom beside the domes 7.8 million triangles in every frame, half of them outside the picture (26 Dec 2026). The eye's own batches (_alone) now get a margin that narrows
## with the lens, and nothing that lies behind her; the shadows and the mirror keep the wide one, for they come from outside the picture too. Same picture. AO_REEF_EYE_TIGHT=0 = the wide one for all.
static var eye_tight := OS.get_environment("AO_REEF_EYE_TIGHT") != "0"
const EYE_MIN_DEG := 5.0
static func eye_margin(fov: float) -> float:
	return clampf(TURN_DEG * tan(deg_to_rad(fov * 0.5)) / tan(deg_to_rad(37.0)), EYE_MIN_DEG, TURN_DEG) if eye_tight else TURN_DEG
## How far she may turn before the next pick, as a cosine: half of what the eye's margin holds
func _turn_cos() -> float:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	return cos(deg_to_rad((eye_margin(cam.fov) if cam != null else TURN_DEG) * 0.5))

## A level's window per metre of radius with the shading floor (SHADE_K): it starts no nearer than where the colony is SHADE_K
## sqrt(tris) px wide, and ends where the next level may start. The finest level always starts at 0 (no hole).
static func shade_win(win: Vector3, tsq: float, tsqn: float, fpx: float) -> Vector3:
	if fpx <= 0.0: return win
	var a := 2.0 * DRAW_R * fpx / SHADE_K; var b := 2.0 * DRAW_R * fpx / SHADE_MIN_PX
	var x := maxf(win.x, minf(a / tsq, b)) if win.x > 0.0 else 0.0
	var y := win.y if win.z > 0.5 or tsqn <= 0.0 else maxf(win.y, minf(a / tsqn, b))
	return Vector3(x, maxf(y, x), win.z)

## A coral that stands large in the picture changes to its coarser shape sooner (29 Dec 2026). Close by the levels go from 48,000 triangles straight to 12,000 or 4,000, so a dozen corals round her at the pink
## ledge had a third of all coral triangles, two or three pixels each. From BIG_PX[0] of a 540 px picture on, a change comes at `big_near` of its distance; under BIG_PX[1] nothing changes: there a level less
## shows as melted knobs. Where one level ends the next begins with the same number, so no gap opens.
## In the game since 29 Dec (Gary: "Yes, use them"); AO_CORAL_BIG=1 = as before. Performance, whose corals all change sooner (Graphics.canvas), has the same shapes at the same distance.
const BIG_NEAR := 0.5
static var big_near := float(OS.get_environment("AO_CORAL_BIG")) if OS.get_environment("AO_CORAL_BIG") != "" else BIG_NEAR
const BIG_PX := Vector2(260.0, 150.0)
## The pink table corals stay as fine as before: their knobs are triangles alone, and the coarser shape loses them (Gary, 29 Dec: "Can't you use normals"; a normal map for them is being made, then this list goes).
const KNOBBED := ["_tiers_a_rose", "_tiers_t_softrose", "_tiers_e_rose", "_shelf_a_rose", "_plate_a1_pink", "_plate_a2_pink", "_plate_a3_pink"]
static func knobbed(file: String) -> bool: return KNOBBED.any(func(q): return q in file)
static func big(d: float, fpx: float) -> float:      # d: how many of its radii away the level changes
	if big_near >= 1.0 or d <= 0.0 or fpx <= 0.0: return d
	var near := 2.0 * DRAW_R * fpx / BIG_PX.x; var far := 2.0 * DRAW_R * fpx / BIG_PX.y
	return d * big_near if d <= near else d if d >= far else lerpf(near * big_near, far, (d - near) / (far - near))

static var _tsq_of := {}                          # mesh path -> sqrt(triangles), shared by every cell (main thread)
func _shade_init() -> void:
	var n := draw_mm.size()
	_tsq.resize(n); _tsqn.resize(n)
	_win = draw_win.duplicate()
	if draw_tsq.size() == n:
		for m in n: _tsq[m] = draw_tsq[m].x; _tsqn[m] = draw_tsq[m].y
		return
	var paths := PackedStringArray(); paths.resize(n)
	for m in n:
		var me: Mesh = (draw_mm[m] as MultiMesh).mesh
		var pth := me.resource_path; paths[m] = pth
		if not _tsq_of.has(pth):
			var c: int = me.surface_get_array_index_len(0) if me is ArrayMesh else 0
			if c <= 0 and me is ArrayMesh: c = me.surface_get_array_len(0)
			_tsq_of[pth] = sqrt(maxf(c / 3.0, 1.0))
		_tsq[m] = _tsq_of[pth]
	for m in n:
		var t := draw_tier[m]
		_tsqn[m] = 0.0 if draw_win[m].z > 0.5 else float(_tsq_of.get(paths[m].replace("_l%d." % t, "_l%d." % (t + 1)), _tsq[m] * 0.5))
	_win = draw_win.duplicate()

## Main thread only (no pick running): remakes the windows when the camera's pixels per radian moved > 5 %; true = changed.
func _set_fpx(view: Array) -> bool:
	if view.size() < 6 or _tsq.size() != draw_mm.size(): return false
	var fpx: float = view[5]
	if _fpx > 0.0 and absf(fpx / _fpx - 1.0) < 0.05 and _detail == detail: return false
	_fpx = fpx; _detail = detail; _dear = PackedFloat32Array()
	for m in draw_mm.size():
		var own := lens * fpx * 2.0 / SHADE_REF_H * (1.0 if "_fan" in _file(m) else detail) if lens > 0.0 else 1.0
		var seen := 0.0 if knobbed(_file(m)) else fpx      # (0 = big() leaves it alone)
		_win[m] = shade_win(Vector3(big(draw_win[m].x * own, seen), draw_win[m].y if draw_win[m].z > 0.5 else big(draw_win[m].y * own, seen), draw_win[m].z), _tsq[m], _tsqn[m], fpx)
	_win_new = true
	return true

## The windows reach the GPU together with the rows picked for them (_apply). Until 29 Dec they went at once and the rows a picture or two later: whenever the lens changed (the camera held up, put away, zoomed) the
## corals whose old level's window had just closed were gone for as long: whole table corals blinked in Gary's film ("major coral popping ins").
var _win_new := false
var _win_on := PackedVector3Array()                # per entry: the window the GPU has now
static var win_late := false                       # planted fault (tests/test_reef_blink.gd): the windows at once, as before
func _send_win() -> void:
	_win_new = false; _win_on = _win.duplicate()
	for m in mini(_win.size(), _rids.size()):
		if _rids[m].is_valid():
			for q in [_rids[m], _mi_rids[m]] + _sh_rids.slice(m * BANDS, (m + 1) * BANDS): if q.is_valid(): RenderingServer.instance_geometry_set_shader_parameter(q, "reef_win", _win[m])

func sea_view_reach(m: float) -> void:   # WorldRoot.sea_air
	for r in _rids: if r.is_valid(): RenderingServer.instance_set_extra_visibility_margin(r, m)

func _view() -> Array:
	var v := view_of(get_viewport().get_camera_3d() if is_inside_tree() else null, TURN_DEG)
	if v.size() >= 5 and is_inside_tree():     # the view's axes in this cell's frame too (see _eye)
		var ib := global_transform.basis.orthonormalized().inverse()
		v[0] = ib * v[0]; v[1] = ib * v[1]; v[2] = ib * v[2]
		if sun_way != Vector3.ZERO and v.size() == 8: v.append(ib * sun_way); v.append(water_at - global_position.y)
	return v

func _sort(eye: Vector3) -> void:
	var d := []
	for i in fill_chunks.size() / 4: d.append([Vector2(fill_chunks[i * 4] - eye.x, fill_chunks[i * 4 + 1] - eye.z).length_squared(), i])
	d.sort_custom(func(a, b): return a[0] < b[0])
	_chunk_order.resize(d.size())
	for i in d.size(): _chunk_order[i] = d[i][1]

## The GPU is given only the colonies that can show at this eye (each tier's own size x distance window, with PICK_MARGIN slack,
## inside the widened view frustum, view_of): a worker copies their rows to the front of each MultiMesh's buffer; the shader then draws each one exactly in its window.
## A detail level's distance window for a colony of radius r: win = its MultiMesh's window per metre of radius (meta "win",
## = the shader's reef_win, from the kind's measured Horizon LOD chain).
static func window(win: Vector3, r: float) -> Vector2:
	return Vector2(minf(win.x * r, END), minf(win.y * r, END))

## Which of the 24 sides (cube faces in quarters, the grower's axes x east, y north, z up) a direction from the colony to the eye lies in.
static func side_of(g: Vector3) -> int:
	var w := Vector3(g.x, -g.z, g.y); var a := w.abs().max_axis_index()
	return (a * 2 + int(w[a] < 0.0)) * 4 + int(w[posmod(a + 1, 3)] < 0.0) + 2 * int(w[posmod(a + 2, 3)] < 0.0)

func _pick(eye: Vector3, view := [], slack := FINE_M + FINE_SLACK) -> void:      # worker thread: reads only this cell's own arrays, writes _fresh
	var n := seat.size()
	var d := PackedFloat32Array(); d.resize(n)
	var cull := view.size() >= 5; var hid := seen_from.size() == n and not pick_all and WorldRoot.sea_air <= 0.0   # (from the air light bends down to a coral: the straight line's rock does not hide it)
	var rx: Vector3 = view[0] if cull else Vector3.ZERO; var uy: Vector3 = view[1] if cull else Vector3.ZERO; var fz: Vector3 = view[2] if cull else Vector3.ZERO
	var th: float = view[3] if cull else 0.0; var tv: float = view[4] if cull else 0.0
	for i in n:
		var v := seat[i] - eye; var l := v.length(); d[i] = l
		if not cull or l <= NEAR_KEEP: continue
		# outside the widened frustum (each side moved out by the colony's own drawn size): never given (d = 1e9 drops it from every level)
		var z := v.dot(fz); var g := 2.4 * radius[i]
		if z <= -g or absf(v.dot(rx)) > th * maxf(z, 0.0) + g * sqrt(1.0 + th * th) or absf(v.dot(uy)) > tv * maxf(z, 0.0) + g * sqrt(1.0 + tv * tv): d[i] = 1e9
		elif hid and l > HID_FROM and not (seen_from[i] >> side_of(-v)) & 1: d[i] = 1e9      # the bits were made for an eye 3 m off or more (garden_reef.py SEE): a nearer one may stand between the coral and the rock that hides it
	_wide.resize(draw_mm.size())
	for m in draw_mm.size():
		var ids: PackedInt32Array = draw_ids[m]; var win: Vector3 = _win[m] if m < _win.size() else draw_win[m]
		var keep := PackedInt32Array()
		for j in ids.size():
			var i := ids[j]
			if not pick_all:
				if d[i] >= 1e9: continue
				var r := radius[i]
				if d[i] < minf(win.x * r, END) - PICK_MARGIN or d[i] >= minf(win.y * r, END) + PICK_MARGIN: continue
			keep.append(j)
		_wide[m] = keep
	_set_aside(eye, view, d)
	_pick_fine(eye, slack)

## Which of the corals given stand wholly beside the picture (1), and throw their shadow beside it too (3): for the batches of the eye alone and of the sun alone (_alone). Judged by the coral's own box
## (`corners`; without one: never left out), the shadow by that box drawn down the sun's way, in the picture and in the water's mirror. Worker thread, after the wide pass.
## The water's mirror looks from the eye's place mirrored in the sea: 8 m down, level, it sees only what lies 20 m off or more, but was given every coral round her (540,000 triangles of its 717,000 where she arrives
## in the calm garden). What lies outside its own picture is left out of its batch (_no_glass), by the same boxes. Same picture. AO_REEF_GLASS_TIGHT=0 = all, as before.
static var glass_tight := OS.get_environment("AO_REEF_GLASS_TIGHT") != "0"
const GLASS_WIDER := 1.3       # SeaMirror.WIDER, and a little for the eye's margin, which grows with it
const SHADE_FAR_M := 14.0      # so far a shadow is followed: from the highest coral to the lowest sand
const SHADE_SOFT_M := 0.4      # ... and so much wider it is there, for the sun is 3 degrees wide
static var sun_way := Vector3.ZERO      # to the sun, world space (WorldRoot sets it, and where the water's face lies); none = every shadow is kept
static var water_at := 0.0
func _set_aside(eye: Vector3, view: Array, d: PackedFloat32Array) -> void:
	var n := seat.size(); var on := eye_tight and view.size() >= 8 and not pick_all and WorldRoot.sea_air <= 0.0 and corners.size() == n * 8 and not _alone.is_empty()
	_aside.resize(n if on else 0); var in_glass := on and glass_tight and view.size() >= 10; _no_glass.resize(n if in_glass else 0)
	if not on: return
	_aside.fill(0); _no_glass.fill(0); var done := PackedByteArray(); done.resize(n)
	var x: Vector3 = view[0]; var y: Vector3 = view[1]; var z: Vector3 = view[2]; var th: float = view[6]; var tv: float = view[7]
	var sides: Array[Vector3] = [(x - z * th).normalized(), (-x - z * th).normalized(), (y - z * tv).normalized(), (-y - z * tv).normalized(), -z]      # out of the picture through each side
	var sun: Vector3 = view[8] if view.size() >= 10 else Vector3.ZERO; var glass: float = view[9] if view.size() >= 10 else 0.0; var seen_in := sides.map(func(q: Vector3) -> Vector3: return Vector3(q.x, -q.y, q.z)); var eye2 := Vector3(eye.x, 2.0 * glass - eye.y, eye.z)
	var down := -sun * SHADE_FAR_M; var gh := th * GLASS_WIDER; var gv := tv * GLASS_WIDER
	var glass_sides: Array[Vector3] = []
	for q: Vector3 in [(x - z * gh).normalized(), (-x - z * gh).normalized(), (y - z * gv).normalized(), (-y - z * gv).normalized(), -z]: glass_sides.append(Vector3(q.x, -q.y, q.z))
	var gz := Vector3(z.x, -z.y, z.z)
	for m in draw_mm.size():
		if _alone[m] == 0: continue
		var ids: PackedInt32Array = draw_ids[m]
		for j: int in _wide[m]:
			var i := ids[j]; if done[i] == 1: continue
			done[i] = 1; var a := i * 8; if corners[a] == corners[a + 7]: continue
			if in_glass and (_beside(a, eye2, glass_sides, Vector3.ZERO, 0.0) or _beyond(a, eye2, gz)): _no_glass[i] = 1
			if not _beside(a, eye, sides, Vector3.ZERO, 0.0): continue
			_aside[i] = 1
			if sun != Vector3.ZERO and _beside(a, eye, sides, down, SHADE_SOFT_M) and _beside(a, eye2, seen_in, down, SHADE_SOFT_M): _aside[i] = 3

## Does box `a` lie past the mirror's far end (SeaMirror.FAR_M along its look), also when she has turned by TURN_DEG?
func _beyond(a: int, eye: Vector3, look: Vector3) -> bool:
	var mid := (corners[a] + corners[a + 7]) * 0.5; var v := mid - eye; var l := v.length(); var near := l - corners[a].distance_to(mid)
	return near * cos(minf(acos(clampf(v.dot(look) / l, -1.0, 1.0)) + deg_to_rad(TURN_DEG), PI)) > (SeaMirror.FAR_M if SeaMirror.LIGHT else 400.0)

## Is box `a` (drawn out along `way`) wholly beyond one side of a view?
func _beside(a: int, eye: Vector3, sides: Array, way: Vector3, soft: float) -> bool:
	for s: Vector3 in sides:
		var least := minf(0.0, way.dot(s)) - s.dot(eye) - soft; var out := true
		for k in 8: if corners[a + k].dot(s) + least <= 0.0: out = false; break
		if out: return true
	return false

## The wide pass's survivors against each one's exact window, slack metres wider at both ends. Worker thread, as _pick.
func _pick_fine(eye: Vector3, slack: float) -> void:
	var nm := draw_mm.size()
	var first := _rows.size() != nm
	if first: _rows.resize(nm); _eye_rows.resize(nm); _lit_rows.resize(nm); _glass_rows.resize(nm)
	var out := _fresh.duplicate() if _fresh.size() == nm else []; out.resize(nm)
	var changed := PackedInt32Array()
	for m in nm:
		var keep := _wide[m]; var ids: PackedInt32Array = draw_ids[m]
		if fine_pick and not pick_all and not keep.is_empty():
			var win: Vector3 = _win[m] if m < _win.size() else draw_win[m]
			var near := PackedInt32Array()
			for j in keep:
				var i := ids[j]; var r := radius[i]; var l := seat[i].distance_to(eye)
				if l >= minf(win.x * r, END) - slack and l < minf(win.y * r, END) + slack: near.append(j)
			keep = near
		var seen := keep; var lit := keep      # what the eye is given, and what throws a shadow
		if not (_hid.is_empty() and _aside.is_empty()) and m < _alone.size() and _alone[m] == 1:
			seen = PackedInt32Array(); var hid := not _hid.is_empty(); var aside := not _aside.is_empty()
			for j in keep: if not (hid and _hid[ids[j]] == 1 or aside and _aside[ids[j]] > 0): seen.append(j)
			if aside:
				lit = PackedInt32Array()
				for j in keep: if _aside[ids[j]] < 3: lit.append(j)
		var glass := keep      # what the water's mirror is given
		if not _no_glass.is_empty() and m < _alone.size() and _alone[m] == 1:
			glass = PackedInt32Array()
			for j in keep: if _no_glass[ids[j]] == 0: glass.append(j)
		if not _fine_m.is_empty(): _far_rows(m, seen, eye, slack)
		if not first and keep == _rows[m] and seen == _eye_rows[m] and lit == _lit_rows[m] and glass == _glass_rows[m]: continue
		_rows[m] = keep; _eye_rows[m] = seen; _lit_rows[m] = lit; _glass_rows[m] = glass; changed.append(m)
		var all := _packed(m, keep); all.append(keep); all.append(_bands(m, lit, eye, all if lit.size() == keep.size() else _packed(m, lit)) if _casts(m) else []); all.append(all.slice(0, 3) if seen.size() == keep.size() else _packed(m, seen)); all.append(all.slice(0, 3) if glass.size() == keep.size() else _packed(m, glass))
		out[m] = all
	_fresh = out; _fresh_new = changed

## [buffer, count, box] of some rows of an entry, packed to its front
func _packed(m: int, keep: PackedInt32Array) -> Array:
	var src: PackedFloat32Array = draw_src[m]; var st := 20 if (draw_mm[m] as MultiMesh).use_colors else 16   # row floats: transform 12 (+ colour 4) + custom 4
	var buf := PackedFloat32Array()
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	for j in keep:
		buf.append_array(src.slice(j * st, j * st + st))
		var o := Vector3(src[j * st + 3], src[j * st + 7], src[j * st + 11])
		lo = lo.min(o); hi = hi.max(o)
	buf.resize(src.size())
	return [buf, keep.size(), AABB(lo - Vector3.ONE * 2.0, hi - lo + Vector3.ONE * 4.0) if keep.size() > 0 else AABB()]

## The sun's shadow is drawn as up to four pictures, each for a stretch of the way from the eye (6, 12, 30, 60 m). One batch round the whole reef lay in all of them, so every coral was
## worked through four times. In batches by distance, one for each of the first stretches and one for the rest, Godot leaves out what lies outside a picture: the same shadows (25 Dec 2026).
const BANDS := 3
const BAND_M := [6.0, 12.0]
func _bands(m: int, keep: PackedInt32Array, eye: Vector3, all: Array) -> Array:
	var parts := [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]; var ids: PackedInt32Array = draw_ids[m]
	for j in keep:
		var l := seat[ids[j]].distance_to(eye); parts[0 if l < BAND_M[0] else 1 if l < BAND_M[1] else 2].append(j)
	return parts.map(func(p: PackedInt32Array) -> Array: return all.slice(0, 3) + [p] if p.size() == keep.size() else _packed(m, p) + [p])

## Picks for this eye now (blocking; tests and the first draw use it).
func pick_now(eye: Vector3, view := []) -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()   # a job sends only what it changed: none may be skipped
	if _tsq.size() != draw_mm.size(): _shade_init()
	make_draws(-1.0)
	_set_fpx(view); _look_far()
	_asked = [eye, eye, FINE_M + FINE_SLACK, view, _hid]; _pick(eye, view); _apply(); _last_eye = eye; _fine_eye = eye; _last_fwd = view[2] if view.size() >= 5 else Vector3.ZERO

## the material a skin is drawn with (CoralSkin.of)
static func mat_of(skin: float, name := "") -> Material:
	if swing > 0.0 and life != "" and (skin == 3.0 or name.contains("whip")): return _bending(BEND_FAN if skin == 3.0 else BEND_WHIP)
	return _mats[0] if skin == 2.0 else _mats[-1]

## Fans and whips are horn, not stone: they bend with the water (look/water_sway.gdshaderinc), as the ones DressCell places. The reef's own fans
## stood still until 26 Dec. Each stiffness has one material; how high a colony stands goes with its draw (sway_h). A place asks for it (scene_place.gd "fans_swing"); AO_REEF_SWAY=1 = they bend
## anywhere, 0 = nowhere. Off elsewhere: a swinging net loses 8 to 15 % of its fine edges (40 % until 26 Dec, when TAA took it for a still one).
static var swing := swing_of(0.0)      # 0 = they stand still, 1 = they go as far as the water carries them, .5 = half as far
static func swing_of(asked: float) -> float: var e := OS.get_environment("AO_REEF_SWAY"); return float(e) if e != "" else asked
const BEND_FAN := 0.4       # s: how slowly it comes back to rest: a stiff net nods with the swell
const BEND_WHIP := 0.5      # a thin rod follows the water further
static var _bend := {}      # stiffness -> material
static func _bending(tau: float) -> Material:
	if not _bend.has(tau): var m: ShaderMaterial = _mats[-1].duplicate(); _bend[tau] = m; _mats.insert(1, m); m.set_shader_parameter("sway_give", swing); WaterSway.join(m, tau)
	return _bend[tau]

## What a light copy throws its shadow with (look/reef_cast.gdshader): its far side alone, a little drawn in. Until 26 Dec 2026 the copy wore the coral's own material and threw from the side the sun
## sees; it is coarser than the coral drawn, so its facets stood up to 1 cm out of the arms and shaded them in slits. AO_REEF_FAR_SIDE=0 = as then.
static var far_side := OS.get_environment("AO_REEF_FAR_SIDE") != "0"
static var _cast := {}      # a coral's material -> its shadow's
static var _cast_wide := {} # the same for the wide thin ones (wide())
static var _cast_solid := {}      # and for the round, solid ones (solid(), look/reef_cast_solid.gdshader)
static func _cast_mat(of: ShaderMaterial, thin := false, round := false) -> ShaderMaterial:
	var kept := _cast_solid if round else _cast_wide if thin else _cast
	if not kept.has(of):
		var m := ShaderMaterial.new(); m.shader = load("res://look/reef_cast_solid.gdshader" if round else "res://look/reef_cast.gdshader")
		for k in ["reef_tier", "reef_end_m", "morph_eye", "morph_band", "own_k"]: var v = of.get_shader_parameter(k); if v != null: m.set_shader_parameter(k, v)
		if round: m.set_shader_parameter("cast_in", 0.0)
		elif thin: m.set_shader_parameter("cast_in", WIDE_IN)
		kept[of] = m; _mats.insert(1, m)      # (with the others: whoever moves the eye or the ground tells it too)
		for tau in _bend: if _bend[tau] == of: m.set_shader_parameter("sway_give", of.get_shader_parameter("sway_give")); WaterSway.join(m, tau)
	return kept[of]

## The fine detail of a coral (its cups, its grain, its soft swellings) is gone from the picture a few metres off (3.5 m on Quality), but every coral's program carried it, a third of its length: it held so many values at once that
## the chip works on few pixels at a time. Now a batch whose nearest coral stands beyond that wears a program without it. Same picture (tests/test_coral_far.gd); on the Mac not timed yet (28 Dec 2026). AO_REEF_FAR_PROGRAM=0 = one program for all.
static var far_program := OS.get_environment("AO_REEF_FAR_PROGRAM") != "0"
static var _far := {}      # a coral's material -> the one for far off
const GRAIN_PX := 0.0075      # m a pixel from which the grain is gone (half of life_grain_m, coral_life_grain), and the swellings where a level has no grain, or on ringed domes (.22 x .055 m, coral_life_relief)
const RELIEF_PX := 0.0121
const FAR_BACK := 0.4         # m: so much farther than it must be before a batch goes back to the short program: none flips to and fro
var _far_px := 0.0            # pixels a metre wide thing covers at one metre, for the eye's picture
var _fine_m := PackedVector2Array()      # per entry: how near its cups show (m; INF = it must keep the whole program), and from how many metres a pixel its grain is gone
var _far_now := PackedByteArray(); var _far_worn := PackedByteArray()      # per entry: 1 = far off. The worker's answer, and what is worn
static func _far_mat(of: ShaderMaterial) -> ShaderMaterial:
	if not _far.has(of):
		var m: ShaderMaterial = of.duplicate(); m.shader = ProgramOf.text(of.shader.code.replace("shader_type spatial;\n", "shader_type spatial;\n#define CORAL_FAR\n"), of.shader)
		_far[of] = m; _mats.insert(1, m)
		for tau in _bend: if _bend[tau] == of: WaterSway.join(m, tau)
	return _far[of]

## Knobs as a picture (Gary, 29 Dec 2026: "Can't you use normals"): a coral whose small form was triangles alone wears a coarser body of its own, and on it a picture of the fine shape's normals, paint and gaps.
## A file `<coral>_knobs.res` beside it (tools/coral_knobs) says so: the body (CUSTOM0.xy = its place in the picture `<coral>_knobs.png`), with what it takes the place of: meta "from_m" (at size 1 m it is worn from there on), "to_level" (up to
## and with this level of the file's own). Its own two programs, near and far, so no other coral pays (#define CORAL_KNOBS, look/seabed_surface.gdshader). AO_KNOBS=0 = without, as before.
static var knobs := {}      # the coral's file -> [body, picture, from_m, to_level], [] = it has none
static var knobs_on := OS.get_environment("AO_KNOBS") != "0"
static func knobs_of(path: String) -> Array:
	var file := path.get_file()
	if not knobs_on: return []
	if not knobs.has(file):
		var at := path.trim_suffix(".glb") + "_knobs"; knobs[file] = []
		if FileAccess.file_exists(at + ".sdf") and OS.get_environment("AO_MARCH") == "1": knobs[file] = _march_of(at + ".sdf", file)
		elif FileAccess.file_exists(at + ".res") and FileAccess.file_exists(at + ".png"):
			var b: ArrayMesh = load(at + ".res").duplicate(); var im := Image.load_from_file(ProjectSettings.globalize_path(at + ".png")); im.generate_mipmaps()
			b.resource_path = ""; b.set_meta("from_file", at + ".res"); b.resource_name = file      # (a mesh with a path of its own is taken for another coral: _file)
			knobs[file] = [b, Kept.packed(ImageTexture.create_from_image(im), at + ".png"), b.get_meta("from_m", 6.0), b.get_meta("to_level", 2)]
	return knobs[file]
## Its knobs searched for in a volume (look/seabed_surface.gdshader CORAL_MARCH): the file holds the volume and the shell
static func _march_of(path: String, file: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ); var d := Vector3i(f.get_32(), f.get_32(), f.get_32()); var lo := Vector3(f.get_float(), f.get_float(), f.get_float()); var h := f.get_float(); var im: Array[Image] = []
	for z in d.z: im.append(Image.create_from_data(d.x, d.y, false, Image.FORMAT_RGBA8, f.get_buffer(d.x * d.y * 4)))
	var tex := ImageTexture3D.new(); tex.create(Image.FORMAT_RGBA8, d.x, d.y, d.z, false, im); var b: ArrayMesh = load(path.trim_suffix(".sdf") + "_shell.res").duplicate(); b.resource_path = ""; b.resource_name = file
	return [b, tex, 0.5, 1, {"march_vol": tex, "march_lo": lo, "march_size": Vector3(d) * h, "march_h": h}]
static var _knob_mats := {}
static func _knob_mat(of: ShaderMaterial, knob: Array, far: bool) -> ShaderMaterial:
	var key := [of, knob[1], far]
	if not _knob_mats.has(key):
		var m: ShaderMaterial = (_far_mat(of) if far else of).duplicate(); m.shader = ProgramOf.text(m.shader.code.replace("shader_type spatial;\n", "shader_type spatial;\n#define %s\n" % ("CORAL_MARCH" if knob.size() > 4 else "CORAL_KNOBS")), m.shader)
		if knob.size() > 4: for k: String in knob[4]: m.set_shader_parameter(k, knob[4][k])
		else: m.set_shader_parameter("knob_map", knob[1])
		_knob_mats[key] = m; _mats.insert(1, m)
		var uv2 = (knob[0] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]; m.set_shader_parameter("knob_uv2", uv2[0] if uv2 != null and uv2.size() > 0 else Vector2.ZERO)
	return _knob_mats[key]
func _wear(i: int, of: ShaderMaterial, far: bool) -> ShaderMaterial:
	var knob: Array = knobs.get(_file(i), []); if not knob.is_empty() and draw_mm[i].mesh != knob[0]: knob = []      # (by its body, not by its level's number: the coral's other levels have no place in the picture and would come out black)
	var m: ShaderMaterial = _knob_mat(of, knob, far) if not knob.is_empty() else _far[of] if far else of
	return _own_mat(m) if _ours_now else m
var _reach := AABB()
func reach_box() -> AABB:      # all its corals, in the world
	if _reach.size == Vector3.ZERO and not seat.is_empty():
		_reach = AABB(seat[0], Vector3.ONE * 0.01); for i in seat.size(): _reach = _reach.expand(seat[i] - Vector3.ONE * 2.4 * radius[i]).expand(seat[i] + Vector3.ONE * 2.4 * radius[i])
	return global_transform * _reach
## The same without Godot's own light (look/own_light.gd): while no lamp can shine on the corals
const OwnLight := preload("res://look/own_light.gd")
static var light_ours := OS.get_environment("AO_OWN_LIGHT") != "0"
var _ours_now := false      # Godot's light is left out just now: one sun, its shade kept, and no lamp that reaches this cell
static var _own := {}      # a material -> the one without Godot's light
static func _own_mat(of: ShaderMaterial) -> ShaderMaterial:
	if not _own.has(of):
		var code := OwnLight.of(of.shader.code); var m: ShaderMaterial = of
		if code != "": m = of.duplicate(); m.shader = ProgramOf.text(code, of.shader); _mats.insert(1, m)
		_own[of] = m
		for tau in _bend: if _bend[tau] == of or _far.get(_bend[tau]) == of: WaterSway.join(m, tau)
	return _own[of]

## Numbers worked out from a coral's mesh, kept on disk (Kept.small) where the mesh says which file it came from; else worked out each time
const KEPT_BY := ["res://world_dress/reef_cell.gd", "res://world_dress/shadow_copy.gd", "res://adapters/godot/scene_place.gd", "res://adapters/godot/glb_loader.gd", "res://adapters/godot/corner_order.gd"]
static func kept_of(mesh: Mesh, what: String, make: Callable) -> Variant:
	return make.call() if mesh == null or not mesh.has_meta("from_file") else Kept.small("%s %s %s" % [what, mesh.get_meta("from_file"), GlbLoader.lods], [mesh.get_meta("from_file")] + KEPT_BY, make)
func _fine_of(mesh: Mesh) -> Vector2:      # look/coral_macro.gdshaderinc: UV = (cup width, its kind and relief), UV2.x = how near the skin is full
	var out := Vector2(0.0, GRAIN_PX if WorldRoot.of_level("coral_grain", 0.0) > 0.0 else RELIEF_PX)
	if mesh == null: return out
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		if a[Mesh.ARRAY_TEX_UV] == null: continue
		var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var near := PackedVector2Array(); if a[Mesh.ARRAY_TEX_UV2] != null: near = a[Mesh.ARRAY_TEX_UV2]
		for i in uv.size():
			var u := uv[i]; if u.x <= 0.0: continue
			if u.y > 4.5: return Vector2(INF, 0.0)      # a star coral's own cups and a brain coral's sunny grooves are there at any distance
			var ring := u.y > 2.5; if ring: out.y = RELIEF_PX
			out.x = maxf(out.x, 2.0 * (near[i].x if u.y > 0.0 and i < near.size() and near[i].x > 0.0 else 1.5) * (1.5 if ring else 1.0))
	return out

## How far an eye at `eye` is from coral i at the least, m
func _gap(i: int, eye: Vector3) -> float:
	var a := i * 8
	if a + 7 >= corners.size() or corners[a] == corners[a + 7]: return seat[i].distance_to(eye) - 2.4 * radius[i]
	return eye.distance_to(eye.clamp(corners[a], corners[a + 7]))

func _look_far() -> void:      # main thread, before a pick: the picture's own fineness
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_far_px = 0.0 if cam == null else get_viewport().get_texture().get_size().y * get_viewport().scaling_3d_scale * 0.5 / tan(deg_to_rad(cam.fov * 0.5))

func _far_rows(m: int, seen: PackedInt32Array, eye: Vector3, slack: float) -> void:      # worker thread
	if seen.is_empty(): return
	var f := _fine_m[m]; var lim := maxf(f.x, f.y * _far_px * 1.06) + slack + 0.05 + (FAR_BACK if _far_now[m] == 0 else 0.0); var ids: PackedInt32Array = draw_ids[m]
	if not is_finite(lim) or _far_px <= 0.0: _far_now[m] = 0; return
	for j in seen: if _gap(ids[j], eye) < lim: _far_now[m] = 0; return
	_far_now[m] = 1

func _wear_far(anew := false) -> void:      # main thread
	var ours := light_ours and OwnLight.may(self); anew = anew or ours != _ours_now; _ours_now = ours
	if _far_now == _far_worn and not anew or _over: return
	if anew: for i in _mi_rids.size(): if _mi_rids[i].is_valid(): RenderingServer.instance_geometry_set_material_override(_mi_rids[i], _wear(i, mat_of(CoralSkin.of(_file(i)), _file(i)), false).get_rid())
	for i in _far_now.size():
		var far := _far_now[i] if far_program else 0
		if far == _far_worn[i] and not anew or not _rids[i].is_valid(): continue
		_far_worn[i] = far; var m := mat_of(CoralSkin.of(_file(i)) if draw_mm[i].mesh != null else 0.0, _file(i)); RenderingServer.instance_geometry_set_material_override(_rids[i], _wear(i, m, far == 1).get_rid())
var _over := false      # a check's own materials are on (set_override)

## what an entry's light copies are drawn with
func sh_mat(i: int) -> ShaderMaterial:
	var m := mat_of(CoralSkin.of(_file(i)), _file(i)) as ShaderMaterial; return _cast_mat(m, wide(_file(i)) and draw_tier[i] <= 1, solid(_file(i))) if far_side else m

func _rise(rid: RID, i: int) -> void:      # the height of an entry's colonies over their feet, the mean of them
	var src: PackedFloat32Array = draw_src[i]; var n := src.size() / 16; if n == 0: return
	var s := 0.0
	for k in n: s += Vector3(src[k * 16 + 1], src[k * 16 + 5], src[k * 16 + 9]).length()
	RenderingServer.instance_geometry_set_shader_parameter(rid, "sway_h", maxf(draw_mm[i].mesh.get_aabb().end.y * s / n, 0.05))

## Makes rendering-server instances for up to budget_ms (budget < 0: all now); each takes the latest pick at once.
func make_draws(budget_ms: float) -> bool:
	var t0 := Time.get_ticks_usec()
	var rs := RenderingServer
	var scen := get_world_3d().scenario
	var xf := global_transform * Transform3D(Basis.IDENTITY, centre)
	var held := 0      # new batches since the last rest
	while _made < _rids.size():
		if budget_ms < 0.0 and held >= FirstPicture.SHARE: held = 0; FirstPicture.rest(get_tree())
		held += 1 + (BANDS if _sh_rids[maxi(_made - 1, 0) * BANDS].is_valid() else 0) + 2      # (at most: what the one before has)
		var mm: MultiMesh = draw_mm[_made]; var win: Vector3 = _win_on[_made] if _made < _win_on.size() else _win[_made] if _made < _win.size() else draw_win[_made]
		mm.instance_count = (draw_ids[_made] as PackedInt32Array).size(); mm.visible_instance_count = 0
		var rid := rs.instance_create2(mm.get_rid(), scen); _rids[_made] = rid
		rs.instance_set_transform(rid, xf)
		var skin := CoralSkin.of(_file(_made)) if mm.mesh != null else 0.0; var mat := mat_of(skin, _file(_made)); var bends := mat in _bend.values()
		rs.instance_geometry_set_material_override(rid, _wear(_made, mat, false).get_rid())
		rs.instance_geometry_set_shader_parameter(rid, "reef_win", win)
		if skin > 0.0: rs.instance_geometry_set_shader_parameter(rid, "skin_kind", skin)
		if bends: _rise(rid, _made)
		_life(rid, _made)
		var light := _light_copy(_made)
		rs.instance_geometry_set_cast_shadows_setting(rid, rs.SHADOW_CASTING_SETTING_ON if light == null and _casts(_made) else rs.SHADOW_CASTING_SETTING_OFF)
		for b in (BANDS if light != null else 0):
			if b > 0: light = _as(mm, light.mesh)
			light.instance_count = mm.instance_count; light.visible_instance_count = 0
			var q := rs.instance_create2(light.get_rid(), scen)
			rs.instance_set_transform(q, xf); rs.instance_geometry_set_material_override(q, sh_mat(_made).get_rid()); rs.instance_geometry_set_shader_parameter(q, "reef_win", win)
			if bends: _rise(q, _made)
			rs.instance_geometry_set_cast_shadows_setting(q, rs.SHADOW_CASTING_SETTING_SHADOWS_ONLY); rs.instance_set_visible(q, false)
			_sh_rids[_made * BANDS + b] = q; _sh_mm[_made * BANDS + b] = light
		var far := _mirror_copy(_made)
		if far != null:
			far.instance_count = mm.instance_count; far.visible_instance_count = 0
			var q := rs.instance_create2(far.get_rid(), scen)
			rs.instance_set_transform(q, xf); rs.instance_geometry_set_material_override(q, _wear(_made, mat, false).get_rid()); rs.instance_geometry_set_shader_parameter(q, "reef_win", win)
			rs.instance_geometry_set_cast_shadows_setting(q, rs.SHADOW_CASTING_SETTING_ON if light == null and _casts(_made) else rs.SHADOW_CASTING_SETTING_OFF); rs.instance_set_visible(q, false)
			if skin > 0.0: rs.instance_geometry_set_shader_parameter(q, "skin_kind", skin)
			if bends: _rise(q, _made)
			_life(q, _made)
			_mi_rids[_made] = q; _mi_mm[_made] = far
		if draw_win[_made].z > 0.5 and mm.mesh != null and mm.instance_count > 0: _map_draw(_made, scen, xf, mat)
		_layers(_made)
		rs.instance_set_visible(rid, false)
		rs.instance_set_extra_visibility_margin(rid, WorldRoot.sea_air)
		if _picked.size() == _rids.size(): _apply_one(_made)
		_made += 1
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms: break
	return _made >= _rids.size()

## Who throws a sun shadow: every level but the last, and of a kit's young colonies (class 0, "_c0_v") only the near ones: from level SMALL_SHADOW on
## (about 3 m for one 20 cm wide) their shadow is a few pixels, which the screen's own contact shade covers, at twice the triangles of the corals themselves.
const SMALL_SHADOW := 3
func _casts(i: int) -> bool:
	if draw_win[i].z > 0.5: return false
	var me: Mesh = (draw_mm[i] as MultiMesh).mesh
	return draw_tier[i] < SMALL_SHADOW or not is_instance_valid(me) or not ("_c0_v" in me.resource_path.get_file())

## Close up, the finest levels were drawn again in every shadow split: 5.5 M triangles with the eye half a metre from the reef (22 Dec), more than the picture itself.
## A shadow does not show polyps or rims, so levels 0 and 1 throw the shadow of level SHADOW_FROM, a small colony (class 0) at levels 0 to 2 that of level SMALL_SHADOW (same places, same window). Same idea as ShadowCopy for the rocks.
## AO_REEF_SHADOW_COPY=0 = the drawn level throws its own, as before.
const SHADOW_FROM := 2
## From there on the shadow stays one level under the coral that throws it (24 Dec 2026): one batch lies in all four shadow splits, so among the calm garden's
## corals the middle levels threw 9.5 M triangles of shadow for a picture of 6.3 M.
const SHADOW_DOWN := 1
## A wide thin coral (plates, tables, shelves, tiers) throws its outline alone, on open sand or through the gaps between its blades, and level 2 keeps 1,100 of 24,000 triangles: steps of 5 cm on the
## sand, gaps torn into wedges (26 Dec 2026). Close by it throws level 1, drawn in less, for its facets stand out less. From level 1 on it throws the very level that is drawn: a few steps further off a green
## plate 2 m wide fell back to level 2, a knife edge with teeth of 5 to 15 cm on the way out's sand (27 Dec 2026). AO_REEF_WIDE_CAST=0 = level 2, as before.
static var wide_cast := OS.get_environment("AO_REEF_WIDE_CAST") != "0"
const WIDE_IN := 0.001      # cast_in of look/reef_cast.gdshader
static func wide(file: String) -> bool:
	return wide_cast and wide_kind(file)
static func wide_kind(file: String) -> bool:
	return ["kf_plate_", "kf_table_", "kf_shelf_", "kf_tiers_", "kf_kit_tiers_"].any(func(k): return file.begins_with(k))
## A dome, a brain or a cushion is one thick body on the rock: its shade has to touch its foot (27 Dec 2026). AO_REEF_SOLID_CAST=0 = from the far side alone, as the branching ones.
static var solid_cast := OS.get_environment("AO_REEF_SOLID_CAST") != "0"
static func solid(file: String) -> bool:
	return solid_cast and ["kf_dome_", "kf_brain_", "kf_cushion_", "brain_", "boulder_", "leather_"].any(func(k): return file.begins_with(k))
static var shadow_copy := OS.get_environment("AO_REEF_SHADOW_COPY") != "0"
func _light_copy(i: int) -> MultiMesh:
	var mm: MultiMesh = draw_mm[i]
	if not shadow_copy or mm.mesh == null or not _casts(i): return null
	if wide(_file(i)) and draw_tier[i] >= 1: return _as(mm, mm.mesh)
	var from := SMALL_SHADOW if "_c0_v" in mm.mesh.resource_path.get_file() else maxi(1 if wide(_file(i)) else SHADOW_FROM, draw_tier[i] + SHADOW_DOWN)
	if draw_tier[i] >= from: return null
	return _as(mm, _other(i, from))

## The file an entry's mesh came from
func _file(i: int) -> String:
	var me: Mesh = (draw_mm[i] as MultiMesh).mesh
	return "" if me == null else me.resource_path.get_file() if me.resource_path != "" else me.resource_name

## The same colony's mesh at another level (null = its kind has none), and a batch like mm that draws it.
func _other(i: int, to: int) -> Mesh:
	if i < ladder.size(): return ladder[i].get(to)
	var own: String = (draw_mm[i] as MultiMesh).mesh.resource_path; var pth := own.replace("_l%d." % draw_tier[i], "_l%d." % to)
	return load(pth) if pth != own and ResourceLoader.exists(pth) else null
static func _as(mm: MultiMesh, mesh: Mesh) -> MultiMesh:
	if mesh == null: return null
	var c := MultiMesh.new(); c.transform_format = mm.transform_format; c.use_colors = mm.use_colors; c.use_custom_data = mm.use_custom_data; c.mesh = mesh
	return c

## The water's mirror (adapters/godot/sea_mirror.gd) draws the reef again at a quarter of the screen's width and height, and ripples break its picture up.
## The levels are picked for the eye, so it drew about 8 triangles for every pixel of its own (Mac, 23 Dec: some 15 ms of the key view's 72). A quarter
## of the size is a colony four times as far away, which is about two levels: so the mirror sees each colony MIRROR_DOWN levels coarser than the eye does,
## at the same place and in the same colours. The eye never sees these copies; they throw a shadow, in the mirror's own shadow map alone, where the colony it stands for throws its own. AO_MIRROR_LIGHT=0 = the eye's own levels, as before.
const MIRROR_DOWN := 2
const LAST_TIER := 4
static var mirror_copy := SeaMirror.LIGHT
func _mirror_copy(i: int) -> MultiMesh:
	var mm: MultiMesh = draw_mm[i]
	if not SeaMirror.ON or mm.mesh == null: return null
	for to in range(mini(draw_tier[i] + MIRROR_DOWN, LAST_TIER), draw_tier[i], -1):      # (a kit with fewer levels: its coarsest)
		var at := _other(i, to)
		if at != null: return _as(mm, at)
	return _as(mm, mm.mesh) if m_alone(i) else null      # (the coarsest level is the mirror's own too: a batch of the same, so that the eye's may leave out what is behind a stone)
func m_alone(i: int) -> bool: return i < _alone.size() and _alone[i] == 1

static var eye_copy := false        # a question for the bench, never the game: what would the eye's view cost with the mirror's copies? (lever "eye_reef_coarse")
func _layers(i: int) -> void:      # who sees the entry, who its copies
	var rs := RenderingServer; var bit := func(l: int) -> int: return 1 << (l - 1)
	var eye: int = bit.call(SeaFloorMap.HERS_LAYER if _apart else SeaFloorMap.FINE_MOVER_LAYER); var mir: int = bit.call(SeaMirror.MIRROR_LAYER); var twin := _mi_rids[i].is_valid()
	rs.instance_set_layer_mask(_rids[i], 0 if twin and eye_copy else eye if twin and mirror_copy else eye | mir)
	for b in BANDS: if _sh_rids[i * BANDS + b].is_valid(): rs.instance_set_layer_mask(_sh_rids[i * BANDS + b], eye | mir)
	if twin: rs.instance_set_layer_mask(_mi_rids[i], eye | mir if eye_copy else mir if mirror_copy else 0)
	if _ma_rids[i].is_valid(): rs.instance_set_layer_mask(_ma_rids[i], bit.call(SeaFloorMap.MAP_LAYER))

## While another eye has a choice of corals of its own (world_dress/reef_second_eye.gd), what was chosen for her picture is hers alone.
var _apart := false
static func apart(c: ReefCell, on: bool) -> void:
	if c._apart == on: return
	c._apart = on
	for i in c._rids.size(): if c._rids[i].is_valid(): c._layers(i)

## Bench and picture lever ("mirror_light", test_level/shadow_levers.gd): the mirror's own coarser colonies, or the eye's.
static func set_mirror(root: Node, on: bool, eye := false) -> void:
	mirror_copy = on; eye_copy = eye
	for n in root.find_children("*", "ReefCell", true, false):
		for i in n._mi_rids.size(): if n._rids[i].is_valid(): n._layers(i)

## The maps the water reads (SeaFloorMap: 17 looks from above and below each time the eye has gone 12 m; RockShade: one along the sun) drew the levels picked for the eye, up to
## 4 M triangles a look in the calm garden, where a texel is 19 cm wide. And they drew only what the eye's pick had kept: the corals behind her were missing in the maps, so what
## the water knew of the reef hung on where she had looked. Now the maps have a batch of their own: every colony of the cell, always, at its kind's last level. It never changes, so it
## is sent once.
## That level again without what a texel of the maps cannot show (ShadowCopy.for_maps), at the size of the largest coral that wears it. True to a coral's arms (CORAL_ERR), not only to a texel: at a quarter of a texel thin arms were gone
func _map_mesh(i: int) -> Mesh:
	var m := draw_mm[i].mesh; var b := draw_src[i]; var n := draw_mm[i].instance_count; if n == 0 or not ScenePlace.MAP_COPIES: return m
	var w := b.size() / n; var big := 0.0
	for k in n: big = maxf(big, Vector3(b[k * w], b[k * w + 4], b[k * w + 8]).length())
	var make := func() -> Array: return [ShadowCopy.for_maps(m, maxf(big, 0.01), ShadowCopy.CORAL_ERR)]      # (in a list: null is an answer too)
	var light: Mesh = (make.call() if not m.has_meta("from_file") else Kept.thing("coral for maps %s %s %.5f %s" % [m.get_meta("from_file"), GlbLoader.lods, big, CornerOrder.on], [m.get_meta("from_file")] + KEPT_BY, make))[0]; return light if light != null else m
func _map_draw(i: int, scen: RID, xf: Transform3D, mat: Material) -> void:
	var rs := RenderingServer; var own: MultiMesh = draw_mm[i]; var mm := _as(own, _map_mesh(i)); mm.instance_count = own.instance_count; rs.multimesh_set_buffer(mm.get_rid(), draw_src[i])
	var q := rs.instance_create2(mm.get_rid(), scen); rs.instance_set_transform(q, xf); rs.instance_geometry_set_material_override(q, mat.get_rid())
	rs.instance_geometry_set_shader_parameter(q, "reef_win", Vector3(0.0, 1e4, 0.0)); rs.instance_geometry_set_cast_shadows_setting(q, rs.SHADOW_CASTING_SETTING_ON)
	_life(q, i); _ma_rids[i] = q; _ma_mm[i] = mm

## Corals stand still, but a pick packs the ones in view to the front of the buffer, so a slot holds another coral than a frame ago. Godot
## remembers last frame's place by slot (mesh_storage.cpp, motion_vectors_previous_offset) and told TAA that every packed coral had jumped to its
## neighbour's place: swimming, the reef lost its smoothing at every pick, about 13 times a second. StillRows writes them where Godot does not
## count it as a move (until 28 Dec a store made new for every change did, at the price of drawing the changed corals as moving things). (tests/test_still_corals.gd; AO_REEF_STILL=0 = as Godot takes it.)
static var still := OS.get_environment("AO_REEF_STILL") != "0"
static func _send(mm: MultiMesh, rows: PackedFloat32Array, count := -1) -> void:
	if still: StillRows.hand(mm, rows, mm.instance_count if count < 0 else count)
	else: RenderingServer.multimesh_set_buffer(mm.get_rid(), rows)

func _apply_one(i: int) -> void:
	var res: Array = _picked[i]
	var mm: MultiMesh = draw_mm[i]
	if not _rids[i].is_valid(): return
	var own: Array = res[5]      # what the eye is given: the rows without those behind a stone
	if int(own[1]) > 0: _send(mm, own[0], int(own[1]))
	mm.visible_instance_count = int(own[1])
	mm.custom_aabb = own[2]
	RenderingServer.instance_set_visible(_rids[i], int(own[1]) > 0)
	for b in BANDS:
		if not _sh_rids[i * BANDS + b].is_valid(): break
		var c: MultiMesh = _sh_mm[i * BANDS + b]; var part: Array = res[4][b]
		if int(part[1]) > 0 and part[3] != _sh_sent.get(i * BANDS + b): _send(c, part[0], int(part[1])); _sh_sent[i * BANDS + b] = part[3]
		c.visible_instance_count = int(part[1]); c.custom_aabb = part[2]
		RenderingServer.instance_set_visible(_sh_rids[i * BANDS + b], int(part[1]) > 0)
	if _mi_rids[i].is_valid():
		var c: MultiMesh = _mi_mm[i]
		var glass: Array = res[6]
		if int(glass[1]) > 0: _send(c, glass[0], int(glass[1]))
		c.visible_instance_count = int(glass[1]); c.custom_aabb = glass[2]
		RenderingServer.instance_set_visible(_mi_rids[i], int(glass[1]) > 0)

func _apply() -> void:
	_picked = _fresh; _on = _asked
	if _win_new: _send_win()
	for i in _fresh_new: _apply_one(i)
	_wear_far()
	picks += 1

## Pass materials (tools/coherence_shots mask/depth, 20 Dec): pick(kind: String) -> Material swaps every drawn MultiMesh to the material
## it returns (kind = the mesh file's kind, e.g. "staghorn"); an empty Callable restores the cell's own material. The material should
## use look/reef_mask.gdshader (keeps the detail window); its morph_eye is copied from the cell material so it draws the same levels.
func set_override(pick: Callable) -> void:
	var own: Material = _mats[0]; _over = pick.is_valid(); _far_worn.fill(0)
	for i in _rids.size():
		if not _rids[i].is_valid(): continue
		var m: Material = mat_of(CoralSkin.of(_file(i)) if draw_mm[i].mesh != null else 0.0, _file(i))
		if pick.is_valid():
			var mm: MultiMesh = draw_mm[i]
			var kind := mm.mesh.resource_path.get_file().get_slice("_t", 0) if mm.mesh != null else ""
			m = pick.call(kind)
			if m is ShaderMaterial and own is ShaderMaterial:
				(m as ShaderMaterial).set_shader_parameter("morph_eye", (own as ShaderMaterial).get_shader_parameter("morph_eye"))
				(m as ShaderMaterial).set_shader_parameter("reef_tier", (own as ShaderMaterial).get_shader_parameter("reef_tier"))
				for k in ["reef_end_m", "morph_band", "own_k"]:
					var v = (own as ShaderMaterial).get_shader_parameter(k)
					if v != null: (m as ShaderMaterial).set_shader_parameter(k, v)
		RenderingServer.instance_geometry_set_material_override(_rids[i], m.get_rid())

## What the cell draws now (checks): per entry {mm, tier, win, ids, src, visible, xf}.
func draws() -> Array:
	var out := []
	var xf := global_transform * Transform3D(Basis.IDENTITY, centre)
	for i in _rids.size():
		var mm: MultiMesh = draw_mm[i]
		out.append({"mm": mm, "tier": draw_tier[i], "win": _win[i] if i < _win.size() else draw_win[i], "ids": draw_ids[i], "src": draw_src[i], "visible": _rids[i].is_valid() and mm.visible_instance_count > 0, "xf": xf})
	return out

func _process(dt: float) -> void:
	if _eye_owner == get_instance_id():
		var cam := get_viewport().get_camera_3d()
		if cam: for m in _mats: (m as ShaderMaterial).set_shader_parameter("morph_eye", cam.global_position)
	var eye := _eye()
	var slack := clampf(eye.distance_to(_seen_eye) / maxf(dt, 1e-3) * FINE_LAG, FINE_SLACK, PICK_MARGIN - FINE_M) + FINE_M
	_seen_eye = eye
	var new := _looks(eye, _view() if screen != null else [])
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()
	elif _task < 0:
		var v := _view()
		var f: Vector3 = v[2] if v.size() >= 5 else Vector3.ZERO
		var ch := _set_fpx(v); _look_far()
		if ch and win_late: _send_win()
		if ch or eye.distance_to(_last_eye) > MOVE_M or f.dot(_last_fwd) < _turn_cos():
			_last_eye = eye; _fine_eye = eye; _last_fwd = f
			_asked = [eye, eye, slack, v, _hid]; _task = WorkerThreadPool.add_task(_pick.bind(eye, v, slack), true, "reef pick")
		elif new or fine_pick and eye.distance_to(_fine_eye) > FINE_M:
			_fine_eye = eye
			_asked = [_last_eye, eye, slack, _asked[3] if not _asked.is_empty() else v, _hid]; _task = WorkerThreadPool.add_task(_pick_fine.bind(eye, slack), true, "reef fine pick")
	if not _on.is_empty() and not _serves(eye): _at_once(eye, slack)
	if (light_ours and OwnLight.may(self)) != _ours_now: _wear_far()
	if _made < _rids.size(): make_draws(DRAW_BUDGET_MS)
	if _next < _chunk_order.size(): fill(BUDGET_MS)

## Do the rows the GPU has serve this eye? A pick holds for as far as its slack and its margin reach; the next one is asked for long before that. But when the eye jumps (the camera put away: from her eyes to behind her
## in one picture; a cut) nothing was asked in time, and until it lands what stands in the new picture alone is missing. Then the pick is made at once, on this thread: a few ms once, no hole.
var _asked := []      # what the last pick was asked for: [the wide one's eye, the fine one's, its slack, view, the corals behind stones]
var _on := []         # ... and the one whose rows the GPU has
static var jumps := OS.get_environment("AO_REEF_JUMPS") != "0"
var at_once := 0      # how often (checks)
func _serves(eye: Vector3) -> bool:
	if not jumps or pick_all or WorldRoot.sea_air > 0.0: return true
	if eye.distance_to(_on[0]) > PICK_MARGIN or fine_pick and eye.distance_to(_on[1]) > maxf(_on[2], FINE_M + FINE_SLACK): return false
	var was: Array = _on[3]; if was.size() < 8: return true
	var v := _view(); if v.size() < 8: return true
	var m := deg_to_rad(eye_margin(get_viewport().get_camera_3d().fov)); var f: Vector3 = v[2]; var z := f.dot(was[2])
	return z > 0.0 and absf(atan2(f.dot(was[0]), z)) + atan(v[6]) - m <= atan(was[6]) + 0.002 and absf(atan2(f.dot(was[1]), z)) + atan(v[7]) - m <= atan(was[7]) + 0.002
func _at_once(eye: Vector3, slack: float) -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()
	if _serves(eye): return      # (the one under way was for here)
	at_once += 1; var v := _view(); _set_fpx(v); _look_far()
	if not _hid.is_empty() and eye.distance_to(_hid_eye) > HOLD_M: _hid = PackedByteArray()
	_last_eye = eye; _fine_eye = eye; _last_fwd = v[2] if v.size() >= 5 else Vector3.ZERO; _asked = [eye, eye, slack, v, _hid]
	_pick(eye, v, slack); _apply()

## The pick for where the eye is now, at once (while a place loads: FirstPicture)
func settle() -> void:
	if _task < 0: _process(0.0)
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1; _apply()

## True when the cell draws its final picture for the current eye and view: every draw made, no pick running, and the last pick
## taken at this eye/view (so _process would not start another). Shot tools and checks wait on it (a shot taken before it showed
## different colonies on the same build: 45% of pixels changed between two runs of one Arch camera, 12 Dec).
func idle() -> bool:
	if _task >= 0 or _look_task >= 0 or _made < _rids.size() or picks == 0: return false
	var v := _view()
	var f: Vector3 = v[2] if v.size() >= 5 else Vector3.ZERO
	if v.size() >= 6 and _fpx > 0.0 and absf(float(v[5]) / _fpx - 1.0) >= 0.05: return false
	return _eye().distance_to(_fine_eye if fine_pick else _last_eye) <= (FINE_M if fine_pick else MOVE_M) and f.dot(_last_fwd) >= _turn_cos()

## Adds collision shapes for up to budget_ms (nearest the eye first); returns true when all are in. budget_ms < 0: all now.
## One static body and one area per 16 m chunk, its shapes added while it is out of the space and put in the space once (adding
## shapes one by one to a body in the space rebuilt its compound every time: 0.3 ms a shape).
var _bodies := []
func fill(budget_ms: float) -> bool:
	var t0 := Time.get_ticks_usec()
	var ps := PhysicsServer3D
	var space := get_world_3d().space
	while _next < _chunk_order.size():
		var c := _chunk_order[_next]; _next += 1
		var h0 := 0 if c == 0 else int(fill_chunks[c * 4 - 2]); var h1 := int(fill_chunks[c * 4 + 2])
		var s0 := 0 if c == 0 else int(fill_chunks[c * 4 - 1]); var s1 := int(fill_chunks[c * 4 + 3])
		if h1 > h0:
			var body := ps.body_create(); ps.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			ps.body_attach_object_instance_id(body, get_instance_id())
			for i in range(h0, h1):
				var o := i * 13
				var b := Basis(Vector3(hard_xf[o], hard_xf[o + 1], hard_xf[o + 2]), Vector3(hard_xf[o + 3], hard_xf[o + 4], hard_xf[o + 5]), Vector3(hard_xf[o + 6], hard_xf[o + 7], hard_xf[o + 8]))
				ps.body_add_shape(body, shapes[int(hard_xf[o + 12])].get_rid(), global_transform * Transform3D(b, Vector3(hard_xf[o + 9], hard_xf[o + 10], hard_xf[o + 11])))
			ps.body_set_space(body, space); _bodies.append(body)
		if s1 > s0:
			var area := ps.area_create(); ps.area_attach_object_instance_id(area, get_instance_id()); ps.area_set_monitorable(area, true)
			for i in range(s0, s1):
				var o := i * 5
				ps.area_add_shape(area, shapes[int(soft_xf[o + 4])].get_rid(), global_transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * soft_xf[o + 3]), Vector3(soft_xf[o], soft_xf[o + 1], soft_xf[o + 2])))
			ps.area_set_space(area, space); _bodies.append(area)
		if budget_ms >= 0.0 and (Time.get_ticks_usec() - t0) / 1000.0 >= budget_ms: break
	if _next < _chunk_order.size(): return false
	if is_in_group(FILLING): remove_from_group(FILLING)
	return true

func _terrain() -> TerrainCells:
	var n := get_parent()
	while n != null:
		if "terrain" in n and n.get("terrain") is TerrainCells: return n.get("terrain")     # the stream loader (no class_name)
		n = n.get_parent()
	return null

## Stats for checks.
func stats() -> Dictionary:
	var s := {"mmi": 0, "instances": [0, 0, 0, 0, 0], "hard": hard_xf.size() / 13, "soft": soft_xf.size() / 5, "chunks_filled": _next}
	for i in _rids.size():
		s.mmi += 1
		s.instances[maxi(draw_tier[i], 0)] += (draw_ids[i] as PackedInt32Array).size()
	return s

## OUTLINES (reef life round 4): a colony's room toward a SurfGrow-frame direction d (unit, about in its seat plane) in height band b, metres.
## pl = {ent (library entry with outline, D, H, tilt), s (draw scale), rs (Basis, maker frame -> SurfGrow frame), p (Godot), n (SurfGrow normal), rad}
const OL_NB := 6
const OL_NA := 12
static func outline_r(pl: Dictionary, d: Vector3, b: int) -> float:
	var ol: Array = pl.ent.get("outline", [])
	var R: float = pl.s * float(pl.ent.D)
	if ol.is_empty(): return 0.5 * R
	var a := deg_to_rad(float(pl.ent.tilt))
	var m: Vector3 = (pl.rs as Basis).inverse() * d       # into the maker frame the mesh was grown in
	var u := m.x * cos(a) - m.z * sin(a); var w2 := m.y
	var an := atan2(w2, u) / TAU
	if an < 0.0: an += 1.0
	return float(ol[b * OL_NA + mini(OL_NA - 1, int(an * OL_NA))]) * R

## two colonies' distance between axes (in A's seat plane) and the least their outlines allow, band by band where their heights meet; a same-kind
## clonal pair may overlap by fuse_share x the smaller drawn radius. Vector2(dist, need): they cross when dist < need.
static func pair_need(A: Dictionary, B: Dictionary, fuse_share: float) -> Vector2:
	var v: Vector3 = (B.p - A.p); v = Vector3(v.x, -v.z, v.y)     # Godot -> SurfGrow axes
	var na: Vector3 = A.n
	var tv := v - na * v.dot(na); var dist := maxf(tv.length(), 1e-4)
	var dir := tv / dist
	var ha: float = A.s * float(A.ent.H); var hb: float = B.s * float(B.ent.H); var off := v.dot(na)
	var need := 0.0
	for bi in OL_NB:
		var a0 := ha * bi / OL_NB; var a1 := ha * (bi + 1) / OL_NB
		var ra := outline_r(A, dir, bi)
		for bj in OL_NB:
			var b0 := off + hb * bj / OL_NB; var b1 := off + hb * (bj + 1) / OL_NB
			if b1 <= a0 or b0 >= a1: continue
			need = maxf(need, ra + outline_r(B, -dir, bj))
	need -= fuse_share * minf(A.s * float(A.ent.D), B.s * float(B.ent.D)) * 0.5
	return Vector2(dist, need)
