## Sea mirror 0.2.0 (adapters/godot; water and light thread, 22 Dec 2026; 0.1.0: look thread, 14 Dec): what the underside of the sea mirrors.
## Past the critical angle the underside is a mirror of the water below it. The floor map's mirror (SeaFloorMap + look/sea_under: a march over a
## height map seen from above) knows no fish and no girl, guesses the flanks of rocks and gives them the colour of their tops. A planar reflection
## is how the real thing is built: a camera at the eye mirrored in the still level sees the underwater world from above, what swims in it too.
## look/sea_under follows each ripple's own ray into that picture (0.1.0 shifted the picture by the ripple's tilt: streaks and dark steps).
## One capture at a fraction of the screen (RES_K), drawn every EVERY frames: the light (exposure x 1, the world's shaders, as SeaFloorMap), with
## the water path from the level to what the mirror sees in alpha (sea_mirror_effect.gd). Between captures the picture stays, with its own matrix:
## the surface looks it up by places in the world, so it stays right while the eye turns.
## What rises above the still level is laid flat on it in the world shaders, known by MIRROR_LAYER (PORT_VIEW in look/port_view.gdshaderinc).
## On by default since 22 Dec 2026 (Gary: "do they reflect what's underneath"); AO_MIRROR_PLANAR=0 = the floor map's mirror as before. Its cost: CHANGELOG.
## Shader globals: water_mirror_tex (sampler2D), water_mirror_way (sampler2D: the water path of its blurred copies), water_mirror_vp (mat4: world -> mirror clip), water_mirror_eye (vec3: the mirrored eye), water_mirror_on, water_mirror_fp (m).
class_name SeaMirror
extends Node3D

const MIRROR_LAYER := 20        # only the mirror camera sees this layer (the world shaders clip above the level for it, and its own sun stands on it): any other camera leaves it out
static var RES_K := 0.25             # capture size / main viewport size (per axis)
const SUN_LAYER := 18           # the world's sun stands on this layer, which the mirror camera does not see: the mirror has a sun of its own
const SHADE_M := 30.0           # ... whose shadow is one picture over this far, not the main view's four over 60 m
const DEEP_M := 20.0            # m: from here down the way up and back (over 60 m of water) leaves nothing of the image; it goes out over the last 5 m
const WIDER := 1.2              # the mirror sees this much more than the screen: a ripple turns rays past its edge
static var ON := OS.get_environment("AO_MIRROR_PLANAR") != "0"
static var EVERY := maxi(int(OS.get_environment("AO_MIRROR_EVERY")), 1) if OS.get_environment("AO_MIRROR_EVERY") != "" else 2
## The image is a quarter of the screen each way and the ripples break it up, so it needs far less than the eye's view (Mac, 23 Dec 2026: it drew 2.4 M
## triangles into 0.3 M pixels, some 15 ms of the key view's 72). LIGHT: meshes may be off by LOD_PX of the image's own pixels, the reef's corals come
## two levels coarser (ReefCell.MIRROR_DOWN), the fish simpler still (SchoolNode._maps), the seagrass thinned as if twice as far off (GrassField.set_mirror), and nothing is drawn beyond FAR_M, where the water hides it. AO_MIRROR_LIGHT=0 = as on 22 Dec.
static var LIGHT := OS.get_environment("AO_MIRROR_LIGHT") != "0"
static var SAND_FP := 0.09      # m: with LIGHT the ground is painted in its far look, without ripples, bits and grains (look/ground_surface.gdshader); 0 = in full
static var LOD_PX := 3.0
static var FAR_M := 40.0
static var shown := false        # the picture is there this frame (water_mirror_on over .5): SeaSurface picks the underside's program by it
static var rough := false        # a storm's sea is on (WhiteWater.join): its waves break every image, nothing is drawn for it
static var SHOW := true          # false: built but not drawn (pairs in one run, tools/water_levers.gd "planar")
var _vp: SubViewport
var _cam: Camera3D
var _fx := SeaMirrorEffect.new()
var _n := 0
var sun: DirectionalLight3D      # the world's sun (WorldRoot)
var _own: DirectionalLight3D
static var OWN_SUN := OS.get_environment("AO_MIRROR_SUN") != "0"
static var DUMP := OS.get_environment("AO_MIRROR_DUMP")

static func declare_globals() -> void:
	if Engine.has_meta("sea_mirror_globals"): return
	var rs := RenderingServer
	rs.global_shader_parameter_add("water_mirror_tex", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_mirror_soft", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_mirror_way", rs.GLOBAL_VAR_TYPE_SAMPLER2D, null)
	rs.global_shader_parameter_add("water_mirror_vp", rs.GLOBAL_VAR_TYPE_MAT4, Projection.IDENTITY)
	rs.global_shader_parameter_add("water_mirror_eye", rs.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO)
	rs.global_shader_parameter_add("water_mirror_on", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	rs.global_shader_parameter_add("water_mirror_fp", rs.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	Engine.set_meta("sea_mirror_globals", true)

static var _drew := -1000
## Does the mirror draw in this frame (whichever of us runs first in it)? What can wait a frame then waits: the maps of the sea floor and of the rock's shade
static func due() -> bool:
	var ago := Engine.get_process_frames() - _drew; return EVERY > 1 and (ago == 0 or ago == EVERY)

func _init(fm: SeaFloorMap = null) -> void:
	name = "SeaMirror"
	declare_globals()
	_vp = SubViewport.new(); _vp.size = Vector2i(64, 64); _vp.use_hdr_2d = true; _vp.transparent_bg = true
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_vp.msaa_3d = Viewport.MSAA_DISABLED; _vp.positional_shadow_atlas_size = 0
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED; _vp.use_taa = false
	_cam = Camera3D.new(); _cam.near = 0.05; _cam.far = 400.0
	if fm: _cam.environment = fm._env; _cam.attributes = fm._cams[0].attributes
	_cam.compositor = Compositor.new(); _cam.compositor.compositor_effects = [_fx]
	# what moves is in it: the girl, the fish. Not in it: the sea itself, the captures' own passes, her eye's things
	_cam.cull_mask = 0xFFFFF & ~(1 << (SeaFloorMap.SEA_LAYER - 1)) & ~(1 << (AtlasLens.SUN_LAYER - 1)) & ~(1 << (SeaFloorMap.HERS_LAYER - 1)) & ~(1 << (SeaFloorMap.PASS_LAYER - 1)) & ~(1 << (SeaFloorMap.EYE_LAYER - 1)) & ~(1 << (SUN_LAYER - 1)) \
		& ~(1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)) & ~(1 << (SeaFloorMap.FINE_PLANT_LAYER - 1)) & ~(1 << (MoverShade.SHADE_LAYER - 1)) & ~(1 << (SeaFloorMap.MAP_LAYER - 1)) | (1 << (MIRROR_LAYER - 1))      # nor the finer fish and the leaves that only the shade map needs
	_vp.add_child(_cam); add_child(_vp)

## The sun once a pixel for this picture too (SunScreenEffect), before its things are lit. Returns the picture's size, or 0 when it is not drawn this frame
func share_sun(fx: SunScreenEffect) -> Vector2i:
	var c := _cam.compositor; if not fx in c.compositor_effects: c.compositor_effects = [fx, _fx]
	return _vp.size if _vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS else Vector2i.ZERO

func _ready() -> void:
	RenderingServer.global_shader_parameter_set("water_mirror_tex", _fx.tex)
	RenderingServer.global_shader_parameter_set("water_mirror_soft", _fx.blur)
	RenderingServer.global_shader_parameter_set("water_mirror_way", _fx.way)

## The mirror's own sun: the world's, with a plain shadow. Drawn at a quarter of the screen and broken up by ripples, the image needs no more.
## While the world's sun shadows are kept (KeptShade) its own shadow is off with the sun's: the sun screen's pass runs for this picture too and reads the kept ones
func set_sun(l: DirectionalLight3D) -> void:
	sun = l
	if not OWN_SUN: sun.layers = 1 | (1 << (MIRROR_LAYER - 1)); return
	_own = DirectionalLight3D.new(); _own.name = "MirrorSun"; _own.shadow_enabled = true; _own.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_own.directional_shadow_max_distance = SHADE_M; _own.directional_shadow_pancake_size = sun.directional_shadow_pancake_size
	_own.light_bake_mode = Light3D.BAKE_DISABLED; _own.layers = 1 << (MIRROR_LAYER - 1); add_child(_own)
	sun.layers = 1 << (SUN_LAYER - 1)

static func _size(vp: Viewport) -> Vector2i:
	var win := vp.get_visible_rect().size; return Vector2i(maxi(int(win.x * RES_K), 32), maxi(int(win.y * RES_K), 32))
## Its pictures before the place is there (GameRoot._take_level)
func prepare(vp: Viewport) -> void: _vp.size = _size(vp); _fx.prepare(_vp.size)

func _process(_dt: float) -> void:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	var lvl := SeaSurface.level
	# the main camera must not see MIRROR_LAYER: the clip in the world shaders is for the mirror camera only, and so is the mirror's sun
	if cam: cam.cull_mask &= ~(1 << (MIRROR_LAYER - 1)); SeaFloorMap.hide_from(cam)
	var deep := lvl - cam.global_position.y if cam else 0.0
	# not from the air, not where no ray of the picture meets the surface (looking down at the sand), and not from so deep that the water hides the image
	if cam == null or not SHOW or rough or not is_finite(lvl) or deep < 0.0 or deep > DEEP_M or (deep > 1.0 and SeaSurface.out_of_view(cam, lvl, 0.8)):
		RenderingServer.global_shader_parameter_set("water_mirror_on", 0.0); shown = false
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; _n = 0
		if _own: _own.visible = false
		return
	_n += 1
	if (_n - 1) % EVERY != 0: _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; return
	var sz := _size(vp)
	if _vp.size != sz: _vp.size = sz
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; _drew = Engine.get_process_frames()
	_vp.mesh_lod_threshold = LOD_PX if LIGHT else 1.0; _cam.far = FAR_M if LIGHT else 400.0
	var t := cam.global_transform
	var p := t.origin; p.y = 2.0 * lvl - p.y
	var f := -t.basis.z; f.y = -f.y
	var u := t.basis.y; u.y = -u.y
	_cam.global_transform = Transform3D(Basis.looking_at(f, u), p)
	_cam.keep_aspect = cam.keep_aspect; _cam.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * WIDER))
	_fx.level = lvl
	if _own: for k in ["global_transform", "light_color", "light_energy", "light_intensity_lux", "light_angular_distance", "shadow_opacity", "light_specular", "directional_shadow_pancake_size", "shadow_enabled", "visible"]: _own.set(k, sun.get(k))
	RenderingServer.global_shader_parameter_set("water_mirror_vp", _cam.get_camera_projection() * Projection(_cam.global_transform.affine_inverse()))
	RenderingServer.global_shader_parameter_set("water_mirror_eye", p)
	RenderingServer.global_shader_parameter_set("water_mirror_fp", SAND_FP if LIGHT else 0.0)
	RenderingServer.global_shader_parameter_set("water_mirror_on", clampf((DEEP_M - deep) / 5.0, 0.51, 1.0)); shown = true      # over .5 = on; how much of the image shows
	if DUMP != "" and _n % 60 == 1: _vp.get_texture().get_image().save_exr(DUMP.path_join("mirror_%d.exr" % _n))   # debug: AO_MIRROR_DUMP=<dir>
