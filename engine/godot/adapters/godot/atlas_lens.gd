## What Atlas sees, for the left screen in the sub 0.1.0 (thread "Design and build the ships", 26 Dec 2026; Gary: "Atlas is its eyes if you read thalassa").
## Prior work: Thalassa v20.19 src/style/kora-feed.js, a real picture of the world from the companion's own lens, 256 x 160, every second frame. Kept: his lens, his gaze, small. Changed: it is drawn
## only while he looks at something and somebody sits before the screen, a few times a second, through a long lens that ends where the water does; its light is the world's without cast shadows
## (a sun of its own on a layer of its own, as the water's mirror has), so it costs a small part of the eye's own picture. Measured: tests/test_atlas_lens.gd
##   lens.step(dt, eye (Transform3D, -z = his gaze) or null, at (the point he looks at) or null)      lens.k = 0 the map .. 1 his picture      lens.picture() = its texture
class_name AtlasLens
extends Node

const SIZE := Vector2i(352, 204); const EVERY := 6      # pixels: the screen's own shape; ticks between two pictures: ten a second. The picture begins 0.3 m before the middle of his eye: nearer there are only his own eyelids
const FAR := 45.0; const WIDE := 56.0; const LONG := 30.0      # m; degrees across, and when he looks closer
const STAYS := 1.2; const COMES := 0.45; const SHOWS := 6.0; const RESTS := 7.0      # s it stays when he has turned away, s it takes to open; s at most, and s the map has the screen then
const SUN_LAYER := 12      # only this camera sees its sun

var k := 0.0; var drawn := 0      # how much of the screen is his; pictures drawn so far
var _vp: SubViewport; var _cam: Camera3D; var _sun: DirectionalLight3D; var _world = null; var _keep := 0.0; var _open := 0.0; var _rest := 0.0; var _n := 0; var _fov := WIDE

func setup(world_root) -> void:
	name = "AtlasLens"; _world = world_root; _vp = SubViewport.new(); _vp.size = SIZE; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; _vp.positional_shadow_atlas_size = 0
	_vp.msaa_3d = Viewport.MSAA_2X; _vp.mesh_lod_threshold = 3.0; _cam = Camera3D.new(); _cam.near = 0.30; _cam.far = FAR; _cam.keep_aspect = Camera3D.KEEP_WIDTH; _vp.add_child(_cam); add_child(_vp)
	_sun = DirectionalLight3D.new(); _sun.name = "LensSun"; _sun.shadow_enabled = false; _sun.light_bake_mode = Light3D.BAKE_DISABLED; _sun.layers = 1 << (SUN_LAYER - 1); _sun.visible = false; add_child(_sun)

func picture() -> Texture2D: return _vp.get_texture()

## busy: the map is needed now (rock is near, the sonar is out), so he waits
func step(dt: float, eye, at, busy := false) -> void:
	_rest = maxf(_rest - dt, 0.0); _keep = STAYS if eye != null and at != null and _rest <= 0.0 else maxf(_keep - dt, 0.0)
	if busy or _open > SHOWS: _keep = 0.0; _rest = maxf(_rest, RESTS)
	k = move_toward(k, 1.0 if eye != null and _keep > 0.0 else 0.0, dt / COMES); _n = 0 if k <= 0.0 else _n + 1
	if k <= 0.0 or eye == null: _off(); return
	_open += dt; _fov += ((LONG if at != null else WIDE) - _fov) * (1.0 - exp(-1.2 * dt))      # he looks closer, slowly
	if (_n - 1) % EVERY != 0: return
	_cam.global_transform = (eye as Transform3D).orthonormalized(); _cam.fov = _fov; _light(); _vp.render_target_update_mode = SubViewport.UPDATE_ONCE; drawn += 1

func _off() -> void:
	if _sun.visible: _sun.visible = false; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_fov = WIDE; _open = 0.0

func _light() -> void:
	var sun: DirectionalLight3D = _world.light; var main := get_viewport().get_camera_3d()
	if main == null or sun == null: return
	if _cam.attributes == null: _cam.attributes = main.attributes; _cam.compositor = Compositor.new(); _cam.compositor.compositor_effects = [_world.agx_fx]
	if sun.layers & 1: sun.layers = 1 << (SeaMirror.SUN_LAYER - 1)      # (the sea's mirror has moved it there, where there is one)
	main.cull_mask &= ~(1 << (SUN_LAYER - 1)); _cam.cull_mask = main.cull_mask & ~sun.layers | (1 << (SUN_LAYER - 1))
	for q in ["global_transform", "light_color", "light_energy", "light_intensity_lux", "light_angular_distance", "light_specular", "sky_mode"]: _sun.set(q, sun.get(q))
	_sun.visible = true
