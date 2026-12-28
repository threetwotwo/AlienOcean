## Mover shade 0.1.0 (adapters/godot; look thread, 14 Dec 2026): the shadows of things that move (fish, the girl, riders), darkness
## by caster height. Asked by the fish thread (school grounding study, plans/fish_style_a/school_grounding_refs.md gap 2: hard, dark
## dashes under a school 1-3 m up; real shadows there are soft and lighter, and a dense school casts one pool).
## How the real thing is built: under water the sun reaching the floor is two lobes. The direct beam (the refracted disc widened by the
## waves, WorldRoot.sun_width) and the share the water has scattered a few degrees forward (SCATTER, over LOBE_DEG). A caster
## h above a point blocks each lobe over a disc of radius h x tan(half the lobe): at contact both are blocked (hard and dark), a fish
## 1.3 m up blocks most of the narrow lobe but little of the wide one (lighter, soft), many fish together block both (one pool).
## Godot's shadow map has one lobe and no blocker height in the shaders, so movers stop casting into it and draw into this map
## instead: an orthographic camera along the sun around the eye sees only MOVER_LAYER; a pass quad writes each texel's caster depth
## along the beam (R) and cover (G). look/mover_shade.gdshaderinc (in sun_under, so every receiver: floor, rock, creatures, the girl)
## does a blocker search and filters both lobes. Rocks keep Godot's contact-hardening map (their h is ~0 at contact).
## ON by default under style A (AO_STYLE=nemo) since baseline A33 (won blind vs M31 both runs, 14 Dec, critic_fable_a45_mover_shade); AO_MOVER_SHADE=0 turns it off for pairs, =1 forces it on in any style. AO_SHADE_SCATTER (0.4; 0.25 was a tie by measurement on the clean re-check, 14 Dec: 0.16 % of the school view moved, max 16 levels) = the scattered share, AO_SHADE_LOBE (14) = its full width, deg.
class_name MoverShade
extends Node3D

const SHADE_LAYER := 19          # only the shade camera sees its pass quad (the quad also discards for any camera that sees layer 1)
const SIZE_M := 32.0             # the map's width around the eye, m
const RES := 1024
const BACK_M := 40.0           # the map's camera sits this far up the beam from the eye; depths are stored minus it (half-float precision)
static var ON := OS.get_environment("AO_MOVER_SHADE") == "1" or (OS.get_environment("AO_MOVER_SHADE") != "0" and AoStyle.current() == "nemo")
static var SCATTER := float(OS.get_environment("AO_SHADE_SCATTER")) if OS.get_environment("AO_SHADE_SCATTER") != "" else 0.4
static var LOBE_DEG := float(OS.get_environment("AO_SHADE_LOBE")) if OS.get_environment("AO_SHADE_LOBE") != "" else 14.0
var light: DirectionalLight3D
var _vps: Array = []
var _cam: Camera3D
var _n := 0
var vp_now := Projection.IDENTITY; var o_now := Vector4.ZERO; var t_now := Vector4.ZERO; var a_now := Vector4.ZERO   # what the shaders got this frame (the shafts' pass reads the map too)
static var DUMP := OS.get_environment("AO_SHADE_DUMP")   # debug: saves the map read this frame every 40 frames

static func declare_globals() -> void:
	if Engine.has_meta("mover_shade_globals"): return
	var rs := RenderingServer
	rs.global_shader_parameter_add("water_shade_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_shade_vp", rs.GLOBAL_VAR_TYPE_MAT4, Projection.IDENTITY)
	rs.global_shader_parameter_add("water_shade_o", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)   # camera origin, on
	rs.global_shader_parameter_add("water_shade_t", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)   # beam direction, scattered share
	rs.global_shader_parameter_add("water_shade_a", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)   # tan half narrow, tan half wide, 1 / SIZE_M, texel m
	Engine.set_meta("mover_shade_globals", true)

func _init(l: DirectionalLight3D = null) -> void:
	name = "MoverShade"
	light = l
	declare_globals()
	# The movers' own materials don't bind water_shade_tex (look/creature_light defines MS_NO_SHADE): a map can't be sampled by
	# what is drawn into it. The camera gets an empty Compositor and a flat environment, as SeaMirror's: without them the world's
	# compositor effects ran in this view too and broke the main view's ("Uniforms were never supplied for set (3)", no water).
	var vp := SubViewport.new()
	vp.size = Vector2i(RES, RES); vp.use_hdr_2d = true; vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_DISABLED; vp.positional_shadow_atlas_size = 0
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; vp.use_taa = false
	_cam = Camera3D.new(); _cam.projection = Camera3D.PROJECTION_ORTHOGONAL; _cam.size = SIZE_M
	_cam.near = 0.05; _cam.far = 2.0 * BACK_M
	var env := Environment.new()   # flat: no sky, no ambient, no GI (only the pass quad's depth read matters)
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_cam.environment = env
	_cam.compositor = Compositor.new()   # none of the world's compositor effects here (its AgX / underwater / AO passes keep per-view state)
	DepthOnlyEffect.on(_cam)             # only how far each thing stands is read: nothing is painted
	_cam.cull_mask = (1 << (SeaFloorMap.MOVER_LAYER - 1)) | (1 << (SHADE_LAYER - 1))
	vp.add_child(_cam); add_child(vp)
	var q := MeshInstance3D.new(); q.name = "ShadePass"
	var qm := QuadMesh.new(); qm.size = Vector2(2, 2); q.mesh = qm
	var mat := ShaderMaterial.new(); mat.shader = load("res://look/mover_shade_pass.gdshader"); q.material_override = mat
	q.layers = 1 << (SHADE_LAYER - 1); q.extra_cull_margin = 16384.0
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_cam.add_child(q)
	_vps = [vp]
	RenderingServer.global_shader_parameter_set("water_shade_tex", vp.get_texture())

func rd_tex() -> RID: return RenderingServer.texture_get_rd_texture(_vps[0].get_texture().get_rid())

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("water_shade_tex", _vps[0].get_texture())

func _process(_dt: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null or light == null:
		o_now = Vector4.ZERO; RenderingServer.global_shader_parameter_set("water_shade_o", o_now); return
	cam.cull_mask &= ~(1 << (SHADE_LAYER - 1))
	# movers cast here, not into Godot's one-lobe map (every 30 frames: schools and the girl add meshes as they load)
	if _n % 30 == 0:
		for m in get_tree().get_nodes_in_group(SeaFloorMap.MOVER_GROUP): _no_cast(m)
	var b := light.global_transform.basis.orthonormalized()
	var t := -b.z                               # the beam's direction of travel
	# centre on the eye, snapped to whole texels in the light's plane (no crawl as the eye moves)
	var tm := SIZE_M / float(RES)
	var lp := b.inverse() * cam.global_position
	lp.x = roundf(lp.x / tm) * tm; lp.y = roundf(lp.y / tm) * tm
	var c := b * lp - t * BACK_M
	_cam.global_transform = Transform3D(b, c)
	_n += 1
	vp_now = _cam.get_camera_projection() * Projection(_cam.global_transform.affine_inverse()); o_now = Vector4(c.x, c.y, c.z, 1.0); t_now = Vector4(t.x, t.y, t.z, SCATTER)
	RenderingServer.global_shader_parameter_set("water_shade_vp", vp_now)
	RenderingServer.global_shader_parameter_set("water_shade_o", o_now)
	RenderingServer.global_shader_parameter_set("water_shade_t", t_now)
	if DUMP != "" and _n % 40 == 0: _vps[0].get_texture().get_image().save_exr(DUMP.path_join("shade_%d.exr" % _n))
	var tan_d := tan(deg_to_rad(maxf(WorldRoot.sun_width(light), 0.1)) * 0.5)
	var tan_s := tan(deg_to_rad(LOBE_DEG) * 0.5)
	a_now = Vector4(tan_d, tan_s, 1.0 / SIZE_M, tm); RenderingServer.global_shader_parameter_set("water_shade_a", a_now)

## What casts into Godot's own map all the same: big on the screen and small in the world, a fish at arm's length (4 cm across, seen along the beam) is a pixel of this map, and its shadow came and went as it leaned. Its owner
## keeps it out of this map.
const OWN_CAST := &"casts_itself"

static func _no_cast(n: Node) -> void:
	if n.has_meta(OWN_CAST): return
	if n is GeometryInstance3D:
		# a copy that is there for its shadow alone has nothing left to do. Only turned to "casts none" it would be drawn, in every camera: until 23 Dec 2026
		# each fish within 25 m swam with its coarsest level drawn over it
		if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: (n as GeometryInstance3D).visible = false
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch in n.get_children(): _no_cast(ch)
