## Rock shade 1.0.0 (24 Dec 2026): what stands still between the sun and the water, seen along the sun's beam under water: a depth picture 96 m wide round the eye, for the light shafts
## (look/god_rays.gdshaderinc god_cut). Before, the shafts asked the map of heights seen from straight above: under a roof all water counted as dark, so a cave's beams had to be placed
## by hand as cones. Along the beam one look is exact: under an arch, a ledge, or a roof with a hole in it, with the sun at any angle.
## Drawn again only when the eye has gone RECENTRE_M, the sun has turned, or the floor map says that the world changed (SeaFloorMap.version). Movers have their own (MoverShade).
class_name RockShade
extends Node3D

const LAYER := 15              # only this camera sees the pass quad (it discards for all others)
const SIZE_M := 96.0
const RES := 1024
const BACK_M := 60.0
const RECENTRE_M := 10.0
const TURN := 0.006            # the beam's change that asks for a new picture (0.35 degrees)
var o_now := Vector4.ZERO; var t_now := Vector4.ZERO; var vp_now := Projection.IDENTITY      # what the shaders get
var drawn := 0                 # pictures so far (tests)
var _vp: SubViewport; var _cam: Camera3D
var _waited := 0; var _at := Vector3.INF; var _sun := Vector3.ZERO; var _seen := -1

func _init() -> void:
	name = "RockShade"
	_vp = SubViewport.new(); _vp.size = Vector2i(RES, RES); _vp.use_hdr_2d = true; _vp.transparent_bg = true; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED; _vp.positional_shadow_atlas_size = 0; _vp.use_taa = false; _vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	_cam = Camera3D.new(); _cam.projection = Camera3D.PROJECTION_ORTHOGONAL; _cam.size = SIZE_M; _cam.near = 0.05; _cam.far = 3.0 * BACK_M
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0); env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED; env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_cam.environment = env; _cam.compositor = Compositor.new(); DepthOnlyEffect.on(_cam)      # only depths are read: nothing is painted
	var skip := 0      # the sea, the eye's own things, what moves, soft plants, other passes
	for l in [SeaFloorMap.SEA_LAYER, SeaFloorMap.PASS_LAYER, SeaFloorMap.EYE_LAYER, SeaFloorMap.MOVER_LAYER, SeaFloorMap.FINE_MOVER_LAYER, SeaFloorMap.PLANT_LAYER, SeaFloorMap.FINE_PLANT_LAYER, MoverShade.SHADE_LAYER, SeaMirror.MIRROR_LAYER, SeaMirror.SUN_LAYER, AtlasLens.SUN_LAYER, SeaFloorMap.HERS_LAYER]: skip |= 1 << (l - 1)
	_cam.cull_mask = 0xFFFFF & ~skip
	var q := MeshInstance3D.new(); q.name = "RockShadePass"; var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm
	var m := ShaderMaterial.new(); m.shader = load("res://look/rock_shade_pass.gdshader"); m.set_shader_parameter("back", BACK_M); q.material_override = m
	q.layers = 1 << (LAYER - 1); q.extra_cull_margin = 16384.0; q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cam.add_child(q); _vp.add_child(_cam); add_child(_vp)

func rd_tex() -> RID: return RenderingServer.texture_get_rd_texture(_vp.get_texture().get_rid())
func texture() -> Texture2D: return _vp.get_texture()

## each frame: the eye, the sun under water (toward it), the floor map's version, and is it drawing
func step(eye: Camera3D, sun_w: Vector3, version: int, busy := false) -> void:
	eye.cull_mask &= ~(1 << (LAYER - 1))
	var p := eye.global_position
	if sun_w.y <= 0.0 or (p.distance_to(_at) < RECENTRE_M and sun_w.distance_to(_sun) < TURN and version == _seen): return
	_waited += 1; if _waited < 60 and p.distance_to(_at) < 2.0 * RECENTRE_M and (busy or SeaMirror.due()): return      # (not in one frame with the mirror or a look of the floor map)
	_waited = 0; _at = p; _sun = sun_w; _seen = version; drawn += 1
	var t := -sun_w.normalized(); var b := Basis.looking_at(t, Vector3.FORWARD if absf(t.z) < 0.9 else Vector3.RIGHT)
	var tm := SIZE_M / RES; var l := b.inverse() * p; l.x = roundf(l.x / tm) * tm; l.y = roundf(l.y / tm) * tm      # whole texels: its edges stay where they are
	var c := b * l - t * BACK_M
	_cam.global_transform = Transform3D(b, c); _vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp_now = _cam.get_camera_projection() * Projection(_cam.global_transform.affine_inverse()); o_now = Vector4(c.x, c.y, c.z, 1.0); t_now = Vector4(t.x, t.y, t.z, BACK_M)
