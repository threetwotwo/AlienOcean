## The light a school of thousands leaves, worked out on the chip 0.1.0 (2 Jan 2027; why and who reads it: look/school_shade.gdshaderinc; how: fish/school_shade.glsl). SchoolCrowd owns it.
## Environment: AO_SCHOOL_SHADE=0 = none.
extends RefCounted
const FILE := "res://fish/school_shade.glsl"; const N := Vector3i(32, 24, 32)
const AREA := 0.17      # ESTIMATE: a trevally's outline seen from every side in turn, as a share of its length squared (its side .24, its back .1, its front .03)
static var stops := Vector2(0.6, 0.3)      # DEFAULT: what of it a sunbeam loses, and the soft light: a silver flank sends most of what it gets on into the school
static var ON := OS.get_environment("AO_SCHOOL_SHADE") != "0"; static var _owner := 0
var rd: RenderingDevice; var tex := Texture3DRD.new(); var at := Vector3.ZERO; var wide := 0.75; var _ids := []; var _pipe := {}; var _sets := {}; var _sh := {}; var _u: RID; var _cells: RID; var _thick: RID; var _left: RID; var _round: RID; var side_tex := Texture3DRD.new(); var _smp: RID; var bad := false; var _box := AABB()

func start(d: RenderingDevice, give := true) -> void:
	rd = d; var code := FileAccess.get_file_as_string(FILE); var all := N.x * N.y * N.z
	var need := {"LAY": [0, 1, 2], "FILL": [0, 2, 3], "MARCH": [0, 4, 5, 6]}
	for s: String in need:
		var lines := Array(code.split("\n")).filter(func(q: String) -> bool: return not q.begins_with("layout(set = 0, binding = ") or need[s].any(func(b): return q.begins_with("layout(set = 0, binding = %d" % b)))
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = "\n".join(lines).replace("#version 450\n", "#version 450\n#define STEP_%s\n" % s)
		var spv := rd.shader_compile_spirv_from_source(src); if spv.compile_error_compute != "": push_error("school_shade.glsl %s: %s" % [s, spv.compile_error_compute]); bad = true; return
		_sh[s] = rd.shader_create_from_spirv(spv, "school shade " + s); _pipe[s] = rd.compute_pipeline_create(_sh[s])
	_u = rd.uniform_buffer_create(112); _cells = rd.storage_buffer_create(4 * all); var q := RDTextureFormat.new(); q.texture_type = RenderingDevice.TEXTURE_TYPE_3D; q.width = N.x; q.height = N.y; q.depth = N.z
	q.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	q.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT; _thick = rd.texture_create(q, RDTextureView.new()); q.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; _left = rd.texture_create(q, RDTextureView.new()); rd.texture_clear(_left, Color(1, 1, 1, 1), 0, 1, 0, 1); _round = rd.texture_create(q, RDTextureView.new()); rd.texture_clear(_round, Color(1, 1, 1, 1), 0, 1, 0, 1)
	var sm := RDSamplerState.new(); sm.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; sm.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; for k in ["u", "v", "w"]: sm.set("repeat_" + k, RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE)
	_smp = rd.sampler_create(sm); if give: _give.call_deferred()
func _give() -> void: tex.texture_rd_rid = _left; RenderingServer.global_shader_parameter_set("school_tex", tex); side_tex.texture_rd_rid = _round; RenderingServer.global_shader_parameter_set("school_side_tex", side_tex)

## where the school is: the cells stand still in the world and the box moves by whole ones, or its light would crawl. It takes coarser cells only for a school that needs them
func hold(box: AABB) -> void:
	_box = box; var need := maxf(maxf(box.size.x / (N.x - 3), box.size.z / (N.z - 3)), box.size.y / (N.y - 3)); while need > wide: wide *= 1.25
	while wide > 0.75 and need < 0.7 * wide: wide = maxf(wide / 1.25, 0.75)
	at = ((box.get_center() - Vector3(N) * wide * 0.5) / wide).round() * wide

## on the drawing thread, after the school's step. fish: its buffer; sun: toward the sun under water
func run(fish: RID, count: int, origin: Vector3, bl: float, alpha: float, sun: Vector3, her := Vector4.ZERO, up := 0.0) -> void:
	if bad or _box.size == Vector3.ZERO: return
	var b := PackedInt32Array([N.x, N.y, N.z, count]).to_byte_array(); b.append_array(PackedFloat32Array([at.x, at.y, at.z, wide, sun.x, sun.y, sun.z, alpha, origin.x, origin.y, origin.z, bl, AREA, stops.x, stops.y, 0.0, her.x, her.y, her.z, her.w, sun.x, sun.y, sun.z, up]).to_byte_array()); rd.buffer_update(_u, 0, 112, b)
	var cells := ceili(N.x * N.y * N.z / 64.0); var l := rd.compute_list_begin(); _do(l, "LAY", fish, cells, 1); _do(l, "LAY", fish, ceili(count / 64.0), 0); _do(l, "FILL", fish, cells); _do(l, "MARCH", fish, cells); rd.compute_list_end()
## on the game's thread: tells the shaders
func tell(sun: Vector3) -> void:
	var rs := RenderingServer; var on := ON and not bad and _box.size != Vector3.ZERO; _owner = get_instance_id() if on else _owner; var s := Vector3(N) * wide
	rs.global_shader_parameter_set("school_at", Vector4(at.x, at.y, at.z, 1.0 if on else 0.0)); rs.global_shader_parameter_set("school_size", Vector4(s.x, s.y, s.z, 0.0)); rs.global_shader_parameter_set("school_sun", Vector4(sun.x, sun.y, sun.z, 0.0))
func off() -> void: if _owner == get_instance_id(): _owner = 0; RenderingServer.global_shader_parameter_set("school_at", Vector4.ZERO)

func _do(l: int, s: String, fish: RID, groups: int, turn := 0) -> void:
	var key := s + str(fish.get_id() if s == "LAY" else 0)
	if not _sets.has(key):
		var us := []; var put := func(b: int, t: int, ids: Array) -> void: var w := RDUniform.new(); w.binding = b; w.uniform_type = t; for r in ids: w.add_id(r); us.append(w)
		put.call(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_u])
		if s == "LAY": put.call(1, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [fish])
		if s != "MARCH": put.call(2, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [_cells])
		if s == "FILL": put.call(3, RenderingDevice.UNIFORM_TYPE_IMAGE, [_thick])
		if s == "MARCH": put.call(4, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_smp, _thick]); put.call(5, RenderingDevice.UNIFORM_TYPE_IMAGE, [_left]); put.call(6, RenderingDevice.UNIFORM_TYPE_IMAGE, [_round])
		_sets[key] = rd.uniform_set_create(us, _sh[s], 0)
	rd.compute_list_bind_compute_pipeline(l, _pipe[s]); rd.compute_list_bind_uniform_set(l, _sets[key], 0); rd.compute_list_set_push_constant(l, PackedInt32Array([turn, 0, 0, 0]).to_byte_array(), 16); rd.compute_list_dispatch(l, groups, 1, 1); rd.compute_list_add_barrier(l)

func free_all() -> void:      # (on the drawing thread)
	if rd == null: return
	for s in _sets.values(): if rd.uniform_set_is_valid(s): rd.free_rid(s)
	for r in _pipe.values() + _sh.values() + [_u, _cells, _thick, _left, _round, _smp]: if r.is_valid(): rd.free_rid(r)
	_sets.clear(); _pipe.clear(); _sh.clear(); rd = null
