## Kept shade 0.2.0 (speed thread, 29 Dec 2026): the sun's shadows of what stands still, drawn once and kept, not every frame.
## The hour stands still while she plays (Gary, 28 Dec: it goes on when the story does, or when she sleeps), and rock and coral do not move, yet Godot drew their shadows anew in every frame: 2.2 to 3.8 ms on
## the Mac in the calm garden, up to 2.9 million triangles.
## How: a world of its own (a scenario) holds the light copies of everything that throws and stands still. Along the beam lie four RINGS round the eye, 10 to 160 m wide, each a picture of 2048 x 2048 depths on a
## torus of TILES x TILES tiles. As she swims, the tiles that come into a ring are drawn, one small camera a tile, WORKERS a frame; the others stay. So a frame never pays for more than a few tiles.
## What sways (fans, soft life), and fish close to the eye (MoverShade.OWN_CAST), is a small picture of its own round the eye, drawn each frame. Fish, the girl, Atlas have MoverShade. look/kept_shade.gdshaderinc reads it, once a pixel (SunScreenEffect).
## The sun's direction is asked every frame: another one = everything drawn again. Until enough stands ready Godot's own shadow map serves (light.shadow_enabled), so nothing is ever without shade.
##   WorldRoot owns one (.kept_shade); a place says "I may be kept" with KeptShade.take(root) once it is built. ON since 29 Dec (Gary: small fish get their shadow); AO_KEPT_SHADE=0 = Godot's own shadow map as before, or KeptShade.ON at run time (tools/perf_runner/place_time.gd asks "kept_shade").
class_name KeptShade
extends Node3D

static var ON := OS.get_environment("AO_KEPT_SHADE") != "0"
const N := 2048; const TILES := 8; const PX := 256      # texels of a ring, tiles across it, texels of a tile
const SIZE := [10.24, 25.6, 64.0, 160.0]                 # m (look/kept_shade.gdshaderinc KEPT_SIZE)
const FROM := [0.6, 4.4, 11.0, 28.0]                     # m from the eye where a ring begins to be read: how fine its casters must be
const SQUARE := [4.0, 4.0, 16.0, 32.0]                   # m: corals of one kind in one square of the sea floor are one batch
const DEEP := 160.0                                      # m along the beam a texel can tell
const SWAY_M := 14.0; const SWAY_PX := 2048              # the swaying things' picture
const SWAY_BIT := 5; const LAYERS := 6
## The same once more for a quarter of that width round the eye, 1.7 mm a texel, drawn while a fish is close (29 Dec 2026, found by the fish movement thread): in the wide one an 8 cm fish's shadow had steps like a staircase, a 3 cm
## fish's was a smear of a few texels. A quarter, not less: both pictures step by the wide one's texel, so neither crawls. AO_KEPT_CLOSE=0 = without.
const CLOSE := 4.0                                       # (look/kept_shade.gdshaderinc KEPT_CLOSE)
static var CLOSE_ON := OS.get_environment("AO_KEPT_CLOSE") != "0"
## Which swimmers of a school belong in it (asked by FishSchool for each fish): the soft picture of what moves (MoverShade) has 3 cm a texel, so a fish under 30 cm is a texel or two there and had no shade at all, however near. By its own
## size and way off, not by its pixels: the same on every screen. Beyond thirty lengths its shade is a few pixels and nobody misses it.
const SMALL_M := 0.3; const LENGTHS := 30.0
static var live := false                                 # the kept pictures serve just now
static func holds(long_m: float, d2: float) -> bool: return live and CLOSE_ON and long_m < SMALL_M and d2 < minf(LENGTHS * LENGTHS * long_m * long_m, pow(0.5 * SWAY_M - 1.0, 2.0))
static var WORKERS := 3
const TURN := 0.0005                                     # rad: the sun has moved

var light: DirectionalLight3D
var scenario := RID(); var cams := []; var sway_cam: Array = []; var close_cam: Array = []      # [viewport, camera, effect]
var tex := RID(); var gd_tex := Texture2DArrayRD.new(); var rd: RenderingDevice
var on := false; var drawn := 0; var full := 0           # drawn = tiles so far; full = times everything was begun anew
var u := Vector3.RIGHT; var v := Vector3.UP; var t := Vector3.FORWARD; var base := 0.0
var _at := []            # per ring: the tile its window begins with (Vector2i), and which of its tiles stand ready (Dictionary Vector2i -> true)
var _have := []; var _box := []; var _stale := []      # _stale: tiles that are shown as they were until they are drawn again (a stone was moved)
var _things := []        # [node, instance, transform, box in the world] of what a node draws; corals are batches without a node
var _rids: Array[RID] = []; var _mms := []; var _mats := []
var _eye := Vector2.ZERO      # she, across the beam
var _roots := []; var _n := 0; var _dirty := true
var casters := 0; var sways := 0

class Take extends CompositorEffect:      # from a small camera's depth picture into its place
	const SRC := "#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth;
layout(set = 0, binding = 1, r16) uniform restrict writeonly image2DArray kept;
layout(push_constant, std430) uniform P { ivec4 to; } p;
void main() { ivec2 q = ivec2(gl_GlobalInvocationID.xy); int n = p.to.w; if (any(greaterThanEqual(q, ivec2(n)))) return;
	float d = texelFetch(depth, q, 0).r; imageStore(kept, ivec3(p.to.x + q.x, p.to.y + n - 1 - q.y, p.to.z), vec4(d <= 0.0 ? 1.0 : 1.0 - d)); }"      # (depths run the other way: 1 at the camera, 0 = nothing there)
	var rd: RenderingDevice; var sh := RID(); var pipe := RID(); var near := RID(); var kept := RID(); var to := Vector4i.ZERO; var go := false; var done := 0
	var job := []; var before := 0      # the tile it was asked for last [ring, tile], and how many it had drawn by then
	func _init() -> void: effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE; RenderingServer.call_on_render_thread(_make)
	func _make() -> void:
		rd = RenderingServer.get_rendering_device(); if rd == null: return
		var s := RDShaderSource.new(); s.language = RenderingDevice.SHADER_LANGUAGE_GLSL; s.source_compute = SRC; var b := rd.shader_compile_spirv_from_source(s)
		if b.compile_error_compute != "": push_error("SHADER ERROR kept_shade: " + b.compile_error_compute); return
		sh = rd.shader_create_from_spirv(b); pipe = rd.compute_pipeline_create(sh); near = rd.sampler_create(RDSamplerState.new())
	func _notification(what: int) -> void: if what == NOTIFICATION_PREDELETE and rd: for r in [pipe, sh, near]: if r.is_valid(): rd.free_rid(r)
	func _render_callback(_t: int, data: RenderData) -> void:
		if not go or not pipe.is_valid() or not kept.is_valid(): return
		var bf := data.get_render_scene_buffers() as RenderSceneBuffersRD; if bf == null: return
		var a := RDUniform.new(); a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; a.binding = 0; a.add_id(near); a.add_id(bf.get_depth_layer(0))
		var o := RDUniform.new(); o.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; o.binding = 1; o.add_id(kept)
		var c := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(c, pipe); rd.compute_list_bind_uniform_set(c, UniformSetCacheRD.get_cache(sh, 0, [a, o]), 0)
		rd.compute_list_set_push_constant(c, PackedInt32Array([to.x, to.y, to.z, to.w]).to_byte_array(), 16); rd.compute_list_dispatch(c, (to.w + 7) / 8, (to.w + 7) / 8, 1); rd.compute_list_end(); done += 1

static func declare_globals() -> void:
	if Engine.has_meta("kept_shade_globals"): return
	var rs := RenderingServer; Engine.set_meta("kept_shade_globals", true)
	rs.global_shader_parameter_add("kept_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null); rs.global_shader_parameter_add("sun_kept_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	for k in ["kept_u", "kept_v", "kept_t", "kept_a", "kept_b", "kept_c", "kept_d", "kept_s"]: rs.global_shader_parameter_add(k, rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

func _init(l: DirectionalLight3D = null) -> void:
	name = "KeptShade"; light = l; declare_globals(); process_priority = 90; add_to_group(&"kept_shade")

## A place that is built: what under it throws a shadow and stands still is kept from now on
static func take(root: Node) -> void:
	if not root.is_inside_tree(): return
	for k in root.get_tree().get_nodes_in_group(&"kept_shade"):
		if root in k._roots: continue
		k._roots.append(root); k._dirty = true
		if not root.get_tree().node_added.is_connected(k._came): root.get_tree().node_added.connect(k._came)

## While a place loads nobody sees the pictures: all of it is drawn here, in the pictures FirstPicture.rest makes, a dozen tiles in each, so the first picture she sees has these shadows (else Godot's map would serve for her first
## hundred, and every program would be built for both). eye: where she will look from (her own eye: the game's camera still stands at 0, 0, 0 then, and until 29 Dec 2026 these tiles lay round that).
const AT_ONCE := 12
static func at_once(tree: SceneTree, eye: Vector3) -> void:
	if not ON or not FirstPicture.on or not SunScreenEffect.ON or RenderingServer.get_rendering_device() == null: return
	for r in tree.root.find_children("*", "Node3D", true, false): if r is ScenePlace or (r.name == &"Lagoon" and r.get_parent() is GameRoot): take(r)
	for k: KeptShade in tree.get_nodes_in_group(&"kept_shade"):
		if not is_instance_valid(k.light) or k._roots.is_empty(): continue
		k.light.shadow_enabled = false
		var ms := SHARE_MS; SHARE_MS = 1000.0      # (nobody waits for a picture here. At play's 4 ms a picture a slow machine was still gathering after all 200: 0 tiles in the calm garden's films, 2 Jan 2027)
		for i in 200:
			k._step(eye); while k.cams.size() < AT_ONCE: k.cams.append(k._camera(PX))
			if not k.strangers.is_empty(): break
			FirstPicture.rest(tree); if k.on and k._next().is_empty(): break
		SHARE_MS = ms
		while k.cams.size() > WORKERS: k._part(k.cams.pop_back())
		if not k.on: k.light.shadow_enabled = true
		print("KEPT SHADE: %d tiles drawn while loading" % k.drawn)

var _known := {}; var _new := []      # what is kept already (instance ids); what came into the tree since
func _came(n: Node) -> void:
	if ON and rd != null and (n is GeometryInstance3D or n is ReefCell) and strangers.is_empty(): _new.append(weakref(n))

## The picture all this is kept in is there from the start, before anything that reads it: when it comes later Godot makes the lists of every thing that reads it anew, all in one picture of the loading (290 lists, 47 of the
## 64 KB a Mac takes in the calm garden, 49.8 with two fish more; tools/perf_runner/handover_count picture 36, 1 Jan 2027).
func _enter_tree() -> void:
	rd = RenderingServer.get_rendering_device()
	if ON and rd != null and not scenario.is_valid(): scenario = RenderingServer.scenario_create(); _make()
func _exit_tree() -> void: _drop(); _off()

func _off() -> void:
	if on and is_instance_valid(light): light.shadow_enabled = true
	on = false; live = false; RenderingServer.global_shader_parameter_set("kept_v", Vector4.ZERO)

func _make() -> void:
	var f := RDTextureFormat.new(); f.width = N; f.height = N; f.array_layers = LAYERS; f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; f.format = RenderingDevice.DATA_FORMAT_R16_UNORM
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	tex = rd.texture_create(f, RDTextureView.new()); gd_tex.texture_rd_rid = tex; RenderingServer.global_shader_parameter_set("kept_tex", gd_tex)
	for k in WORKERS: cams.append(_camera(PX))
	sway_cam = _camera(SWAY_PX, true); close_cam = _camera(SWAY_PX, true)

## first: drawn before the eye's own picture, for what is drawn anew in every one. A tile's camera must not be: Godot draws no child of a picture that is switched off, and the window's is while a place loads (FirstPicture.rest)
func _camera(px: int, first := false) -> Array:
	var rs := RenderingServer; var vp := rs.viewport_create(); rs.viewport_set_size(vp, px, px); rs.viewport_set_scenario(vp, scenario); rs.viewport_set_active(vp, true); rs.viewport_set_update_mode(vp, rs.VIEWPORT_UPDATE_DISABLED)
	rs.viewport_set_msaa_3d(vp, rs.VIEWPORT_MSAA_DISABLED); rs.viewport_set_use_taa(vp, false); rs.viewport_set_disable_2d(vp, true); rs.viewport_set_positional_shadow_atlas_size(vp, 0); rs.viewport_set_debug_draw(vp, rs.VIEWPORT_DEBUG_DRAW_UNSHADED)
	if first and is_inside_tree(): rs.viewport_set_parent_viewport(vp, get_tree().root.get_viewport_rid())
	var cam := rs.camera_create(); rs.viewport_attach_camera(vp, cam)
	var env := rs.environment_create(); rs.environment_set_background(env, rs.ENV_BG_COLOR); rs.camera_set_environment(cam, env)
	var fx := Take.new(); fx.kept = tex; var comp := Compositor.new(); comp.compositor_effects = [fx]; rs.camera_set_compositor(cam, comp.get_rid())
	return [vp, cam, fx, comp, env]

func _part(c: Array) -> void: for k in [0, 1, 4]: RenderingServer.free_rid(c[k])

func _drop() -> void:
	for r in _rids: RenderingServer.free_rid(r)
	_spans.clear(); shown = 0; _rids.clear(); _mms.clear(); _things.clear(); _known.clear(); casters = 0; sways = 0

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for c in cams + ([sway_cam, close_cam] if not sway_cam.is_empty() else []): _part(c)
	for g in _own: RenderingServer.free_rid(_own[g])
	if scenario.is_valid(): RenderingServer.free_rid(scenario)
	if tex.is_valid() and rd: gd_tex.texture_rd_rid = RID(); rd.free_rid(tex)

# ---- what throws

const SHARE := 800; static var SHARE_MS := 4.0      # what is gathered in one picture: new batches (more would overrun the Mac's hand-over buffer, adapters/godot/first_picture.gd: all at once took 130 of 64 KB, 28 Dec), and time
var _jobs := []; var _spent := 0.0
var _homes: Array[WeakRef] = []      # the coral cells and beds that are kept: their corals are batches without a node, so it is asked of them whether they are still there (until 29 Dec 2026 the shade of a bed that was taken away stayed for good)
func _gather() -> void:
	_drop(); _dirty = false; _new.clear(); _jobs.clear(); _homes.clear(); _spent = 0.0
	for r in _roots.duplicate(): if not is_instance_valid(r): _roots.erase(r)
	for r: Node in _roots:
		_jobs.append_array(r.find_children("*", "GeometryInstance3D", true, false))
		for c: ReefCell in r.find_children("*", "ReefCell", true, false): if not _known.has(c.get_instance_id()): _known[c.get_instance_id()] = true; _homes.append(weakref(c)); for i in c.draw_mm.size(): _jobs.append([c, i])
		for f: CoralForest in r.find_children("*", "CoralForest", true, false): _forest(f)
	_jobs.reverse()

func _forest(f: CoralForest) -> void:
	if _known.has(f.get_instance_id()): return
	_known[f.get_instance_id()] = true; _homes.append(weakref(f))
	for b in f._beds:
		for g: GeometryInstance3D in b.draw: _known[g.get_instance_id()] = true
		if b.others != null: _known[b.others.get_instance_id()] = true
		for i in b.draw.size(): _jobs.append([f, i, b])

## What throws a shadow and was never named to it (29 Dec 2026: the lagoon's grown reef stands beside the place, not in it, and lost its shadows; the open world's ground comes later still). While there is any, Godot's own map serves: nothing ever stands without shade.
static var ASKS := true
var strangers := {}      # who (path) -> itself (WeakRef)
func _strange(n: Node3D) -> bool:
	if not n.is_visible_in_tree() or _known.has(n.get_instance_id()): return false
	if n is MeshInstance3D and n.mesh == null: return false      # (a node that only holds others: a great tree drawn in parts)
	var g := n as GeometryInstance3D
	return g == null or (g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and g.layers & (1 << (SeaFloorMap.MOVER_LAYER - 1)) == 0 and light.shadow_caster_mask & g.layers and not g.is_in_group(MoverShade.OWN_CAST))
func _ask_strangers(of := []) -> void:
	strangers = {}; if not ASKS: return
	var top := get_tree().root; if of.is_empty(): of = top.find_children("*", "GeometryInstance3D", true, false) + top.find_children("*", "ReefCell", true, false)
	for n: Node3D in of: if _strange(n): strangers[String(top.get_path_to(n))] = weakref(n)
	if not strangers.is_empty(): print("KEPT SHADE: stays off, %d throw a shadow and were not named to it: %s" % [strangers.size(), strangers.keys().slice(0, 4)])
func _still_there() -> bool:
	return strangers.values().any(func(w: WeakRef): var n = w.get_ref(); return n != null and n.is_inside_tree() and _strange(n))

func _work() -> void:
	var n := _mms.size(); var t0 := Time.get_ticks_usec()
	while not _jobs.is_empty() and _mms.size() - n < SHARE and Time.get_ticks_usec() - t0 < SHARE_MS * 1000.0:
		var j = _jobs.pop_back()
		if j is Array:
			if not is_instance_valid(j[0]): continue
			if j[0] is CoralForest: _bed_level(j[0], j[2], j[1])
			else: _coral(j[0], j[1])
		elif is_instance_valid(j): _node(j)
	_spent += (Time.get_ticks_usec() - t0) / 1000.0
	if _jobs.is_empty(): print("KEPT SHADE: %d throw their shade and stand still, %d sway; %d batches, %.0f ms" % [casters, sways, _mms.size(), _spent])

func _put(base_: RID, xf: Transform3D, mat: RID, bits: int) -> RID:
	var rs := RenderingServer; var q := rs.instance_create2(base_, scenario); rs.instance_set_transform(q, xf); rs.instance_set_layer_mask(q, bits)
	if mat.is_valid(): rs.instance_geometry_set_material_override(q, mat)
	_rids.append(q); return q

const ALL := 15
## What sways and is taller than that small picture is wide (giant kelp, 17 m; 29 Dec 2026): its shade fell out of it a second after the start. Until the rings can hold a slow sway, a place with such things keeps Godot's map
const TALL := &"tall_sway"
func _node(g: GeometryInstance3D) -> void:
	if g.is_in_group(TALL): return      # (stays a stranger: Godot's own map serves this place)
	if _known.has(g.get_instance_id()) or g.is_in_group(MoverShade.OWN_CAST) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not g.is_visible_in_tree() or g.layers & ((1 << (SeaFloorMap.MOVER_LAYER - 1)) | (1 << (SeaFloorMap.FINE_MOVER_LAYER - 1))) == (1 << (SeaFloorMap.MOVER_LAYER - 1)): return
	var base_ := RID(); var mesh: Mesh = null
	if g is MeshInstance3D and g.mesh != null: base_ = g.mesh.get_rid(); mesh = g.mesh
	elif g is MultiMeshInstance3D and g.multimesh != null and g.multimesh.mesh != null: base_ = g.multimesh.get_rid(); mesh = g.multimesh.mesh
	else: return
	var own := g.material_override if g.material_override != null else mesh.surface_get_material(0) if mesh.get_surface_count() > 0 else null; var moves := false
	if own is ShaderMaterial and own.shader != null: moves = _moves(own.shader.code)
	var plain := _plain(g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED)
	var q := _put(base_, g.global_transform, own.get_rid() if moves else plain.get_rid(), 1 << (SWAY_BIT - 1) if moves else ALL)
	if g is MeshInstance3D and g.skin == null and own != null and moves: for p in RenderingServer.instance_geometry_get_shader_parameter_list(g.get_instance()): RenderingServer.instance_geometry_set_shader_parameter(q, p.name, RenderingServer.instance_geometry_get_shader_parameter(g.get_instance(), p.name))
	if moves: sways += int(g.visibility_range_begin <= 0.0); _span(q, mesh, g.global_position, g.visibility_range_begin, g.visibility_range_end if g.visibility_range_end > 0.0 else INF, g)
	else: casters += 1
	_known[g.get_instance_id()] = true; _things.append([g, q, g.global_transform, g.global_transform * g.get_aabb(), true, moves])

## Its corners are worked out with the clock. What stands in "#ifdef SWAYS" runs only where WaterSway wrote that word in (until 29 Dec 2026 every small coral of the Canyons and the First Cave was taken for a swaying one)
static func _moves(code: String) -> bool:
	var v := code.get_slice("void fragment", 0).get_slice("void vertex", 1)
	if not "#define SWAYS\n" in code: while "#ifdef SWAYS" in v: var a := v.find("#ifdef SWAYS"); var b := v.find("#endif", a); v = v.substr(0, a) + (v.substr(b) if b > 0 else "").trim_prefix("#endif")
	return "TIME" in v

## What sways is drawn anew in every picture, so of each only the one shape is there that it throws today at its way off (29 Dec 2026: every anemone stood there twice, in both the shapes it changes between, and every fan as fine as from 2 m:
## 647,000 triangles a picture at the calm garden's pink ledge, 63,000 on its way in, and that ate what these shadows save on the Mac).
const REACH := 12.0; const LOOKS := 48      # m from the eye: nothing further is in that picture; how many are asked in one picture
var _spans := []; var _turn := 0; var shown := 0      # [its copy here, where, from (m2), to (m2), is it there, its node if it has one, [its share of its own thickness, where that ends (m at size 1), its size, as told] (a feather star's), triangles]
func _span(q: RID, mesh: Mesh, at: Vector3, a: float, b: float, g: GeometryInstance3D = null) -> void:
	var thin := []; var m := g.material_override as ShaderMaterial if g != null else null
	if m != null and m.get_shader_parameter("shade_far") != null: var far: float = m.get_shader_parameter("shade_far"); var k = m.get_shader_parameter("shade_k"); if far > 0.0 or k != null: thin = [float(k) if k != null else 1.0, far, g.global_transform.basis.get_scale().y, -1.0]
	RenderingServer.instance_set_visible(q, false); _spans.append([q, at, a * a, minf(b * b, REACH * REACH), false, g, thin, _tris(mesh) * (g.multimesh.instance_count if g is MultiMeshInstance3D else 1)])
static func _tris(m: Mesh) -> int:
	var n := 0
	for k in m.get_surface_count(): n += (m.surface_get_array_index_len(k) if m is ArrayMesh and m.surface_get_array_index_len(k) > 0 else m.surface_get_array_len(k) if m is ArrayMesh else m.surface_get_arrays(k)[Mesh.ARRAY_INDEX].size()) / 3
	return n

func _pick(eye: Vector3, most: int) -> void:
	for i in mini(most, _spans.size()):
		_turn = (_turn + 1) % _spans.size(); var s: Array = _spans[_turn]; var d2: float = eye.distance_squared_to(s[1]); var seen: bool = d2 >= s[2] and d2 < s[3] and (s[5] == null or (is_instance_valid(s[5]) and s[5].is_visible_in_tree()))
		if seen and not s[6].is_empty():
			var k: float = s[6][0] * ((1.0 - smoothstep(0.5 * s[6][1], 0.95 * s[6][1], sqrt(d2) / s[6][2])) if s[6][1] > 0.0 else 1.0); seen = k > 0.02
			if seen and absf(k - s[6][3]) > 0.03: s[6][3] = k; RenderingServer.instance_geometry_set_shader_parameter(s[0], "cast_k", k)
		if seen != s[4]: s[4] = seen; shown += 1 if seen else -1; RenderingServer.instance_set_visible(s[0], seen)

static var _two: Array = []
static func _plain(both: bool) -> ShaderMaterial:
	if _two.is_empty():
		for how in ["cull_back", "cull_disabled"]: var m := ShaderMaterial.new(); m.shader = Shader.new(); m.shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, shadows_disabled, %s;\n" % how; _two.append(m)
	return _two[int(both)]

## The corals, each ring with the copy a coral that far off throws today (ReefCell._light_copy, its windows): the same shapes, so the same shade.
var _coat := {}
func _coat_of(c: ReefCell, i: int) -> ShaderMaterial:
	var from := c.sh_mat(i); if _coat.has(from): return _coat[from]
	var m: ShaderMaterial = from.duplicate(); m.set_shader_parameter("reef_end_m", 1.0e6); m.set_shader_parameter("morph_band", Vector2.ZERO); m.set_shader_parameter("morph_eye", Vector3.ZERO)
	for tau in ReefCell._bend: if from == c._cast_mat(ReefCell._bend[tau]) or from == c._cast_mat(ReefCell._bend[tau], true) or from == c._cast_mat(ReefCell._bend[tau], false, true): WaterSway.join(m, tau); m.set_meta("sways", true)
	_coat[from] = m; return m

## A bed of small corals (adapters/godot/coral_forest.gd): its batches are filled anew as she swims, but every coral is there from the start and stands still. Each ring gets the level a coral that far off wears, if that level throws at all
var _bed_coat: ShaderMaterial = null
func _bed_level(f: CoralForest, b: CoralForest.Bed, i: int) -> void:
	var g := b.draw[i]; if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or b.at.is_empty(): return
	if _bed_coat == null: _bed_coat = ShaderMaterial.new(); _bed_coat.shader = load("res://look/reef_cast.gdshader"); for q: Array in [["reef_tier", 0], ["reef_end_m", 1.0e6], ["morph_band", Vector2.ZERO], ["morph_eye", Vector3.ZERO]]: _bed_coat.set_shader_parameter(q[0], q[1])
	_rings(b.rows, 16, b.at.size(), Vector3(b.from[i], b.to[i], 0.0), f.global_transform.basis.get_scale().x, g.multimesh.mesh, g.multimesh, f.global_transform, _bed_coat)

func _coral(c: ReefCell, i: int) -> void:
	var xf := c.global_transform * Transform3D(Basis.IDENTITY, c.centre); var big := c.global_transform.basis.get_scale().x
	if i >= c.draw_mm.size() or c.draw_mm[i].mesh == null or not c._casts(i): return
	var copy: MultiMesh = c._light_copy(i); var mesh: Mesh = copy.mesh if copy != null else c.draw_mm[i].mesh
	var src: PackedFloat32Array = c.draw_src[i]; var n: int = c.draw_ids[i].size(); if n == 0: return
	var w := src.size() / n; var win: Vector3 = c._win[i] if i < c._win.size() else c.draw_win[i]; var mat := _coat_of(c, i); var bends := mat.has_meta("sways")
	if bends:      # one by one, each in the shapes it can have within reach
		for k in n:
			var r := src[k * w + w - 4] * big; var a := win.x * r; var b := win.y * r; if b <= 2.0 or a > REACH: continue      # (nearer than 2 m it keeps that shape: a finer one is no other shade)
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = c.draw_mm[i].use_colors; mm.use_custom_data = c.draw_mm[i].use_custom_data; mm.mesh = mesh; mm.instance_count = 1; mm.buffer = src.slice(k * w, k * w + w); _mms.append(mm)
			var q := _put(mm.get_rid(), xf, mat.get_rid(), 1 << (SWAY_BIT - 1)); RenderingServer.instance_geometry_set_shader_parameter(q, "reef_win", Vector3(0.0, 1.0e4, 0.0)); c._rise(q, i)
			_span(q, mesh, c.global_transform * (Vector3(src[k * w + 3], src[k * w + 7], src[k * w + 11]) + c.centre), 0.0 if a < 2.0 else a, b); sways += int(a < 2.0)
		return
	_rings(src, w, n, win, big, mesh, c.draw_mm[i], xf, mat)

## n still corals (w numbers each) whose level is worn from win.x to win.y m a metre of their size: into each ring those that wear it at that ring's distance, in squares
func _rings(src: PackedFloat32Array, w: int, n: int, win: Vector3, big: float, mesh: Mesh, like: MultiMesh, xf: Transform3D, mat: ShaderMaterial) -> void:
	for ring in SIZE.size():
		var parts := {}
		for k in n:
			var r := src[k * w + w - 4] * big; var d: float = FROM[ring]
			if d < win.x * r or d >= win.y * r: continue
			var key := Vector2i(floori(src[k * w + 3] / SQUARE[ring]), floori(src[k * w + 11] / SQUARE[ring]))
			if not parts.has(key): parts[key] = PackedFloat32Array()
			parts[key].append_array(src.slice(k * w, k * w + w))
		for key in parts:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = like.use_colors; mm.use_custom_data = like.use_custom_data; mm.mesh = mesh
			mm.instance_count = parts[key].size() / w; mm.buffer = parts[key]; _mms.append(mm)
			var q := _put(mm.get_rid(), xf, mat.get_rid(), 1 << ring); RenderingServer.instance_geometry_set_shader_parameter(q, "reef_win", Vector3(0.0, 1.0e4, 0.0))
			casters += mm.instance_count

# ---- each frame

var _pictures := -1      # how many had been drawn when a tile was last asked for: the game goes on behind another window, but nothing is drawn there, and a tile asked for then would count as ready and stay empty (29 Dec 2026)
func _process(_dt: float) -> void:
	var vp := get_viewport(); var cam := vp.get_camera_3d() if vp else null
	var can := ON and rd != null and cam != null and not _roots.is_empty() and SunScreenEffect.ON and is_instance_valid(light)
	if not can:
		if on: _off()
	elif _pictures != Engine.get_frames_drawn(): _pictures = Engine.get_frames_drawn(); _step(cam.global_position)

func _step(eye: Vector3) -> void:
	if not scenario.is_valid(): scenario = RenderingServer.scenario_create(); _make()
	if _dirty:
		_gather(); if _jobs.is_empty(): _begin(eye)      # (nothing is left that throws)
	elif not strangers.is_empty() and _jobs.is_empty():      # (while things are being gathered the old answer about strangers does not count: until 29 Dec 2026 a gathering of more than one picture was never finished, and the kept shade stayed off for good)
		_n += 1; if _n % 30 != 0 or _still_there(): return
		_gather()
	if not _jobs.is_empty():
		_work(); if on: _off()
		if not _jobs.is_empty(): return
		_ask_strangers(); if not strangers.is_empty(): _drop(); return
		_begin(eye); _pick(eye, _spans.size())
	_n += 1
	if _n % 10 == 0:
		_moved(); if not strangers.is_empty(): _drop(); _off(); return
	var way := -light.global_transform.basis.z.normalized()
	if way.angle_to(t) > TURN or absf(eye.dot(t) - base - 0.5 * DEEP) > 0.25 * DEEP: _begin(eye)
	_eye = Vector2(eye.dot(u), eye.dot(v))
	for k in SIZE.size():
		var tile: float = SIZE[k] / TILES; var want := Vector2i(roundi(eye.dot(u) / tile) - TILES / 2, roundi(eye.dot(v) / tile) - TILES / 2)
		if _at[k] != want:
			_at[k] = want; var kept := {}
			for q: Vector2i in _have[k]: if Rect2i(want, Vector2i(TILES, TILES)).has_point(q): kept[q] = true
			_have[k] = kept; _box[k] = _ready_box(k); for q in _stale[k].keys(): if not kept.has(q): _stale[k].erase(q)
	for c in cams: _tile(c)
	if _n % 10 == 1: _swimmers()
	_pick(eye, LOOKS)
	_sway(eye); _tell()

func _begin(eye: Vector3) -> void:
	var b := light.global_transform.basis.orthonormalized(); u = b.x; v = b.y; t = -b.z; base = eye.dot(t) - 0.5 * DEEP; full += 1; _at = []; _have = []; _box = []; _stale = []
	for k in SIZE.size(): _at.append(Vector2i(1 << 30, 0)); _have.append({}); _box.append(Rect2i()); _stale.append({})
	for c in cams: c[2].job = []

## The largest block of tiles that all stand ready, round the eye: whole rows only, so that a picture never ends in a corner
func _ready_box(k: int) -> Rect2i:
	var r := Rect2i(_at[k], Vector2i(TILES, TILES)); var have: Dictionary = _have[k]; var mid: Vector2i = _at[k] + Vector2i(TILES / 2, TILES / 2)
	while r.size.x > 0 and r.size.y > 0:
		var worst := Vector2i(-1, -1); var most := 0      # the edge row that lacks the most goes first
		for e in 4:
			var miss := 0; var len := r.size.y if e < 2 else r.size.x
			for j in len: var q := r.position + (Vector2i(0 if e == 0 else r.size.x - 1, j) if e < 2 else Vector2i(j, 0 if e == 2 else r.size.y - 1)); if not have.has(q): miss += 1
			if miss * 64 / len > most: most = miss * 64 / len; worst = Vector2i(e, miss)
		if most == 0:
			var hole := false
			for y in range(1, r.size.y - 1): for x in range(1, r.size.x - 1): if not have.has(r.position + Vector2i(x, y)): hole = true
			return Rect2i() if hole else r
		match worst.x:
			0: r = Rect2i(r.position + Vector2i(1, 0), r.size - Vector2i(1, 0))
			1: r.size.x -= 1
			2: r = Rect2i(r.position + Vector2i(0, 1), r.size - Vector2i(0, 1))
			3: r.size.y -= 1
		if not r.has_point(mid): return Rect2i()
	return Rect2i()

## The next tile a camera draws: a moved stone's first; at a new beginning the widest ring first, so that everything soon has some shade; as she swims the ring whose edge has come nearest to her for its size.
## In a ring the tile nearest to her. Empty = all is drawn. free: leaves out what another camera was asked for already
func _next(free := false) -> Array:
	var asked := {}; var more := [0, 0, 0, 0]
	for c in cams:
		var j: Array = c[2].job; if j.is_empty(): continue
		if not free: return j
		asked[Vector3i(j[0], j[1].x, j[1].y)] = true; more[j[0]] += int(not _have[j[0]].has(j[1]))
	for k in SIZE.size(): for q: Vector2i in _stale[k]: if not asked.has(Vector3i(k, q.x, q.y)): return [k, q]
	var ring := -1; var least := 1e9
	for k in range(SIZE.size() - 1, -1, -1):
		if _have[k].size() + more[k] >= TILES * TILES: continue
		if not on: ring = k; break
		var b := box(k); var g: float = minf(minf(_eye.x - b.x, b.z - _eye.x), minf(_eye.y - b.y, b.w - _eye.y)) / SIZE[k]
		if g < least: least = g; ring = k
	if ring < 0: return []
	var best := Vector2i.ZERO; var near := 1e9; var mid: Vector2 = _eye / (SIZE[ring] / TILES) - Vector2(0.5, 0.5)
	for y in TILES: for x in TILES:
		var q: Vector2i = _at[ring] + Vector2i(x, y); if _have[ring].has(q) or asked.has(Vector3i(ring, q.x, q.y)): continue
		var d: float = Vector2(q).distance_squared_to(mid); if d < near: near = d; best = q
	return [ring, best]

## A tile counts as ready once its camera has drawn it, not when it is asked for: 0 in the picture reads as full shade. Until 29 Dec 2026 the 256 tiles of at_once were never drawn, and round the start of every place all stood in the dark.
static var PROOF := true      # false = ready when asked for, as it was (tests/test_kept_shade.gd, faults "load" and "hidden")
func _tile(c: Array) -> void:
	var fx: Take = c[2]
	if not fx.job.is_empty():
		var here := Rect2i(_at[fx.job[0]], Vector2i(TILES, TILES)).has_point(fx.job[1])      # (else she has swum on, and its place in the picture is another tile's)
		if here and PROOF and fx.done == fx.before: RenderingServer.viewport_set_update_mode(c[0], RenderingServer.VIEWPORT_UPDATE_ONCE); return      # (not drawn yet: asked once more)
		if here: _have[fx.job[0]][fx.job[1]] = true; _box[fx.job[0]] = _ready_box(fx.job[0])
		fx.job = []
	var job := _next(true); fx.go = not job.is_empty(); if job.is_empty(): return
	var k: int = job[0]; var q: Vector2i = job[1]; var m: float = SIZE[k] / TILES
	_aim(c, (q.x + 0.5) * m, (q.y + 0.5) * m, m, 1 << k); fx.to = Vector4i(posmod(q.x, TILES) * PX, posmod(q.y, TILES) * PX, k, PX)
	_stale[k].erase(q); fx.job = job; fx.before = fx.done; drawn += 1

func _aim(c: Array, x: float, y: float, wide: float, bits: int) -> void:
	var rs := RenderingServer; var from := u * x + v * y + t * base
	rs.camera_set_orthogonal(c[1], wide, 0.001, DEEP); rs.camera_set_cull_mask(c[1], bits); rs.camera_set_transform(c[1], Transform3D(Basis(u, v, -t), from)); rs.viewport_set_update_mode(c[0], rs.VIEWPORT_UPDATE_ONCE)

var _sway_at := Vector4.ZERO; var _close := false
var _own := {}      # fish close to the eye, too fine for the soft picture of what moves (MoverShade.OWN_CAST, SchoolNode): drawn with what sways. MultiMeshInstance3D -> its copy here
func _swimmers() -> void:
	for g in _own.keys(): if not is_instance_valid(g) or not g.is_in_group(MoverShade.OWN_CAST): RenderingServer.free_rid(_own[g]); _own.erase(g)
	for g: MultiMeshInstance3D in get_tree().get_nodes_in_group(MoverShade.OWN_CAST):
		if _own.has(g) or g.multimesh == null: continue
		var rs := RenderingServer; var q := rs.instance_create2(g.multimesh.get_rid(), scenario); rs.instance_set_transform(q, g.global_transform); rs.instance_set_layer_mask(q, 1 << (SWAY_BIT - 1)); rs.instance_set_custom_aabb(q, g.custom_aabb)
		if g.material_override: rs.instance_geometry_set_material_override(q, g.material_override.get_rid())
		_own[g] = q
func _sway(eye: Vector3) -> void:
	var fish := false
	for g in _own:
		if is_instance_valid(g): var there: bool = g.is_visible_in_tree() and g.multimesh.visible_instance_count != 0; RenderingServer.instance_set_visible(_own[g], there); fish = fish or there
	var any := shown > 0 or fish; _close = fish and CLOSE_ON; close_cam[2].go = _close
	var fx: Take = sway_cam[2]; fx.go = any; _sway_at = Vector4.ZERO; if not any: return
	var tx := SWAY_M / SWAY_PX; var x := roundf(eye.dot(u) / tx) * tx; var y := roundf(eye.dot(v) / tx) * tx
	_aim(sway_cam, x, y, SWAY_M, 1 << (SWAY_BIT - 1)); fx.to = Vector4i(0, 0, SIZE.size(), SWAY_PX); _sway_at = Vector4(x, y, 0.5 * SWAY_M, 0.0)
	if _close: _aim(close_cam, x, y, SWAY_M / CLOSE, 1 << (SWAY_BIT - 1)); close_cam[2].to = Vector4i(0, 0, SIZE.size() + 1, SWAY_PX)

func box(k: int) -> Vector4:
	var r: Rect2i = _box[k]; var m: float = SIZE[k] / TILES; return Vector4(r.position.x, r.position.y, r.end.x, r.end.y) * m

var now := []      # what the pass gets (SunScreenEffect): u, v, t, the four boxes, the swaying picture
func _tell() -> void:
	var good: bool = _box[SIZE.size() - 1].size.x >= TILES - 1 and _box[SIZE.size() - 1].size.y >= TILES - 1 and _box[2].size.x >= TILES - 3 and _box[2].size.y >= TILES - 3 and _box[1].has_area() and _box[0].has_area()
	if good != on: on = good; light.shadow_enabled = not on
	live = on
	now = [Vector4(u.x, u.y, u.z, base), Vector4(v.x, v.y, v.z, (2.0 if _close else 1.0) if on else 0.0), Vector4(t.x, t.y, t.z, tan(deg_to_rad(maxf(WorldRoot.sun_width(light), 0.1)) * 0.5)), box(0), box(1), box(2), box(3), Vector4(_sway_at.x, _sway_at.y, _sway_at.z, light.shadow_opacity)]
	for i in now.size(): RenderingServer.global_shader_parameter_set(["kept_u", "kept_v", "kept_t", "kept_a", "kept_b", "kept_c", "kept_d", "kept_s"][i], now[i])

## A stone that was moved, shown, hidden or taken away, and one that came: its tiles, where it was and where it is, are drawn again
func _moved() -> void:
	for w in _homes: var h = w.get_ref(); if h == null or not h.is_inside_tree(): _dirty = true; return
	for i in range(_things.size() - 1, -1, -1):
		var q: Array = _things[i]
		if not is_instance_valid(q[0]): _again(q[3]); _spans = _spans.filter(func(s): return s[0] != q[1]); shown = _spans.filter(func(s): return s[4]).size(); RenderingServer.free_rid(q[1]); _rids.erase(q[1]); _things.remove_at(i); continue
		var g: GeometryInstance3D = q[0]; var seen := g.is_visible_in_tree()
		if not seen and not q[4]: continue
		if seen and q[4] and g.global_transform == q[2]: continue
		q[4] = seen
		if q[5]:      # what sways is in no kept tile; _pick says whether it is seen
			q[2] = g.global_transform; RenderingServer.instance_set_transform(q[1], q[2]); for s in _spans: if s[0] == q[1]: s[1] = q[2].origin
			continue
		RenderingServer.instance_set_visible(q[1], seen); _again(q[3])
		if seen: var to := g.global_transform * g.get_aabb(); RenderingServer.instance_set_transform(q[1], g.global_transform); _again(to); q[2] = g.global_transform; q[3] = to
	var beside := []
	for w: WeakRef in _new:
		var g = w.get_ref(); if g == null or not g.is_inside_tree(): continue
		if not _roots.any(func(r): return is_instance_valid(r) and r.is_ancestor_of(g)): beside.append(g); continue
		if g is ReefCell: if not _known.has(g.get_instance_id()): _dirty = true
		if g is ReefCell or _known.has(g.get_instance_id()): continue
		if g.get_parent() is CoralForest and not _known.has(g.get_parent().get_instance_id()): _dirty = true; continue
		var n := _things.size(); _node(g); if _things.size() > n and not _things[n][5]: _again(_things[n][3])
	_new.clear(); if not beside.is_empty(): _ask_strangers(beside)

func _again(b: AABB) -> void:
	var lo := Vector2(1e9, 1e9); var hi := -lo
	for i in 8: var e := b.get_endpoint(i); var p := Vector2(e.dot(u), e.dot(v)); lo = lo.min(p); hi = hi.max(p)
	for k in SIZE.size():
		var m: float = SIZE[k] / TILES; var r := Rect2(lo, hi - lo).grow(m * 0.02)
		for q: Vector2i in _have[k].keys(): if r.intersects(Rect2(Vector2(q) * m, Vector2(m, m))): _stale[k][q] = true
