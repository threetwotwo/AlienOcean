## A school of thousands 0.1.0 (thread "Fill the sea with huge fish schools", 2 Jan 2027; Gary: "50x-100x more fish", his photo of the trevallies all round): thinks (school_gpu.gd) and is drawn
## (fish/school_draw.glsl) on the graphics chip; the processor never touches a fish. The same records, movement, bodies and skins as FishSchool, for open water: no rocks yet, no food, no faces that act.
## Use: var s := SchoolCrowd.new(); s.species_id = "trevally"; s.count = 3000; s.position = its home; s.actors = [..as FishSchool..]; add_child(s)
## Environment: AO_CROWD=0 = none of them (to time what they cost).
class_name SchoolCrowd
extends Node3D

const Gpu := preload("res://adapters/godot/school_gpu.gd"); const Shade := preload("res://adapters/godot/school_shade.gd"); const Species := preload("res://core/m31_school/school_species.gd"); const Body := preload("res://fish/creature_school_mesh.gd"); const Gait := preload("res://fish/gait.gd"); const FarFish := preload("res://fish/far_mesh.gd"); const Journey := preload("res://core/m31_school/journey.gd")
const FILE := "res://fish/school_draw.glsl"; const NOW := 384; const LEVELS := 6; const BUILDS := 2048      # DEFAULT: so many different fish, then the same builds again with other movements
const HEAD_ROWS := 80      # (a shader reads eight blocks of five rows from its head_row on: the sixth level has the next forty)
const NEEDS := {"POSE": [0, 1, 2, 3, 4, 5, 6], "CUT": [0, 6], "LAY": [0, 3, 4, 5, 6, 7, 8, 9], "CAST": [0, 5, 6, 7]}
@export var species_id := "trevally"; @export var count := 3000; @export var seed_ := 1; @export var body_m := -1.0; @export var overrides := {}; @export var look := {}
@export var home_radius_m := -1.0
## At most so many fish at the near level (67,000 triangles), whole (14,000), at the second level (2,000) and as the simple fish of 250 and of 110: the biggest on screen first. The rest is the simplest (33).
@export var most := PackedInt32Array([2, 16, 140, 1500, 4000])
@export var lod_px := Vector2(120, 40); @export var near_px := 450.0; @export var far_px := Vector2(70, 24); @export var lod_dist := Vector2(12, 25)
@export var path := PackedVector3Array(); @export var path_speed_m := 0.0; @export var lead_frac := 0.08
## No fish closer to the lens than this (m; 0 = they may): in a wall of thousands one always swims through it, and the picture is one flank. It is a place they go round, never one they flee.
@export var lens_m := 0.6
## The fish between her (the first actor of kind "player") and the sun throw shadows of their own on her, as far round that way and so far up (m), at most so many (110 triangles each, always drawn); all others shade as a crowd
## (school_shade.gd). Seen from the sun, so a fish the picture does not show throws its shadow too. AO_CROWD_CAST=0 = none.
@export var cast_m := Vector2(1.5, 6.0)
const CASTERS := 300
var _cast: MultiMeshInstance3D; var actors: Array = []; var light := 1.0; var water_c := 0.2; var floor_y := -INF; var surf_y := INF; var paused := false
var sim: Gpu; var asset := {}; var gait: Gait; var numbers := {}; var levels := PackedInt32Array(); var ms := 0.0
var rd: RenderingDevice; var _pipe := {}; var _sh := {}; var _buf := {}; var _sets := {}; var _heads: RID; var _tex := Texture2DRD.new(); var _mm: Array[RID] = []; var _inst: Array[RID] = []; var _cap := PackedInt32Array(); var _surf := PackedInt32Array(); var _meshes: Array = []
var _lone: Array[RID] = []      # each list's buffer as it was made, for one picture; Godot makes one twice as long when it first wants to know how things move
var shade := Shade.new(); var _flush: RID; var _clock := 0.0; var _acc := 0.0; var _frame := 0; var _on := false; var _asked := false; var _post := {}; var _kinds := PackedFloat32Array(); var _keep := []; var _first := true; var _steps := 0; var _her := Vector4.ZERO

func _ready() -> void:
	if OS.get_environment("AO_CROWD") == "0" or RenderingServer.get_rendering_device() == null: set_process(false); return
	var rec := Species.params(species_id); var aid: String = Body.styled_id(rec.get("asset", "")); var lk: Dictionary = (rec.get("look", {}) as Dictionary).duplicate(); lk.merge(look, true); asset = Body.load_species(aid, lk)
	if asset.is_empty(): push_error("SchoolCrowd: no body for " + species_id); set_process(false); return
	if body_m <= 0.0: body_m = asset.bl_m
	var p := Species.by_size(Species.params(species_id, body_m, overrides), count, overrides); if home_radius_m >= 0.0: p.R_home = home_radius_m / body_m
	sim = Gpu.new(); sim.setup(p, count, seed_, body_m, global_position)
	if path.size() >= 3: sim.set_path(Array(path).map(func(q): return (q - global_position) / body_m), (path_speed_m if path_speed_m > 0.0 else 0.9 * p.v0 * body_m) / body_m); sim.p.lead_n = maxi(1, roundi(lead_frac * count))
	gait = Gait.new(Journey.record(String(rec.asset)).body, asset.swim, 1, 1); _dress(p); _individuals(); var scen := get_world_3d().scenario; var rs := RenderingServer
	_meshes = [asset.meshes[3] if asset.meshes.size() > 3 else asset.meshes[0], asset.meshes[0], asset.meshes[1], _far(FarFish.SOME), _far(FarFish.FEW), _far(FarFish.LEAST)]
	for l in LEVELS:
		var cap := mini(most[l], count) if l < most.size() else count; if l == 0 and asset.meshes.size() < 4: cap = 0
		_cap.append(cap); var q := rs.multimesh_create(); rs.multimesh_allocate_data(q, maxi(cap, 1), RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true); rs.multimesh_set_mesh(q, _meshes[l].get_rid()); rs.multimesh_set_visible_instances(q, 1); rs.multimesh_set_custom_aabb(q, AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4))
		var n := rs.instance_create2(q, scen); rs.instance_set_layer_mask(n, 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)); rs.instance_geometry_set_cast_shadows_setting(n, RenderingServer.SHADOW_CASTING_SETTING_OFF); rs.instance_geometry_set_shader_parameter(n, "head_row", l if l < 5 else 40); rs.instance_set_visible(n, false)
		_mm.append(q); _inst.append(n); _surf.append(_meshes[l].get_surface_count())
	_flush = rs.multimesh_create(); rs.multimesh_allocate_data(_flush, 1, RenderingServer.MULTIMESH_TRANSFORM_3D); rs.multimesh_set_mesh(_flush, _meshes[-1].get_rid())
	if OS.get_environment("AO_CROWD_CAST") != "0":
		var q := MultiMesh.new(); q.transform_format = MultiMesh.TRANSFORM_3D; q.use_custom_data = true; q.mesh = _far(FarFish.FEW); q.instance_count = CASTERS; q.visible_instance_count = 0; q.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4)
		_cast = MultiMeshInstance3D.new(); _cast.multimesh = q; _cast.top_level = true; _cast.custom_aabb = q.custom_aabb; _cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; _cast.set_instance_shader_parameter("head_row", 41)      # (rows nobody writes)
		_cast.set_meta(MoverShade.OWN_CAST, true); _cast.add_to_group(MoverShade.OWN_CAST); add_child(_cast); _cast.global_transform = Transform3D.IDENTITY
	rs.call_on_render_thread(_build)

func _far(few: Vector2i) -> Mesh:
	var f := FarFish.of(asset.meshes[2], few)
	for k in f.get_surface_count(): f.surface_set_material(k, f.surface_get_material(k).duplicate())
	_keep.append(f); return f

## The bodies' materials as FishSchool sets them: the kind's stiffness, each fish's own build and coat, and the picture their heads and fins are read from
func _dress(_p: Dictionary) -> void:
	var fs := FishSchool.new(); fs.gait = gait; fs.asset = asset; fs._set_waves(); fs.free()
	if asset.meshes.size() > 3: Body.through_from(asset.meshes[3], near_px)
func _individuals() -> void:
	var n := mini(count, BUILDS); var whos := PackedInt64Array(); var r := RandomNumberGenerator.new(); r.seed = seed_ * 7741 + 3; var f := sim.first.to_float32_array(); _kinds.resize(n * 12)
	for i in n:
		var who: int = Body.Individual.of(seed_, i); whos.append(who); var tp: Dictionary = Body.Individual.temper(who, {}); var k := 12 * i
		_kinds[k] = clampf(1.0 + 0.10 * r.randfn(), 0.8, 1.2); _kinds[k + 1] = clampf(lerpf(0.93, 1.07, tp.lively) + 0.03 * r.randfn(), 0.88, 1.12); _kinds[k + 2] = clampf(1.0 + 0.10 * r.randfn(), 0.8, 1.2); _kinds[k + 3] = tp.bold
		for j in 4: _kinds[k + 4 + j] = r.randf_range(TAU / 10.0, TAU / 7.0) if j == 1 else r.randf_range(0.35, 1.0); _kinds[k + 8 + j] = r.randf() * TAU
		for q in range(i, count, n): f[q * 28 + 18] = lerpf(1.35, 0.65, tp.bold); f[q * 28 + 19] = 0.5 + tp.curious
	sim.first = f.to_byte_array(); var who_tex := Body.who_table(whos, {}, 1.0); _keep.append(who_tex)
	for m in asset.meshes: for q in Body.materials(m): q.set_shader_parameter("who_tex", who_tex); q.set_shader_parameter("head_tex", _tex)

func _build() -> void:
	rd = RenderingServer.get_rendering_device(); sim.start(rd); if sim.bad: return
	shade.start(rd)
	for q in _mm: _lone.append(RenderingServer.multimesh_get_buffer_rd_rid(q))
	var code := FileAccess.get_file_as_string(FILE)
	for s: String in NEEDS:
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = code.replace("#version 450\n", "#version 450\n#define STEP_%s\n" % s)
		for m in Gpu._blocks(code, NEEDS[s]): src.source_compute = src.source_compute.replace(m, "")
		if not 9 in NEEDS[s]: src.source_compute = src.source_compute.replace("layout(set = 0, binding = 9, rgba32f) uniform restrict writeonly image2D heads;\n", "")
		var spv := rd.shader_compile_spirv_from_source(src); if spv.compile_error_compute != "": push_error("school_draw.glsl %s: %s" % [s, spv.compile_error_compute]); return
		_sh[s] = rd.shader_create_from_spirv(spv, "school " + s); _pipe[s] = rd.compute_pipeline_create(_sh[s])
	var q := RDTextureFormat.new(); q.width = clampi(count, 1, 16384); q.height = HEAD_ROWS; q.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; q.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	_heads = rd.texture_create(q, RDTextureView.new()); rd.texture_clear(_heads, Color(0, 0, 0, 0), 0, 1, 0, 1)
	_buf = {0: rd.uniform_buffer_create(NOW), 3: rd.storage_buffer_create(_kinds.size() * 4, _kinds.to_byte_array()), 4: rd.storage_buffer_create(64 * count), 5: rd.storage_buffer_create(144 * count), 6: rd.storage_buffer_create(4 * 288)}
	_given.call_deferred()
func _given() -> void: _tex.texture_rd_rid = _heads; _on = true

func _bound(s: String, l := 0) -> RID:      # (the lists' own buffers are Godot's: it may make new ones)
	var mine := [RenderingServer.multimesh_get_buffer_rd_rid(_mm[l]), RenderingServer.multimesh_get_command_buffer_rd_rid(_mm[l])] if s == "LAY" else [RenderingServer.multimesh_get_buffer_rd_rid(_cast.multimesh.get_rid())] if s == "CAST" else []; var key := "%s %d %d %s" % [s, l, sim.side if s == "POSE" else 0, mine]
	if _sets.has(key) and rd.uniform_set_is_valid(_sets[key]): return _sets[key]
	var us := []
	for b: int in NEEDS[s]:
		var w := RDUniform.new(); w.binding = b; w.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER if b == 0 else RenderingDevice.UNIFORM_TYPE_IMAGE if b == 9 else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		w.add_id(sim.before() if b == 1 else sim.newest() if b == 2 else mine[b - 7] if b in [7, 8] else _heads if b == 9 else _buf[b]); us.append(w)
	_sets[key] = rd.uniform_set_create(us, _sh[s], 0); return _sets[key]

func _process(delta: float) -> void:
	if not _on: return
	if _post.has("where"): levels = _post.levels.slice(0, 4 * LEVELS).to_int32_array(); _heard(_post.where); _post.clear()
	var t0 := Time.get_ticks_usec(); var cam := get_viewport().get_camera_3d(); if cam == null: return
	var dt := 0.0 if paused else delta; var steps := 0; _acc = minf(_acc + dt, 3.0 * sim.dt)
	while _acc >= sim.dt: _acc -= sim.dt; steps += 1
	sim.light = light; sim.water_c = water_c; sim.floor_y = floor_y; sim.surf_y = surf_y; sim.actors = actors.duplicate(true)
	if lens_m > 0.0: sim.actors.append({"id": "lens", "pos": cam.global_position, "vel": Vector3.ZERO, "radius": lens_m, "kind": "player"})
	if lens_m > 0.0:      # the line from the eye to her is kept clear too: a fish that passed between them seemed to grow out of her hair (2 Jan 2027)
		var line := sight(actors, cam.global_position); if not line.is_empty(): sim.actors.append(line)
	_clock += dt; _frame += 1
	var stamp := float(1000000 + _frame % 1000000); var mark := Transform3D(Basis(Vector3(stamp, 0, 0), Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
	for q in _mm: RenderingServer.multimesh_instance_set_transform(q, 0, mark)      # (tells Godot the list moves, so that it keeps two halves, today's and the last picture's; the mark says which is which)
	RenderingServer.multimesh_instance_set_transform(_flush, 0, mark)
	shade.tell(ReefCell.sun_way); _her = Vector4.ZERO
	if _cast != null:
		for w: Dictionary in actors: if w.get("kind", "") == "player" and w.has("axis"): _her = Vector4(w.pos.x, w.pos.y, w.pos.z, cast_m.x); break
		_cast.multimesh.visible_instance_count = CASTERS if _her.w > 0.0 else 0
	var now := _now(cam, dt); RenderingServer.call_on_render_thread(_run.bind(now, steps)); ms = (Time.get_ticks_usec() - t0) / 1000.0

func settle(seconds: float) -> void: _steps += roundi(seconds / sim.dt)      ## swim on so long before the next picture

func _run(now: PackedByteArray, steps: int) -> void:
	RenderingServer.multimesh_get_aabb(_flush)      # (Godot's own writes to the lists happen here and now, before ours)
	for k in steps + _steps: sim.step()
	if _steps > 0: _first = true      # (after a leap in time each fish is drawn as it swims now; it does not first turn there from where it looked before)
	_steps = 0; now.encode_u32(12, 1 if _first else 0); _first = false; rd.buffer_update(_buf[0], 0, now.size(), now); var l := rd.compute_list_begin(); var each := ceili(count / 64.0)
	_do(l, "CUT", 0, 1, 1); _do(l, "POSE", 0, each); _do(l, "CUT", 0, 1, 0)
	for q in LEVELS: if _cap[q] > 0: _do(l, "LAY", q, 1, 0); _do(l, "LAY", q, each, 1); _do(l, "LAY", q, 1, 2)
	if _her.w > 0.0: _do(l, "CAST", 0, ceili(4 * CASTERS / 64.0), 1); _do(l, "CAST", 0, each, 0)
	rd.compute_list_end(); shade.run(sim.newest(), count, sim.origin, body_m, now.decode_float(16), ReefCell.sun_way, _her, cast_m.y)
	if not _asked:      # (the answers go into a box of their own, not to this node: it may be gone when they come)
		_asked = true; var box := _post; rd.buffer_get_data_async(_buf[6], func(b: PackedByteArray) -> void: box["levels"] = b); rd.buffer_get_data_async(sim.buf[7], func(b: PackedByteArray) -> void: box["where"] = b)

func _do(l: int, s: String, level: int, groups: int, turn := 0) -> void:
	rd.compute_list_bind_compute_pipeline(l, _pipe[s]); rd.compute_list_bind_uniform_set(l, _bound(s, level), 0); var c := PackedInt32Array([turn, level, _surf[level] | (256 if RenderingServer.multimesh_get_buffer_rd_rid(_mm[level]) != _lone[level] else 0), maxi(_cap[level], 1)]).to_byte_array(); rd.compute_list_set_push_constant(l, c, 16); rd.compute_list_dispatch(l, groups, 1, 1); rd.compute_list_add_barrier(l)

## where the school is, as the chip said a few pictures ago: the box it is looked for in
func _heard(b: PackedByteArray) -> void:
	_asked = false; numbers = sim.numbers(b); var lo: Vector3 = numbers.lo; var hi: Vector3 = numbers.hi
	if sim.steps == 0 or not (lo.is_finite() and hi.is_finite()) or hi.x < lo.x: return
	shade.hold(AABB(lo, hi - lo)); var box := AABB(lo, hi - lo).grow(body_m * 1.5 + 3.0); for k in LEVELS: RenderingServer.multimesh_set_custom_aabb(_mm[k], box); RenderingServer.instance_set_visible(_inst[k], _cap[k] > 0 and is_visible_in_tree())

func _now(cam: Camera3D, dt: float) -> PackedByteArray:
	var g := gait; var vp := get_viewport(); var kpx := vp.get_visible_rect().size.y * vp.scaling_3d_scale / (2.0 * tan(deg_to_rad(cam.fov) * 0.5)); var e := func(r: float) -> float: return 1.0 - exp(-r * dt)
	var eye := cam.global_position
	var f := PackedFloat32Array([clampf(_acc / sim.dt, 0.0, 1.0), dt, _clock, body_m, sim.origin.x, sim.origin.y, sim.origin.z, kpx, eye.x, eye.y, eye.z, WorldRoot.sea_air])
	for pl in cam.get_frustum(): f.append_array([pl.normal.x, pl.normal.y, pl.normal.z, pl.d])
	f.append_array([e.call(g.head), e.call(maxf(6.5, 1.2 * g.head)), e.call(g.speed), e.call(5.5), e.call(14.0), e.call(Gait.EASE[0]), e.call(Gait.EASE[2]), 0.0, g.turn_max, g.turn_max + 3.0, g.sway, g.bank, g.bank_cap, FishSchool.SLOW_BEND, g.bend, minf(g.bend_most, sim.p.get("bend_cap", 2.5)), g.front, 2.0 - g.front, 0.0, 0.0,
		g._share.x, g._share.y, g._at.x, g._at.y, g._hz, g._amp, g._most, g._rest, g._rest_hz, g._f_rec, g._c, g._u_rec, g._u_min, near_px, far_px.x, far_px.y, lod_px.x, lod_px.y, lod_dist.x, lod_dist.y])
	var b := PackedInt32Array([count, mini(count, BUILDS), 0, 0]).to_byte_array(); b.append_array(f.to_byte_array()); b.append_array(PackedInt32Array([_cap[0], _cap[1], _cap[2], _cap[3], _cap[4], _cap[5], 1000000 + _frame % 1000000, CASTERS]).to_byte_array()); b.append_array(PackedFloat32Array([_her.x, _her.y, _her.z, _her.w, ReefCell.sun_way.x, ReefCell.sun_way.y, ReefCell.sun_way.z, cast_m.y]).to_byte_array()); if b.size() != NOW: push_error("SchoolCrowd: %d bytes told, %d asked" % [b.size(), NOW])
	return b

## the clear line between the eye and the player it follows: {} where she is farther off than SIGHT_M or is the eye herself
const SIGHT_M := 7.0; const SIGHT_R := 0.3      # m: how far off she may be; how thick the line is (half her head and a hand), a fish's own keep_out comes on top
static func sight(who: Array, eye: Vector3) -> Dictionary:
	for w: Dictionary in who:
		if w.get("kind", "") != "player" or w.get("id", "") == "lens": continue
		var d: Vector3 = w.pos + (w.get("axis", Vector3.UP) as Vector3) * (float(w.get("half_len", 0.0)) + float(w.get("radius", 0.0))) - eye; var l := d.length()      # to the top of her head (to her middle, one still swam over her hair)
		if l > 0.6 and l < SIGHT_M: return {"id": "sight", "pos": eye + 0.5 * d, "vel": Vector3.ZERO, "radius": SIGHT_R, "axis": d / l, "half_len": 0.5 * l, "kind": "clear"}
	return {}

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree(): for k in _inst.size(): RenderingServer.instance_set_visible(_inst[k], is_visible_in_tree() and _cap[k] > 0 and _on)
	if what != NOTIFICATION_PREDELETE: return
	for q in _inst + _mm + ([_flush] if _flush.is_valid() else []): RenderingServer.free_rid(q)
	_tex.texture_rd_rid = RID(); shade.off(); shade.tex.texture_rd_rid = RID(); shade.side_tex.texture_rd_rid = RID(); if rd == null: return
	var sets := _sets.values(); var all := []; for q in [_pipe, _sh, _buf]: all.append_array(q.values())
	all.append(_heads); var d := rd; var s := sim; var sh := shade; var due := _asked; var b6: RID = _buf.get(6, RID()); RenderingServer.call_on_render_thread(func() -> void:
		if due and b6.is_valid(): d.buffer_get_data(b6, 0, 4)      # (waits for the chip, so that no answer is still on its way when the game closes: Godot crashed there)
		for r in sets: if d.uniform_set_is_valid(r): d.free_rid(r)
		for r in all: if r.is_valid(): d.free_rid(r)
		sh.free_all(); s.free_all())
