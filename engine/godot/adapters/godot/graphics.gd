## Graphics 0.2.0 (60 fps thread, 25 Dec 2026): how the player's picture is drawn, for every level: the preset (Options, saved in user://settings.cfg), the share of the
## screen's pixels the world is drawn at, and what enlarges it. It stood in the test level alone, so the places built from a record (KitPlay: calm garden, Canyons, coral
## trees) were drawn at every pixel of the Mac's screen, 5.7 times as many as Gary picked, and with no smoothing of edges.
##   quality      0.42 of each side of the screen (Gary, 14 Dec), FSR 2 with SMAA (24 Dec), four sun shadow cascades, held at a steady 30;
##                enlarged to 1440 lines, which the window then stretches over the screen (Gary, 25 Dec): the same pixels drawn, 72 % of the enlarger's and the screen passes' work
##   performance  1080 lines in the screen's own shape, half of each side, the same enlarger, two cascades, held at 60
## A screen that is not Retina (the cloud) draws every pixel, as before. AO_PRESET, AO_SCALE, AO_UPSCALER, AO_FULL_RES=1, AO_UNCAPPED=1, AO_SHADOW_SPLITS override; AO_QUALITY_LINES=0 (or AO_SCALE) = Quality
## enlarged to every pixel of the screen, as before; AO_FINE_SCREEN=1 = the cloud's screen stands for a Retina one.
class_name Graphics
extends RefCounted

const PRESETS := ["quality", "performance"]
const SETTINGS := "user://settings.cfg"
const CORAL_DETAIL := 0.76       # Performance draws 540 lines where Quality draws 712: its corals change to a coarser level that much sooner. AO_CORAL_DETAIL=0 = as in Quality
const QUALITY_SCALE := 0.42      # Style choices "Quality preset: how many pixels the game draws"
const QUALITY_LINES := 1440      # Gary's pick B, 25 Dec (plans/perf/cloud_dec25/size_now_and_smaller.jpg)
static var _window_lines := 0    # the window's lines where Quality is enlarged to fewer; 0 = to all of them

static func wanted() -> String:
	var e := OS.get_environment("AO_PRESET")
	if e in PRESETS: return e
	if OS.get_environment("AO_UNCAPPED") == "1" or OS.get_environment("AO_BENCH") == "1": return "quality"   # benches: never a saved pick
	var cf := ConfigFile.new()
	var v: String = cf.get_value("graphics", "preset", "quality") if cf.load(SETTINGS) == OK else "quality"
	return v if v in PRESETS else "quality"

static func save(preset: String) -> void:
	var cf := ConfigFile.new(); cf.load(SETTINGS)
	cf.set_value("graphics", "preset", preset); cf.save(SETTINGS)

## Does this screen draw at a share of its pixels?
static func fine_screen() -> bool: return (DisplayServer.screen_get_scale() >= 1.99 or OS.get_environment("AO_FINE_SCREEN") == "1") and OS.get_environment("AO_FULL_RES") != "1"

static func scale_of(preset: String) -> float:
	if OS.get_environment("AO_SCALE") != "": return clampf(float(OS.get_environment("AO_SCALE")), 0.25, 1.0)
	if preset != "quality": return 0.5
	return QUALITY_SCALE * _window_lines / QUALITY_LINES if _window_lines > 0 else QUALITY_SCALE      # of the window's lines in both cases

## The lines Quality is enlarged to in a window of so many; 0 = all of them (a small window, a screen that draws every pixel, a bench that names its own share)
static func quality_lines(window: int) -> int:
	if not fine_screen() or OS.get_environment("AO_SCALE") != "" or OS.get_environment("AO_QUALITY_LINES") == "0": return 0
	return QUALITY_LINES if window > QUALITY_LINES else 0

## A whole level at once, for whoever has no switches of its own (KitPlay). The test level does the same piece by piece, through its switches.
static func apply(vp: Viewport, sun: DirectionalLight3D, preset: String) -> void:
	picture(vp, preset); cascades(sun, preset); hold(preset)
	print("GRAPHICS %s: drawn at %.3f of %s, enlarged by mode %d" % [preset, vp.scaling_3d_scale, str(vp.get_visible_rect().size), vp.scaling_3d_mode])

## How large it draws and how it enlarges that, alone: asked for before the place is built, so that what has the screen's size has it from the start (KitPlay, GameRoot._take_level)
static func picture(vp: Viewport, preset: String) -> void:
	canvas(vp.get_window(), preset)
	if fine_screen() or OS.get_environment("AO_SCALE") != "": enlarge(vp, scale_of(preset))

## The size Godot draws the 3D at (its renderer_viewport: whole pixels, cut off)
static func drawn(vp: Viewport) -> Vector2i: return Vector2i(vp.get_visible_rect().size * vp.scaling_3d_scale)

## The size of the finished picture: Performance 1080 lines in the window's shape, Quality 1440 on a finer screen. Comes before scale_of.
static func canvas(win: Window, preset: String) -> void:
	ReefCell.detail = CORAL_DETAIL if preset == "performance" and OS.get_environment("AO_CORAL_DETAIL") != "0" else 1.0
	if OS.get_environment("AO_CORAL_BIG") == "": ReefCell.big_near = ReefCell.BIG_NEAR / ReefCell.detail
	var lines := 1080 if preset == "performance" else quality_lines(win.size.y)
	_window_lines = win.size.y if preset == "quality" and lines > 0 else 0
	picture_lines(win, lines)

## A picture of so many lines in the window's shape, stretched over it; 0 = the window's own
static func picture_lines(win: Window, lines: int) -> void:
	if lines <= 0: win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED; return
	var ws := Vector2(win.size); var asp := ws.x / ws.y if ws.y > 0.0 else 16.0 / 10.0
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.content_scale_size = Vector2i(int(round(lines * asp / 2.0)) * 2, lines)

## Sun shadow cascades: Performance 2, Quality 4 (Gary's pick, 4 Dec: same-camera pictures matched, plans/perf/cascades/)
static func cascades(sun: DirectionalLight3D, preset: String) -> void:
	if sun == null or OS.get_environment("AO_SHADOW_SPLITS") != "": return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if preset == "performance" else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS

static func hold(preset: String) -> void:
	if OS.get_environment("AO_UNCAPPED") == "1": return
	Engine.max_fps = 60 if preset == "performance" else 30
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

## Drawn at `share` of each side and enlarged. A spatial upscaler brings TAA with it, so thin edges (grass) stay anti-aliased; FSR 2 smooths over time itself, and
## SMAA after it takes the small steps it leaves on near edges that move fast (no cost on the Mac, 24 Dec).
static func enlarge(vp: Viewport, share: float) -> void:
	var m := upscaler(); vp.scaling_3d_mode = m; vp.scaling_3d_scale = share; vp.use_taa = needs_taa(m)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if needs_smaa(m) else Viewport.SCREEN_SPACE_AA_DISABLED
	mesh_detail(vp)

## Mesh detail follows the pixels the game really draws (60 fps thread, 22 Dec). Godot picks a mesh's level so its error stays under
## mesh_lod_threshold pixels of the WINDOW (renderer_viewport.cpp: threshold / size.width), also when the 3D is drawn at a fraction of it:
## at Quality's 0.42 every rock, coral and shadow was drawn 2.4 times finer than one drawn pixel. The threshold is now one drawn pixel.
static func mesh_detail(vp: Viewport, on := true) -> void:
	vp.mesh_lod_threshold = 1.0 / clampf(vp.scaling_3d_scale, 0.25, 1.0) if on else 1.0

## AO_UPSCALER = fsr | fsr2 | metalfx | metalfx_temporal picks one; by default AMD FSR 2 with SMAA
## (Gary's pick, 24 Dec, thread "Make the moving picture clean"); fsr = FSR 1 with Godot's TAA, his pick of 28 Nov.
static func upscaler() -> int:
	# Filmed on his Mac while swimming, 0.42 of 2704 x 1696 (plans/look/clean_picture_dec24/RANKED.md), FSR 1 + TAA / FSR 2 + SMAA:
	# difference from the full picture 5.7 / 4.6, flicker 1.36 / 0.42, +4 ms a frame. MetalFX temporal is as near, but draws fine
	# stripes in the water overhead. FSR 2 lost on 28 Nov and 14 Dec through a fault of ours: AgxEffect told it never to smooth.
	var m := upscaler_of(OS.get_environment("AO_UPSCALER"))
	return m if m >= 0 else Viewport.SCALING_3D_MODE_FSR2

## One of those names as Godot's mode; -1 = no such name, or a MetalFX this machine has not got.
static func upscaler_of(what: String) -> int:
	var rd := RenderingServer.get_rendering_device()
	match what:
		"fsr": return Viewport.SCALING_3D_MODE_FSR
		"fsr2": return Viewport.SCALING_3D_MODE_FSR2
		"metalfx": return Viewport.SCALING_3D_MODE_METALFX_SPATIAL if rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL) else -1
		"metalfx_temporal": return Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if rd != null and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL) else -1
	return -1

## A spatial upscaler does no anti-aliasing of its own: TAA goes with it
static func needs_taa(mode: int) -> bool:
	if OS.get_environment("AO_TAA") == "0": return false      # a still in the cloud: with it every program is built once more "with motion" and the garden takes 50 GB
	return mode == Viewport.SCALING_3D_MODE_FSR or mode == Viewport.SCALING_3D_MODE_METALFX_SPATIAL or mode == Viewport.SCALING_3D_MODE_BILINEAR

static func needs_smaa(mode: int) -> bool:
	return mode == Viewport.SCALING_3D_MODE_FSR2
