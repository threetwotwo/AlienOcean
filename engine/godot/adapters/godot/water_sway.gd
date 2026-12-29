## Water sway 0.4.0 (lagoon surfaces thread, 22 Dec 2026): writes the water's own current into every material whose plants answer it, once a
## drawn frame. A material that includes look/water_sway.gdshaderinc joins with WaterSway.join(material, tau) and is written while the
## node lives; the maths is core/world/plant_sway.gd (PlantSway), so grass, sea fans and the swimmer feel the same wave at the same moment.
## GameRoot owns the one node and gives it the flow and the game clock. Without the node nothing sways (sway_tau stays 0).
## 0.4.0 (speed thread, 28 Dec 2026): join() gives a coral's material the program that sways (_give); without joining none is in it.
## 0.3.0 (60 fps thread, 24 Dec 2026): the waves are added up once a frame into a small table (adapters/godot/water_sway_table.gd), not by every corner of every plant.
## 0.2.0 (seagrass thread, 22 Dec 2026): it also tells the shaders where the renderer's own TIME stands in each drawn frame, so the engine's look
## back (what TAA uses to follow a moving edge) finds the plants where they were a frame ago (sway_ago in the include says why).
class_name WaterSway
extends Node

static var sum := false             # true = every corner of a plant adds the waves up itself (a shader with "#define SWAY_SUM" at its head needs them), as until 24 Dec 2026
static var now := []                # PlantSway.uniforms in the drawn frame
static var at_t := 0.0             # game time in the drawn frame
static var _mats := {}              # ShaderMaterial -> tau (s: how slowly that plant comes back to rest)
var flow: LagoonCurrent
var time_fn := Callable()           # Callable() -> float: game time at this drawn frame
var _sway: PlantSway = null
var drawn_at := -1.0                # the renderer's TIME in the last drawn frame; -1 = not known (headless), then nothing is told
var _step := 0.0; var _seen := 0    # the last frame's length, and how many frames had been drawn when it began
var _t := NAN                       # game time in the last frame
var _probe: SubViewport = null

static func join(m: ShaderMaterial, tau: float) -> void:
	_mats[m] = tau
	if m.shader != null and SWITCH in m.shader.code: _give(m)

## A shader that is worn mostly by things that stand still (look/seabed_surface.gdshader) keeps its swaying in "#ifdef SWAYS": only a material that joins gets a program with it, for what names TIME in vertex() is
## drawn as a moving thing, each corner worked out twice.
const SWITCH := "#ifdef SWAYS"
static var _moving := {}            # shader -> the same with SWAYS
static func _give(m: ShaderMaterial) -> void:
	var from := m.shader; var had := {}
	for u in from.get_shader_uniform_list(): had[u.name] = m.get_shader_parameter(u.name)
	m.shader = _with(from)
	if m.has_meta("fit_from"): m.set_meta("fit_from", _with(m.get_meta("fit_from")))      # (ProgramFit makes later programs from this one)
	for n in had: if had[n] != null: m.set_shader_parameter(n, had[n])

static func _with(sh: Shader) -> Shader:
	if "#define SWAYS\n" in sh.code: return sh
	if not _moving.has(sh): var s := Shader.new(); s.code = sh.code.replace("shader_type spatial;\n", "shader_type spatial;\n#define SWAYS\n"); s.set_meta("made_from", sh.get_meta("made_from", sh.resource_path)); _moving[sh] = s
	return _moving[sh]

## The renderer's TIME is not readable from a script, only its steps are (each drawn frame adds that frame's delta). So it is read once, off
## a four pixel viewport that draws TIME as a colour (24 bits, a quarter of a millisecond), and carried on from there.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if RenderingServer.get_rendering_device() == null: return
	_probe = SubViewport.new(); _probe.size = Vector2i(2, 2); _probe.transparent_bg = true; _probe.disable_3d = true
	_probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(_probe)
	var r := ColorRect.new(); r.size = Vector2(2, 2); var m := ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = "shader_type canvas_item; void fragment() { float v = floor(TIME * 4096.0 + 0.5); COLOR = vec4(mod(v, 256.0), mod(floor(v / 256.0), 256.0), floor(v / 65536.0), 255.0) / 255.0; }"
	r.material = m; _probe.add_child(r)
	RenderingServer.frame_post_draw.connect(_read_time)

func _read_time() -> void:
	var img := _probe.get_texture().get_image()
	var c := img.get_pixel(0, 0) if img != null and not img.is_empty() else Color(0, 0, 0, 0)
	if c.a < 0.99: return               # not drawn yet
	drawn_at = maxf((c.r8 + 256.0 * c.g8 + 65536.0 * c.b8) / 4096.0 - _step, 0.0)   # _tick() adds this frame's own step when the next one begins. Never below 0: read in the very
	# first drawn frame, the rounding gave -0.0001, which means "not known", and for that whole session no plant looked back (26 Dec 2026, tests/test_sway_clock.gd)
	RenderingServer.frame_post_draw.disconnect(_read_time)
	_probe.queue_free(); _probe = null

## Every process frame, drawn or not, also while the game is paused: carries drawn_at on by the frames that were drawn.
func _tick(dt: float, drawn: int) -> void:
	if drawn_at >= 0.0 and drawn != _seen: drawn_at = fposmod(drawn_at + _step, float(ProjectSettings.get_setting("rendering/limits/time/time_rollover_secs", 3600.0)))
	_seen = drawn; _step = dt

## [the shader's TIME in the frame about to be drawn, game seconds per second of it]; [0, 0] while TIME is not known.
func _clock(t: float) -> Array:
	var rate := (t - _t) / _step if _step > 0.0 and not is_nan(_t) else 0.0
	_t = t
	if drawn_at < 0.0: return [0.0, 0.0]
	return [drawn_at + _step, rate if absf(rate) < 4.0 else 0.0]     # a jump of the game's clock is not a movement

func _exit_tree() -> void:
	if _probe != null: RenderingServer.frame_post_draw.disconnect(_read_time)
	for m in _mats: (m as ShaderMaterial).set_shader_parameter("sway_tau", 0.0)
	_mats.clear(); now = []

func _process(dt: float) -> void:
	_tick(dt, Engine.get_frames_drawn())
	if flow == null or not time_fn.is_valid() or _mats.is_empty(): return
	if _sway == null: _sway = PlantSway.new(flow)
	var t: float = time_fn.call(); var u := _sway.uniforms(t); var c := _clock(t); var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	now = u; at_t = t; WaterSwayTable.write(u, -_step * float(c[1]), cam.global_position if cam != null else Vector3.ZERO)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("sway_tau", _mats[m]); m.set_shader_parameter("sway_mean", u[2])
		if sum: m.set_shader_parameter("sway_k", u[0]); m.set_shader_parameter("sway_u", u[1])
		m.set_shader_parameter("sway_clock", c[0]); m.set_shader_parameter("sway_rate", c[1])
