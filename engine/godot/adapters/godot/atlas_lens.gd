## What Atlas sees, for the left screen in the sub 0.1.0 (thread "Design and build the ships", 26 Dec 2026; Gary: "Atlas is its eyes if you read thalassa").
## Prior work: Thalassa v20.19 src/style/kora-feed.js, a real picture of the world from the companion's own lens, 256 x 160, every second frame. Kept: his lens, his gaze, small. Changed: it is drawn
## only while he looks at something and somebody sits before the screen, a few times a second, through a long lens; its light is the world's without cast shadows
## (a sun of its own on a layer of its own, as the water's mirror has), so it costs a small part of the eye's own picture. Measured: tests/test_atlas_lens.gd
##   lens.step(dt, eye (Transform3D, -z = his gaze) or null, at (the point he looks at) or null)      lens.k = 0 the map .. 1 his picture      lens.picture() = its texture
class_name AtlasLens
extends Node

const SIZE := Vector2i(352, 204); const EVERY := 6      # pixels: the screen's own shape; ticks between two pictures: ten a second. The picture begins 0.3 m before the middle of his eye: nearer there are only his own eyelids
const FAR := 400.0; const WIDE := 56.0; const LONG := 30.0      # m, as hers: nearer, and the water's surface ends in a hard line at the horizon; degrees across, and when he looks closer
const STAYS := 1.2; const COMES := 0.45; const SHOWS := 6.0; const RESTS := 7.0      # s it stays when he has turned away, s it takes to open; s at most, and s the map has the screen then
const SUN_LAYER := 12      # only this camera sees its sun: not the eye's, the mirror's or the floor map's (else all they see is lit twice while his picture is up)

static var looks: Camera3D = null      # his eye while his picture is drawn: it sees the same water quad as hers (HazeProgram)
var k := 0.0; var drawn := 0      # how much of the screen is his; pictures drawn so far
var _vp: SubViewport; var _cam: Camera3D; var _sun: DirectionalLight3D; var _world = null; var _keep := 0.0; var _open := 0.0; var _rest := 0.0; var _n := 0; var _fov := WIDE

func setup(world_root) -> void:
	name = "AtlasLens"; _world = world_root; _vp = SubViewport.new(); _vp.size = SIZE; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED; _vp.positional_shadow_atlas_size = 0
	_vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; _vp.mesh_lod_threshold = 3.0      # (no msaa_3d: with it most of what he sees was not drawn at all, only the water before it; cloud Vulkan, 26 Dec)
	_cam = Camera3D.new(); _vp.add_child(_cam); add_child(_vp)
	_sun = DirectionalLight3D.new(); _sun.name = "LensSun"; _sun.shadow_enabled = false; _sun.light_bake_mode = Light3D.BAKE_DISABLED; _sun.layers = 1 << (SUN_LAYER - 1); _sun.visible = false; add_child(_sun)

func picture() -> Texture2D: return _vp.get_texture()

## busy: the map is needed now (rock is near, the sonar is out), so he waits
const AIMED := 0.17             # rad: the picture comes up once he truly looks at it; while he turns on to the next thing it stays and one sees him pan
func step(dt: float, eye, at, busy := false) -> void:
	var aimed: bool = eye != null and at != null and (-(eye as Transform3D).basis.z).angle_to((at as Vector3) - (eye as Transform3D).origin) < AIMED
	_rest = maxf(_rest - dt, 0.0); _keep = STAYS if aimed and _rest <= 0.0 else maxf(_keep - dt, 0.0)
	if busy or _open > SHOWS: _keep = 0.0; _rest = maxf(_rest, RESTS)
	k = move_toward(k, 1.0 if eye != null and _keep > 0.0 else 0.0, dt / COMES); _n = 0 if k <= 0.0 else _n + 1
	if k <= 0.0 or eye == null: _off(); return
	_open += dt; _fov += ((LONG if at != null else WIDE) - _fov) * (1.0 - exp(-1.2 * dt))      # he looks closer, slowly
	if (_n - 1) % EVERY != 0: return
	looks = _cam; _cam.global_transform = (eye as Transform3D).orthonormalized(); _light(); _angle(_fov); _vp.render_target_update_mode = SubViewport.UPDATE_ONCE; drawn += 1

## For a display of its own: feed = Atlas.feed(); in_view = false while the display itself is outside her picture. Then no picture is drawn, and the last one stands.
## 8 a second at most, never in two pictures of hers one after the other (limits of the speed thread, 28 Dec 2026: 3 ms a picture, 25 ms a second, half a million triangles).
const SHAPE := Vector2i(330, 204); const RATE := 7.5
var _since := 1.0; var _frame := -9
func show_feed(dt: float, feed: Dictionary, in_view := true) -> void:
	k = feed.lit; _since += dt
	if _vp.size != SHAPE: _vp.size = SHAPE
	if not feed.live or not in_view:
		at = Vector3.INF; for e in _reefs: e.shut()
		if _sun.visible and _since > 0.1: _off()
		return
	if _since < 1.0 / RATE - 0.001 or Engine.get_process_frames() - _frame < 2: return
	_since = 0.0; _frame = Engine.get_process_frames(); _cam.global_transform = (feed.eye as Transform3D).orthonormalized(); _light(); _angle(feed.wide, SHAPE); _reef(feed.wide); _vp.render_target_update_mode = SubViewport.UPDATE_ONCE; drawn += 1

## What stands round him is chosen for him: the reef's corals for his place, the sand in pieces (SandTiles reads `at`), no spray.
static var at := Vector3.INF
var _reefs: Array[ReefSecondEye] = []; var _looked := 0.0
func _reef(wide: float) -> void:
	at = _cam.global_position; _cam.cull_mask &= ~(1 << (SeaFloorMap.HERS_LAYER - 1)); _vp.mesh_lod_threshold = LOD
	if _looked == 0.0 or Time.get_ticks_msec() - _looked > 5000.0:      # (cells come and go with the places)
		_looked = Time.get_ticks_msec(); _reefs = _reefs.filter(func(e): return is_instance_valid(e.cell)); var had := _reefs.map(func(e): return e.cell)
		for c: ReefCell in get_tree().root.find_children("*", "ReefCell", true, false): if not c in had: _reefs.append(ReefSecondEye.new(c))
	var h := tan(deg_to_rad(wide) * 0.5); for e in _reefs: e.look(_cam.global_transform, h * SHAPE.y / SHAPE.x, h, SHAPE.y)
static var LOD := 5.0           # pixels a mesh with levels of its own may be off (28 Dec, the garden drawn at 1.5, 3 and 5: no difference to be seen, 438, 379 and 289 thousand triangles)

func _exit_tree() -> void: at = Vector3.INF; for e in _reefs: e.shut()
func _off() -> void:
	if looks == _cam: looks = null
	if _sun.visible: _sun.visible = false; _vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_fov = WIDE; _open = 0.0

## A camera's physical exposure also owns its angle and its near and far ends, and overrides the camera's own: so his exposure is a copy of the eye's, never the same object (else he saw through
## her wide lens from 2 cm on). `wide` = degrees across; Godot takes the angle from top to bottom from a film 24 mm high.
const NEAR := 0.30
var _own: CameraAttributesPhysical = null
func _angle(wide: float, shape := SIZE) -> void:
	if _own == null: return
	_own.frustum_focal_length = 12.0 / (tan(deg_to_rad(wide) * 0.5) * shape.y / shape.x); _own.frustum_near = NEAR; _own.frustum_far = FAR; WorldRoot.no_dof(_own)

func _light() -> void:
	var sun: DirectionalLight3D = _world.light; var main := get_viewport().get_camera_3d()
	if main == null or sun == null: return
	if _own == null: _own = main.attributes.duplicate(); _cam.attributes = _own; _cam.compositor = Compositor.new(); _cam.compositor.compositor_effects = [_world.agx_fx]
	for q in ["exposure_aperture", "exposure_shutter_speed", "exposure_sensitivity", "exposure_multiplier"]: _own.set(q, main.attributes.get(q))
	if sun.layers & 1: sun.layers = 1 << (SeaMirror.SUN_LAYER - 1)      # (the sea's mirror has moved it there, where there is one)
	main.cull_mask &= ~(1 << (SUN_LAYER - 1)); _cam.cull_mask = main.cull_mask & ~sun.layers | (1 << (SUN_LAYER - 1))
	for q in ["global_transform", "light_color", "light_energy", "light_intensity_lux", "light_angular_distance", "light_specular", "sky_mode"]: _sun.set(q, sun.get(q))
	_sun.visible = true
