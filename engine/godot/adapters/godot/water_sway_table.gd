## Water sway table 0.1.0 (60 fps thread, 24 Dec 2026): the small picture that holds how far the current has carried a plant, for every metre round the eye (look/water_sway_table.gdshader
## says what is in it, look/water_sway.gdshaderinc reads it as the global water_sway_map). Drawn once a frame, before all else, while WaterSway writes it. Like the water light table it
## belongs to the shaders' globals (WorldRoot.declare_globals makes it).
class_name WaterSwayTable
extends RefCounted

const N := 96; const LAYERS := 12; const M := 1.0; const T0 := 0.4; const T1 := 8.0      # look/water_sway_layout.gdshaderinc
static var viewport := RID()
static var _keep := []               # the shader; its canvas, its rectangle, its material

static func make() -> void:
	if viewport.is_valid(): return
	var rs := RenderingServer; var sh := load("res://look/water_sway_table.gdshader") as Shader
	viewport = rs.viewport_create(); rs.viewport_set_size(viewport, N, N * LAYERS)
	rs.viewport_set_disable_3d(viewport, true); rs.viewport_set_use_hdr_2d(viewport, true); rs.viewport_set_transparent_background(viewport, true)      # RGBA16F, all four are numbers
	rs.viewport_set_clear_mode(viewport, RenderingServer.VIEWPORT_CLEAR_NEVER); rs.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_DISABLED); rs.viewport_set_active(viewport, true)
	var canvas := rs.canvas_create(); var item := rs.canvas_item_create(); var mat := rs.material_create()
	rs.viewport_attach_canvas(viewport, canvas); rs.canvas_item_set_parent(item, canvas); rs.material_set_shader(mat, sh.get_rid())
	rs.canvas_item_set_material(item, mat); rs.canvas_item_add_rect(item, Rect2(0, 0, N, N * LAYERS), Color.WHITE)
	_keep = [sh, canvas, item, mat]
	if Engine.get_main_loop() is SceneTree and Engine.get_main_loop().root: rs.viewport_set_parent_viewport(viewport, Engine.get_main_loop().root.get_viewport_rid())      # drawn before its parent and before the pictures that came later
	rs.global_shader_parameter_set("water_sway_map", rs.viewport_get_texture(viewport))
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root: tree.root.tree_exiting.connect(free_all, CONNECT_ONE_SHOT)

## This frame's water. u: PlantSway.uniforms; ago: the last frame's time from now (0 or less); eye: the table lies round it, on whole metres, so a plant always reads the same texels
static func write(u: Array, ago: float, eye: Vector3) -> void:
	if not viewport.is_valid(): return
	var at := (Vector2(eye.x, eye.z) / M).round() * M - Vector2.ONE * (N / 2 * M); var rs := RenderingServer; var m: RID = _keep[3]
	rs.material_set_param(m, "sway_k", u[0]); rs.material_set_param(m, "sway_u", u[1]); rs.material_set_param(m, "at0", at); rs.material_set_param(m, "ago", ago)
	rs.global_shader_parameter_set("water_sway_at", Vector4(at.x, at.y, 0.0, 0.0)); rs.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_ONCE)

static func free_all() -> void:
	if not viewport.is_valid(): return
	RenderingServer.global_shader_parameter_set("water_sway_map", RID())
	for r: RID in [_keep[2], _keep[1], viewport, _keep[3]]: RenderingServer.free_rid(r)
	viewport = RID(); _keep = []
