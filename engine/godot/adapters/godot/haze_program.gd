## Which of the haze's programs is drawn (look/underwater_view.gdshader; 28 Dec 2026, 60 fps thread). The view covers the whole screen, and more than a quarter of its program was for what is seldom there:
## the waterline on the lens, the ship's glass ball that bends what lies behind it, the unified water of the deep, the light grid of a place with roofs. What a program holds costs on the Mac even where it never runs. So there are four:
##   WHOLE    all of it: near the surface, or the ball is in the picture and the eye outside it
##   BELOW    the eye further under the still level than the waterline reaches, no ball in the picture
##   SHALLOW  that, and over the depth where the unified water begins (WorldRoot.light_neutral_z): the Canyons' upper water
##   OPEN     that, in a place without a light grid of its own (PlaceLight.on): the garden, the lagoon
##   BALL     OPEN with the ship's glass ball in the picture: 3,393 instructions on the M1, the whole one 4,841, OPEN 3,035
## Each draws exactly what the whole one draws there. All are drawn once while the place loads, so none is built in the middle of a swim. AO_HAZE_PROGRAMS=0 = always the whole one.
## A second eye that sees the same quad (Atlas's display) must agree, else the whole one. A test's own shader is left alone. Test: tests/test_haze_programs.gd
class_name HazeProgram
extends RefCounted

enum {WHOLE, BELOW, SHALLOW, OPEN, BALL}
const FILE := "res://look/underwater_view.gdshader"
const DEFINES := ["", "#define HAZE_BELOW\n", "#define HAZE_BELOW\n#define HAZE_SHALLOW\n", "#define HAZE_BELOW\n#define HAZE_SHALLOW\n#define PLACE_OPEN\n", "#define HAZE_BELOW\n#define HAZE_SHALLOW\n#define PLACE_OPEN\n#define HAZE_BALL\n"]
const EASE := 0.3            # m further on before a shorter one is taken: a bobbing eye does not switch to and fro
const BALL_ROOM := 0.5       # m round the ball: it may still move before the picture is drawn
static var ON := OS.get_environment("AO_HAZE_PROGRAMS") != "0"
static var WARM := true      # each is drawn once as the place loads
static var ball := Vector4.ZERO      # what the shaders know as ship_lens (VesselRig)
static var wave := 0.0               # m the wave at the eye stands over the still level (WorldRoot.set_eye_wave)
static var _programs := {}
var now := WHOLE
static var held := -1      # a test's: this one and no other
var _mat: ShaderMaterial; var _drawn := 0

static func program(which: int) -> Shader:
	if not _programs.has(WHOLE): _programs[WHOLE] = load(FILE)      # (kept: once a short one was worn nobody held the whole one, Godot let it go, and the next time it was needed it was read and built anew: 80 ms in mid-swim, 28 Dec 2026)
	if not _programs.has(which):
		var sh := Shader.new(); sh.code = (load(FILE) as Shader).code.replace("shader_type spatial;", "shader_type spatial;\n" + DEFINES[which])
		sh.set_meta("made_from", FILE); _programs[which] = sh
	return _programs[which]

func start(mat: ShaderMaterial) -> void: _mat = mat; now = WHOLE; _drawn = 0

## before each picture is drawn, when all that moves has moved
func pick(world: WorldRoot, eye: Camera3D) -> void:
	if eye == null or _mat == null or _mat.shader != program(now): return
	var want := _wanted(world, eye)
	if AtlasLens.looks != null and want != WHOLE: want = both(want, _wanted(world, AtlasLens.looks))
	if WARM and FirstPicture.resting: want = FirstPicture.rests % DEFINES.size(); world.under_quad.visible = true      # (a picture of the loading: it builds the program, the eye's own first ones its last touch)
	elif WARM and _drawn < DEFINES.size(): want = _drawn; _drawn += 1; world.under_quad.visible = true
	if not ON: want = WHOLE
	if held >= 0: want = held
	if want == now: return
	now = want; _mat.shader = program(now)

func _wanted(world: WorldRoot, eye: Camera3D) -> int:
	var under := world.water.level - eye.global_position.y; var ease := EASE if now == WHOLE else 0.0
	if under < 2.0 * WaterlineEffect.hs + 1.0 + ease: return WHOLE
	if float(_mat.get_shader_parameter("god_k")) > 1.5: return WHOLE      # (a check that shows the shafts' sum)
	var over := over_the_deep(under, now >= SHALLOW)
	if _ball_seen(eye): return BALL if over and not PlaceLight.on else WHOLE
	if not over: return BELOW
	return SHALLOW if PlaceLight.on else OPEN

## the shortest that serves two eyes
static func both(a: int, b: int) -> int:
	if a == b: return a
	if maxi(a, b) == BALL: return BALL if mini(a, b) == OPEN else WHOLE
	return mini(a, b)

## is this eye, so many m under the still level, over the depth where the unified water begins? was: what was said before
static func over_the_deep(under: float, was: bool) -> bool:
	return WorldRoot.WATER_UNIFIED == 0.0 or WorldRoot.WATER_UNIFIED <= 1.5 and under + maxf(wave, 0.0) + (0.0 if was else EASE) < WorldRoot.light_neutral_z

## the same two questions for the sea seen from below (SeaSurface): over the deep, in a place without a light grid, for every eye that looks
static func open_water(level: float, eye: Camera3D, was: bool) -> bool:
	if held >= 0: return held >= OPEN
	return ON and not PlaceLight.on and [eye, AtlasLens.looks].all(func(e) -> bool: return e == null or over_the_deep(level - e.global_position.y, was))

## the ball bends the picture only for an eye outside it, and only where it stands
static func _ball_seen(eye: Camera3D) -> bool:
	if ball.w <= 0.0: return false
	var at := Vector3(ball.x, ball.y, ball.z)
	if eye.global_position.distance_to(at) < ball.w - BALL_ROOM: return false
	return eye.get_frustum().all(func(p: Plane) -> bool: return p.distance_to(at) < ball.w + BALL_ROOM)      # (its planes look outwards)
