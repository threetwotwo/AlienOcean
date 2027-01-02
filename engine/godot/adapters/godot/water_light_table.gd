## Water light table 0.4.0 (60 fps thread, 24 Dec 2026): the small picture that holds the water's light for every creature and every lit surface (look/water_light_table.gdshader says
## what is in it, look/water_light_read.gdshaderinc reads it as the global water_light_map). Drawn once a frame, before all else, 96 x 672: the light follows the hour, the
## level and the floor under the eye. It belongs to the shaders' globals, not to a scene (WorldRoot.declare_globals makes it), so whoever draws a creature has it.
class_name WaterLightTable
extends RefCounted

const SIZE := Vector2i(96, 672)      # WL_W, WL_BLOCKS WL_H (look/water_light_layout.gdshaderinc)
static var viewport := RID()
static var _keep := []               # the shader; its canvas, its rectangle, its material

static func make() -> void:
	if viewport.is_valid(): return
	var rs := RenderingServer; var sh := load("res://look/water_light_table.gdshader") as Shader
	viewport = rs.viewport_create(); rs.viewport_set_size(viewport, SIZE.x, SIZE.y)
	rs.viewport_set_disable_3d(viewport, true); rs.viewport_set_transparent_background(viewport, true); rs.viewport_set_use_hdr_2d(viewport, true)      # RGBA16F: nits, and what the veil takes is below 0; transparent: without it every a read as 1 (the sky's share of the glow did, until 2 Jan 2027)
	rs.viewport_set_clear_mode(viewport, RenderingServer.VIEWPORT_CLEAR_NEVER); rs.viewport_set_update_mode(viewport, RenderingServer.VIEWPORT_UPDATE_ALWAYS); rs.viewport_set_active(viewport, true)
	var canvas := rs.canvas_create(); var item := rs.canvas_item_create(); var mat := rs.material_create()
	rs.viewport_attach_canvas(viewport, canvas); rs.canvas_item_set_parent(item, canvas); rs.material_set_shader(mat, sh.get_rid())
	rs.canvas_item_set_material(item, mat); rs.canvas_item_add_rect(item, Rect2(Vector2.ZERO, SIZE), Color.WHITE)
	_keep = [sh, canvas, item, mat]
	# children are drawn before their parent, in the order they came: so this one stands ready for the pictures that are taken once (the floor map, the reef's light)
	if Engine.get_main_loop() is SceneTree and Engine.get_main_loop().root: rs.viewport_set_parent_viewport(viewport, Engine.get_main_loop().root.get_viewport_rid())
	rs.global_shader_parameter_set("water_light_map", rs.viewport_get_texture(viewport))
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root: tree.root.tree_exiting.connect(free_all, CONNECT_ONE_SHOT)

static func free_all() -> void:
	if not viewport.is_valid(): return
	RenderingServer.global_shader_parameter_set("water_light_map", RID())
	for r: RID in [_keep[2], _keep[1], viewport, _keep[3]]: RenderingServer.free_rid(r)
	viewport = RID(); _keep = []
