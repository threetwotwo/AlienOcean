## Reef shape 0.1.0 (water and light thread, 22 Dec 2026): the lagoon's rock as solid stretches a column, for the reef light. Why: look/reef_shape.glsl.
## SeaFloorMap owns one and drives it: one small orthographic look a frame, up and down from every layer of light points, only when the eye has
## moved to a new map (12 m) or the world changed there; then tex holds the shape over the same square as the floor map.
class_name ReefShape
extends RefCounted

static var heights := PackedFloat32Array([0.15, 0.5, 0.85, 1.2, 1.55, 1.9, 2.25])   # m over the floor: the light points' layers (WorldRoot sets it with them)
var solid := RID()              # sampler2DArray, two layers: look/reef_shape.glsl
var _rd: RenderingDevice
var _shader := RID()
var _pipe := RID()
var _near := RID()
var _faces := RID()
var _res := 0

func looks() -> int: return heights.size() * 2 - 1       # from the lowest layer only up: under it lies the floor

## the look to take at step k: [y over the floor, up?]
func look(k: int) -> Array: return [heights[k], true] if k < heights.size() else [heights[k - heights.size() + 1], false]

## render thread
func init_rd(res: int) -> void:
	_rd = RenderingServer.get_rendering_device(); _res = res
	if _rd == null: return
	var s := FileAccess.get_file_as_string("res://look/reef_shape.glsl"); var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = s.substr(s.find("#version"))
	var spirv := _rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "": push_error("reef_shape: " + spirv.compile_error_compute); return
	_shader = _rd.shader_create_from_spirv(spirv); _pipe = _rd.compute_pipeline_create(_shader); _near = _rd.sampler_create(RDSamplerState.new())
	var f := RDTextureFormat.new(); f.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; f.width = res; f.height = res
	f.array_layers = looks(); f.format = RenderingDevice.DATA_FORMAT_R32_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	_faces = _rd.texture_create(f, RDTextureView.new())
	f.array_layers = 2; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	solid = _rd.texture_create(f, RDTextureView.new())

## render thread: take the look drawn in the last frame (mode 0, step k), or make the stretches from all of them and the floor map's tops (mode 1)
func run(mode: int, k: int, tex: RID) -> void:
	if not _pipe.is_valid(): return
	var src := RenderingServer.texture_get_rd_texture(tex); if not src.is_valid(): return
	var a := RDUniform.new(); a.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; a.binding = 0; a.add_id(_near); a.add_id(src)
	var b := RDUniform.new(); b.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; b.binding = 1; b.add_id(_faces)
	var c := RDUniform.new(); c.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; c.binding = 2; c.add_id(solid)
	var pc := PackedInt32Array([mode, k, heights.size(), heights.size() - 1]).to_byte_array(); var cl := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(cl, _pipe); _rd.compute_list_bind_uniform_set(cl, UniformSetCacheRD.get_cache(_shader, 0, [a, b, c]), 0)
	_rd.compute_list_set_push_constant(cl, pc, pc.size()); _rd.compute_list_dispatch(cl, (_res + 7) / 8, (_res + 7) / 8, 1); _rd.compute_list_end()

func free_rd() -> void:   # render thread
	if _rd == null: return
	for r in [_pipe, _shader, _near, _faces, solid]: if r.is_valid(): _rd.free_rid(r)
	solid = RID(); _pipe = RID()
