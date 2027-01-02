## Splash and wake 0.1.0 (bubble and splash thread, 28 Dec 2026): what breaks the water's surface, whoever it is. Gary, 28 Dec: "This requires layered splash/water surface wake work.", "Also make it work for ships
## later.", "And animals that breach the surface. Can use stand in". core/m40_splash/PASS.md has the layers, the law behind each and the checks.
## A body is a few beads (balls that together hold its volume). Whoever owns it says every tick where they are:
##   if SeaTouch.now: SeaTouch.now.move("girl", places: PackedVector3Array, radii: PackedFloat32Array, volumes: PackedFloat32Array, dt, t, water_y: Callable)
## and nothing else: how high it splashes, what runs off it, the rings, the V behind it and the white come from how those beads go through the surface.
## The water itself is adapters/godot/touch_pool.gd; what is thrown is a list of rows (look/splash_events.gdshaderinc) drawn by look/splash_drops and look/splash_sheet.
## Asleep (nothing touched the water for a few seconds) it costs nothing: no step, nothing drawn, and the sea wears the programs without it (wear). AO_SEA_TOUCH=0: never.
class_name SeaTouch
extends Node3D

static var ON := OS.get_environment("AO_SEA_TOUCH") != "0"
static var now: SeaTouch = null
static var CLOUD := OS.get_environment("AO_SPLASH_CLOUD") == "1"      # everybody's foam is the storm's cloud foam and everybody's fine spray flies as its parcels (29 Dec; not in the game before Gary has seen it beside the splash he approved)
const ROWS := 384           # (her hardest leap throws about 250 in two seconds, a ship in a storm 50 a second)
const EACH := SplashFlight.EACH
const MIST := 8               # puffs of fine spray a row (a small body uses 5)
const STAY := 8.0            # s: the last long rings and threads of foam are gone by then
const REACH := 32.0          # m from the eye: farther off nothing is worked out
const STEPS := 5            # rows a part leaves on its way through
const FAST := 0.7            # m/s: slower than this a part slips in without a sound
var pool: TouchPool
var awake := false
var until := -INF            # when it sleeps
var thrown := 0              # rows so far (tests)
var log_on := false; var log: Array = []      # tests: every row
var _cabin := Vector4.ZERO       # the ship's cabin, as the drops know it
var touch_us := 0.0          # the last tick's cost, all bodies
var t_ := 0.0; var zero := 0.0
var _bodies := {}            # id -> its parts: places, radii, volumes, speeds, how wet, what of them the pool has (_new_body)
var _slot := 0; var _when := PackedFloat64Array(); var _fly := 0; var _img := Image.create(4, ROWS, false, Image.FORMAT_RGBAF); var _tex: ImageTexture; var _new := false
var _drops: MultiMeshInstance3D; var _sheet: MultiMeshInstance3D; var _mist: MultiMeshInstance3D; var _mats: Array = []
var _land: Array = []        # [when, where, radius, how much white, dimple m]
var _later: Array = []; var _jet := -1       # rows still to come (the jet), the last of them
var _whites: Array = []; var _dimples: Array = []; var _hollows: Array = []
var _flying := -INF; var _flown := -1.0; var _us := 0; var _who := 0
var rng := RandomNumberGenerator.new()
signal went_in(id: String, at: Vector3, v: Vector3, r: float, share: float)      # a part broke the surface there: Bubbles drags air down with it

static func declare_globals() -> void:
	WakeWater.declare_globals(); RockWash.declare_globals()
	if Engine.has_meta("touch_globals"): return
	Engine.set_meta("touch_globals", true); var rs := RenderingServer
	rs.global_shader_parameter_add("sea_touch_top", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null); rs.global_shader_parameter_add("sea_touch_white", rs.GLOBAL_VAR_TYPE_SAMPLER2DARRAY, null)
	rs.global_shader_parameter_add("sea_touch_rest", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	rs.global_shader_parameter_add("plankton_glow", rs.GLOBAL_VAR_TYPE_VEC3, Vector3.ZERO); rs.global_shader_parameter_add("sea_touch_at", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO); rs.global_shader_parameter_add("sea_touch_at2", rs.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

func _init() -> void:
	name = "SeaTouch"; rng.seed = 0x5ea; _when.resize(ROWS); declare_globals(); pool = TouchPool.new(); _tex = ImageTexture.create_from_image(_img)
	_drops = _many(QuadMesh.new(), ROWS * EACH, "res://look/splash_drops.gdshader", 4); _sheet = _many(_ring(64, 2), ROWS, "res://look/splash_sheet.gdshader", 3); _mist = _many(QuadMesh.new(), ROWS * MIST, "res://look/splash_mist.gdshader", 5)
	now = self

func _many(mesh: Mesh, n: int, shader: String, prio: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = n; mm.custom_aabb = AABB(Vector3(-1e5, -1e4, -1e5), Vector3(2e5, 2e4, 2e5))
	for i in n: mm.set_instance_transform(i, Transform3D())
	var m := ShaderMaterial.new(); m.shader = load(shader); m.render_priority = prio; m.set_shader_parameter("thrown_rows", _tex); _mats.append(m)
	var o := MultiMeshInstance3D.new(); o.multimesh = mm; o.material_override = m; o.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; o.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; o.layers = 1 << 3; o.visible = false; add_child(o); return o

static func _ring(around: int, along: int) -> ArrayMesh:
	var v := PackedVector3Array(); var u := PackedVector2Array(); var ix := PackedInt32Array()
	for j in along + 1: for i in around + 1: v.append(Vector3(i, j, 0)); u.append(Vector2(float(i) / around, float(j) / along))
	for j in along: for i in around: var a := j * (around + 1) + i; ix.append_array([a, a + 1, a + around + 1, a + 1, a + around + 2, a + around + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

## The sea's materials have two programs each: the plain one, and one with SEA_TOUCH written in, worn only while something touches the water (a third of the sea's work). Both are built while the sea comes in (SeaSurface.WARM).
static var worn := false
static var _coats := []      # WeakRefs of the materials
static var _wet := {}        # a program -> the same with SEA_TOUCH
static var _dry := {}        # and back
## what a material of the sea wears now for this program: itself, or the same with the touched water in it
static func coat(sh: Shader) -> Shader:
	if not ON: return sh
	if not _wet.has(sh):
		var w := Shader.new(); w.code = sh.code.replace("shader_type spatial;", "shader_type spatial;\n#define SEA_TOUCH" + ("\n#define SEA_TOUCH_CLOUD" if CLOUD else "") + ("\n#define SEA_WAKES" if TouchPool.WAKE else "")); w.set_meta("made_from", sh.get_meta("made_from", sh.resource_path)); _wet[sh] = w; _dry[w] = sh
	return _wet[sh] if worn else sh
static func join(m: ShaderMaterial) -> void:
	_coats = _coats.filter(func(q): return q.get_ref() != null); _coats.append(weakref(m)); m.shader = coat(m.shader); m.set_shader_parameter("ww_veil", WhiteWater.skin("foam_cloud")); m.set_shader_parameter("ww_skin", WhiteWater.skin("foam_near"))
static func wear(wet: bool) -> void:
	if wet == worn or not ON: return
	worn = wet
	for q in _coats:
		var m: ShaderMaterial = q.get_ref(); var sh: Shader = (_wet if wet else _dry).get(m.shader) if m != null else null
		if sh != null: m.shader = sh      # (one that a check has given a program of its own keeps it)

func _exit_tree() -> void:
	if wash != null: wash.leave(); wash = null
	if now == self: now = null; wear(false); _planes.clear(); _tell_plane()
func _enter_tree() -> void: now = self

static func sunk(x: float) -> float: return 0.0 if x <= -1.0 else 1.0 if x >= 1.0 else (2.0 + 3.0 * x - x * x * x) * 0.25      # share of a ball under water, its middle x radii down

## one body, one tick
func move(id: String, p: PackedVector3Array, r: PackedFloat32Array, vol: PackedFloat32Array, dt: float, t: float, water_y: Callable) -> void:
	var us := Time.get_ticks_usec(); t_ = t; var n := p.size(); var b: Dictionary = _bodies.get(id, {}); var w0 := _whites.size()
	if b.is_empty() or b.p.size() != n: b = _new_body(p, r, vol, water_y); b.id = id; _bodies[id] = b; return
	var was: PackedVector3Array = b.p; b.p = p.duplicate(); b.r = r; b.vol = vol; b.n += 1; if dt <= 0.0: return
	var jumped := p[0].distance_to(was[0]) > 25.0 * dt + 0.5; var reach: float = REACH * (4.0 if b.size > 2.5 else 1.0) * _lens(); var far := _eye().distance_squared_to(p[0]) > reach * reach
	# a gale's water goes round in its waves at some metres a second and takes along what floats in it (until 2 Jan a body's way was reckoned over the ground: a girl adrift threw water like one who sprints). A ship lies over many waves at once: none of them takes it along
	var sea := FftSea._published as FftSea; var with := Vector3.ZERO if sea == null or far or jumped or b.size > 2.5 else sea.drift_at(p[mini(3, n - 1)].x, p[mini(3, n - 1)].z); b.with = with; var adrift := with != Vector3.ZERO
	for i in n:
		var rr := r[i]; var wy: float = water_y.call(p[i].x, p[i].z); var s1 := p[i].y - wy; var was_wy: float = b.y[i]; var s0: float = was[i].y - was_wy; b.y[i] = wy; var v := (p[i] - was[i]) / dt; b.v[i] = v
		if jumped or far: b.wet[i] = 1.0 if s1 < 0.0 else 0.0; b.from[i] = _rests(p[i]); _settle(b, i); continue      # (set there, or too far off to be seen: the water knows nothing of it)
		b.wy[i] += (clampf((wy - was_wy) / dt, -15.0, 15.0) - b.wy[i]) * minf(dt / 0.08, 1.0); var up: float = v.y - b.wy[i]; v -= Vector3(with.x, 0.0, with.z); var flat := Vector2(v.x, v.z).length()      # how it goes through the moving water, not through the still level. The sea is worked out once a picture, not once a tick, so its height comes in steps: its speed is taken over .08 s (a step taken for speed threw a ship's water to 300 m)
		if _skins.has(id): b.orb += (float(b.wy[i] * b.wy[i]) - b.orb) * dt / (4.0 * n); continue      # (its balls only make room in the water: what it throws comes from its real edge, _edge)
		if s1 > rr and s0 > rr: _run_off(b, i, dt, t, s1); continue
		if s1 < 0.0: b.wet[i] = 1.0
		if s1 > -b.size * 6.0 and v.length_squared() > 0.01: touched(t)
		if s1 < -rr and s0 < -rr: continue
		if up < -FAST: _goes_in(b, i, was[i], v, -up, s0, s1, wy, dt, t, flat)
		elif up > FAST: _comes_out(b, i, was[i], v, up, s0, s1, wy, dt, t)
		elif flat > 1.3 and absf(s1) < rr * 0.8: _along(b, i, p[i], v, s1, wy, flat, t)
		b.orb += ((0.0 if adrift else float(b.wy[i] * b.wy[i])) - b.orb) * dt / (4.0 * n)      # (waves move water to and fro as fast as up and down: what does not go with it is washed)
		if rr > 1.0 and flat > 2.0 and absf(s1) < rr * 0.95: _lanes(b, i, p[i], v, s1, wy, flat, dt, t)
		if absf(s1) < rr * 0.9: _laps(b, i, p[i], s1, wy, Vector3(up, 0.35 * flat, 0.8 * sqrt(b.orb)).length(), dt, t)
		_run_off(b, i, dt, t, s1)
	if b.hole > 0.0 and t - b.hole_t > 0.05: _closes(b, t)
	if WakeWater.now and b.size > 2.5: _whites.resize(w0)      # (a ship whose wake is water of its own, look/wake_water.glsl: no spots of foam beside it)
	if far: _planes.erase(id)
	else: _plane(id, p, r, water_y)
	_us += Time.get_ticks_usec() - us

func gone(id: String) -> void:
	_bodies.erase(id); _planes.erase(id); _skins.erase(id); _decks.erase(id)
	if id == _washes and wash != null: wash.leave(); wash = null; _washes = ""

## how the sea stands round the body nearest the eye, for the light that bends there (look/port_view.gdshaderinc sea_level_at): its middle, its reach, the water's height and tilt. It comes in as the body nears the surface
static var here := Vector4.ZERO; static var tilt := Vector4.ZERO
const PLANE_R := Vector2(3.0, 6.0)      # m: a longer body lies over waves that bend within its own length, no plane tells those (a ship of 62 m lost its stern in the sea): for it the still level, as before
var _planes := {}            # id -> [here, tilt, when]
func _plane(id: String, p: PackedVector3Array, r: PackedFloat32Array, water_y: Callable) -> void:
	var m := Vector3.ZERO; for q in p: m += q / p.size()
	var R := 0.0; for i in p.size(): R = maxf(R, m.distance_to(p[i]) + r[i])
	var y: float = water_y.call(m.x, m.z); var k := (1.0 - smoothstep(1.0, 2.0, absf(m.y - y) / R)) * (1.0 - smoothstep(PLANE_R.x, PLANE_R.y, R)); if k <= 0.0: _planes.erase(id); return
	var e := 0.6 * R; var gx: float = (water_y.call(m.x + e, m.z) - water_y.call(m.x - e, m.z)) / (2.0 * e); var gz: float = (water_y.call(m.x, m.z + e) - water_y.call(m.x, m.z - e)) / (2.0 * e)
	_planes[id] = [Vector4(m.x, m.z, R, y), Vector4(gx, gz, k, 0.0), t_]
func _tell_plane() -> void:
	var best := [Vector4.ZERO, Vector4.ZERO]; var near := INF; var eye := _eye()
	for id in _planes.keys(): if t_ - _planes[id][2] > 0.25: _planes.erase(id)      # (no longer followed)
	for q: Array in _planes.values(): var d := Vector2(q[0].x - eye.x, q[0].y - eye.z).length() - float(q[0].z); if d < near: near = d; best = q      # (to its edge: Atlas beside the ship, a hand nearer than her middle, took the plane from her, and her engines broke in two at the still level)
	for q: Array in _planes.values(): if q[0].z > best[0].z and Vector2(q[0].x - best[0].x, q[0].y - best[0].y).length() < 1.5 * float(q[0].z): best = q      # (who swims close by a ship shares her plane: it reaches far enough for both)
	if best[0] == here and best[1] == tilt: return
	here = best[0]; tilt = best[1]; RenderingServer.global_shader_parameter_set(&"sea_here", here); RenderingServer.global_shader_parameter_set(&"sea_here_tilt", tilt)
## where the water stands on a body at this moment, as a plane: [the spot over its middle, world m, how much the water rises a metre along x and along z]; empty while nobody tells of it, far from the surface or far from the eye. Ids: "girl", "atlas", "ship <its instance id>"
## (for what the water does to the body itself: a wet film, a tide line. Its own rings and its foam are only on the graphics chip: look/sea_touch.gdshaderinc touch_top)
func stands(id: String) -> Array:
	if not _planes.has(id) or t_ - _planes[id][2] > 0.25: return []
	var a: Vector4 = _planes[id][0]; var g: Vector4 = _planes[id][1]; return [Vector3(a.x, a.w, a.y), Vector2(g.x, g.y)]
## where the water is hollow behind a body that went in just now, else p
func hollow(id: String, p: Vector3) -> Vector3: var b: Dictionary = _bodies.get(id, {}); return b.last_at if not b.is_empty() and t_ - b.hole_t < 0.6 else p

func _new_body(p: PackedVector3Array, r: PackedFloat32Array, vol: PackedFloat32Array, water_y: Callable) -> Dictionary:
	var n := p.size(); var all := 0.0; for x in vol: all += x
	_who = (_who + 1) % 97; var b := {"p": p.duplicate(), "r": r, "vol": vol, "n": 0, "size": pow(all * 0.2387, 1.0 / 3.0), "v": PackedVector3Array(), "y": PackedFloat32Array(), "wy": PackedFloat32Array(), "wet": PackedFloat32Array(), "row": PackedInt32Array(), "row_t": PackedFloat64Array(), "who": PackedInt32Array(), "open": PackedFloat32Array(), "nth": PackedInt32Array(),
		"from": p.duplicate(), "way": Vector2.ZERO, "dug": false, "dug_at": Vector3.ZERO, "fed": [], "hole": 0.0, "hole_at": Vector3.ZERO, "last_at": Vector3.ZERO, "hole_t": -INF, "hole_r": 0.0, "hole_u": 0.0, "in_at": Vector3.ZERO, "in_t": -INF, "in_r": 0.0, "in_i": -1, "orb": 0.0}
	for k in ["v", "y", "wy", "wet", "row", "row_t", "who", "open", "nth"]: b[k].resize(n)
	for i in n: b.y[i] = water_y.call(p[i].x, p[i].z); b.wet[i] = 1.0 if p[i].y < b.y[i] else 0.0; b.row_t[i] = -INF; b.who[i] = (_who * 41 + i * 13) % 4096; b.fed.append(Vector4.ZERO); _settle(b, i)
	return b

## what of a part the water has to make room for: where (x, z), how deep, how much of it (m3). A resting body has a flat sea over it, so only what CHANGES is told to the pool
func _load(b: Dictionary, i: int) -> Vector4:
	var p: Vector3 = b.p[i]; var R: float = b.r[i]; var x: float = (b.y[i] - p.y) / R; var under := sunk(x); p = _rests(p); if under <= 0.0: return Vector4(p.x, p.z, 0.9 * R, 0.0)
	var d := maxf(b.y[i] - p.y, 0.9 * R); return Vector4(p.x, p.z, d, b.vol[i] * under * (1.0 - smoothstep(4.0, 8.0, d / b.size)))
## The pool lies where the water rests, as the storm's own foam does (2 Jan 2027): a storm's waves carry it to and fro by metres, and with it every ring and every trail of foam. In a calm sea, and for a ship that lies over many waves at once, it lies in the world
var _push := Vector2.ZERO; var _at_rest := false
func _rests(p: Vector3) -> Vector3: return Vector3(p.x - _push.x, p.y, p.z + _push.y)
func _settle(b: Dictionary, i: int) -> void: b.fed[i] = _load(b, i)

## GARY, 28 Dec 2026: "Splash size should act accordingly to how much force one uses when breaching the surface". On splashes of 1 and of 1.75 times life's speed: "Right idea, make it bigger", then "far too strong. Find balance. Use real life".
## So it stays near life: coming out, water leaves with a body and never faster than it (_comes_out); going in, the white goes about as high as the body fell. WILD is the one number of art, what is added to the speed of a hard entry.
## A ship's is larger: the air tears her sheets to spray, which these laws of a clean laboratory do not know
const WILD := [0.10, 1.30]      # her and an animal; a ship
static func wild(U: float, R := 0.0) -> float: return 1.0 + lerpf(WILD[0], WILD[1], smoothstep(0.6, 2.4, R)) * smoothstep(1.0, 4.0, U)

## going in: the wetted edge runs out over the ball at dc/dt (Wagner: c = sqrt(3 R h)), so the first water is thin, fast and low, the last slow, thick and steep
func _goes_in(b: Dictionary, i: int, was: Vector3, v: Vector3, U: float, s0: float, s1: float, wy: float, dt: float, t: float, flat: float) -> void:
	var R: float = b.r[i]; if t - b.row_t[i] > 0.12: b.who[i] = (b.who[i] + 1009) % 4096; b.nth[i] = 0; b.open[i] = _opened(b, i, was, t)      # a new dive has its own fingers
	var fit: float = b.open[i] * R / (R + 0.05); var h0 := R - s0; var h1 := R - s1
	for k in STEPS:      # one row at each of the same few depths, whenever in the tick it is passed: the same splash at any pace of the game
		var h := (k + 0.5) * 2.0 * R / STEPS; if h <= h0 or h > h1: continue
		var f := (h - h0) / (h1 - h0); var s := R - h; var a := sqrt(maxf(R * R - s * s, 0.0)); var c := minf(sqrt(3.0 * R * h), 1.25 * R)
		var run := U * 0.5 * sqrt(3.0 * R / maxf(h, 0.08 * R)); var u := minf(1.30 * run + 0.38 * U, 2.4 * U) * clampf((U - FAST) / 1.0, 0.25, 1.0) * fit * wild(U, R); if R > 0.6: var top := lerpf(40.0, 23.0, smoothstep(0.6, 2.4, R)); u = top * tanh(u / top)      # (as fast as that the air tears it to spray)
		var rise := lerpf(0.55, 1.28, smoothstep(0.1 * R, 1.3 * R, h))
		var at := was.lerp(b.p[i], f); at.y = wy; var bias := clampf(0.55 * flat / maxf(U, 0.5), 0.0, 0.75)
		var lean := atan2(v.z, v.x); if R > 1.0: var o := _outward(b, i); if o.length() > 0.1: lean = atan2(o.z, o.x); bias = 0.8 * minf(o.length() * 1.5, 1.0)
		_throw(b, i, at, t - dt * (1.0 - f), Vector3(v.x, 0.0, v.z), maxf(c, a), u, rise, 0, lean, bias)      # (it goes on with the body, not down with it)
		var deep := clampf((U / sqrt(9.81 * R) - 1.0) * 0.8, 0.0, 2.5); var hole := minf(PI * a * a * 2.0 * R / STEPS * deep, maxf(2.0 * pow(maxf(b.hole_r, R), 3.0) - b.hole, 0.0)); if hole > 0.0: _hollows.append([at, 0.85 * maxf(b.hole_r, R), hole])      # water pushed aside and not yet back: one dive opens one hollow, no deeper than its widest part is wide
		b.last_at = at; b.hole += hole; b.hole_at = (b.hole_at as Vector3).lerp(at, hole / maxf(b.hole, 1e-9)); b.hole_t = t; b.hole_r = maxf(b.hole_r, R); b.hole_u = maxf(b.hole_u, U)
		_whites.append([at, 2.4 * R, clampf((U - 1.2) * 0.15, 0.0, 0.6) / STEPS * 2.0]); if U > 1.5: went_in.emit(b.id, at, v, R, fit)
	b.in_at = Vector3(was.x, wy, was.z); b.in_t = t; b.in_r = maxf(R, b.in_r if b.in_i != i else 0.0); b.in_i = i

## which way is out of a wide body, seen from one of its parts: water does not fly through a ship's side
func _outward(b: Dictionary, i: int) -> Vector3:
	var p: Vector3 = b.p[i]; var c := Vector3.ZERO; var n := 0
	for j in b.p.size(): if j != i and absf(b.p[j].x - p.x) + absf(b.p[j].z - p.z) < 5.0 * float(b.r[i]): c += b.p[j]; n += 1
	if n == 0: return Vector3.ZERO
	c = (p - c / n) / float(b.r[i]); return Vector3(c.x, 0, c.z)

## a part that follows another through the hole it has just opened throws only what it is wider than that one
func _opened(b: Dictionary, i: int, at: Vector3, t: float) -> float:
	if t - b.in_t > 0.3 or b.in_i == i or Vector2(at.x - b.in_at.x, at.z - b.in_at.z).length() > 1.6 * b.in_r: b.in_r = 0.0; return 1.0
	return lerpf(0.4, 1.0, smoothstep(0.9, 1.7, float(b.r[i]) / maxf(b.in_r, 1e-3)))

## coming out: it lifts a skin of water with it, that tears and falls back; the rest runs off (_run_off)
func _comes_out(b: Dictionary, i: int, was: Vector3, v: Vector3, up: float, s0: float, s1: float, wy: float, dt: float, t: float) -> void:
	var R: float = b.r[i]; if t - b.row_t[i] > 0.12: b.who[i] = (b.who[i] + 1009) % 4096; b.nth[i] = 0
	for k in range(STEPS - 1, -1, -1):
		var h := (k + 0.5) * 2.0 * R / STEPS; if h >= R - s0 or h < R - s1: continue
		var f := (R - s0 - h) / (s1 - s0); var s := R - h; var at := was.lerp(b.p[i], f); at.y = wy
		_throw(b, i, at, t - dt * (1.0 - f), Vector3(v.x, 0.0, v.z), maxf(sqrt(maxf(R * R - s * s, 0.0)), 0.3 * R), 0.90 * (up - FAST * 0.5) * R / (R + 0.035) * lerpf(1.0, 1.3, smoothstep(0.6, 2.4, R)), 1.25 if k % 2 == 0 else 1.0, 1, atan2(v.z, v.x), clampf(0.3 * Vector2(v.x, v.z).length() / up, 0.0, 0.5))
		_whites.append([at, 1.9 * R, clampf((up - 0.8) * 0.05, 0.0, 0.20)])

## a wet part in the air: water runs off it, much at first, then in drops
const RUNS := 0.45           # s: a third is left after that
static func slow(R: float) -> float: return maxf(1.0, sqrt(R / 0.3))      # a large thing goes through the surface at its own pace (Froude: time as the root of size), so it leaves its rows that much farther apart
func _run_off(b: Dictionary, i: int, dt: float, t: float, s: float) -> void:
	var R: float = b.r[i]; if s < 0.4 * R or b.wet[i] < 0.04: return
	var before: float = b.wet[i]; b.wet[i] *= exp(-dt / RUNS / slow(R)); var by := -9.0 / slow(R) * clampf(R / 0.1, 0.35, 1.0); if floorf(log(before) * by + i * 0.37) == floorf(log(b.wet[i]) * by + i * 0.37): return      # (each row the same share of what is left; a hand sheds in fewer, larger drops than a chest)
	_throw(b, i, b.p[i], t, b.v[i], R, 0.22 + 0.3 * before, -0.35, 2, 0.0, 0.0, before, b.y[i])

## half in and moving along: the water piles up before its foremost part and is thrown off to the sides; behind its last part it closes, white
func _along(b: Dictionary, i: int, p: Vector3, v: Vector3, s: float, wy: float, flat: float, t: float) -> void:
	var R: float = b.r[i]; if t - b.row_t[i] < clampf(0.45 * R / flat, 0.03, 0.055 * slow(R)): return      # (close enough together for one unbroken skin)
	var way := Vector3(v.x, 0.0, v.z) / flat; var ends := _ends(b, i, p, way); var bow := ends.x; var stern := ends.y
	var a := sqrt(maxf(R * R - s * s, 0.0)); b.row_t[i] = t
	if bow > 0.1: _throw(b, i, Vector3(p.x, wy, p.z), t, v * 0.6, a, 1.0 * (flat - 0.8) * bow, 0.95, 3, atan2(v.z, v.x), 0.85)
	if bow > 0.1 and R < 1.0:
		for side: float in [-1.0, 1.0]: _whites.append([Vector3(p.x, wy, p.z) + way * 0.2 * a + Vector3(-way.z, 0, way.x) * side * 1.15 * a, 0.30 * R, clampf((flat - 1.5) * 0.05, 0.0, 0.2) * bow])
	if stern > 0.1: _whites.append([Vector3(p.x, wy, p.z) - way * 0.7 * R, 0.9 * R, clampf((flat - 1.2) * 0.032, 0.0, 0.13 if R < 1.0 else 0.20) * stern])

## how much of a part stands out past the one before it (x) and past the one behind (y), 0..1
func _ends(b: Dictionary, i: int, p: Vector3, way: Vector3) -> Vector2:
	var R: float = b.r[i]; var o := Vector2.ONE
	for j in b.p.size():
		if j == i: continue
		var d: Vector3 = b.p[j] - p; var on := d.dot(way); if absf(b.p[j].y - b.y[j]) > b.r[j] or d.length() > (R + b.r[j]) * 1.2: continue
		var past := clampf(2.0 * (R - float(b.r[j])) / R, 0.0, 1.0)
		if on > 0.25 * R: o.x = minf(o.x, past)
		elif on < -0.25 * R: o.y = minf(o.y, past)
	return o

## a ship's bow wave keeps on breaking as it runs out from her: the two outer lanes of a real wake (REAL_STORM.md RS8), some 17 degrees off her way. It does so while she pitches too, so this does not wait for a bow that rides level
func _lanes(b: Dictionary, i: int, p: Vector3, v: Vector3, s: float, wy: float, flat: float, dt: float, t: float) -> void:
	var R: float = b.r[i]; var every := 0.055 * slow(R); if floorf((t + i * 0.037) / every) == floorf((t - dt + i * 0.037) / every): return
	var way := Vector3(v.x, 0.0, v.z) / flat; var bow := _ends(b, i, p, way).x; if bow < 0.1: return
	var a := sqrt(maxf(R * R - s * s, 0.0))
	for side: float in [-1.0, 1.0]: _whites.append([Vector3(p.x, wy, p.z) + way * 0.2 * a + Vector3(-way.z, 0, way.x) * side * 1.15 * a, 0.50 * R, clampf((flat - 1.5) * 0.10, 0.0, 0.5) * bow])      # (the curl at her stem)
	for k in range(1, 10):      # (nearer to her it has hardly fallen over yet: dark water between the lanes and the boil from her screws)
		var d := (k - 0.5 + rng.randf()) * 2.6 * R; var side := 1.0 if rng.randf() < 0.5 else -1.0; if rng.randf() < 0.3: continue
		_whites.append([Vector3(p.x, wy, p.z) - way * d + Vector3(-way.z, 0, way.x) * side * (1.2 * a + 0.32 * d + rng.randf() * 0.6 * R), rng.randf_range(0.35, 0.95) * R, clampf((flat - 2.0) * 0.075, 0.0, 0.40) * (0.8 if k < 3 else 0.16 if k < 5 else 1.5 - k / 9.0) * bow])

## the water laps at whatever floats, moving or not: it slops up and down its sides and beats a little air in there, so a thread of foam lies round it, and what is made drifts off in small rafts. As strong as the water goes along its skin; none in still water
func _laps(b: Dictionary, i: int, p: Vector3, s: float, wy: float, slop: float, dt: float, t: float) -> void:
	var R: float = b.r[i]; if slop < 0.10: return
	var every := clampf(0.06 * pow(slow(R), 1.6), 0.06, 0.5); if floorf((t + i * 0.037) / every) == floorf((t - dt + i * 0.037) / every): return
	var a := sqrt(maxf(R * R - s * s, 0.0))
	var want := 1 if b.size > 2.5 else clampi(ceili(3.0 * R), 1, 4)      # (a thing of one or two parts is washed all round; a ship has forty)
	for k in 4 + want:      # (a place on its waterline, not inside another part of it)
		var way := rng.randf() * TAU; var at := Vector3(p.x, wy, p.z) + Vector3(cos(way), 0, sin(way)) * a * rng.randf_range(1.0, 1.2); var free := true
		for j in b.p.size(): if j != i and Vector2(b.p[j].x - at.x, b.p[j].z - at.z).length() < 0.95 * float(b.r[j]) and absf(b.p[j].y - b.y[j]) < b.r[j]: free = false; break
		if not free: continue
		var lee := Vector3(SplashFlight.wind.x, 0.0, SplashFlight.wind.z) / 9.0; var off := pow(rng.randf(), 2.5); at += lee.limit_length(1.0) * R * 5.0 * off      # (and the wind takes it off, thinner and thinner)
		_whites.append([at, maxf(rng.randf_range(0.16, 0.44) * R, 0.02), clampf((slop - 0.10) * (0.7 if TouchPool.WAKE else 1.8), 0.0, 0.70) * (1.0 - 0.75 * off)]); touched(t, 6.0); want -= 1; if want < 1: return

## THE REAL EDGE (2 Jan 2027; Gary: "Water surface not reacting correctly to half submerged objects"). A few balls know where a body is, not where its edge runs: a rock stood in the sea with hardly any white at its foot, and that not along it. So what is drawn hands over
## its own skin once, as points spread evenly over it; those that stand at the water now ARE its edge, whatever its shape and lean. A wave that climbs there breaks and beats air in, most on the side it comes from; the white runs out from the rock as the water falls, is
## stirred and ages by the wake's law (look/sea_touch_wake.glsl), and the next wave lays new. How much: how fast the water goes along the skin there, so nothing in a calm lagoon
const SKIN := 1400           # points
const WASH := Vector2(0.12, 0.95)      # m/s: slower water laps and leaves no white; as fast as this it is white through and through
static var _gully := _noise()
static func _noise() -> FastNoiseLite: var n := FastNoiseLite.new(); n.frequency = 0.9; n.seed = 7; n.fractal_octaves = 2; return n
var _decks := {}             # id -> [how far it reaches round its middle m, its lowest, its highest]
var _skins := {}             # id -> [places, outward ways, how far apart they lie m, its balls as parts_of]
## anything that is drawn and stands or floats in the sea, told by what is drawn. n stays the same node; balls come out of its own shape
func stone(id: String, n: Node3D, dt: float, t: float, water_y: Callable) -> void:
	if not _skins.has(id): _skins[id] = skin_of(n)
	var k: Array = _skins[id]; var x := n.global_transform.orthonormalized(); var p := PackedVector3Array(); for q: Vector3 in k[3][0]: p.append(x * q)
	move(id, p, k[3][1], k[3][2], dt, t, water_y); if dt > 0.0 and _bodies.has(id) and not _bodies[id].v.is_empty(): _edge(id, _bodies[id], k, x, dt, t, water_y); _climbs(id, n, k, x, water_y)
## the water climbs it and runs back (adapters/godot/rock_wash.gd): one pool, round the stone nearest to the eye that the sea washes at all
var wash: RockWash; var _spray: SprayParcels; var _washes := ""; var _wash_r := 0.0; var _wash_c := Vector3.ZERO
func _climbs(id: String, n: Node3D, k: Array, x: Transform3D, water_y: Callable) -> void:
	var sea := FftSea._published as FftSea; if not RockWash.on or sea == null: return
	var b: Dictionary = _bodies[id]; var far := _eye().distance_to(b.p[0]); if id == _washes:
		if float(b.get("foams", 0.0)) > 0.05: _flies(sea, far)      # (its spray is born in the pool)
		if far > 9.0 * _wash_r + 40.0 and wash != null: wash.leave(); wash = null; _washes = ""
		return
	if float(b.get("foams", 0.0)) < 0.15 or (_washes != "" and far > 0.7 * _eye().distance_to(_wash_c)): return
	var hs: float = sea.moments.get("hs", 0.0); var still := 0.0; var c: Vector3 = b.p[0]; still = float(water_y.call(c.x, c.z)) - sea.height_at(c.x, c.z); var box := AABB(); var any := false
	for q: Vector3 in k[0]:
		var p := x * q; if absf(p.y - still) > 1.1 * hs + 0.2: continue
		box = box.expand(p) if any else AABB(p, Vector3.ZERO); any = true
	if not any: return
	var long: Vector4 = SeaSpectrum.band_moments(SeaSpectrum.derive(sea.params), 0.02, 1.6, 30, 24); var kk := sqrt((long.y + long.z) / maxf(long.x, 1e-6)); var r := 0.5 * maxf(box.size.x, box.size.z)
	if wash != null: wash.leave()
	wash = RockWash.new(sea); wash.depth = clampf(1.0 / maxf(kk, 0.05), 1.0, 9.0); _washes = id; _wash_r = r; _wash_c = box.get_center(); wash.rest_on(n, _wash_c, 2.0 * (r + clampf(1.3 * wash.depth, 1.5, 0.8 * r + 4.0)), still)
## the same for a ship (2 Jan 2027; Gary: "Climbing surfaces"): the pool goes along with her, a sea that comes over her bow runs along the deck and pours off. n = what is drawn of her, v = how fast she goes. Call it after hull() or move(), every step
func deck(id: String, n: Node3D, v: Vector3, water_y: Callable, balls := [], x_ = null) -> void:
	var sea := FftSea._published as FftSea; if not RockWash.on or sea == null or n == null or not _bodies.has(id): return
	var x: Transform3D = (n.global_transform if x_ == null else x_ as Transform3D).orthonormalized(); var far := _eye().distance_to(x.origin); var c := x.origin; var level: float = water_y.call(c.x, c.z); if not _decks.has(id): _decks[id] = reach_of(n) if balls.is_empty() else reach_balls(balls)
	var k: Array = _decks[id]; var r: float = k[0]; var hs: float = sea.moments.get("hs", 0.0); var away := c.y + float(k[1]) > level + hs + 0.5 or c.y + float(k[2]) < level - 1.5 * hs - 1.0      # (wholly in the air, or wholly under. A lagoon's swell, 9 cm, climbs nothing: there TouchPool alone, and no cost)
	if id == _washes:
		if wash == null: _washes = ""; return
		if away or far > 9.0 * r + 40.0: wash.leave(); wash = null; _washes = ""; return
		wash.move(x, v); _flies(sea, far); return
	if away or far > 7.0 * r + 30.0 or hs < 0.25 or (_washes != "" and far > 0.7 * _eye().distance_to(_wash_c)): return
	if wash != null: wash.leave()
	var long: Vector4 = SeaSpectrum.band_moments(SeaSpectrum.derive(sea.params), 0.02, 1.6, 30, 24); var kk := sqrt((long.y + long.z) / maxf(long.x, 1e-6))
	wash = RockWash.new(sea); wash.depth = clampf(1.0 / maxf(kk, 0.05), 1.0, 9.0); _washes = id; _wash_r = r; _wash_c = c; wash.move(x, v); var wide := 2.0 * (r + clampf(1.3 * wash.depth, 1.5, 0.6 * r + 2.0)); var still := level - sea.height_at(c.x, c.z)
	if balls.is_empty(): wash.ride(n, wide, still)
	else: wash.ride_balls(balls, x, wide, still)
## the same for a swimmer, told as her balls (p, r) at every step. AO_GIRL_WASH=1 only, until Gary has seen it beside the water round her that he knows
static var WADES := OS.get_environment("AO_GIRL_WASH") == "1"; var _mid := Vector3.INF; var _mid_v := Vector3.ZERO; var _mid_was := Vector3.ZERO
func _wade(id: String, p: PackedVector3Array, r: PackedFloat32Array, dt: float, water_y: Callable) -> void:
	var sea := FftSea._published as FftSea; if not WADES or not RockWash.on or sea == null or dt <= 0.0: return
	var c := Vector3.ZERO; for q in p: c += q / p.size()
	if _mid == Vector3.INF or _mid.distance_to(c) > 1.5: _mid = c; _mid_v = Vector3.ZERO; _mid_was = c
	_mid_v += (9.0 * (c - _mid) + 6.0 * ((c - _mid_was) / dt - _mid_v)) * minf(dt, 0.05); _mid_was = c; _mid += _mid_v * dt      # (her middle sways with every stroke; the pool goes on evenly)
	var level: float = water_y.call(c.x, c.z); var away := c.y < level - 1.6 or c.y > level + 1.6 or _eye().distance_to(c) > 40.0
	if id == _washes:
		if wash == null: _washes = ""; return
		if away: wash.leave(); wash = null; _washes = ""; return
		wash.wade(p, r, _mid, _mid_v); return
	if away or _washes != "": return
	wash = RockWash.new(sea); wash.depth = 1.0; _washes = id; _wash_r = 1.0; _wash_c = c; wash.wade(p, r, _mid, _mid_v, 5.0, level - sea.height_at(c.x, c.z))
## what the pool throws up flies with the storm's own spray (a fair sea has none of that: then we bring it)
func _flies(sea: FftSea, far: float) -> void:
	if SprayParcels.now == null: _spray = SprayParcels.new(sea); add_child(_spray)
	elif _spray != null and SprayParcels.now != _spray: _spray.queue_free(); _spray = null
	if far < 160.0: SprayParcels.now.awake()
static func reach_balls(balls: Array) -> Array:
	var r := 0.5; var lo := INF; var hi := -INF; for b: Array in balls: r = maxf(r, Vector2(b[0], b[2]).length() + b[3]); lo = minf(lo, b[1] - b[3]); hi = maxf(hi, b[1] + b[3])
	return [r, lo, hi]
static func reach_of(n: Node3D) -> Array:      # how far it reaches round its own middle m, its lowest and its highest
	var back := n.global_transform.orthonormalized().affine_inverse(); var own: Array = n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: own.append(n)
	var box := AABB(); var any := false; for m: MeshInstance3D in own: if m.mesh != null and m.visible: var b := (back * m.global_transform) * m.mesh.get_aabb(); box = box.merge(b) if any else b; any = true
	return [maxf(0.5, maxf(maxf(absf(box.position.x), absf(box.end.x)), maxf(absf(box.position.z), absf(box.end.z)))), box.position.y, box.end.y]
static func skin_of(n: Node3D) -> Array:
	var f := PackedVector3Array(); var back := n.global_transform.orthonormalized().affine_inverse(); var own: Array = n.find_children("*", "MeshInstance3D", true, false); if n is MeshInstance3D: own.append(n)
	for m: MeshInstance3D in own: if m.mesh != null: f.append_array((back * m.global_transform) * m.mesh.get_faces())
	var sum := PackedFloat32Array(); var all := 0.0; var box := AABB(f[0], Vector3.ZERO)
	for i in range(0, f.size(), 3): all += 0.5 * (f[i + 1] - f[i]).cross(f[i + 2] - f[i]).length(); sum.append(all); box = box.expand(f[i])
	var at := PackedVector3Array(); var out := PackedVector3Array(); var c := RandomNumberGenerator.new(); c.seed = 5; var n_ := SKIN
	for j in n_:
		var i := 3 * mini(sum.bsearch(all * (j + 0.5) / n_), sum.size() - 1); var u := c.randf(); var v := c.randf(); if u + v > 1.0: u = 1.0 - u; v = 1.0 - v
		at.append(f[i] + (f[i + 1] - f[i]) * u + (f[i + 2] - f[i]) * v); out.append((f[i + 2] - f[i]).cross(f[i + 1] - f[i]).normalized())
	# its balls: abreast along its longest level way, each as wide as the thing is there
	var long := 0 if box.size.x > box.size.z else 2; var wide := 2 - long; var many := clampi(roundi(box.size[long] / maxf(box.size[wide], 0.01)), 1, 4); var bp := PackedVector3Array(); var br := PackedFloat32Array(); var bv := PackedFloat32Array()
	for k in many:
		var mid := Vector3.ZERO; var m_ := 0; var a := box.position[long] + box.size[long] * k / many; var e := a + box.size[long] / many
		for q in at: if q[long] >= a and q[long] <= e: mid += q; m_ += 1
		if m_ < 8: continue
		mid /= m_; var r := 0.0; for q in at: if q[long] >= a and q[long] <= e: r += Vector2(q.x - mid.x, q.z - mid.z).length() / m_
		r = minf(1.15 * r, 0.62 * box.size.y + 0.1); bp.append(mid); br.append(r); bv.append(4.189 * r * r * r)
	return [at, out, sqrt(all / n_), [bp, br, bv]]
func _edge(id_: String, b: Dictionary, k: Array, x: Transform3D, dt: float, t: float, water_y: Callable) -> void:
	var w := 0.0; var level := 0.0; var up := 0.0; for i in b.p.size(): up += (float(b.wy[i]) - float(b.v[i].y)) / b.p.size(); level += float(b.y[i]) / b.p.size()
	w = Vector2(up, 0.8 * sqrt(b.orb)).length(); b.wash = w; var edge: Array = b.get_or_add("edge", []); edge.clear(); var f := smoothstep(WASH.x, WASH.y, w); b.foams = maxf(f, float(b.get("foams", 0.0)) * exp(-dt / 2.5)); if f < 0.01 or _eye().distance_squared_to(b.p[0]) > pow(REACH * (4.0 if b.size > 2.5 else 1.0) * _lens(), 2.0): return
	# how the sea stands round it: five heights and the bow through them (a height costs some 20 us in a storm, and there are 160 places to ask for)
	var c: Vector3 = Vector3.ZERO; for q: Vector3 in b.p: c += q / b.p.size()
	var R: float = 1.2 * b.size; var h0: float = water_y.call(c.x, c.z); var hx: float = water_y.call(c.x + R, c.z); var hx_: float = water_y.call(c.x - R, c.z); var hz: float = water_y.call(c.x, c.z + R); var hz_: float = water_y.call(c.x, c.z - R)
	var g := Vector2(hx - hx_, hz - hz_) / (2.0 * R); var bow := Vector2(hx + hx_ - 2.0 * h0, hz + hz_ - 2.0 * h0) / (2.0 * R * R)
	touched(t, 6.0); var wind := Vector3(SplashFlight.wind.x, 0.0, SplashFlight.wind.z).limit_length(1.0); var size: float = b.size; var band: float = 0.6 * float(k[2]); var n: int = k[0].size()
	for j in 160:      # (some of its points each time, so that all have had their turn within a sixth of a second)
		b.next = (int(b.get("next", 0)) + 37) % n; var i: int = b.next; var p := x * (k[0][i] as Vector3); if absf(p.y - level) > 0.8 * size + 1.0: continue
		var d := Vector2(p.x - c.x, p.z - c.z); var s := p.y - h0 - g.dot(d) - bow.dot(d * d); if absf(s) > band: continue
		var o := x.basis * (k[1][i] as Vector3); o.y = 0.0; var steep := o.length(); o = o.normalized() if steep > 0.05 else Vector3.ZERO; var lee := o.dot(wind)      # (-1: it looks into the wind, and the waves come from there)
		var here_ := smoothstep(-0.35, 0.30, _gully.get_noise_3d(p.x / size, p.z / size, t * 0.10))      # (a gully takes the wave in and throws it out again, a smooth flank lets it by: an even ring all round is a doily)
		edge.append([p - Vector3(0, s, 0), o * 0.9 + wind * 1.3, f * lerpf(1.0, 0.65, 0.5 + 0.5 * lee) * (1.0 if up > 0.0 else 0.6) * lerpf(0.25, 1.0, here_)])      # (and the wind and its waves take all that floats off to the lee)
	if edge.is_empty(): return
	var pool: bool = wash != null and id_ == _washes      # (where the water itself climbs, look/rock_wash.glsl makes the white of the strike and its spray: here only what drifts off and grows old)
	if pool and TouchPool.WAKE: edge.clear(); return      # (the pool's white goes into the map: a storm's own, look/wake_water.glsl, else this one's, look/sea_touch_wake.glsl)
	b.owed = minf(float(b.get("owed", 0.0)) + dt * (2.6 if pool else 6.0) * size * (0.3 + f), 4.0)
	while b.owed >= 1.0:
		b.owed -= 1.0; var q: Array = edge[rng.randi() % edge.size()]; var far := pow(rng.randf(), 2.0); _whites.append([q[0] + q[1] * far * 0.55 * size * f, rng.randf_range(0.10, 0.22) * size * (0.7 + 0.8 * far), q[2] * (1.0 - 0.6 * far)])
	# where a wave runs up against it, it is thrown up: in a few places, on the side it comes from, higher the faster it came (by the photo: one white burst at a time, the rest only pours. A slow swell only pours: thrown a hand high it was a row of white needles)
	if not pool and up > 1.6 and t > float(b.get("burst", -INF)):      # (a fair sea of 1.5 m only pours too: 2 Jan, seen in the film)
		var q: Array = []; var best := 0.25; for m in 10: var e: Array = edge[rng.randi() % edge.size()]; var o_: Vector3 = (e[1] - wind * 1.3) / 0.9; var hit: float = e[2] * (0.35 - o_.dot(wind)) * o_.length(); if hit > best: best = hit; q = e
		if q.is_empty(): return
		var o: Vector3 = (q[1] - wind * 1.3) / 0.9; b.burst = t + rng.randf_range(0.35, 1.1) * sqrt(size / 2.0); var u := clampf(5.5 * up, 2.5, 13.0) * rng.randf_range(0.7, 1.15); var who := rng.randi() % 4096; var along := Vector3(-o.z, 0, o.x)
		for m in 3:      # three fans beside each other, the middle one first and highest (one after the other: the rows of a fan are joined, _jet). What leads is thin and fast, what follows wide and slow
			var at: Vector3 = q[0] + along * [0.0, -0.20, 0.17][m] * size - o * 0.02 * size; var u_ := u * (1.0 if m == 0 else rng.randf_range(0.5, 0.8))
			for j in 5: _later.append({"t": t + 0.155 * m + j * 0.03, "at": at, "v": (o * 0.30 + along * [0.0, -0.25, 0.22][m]) * u_ * 0.8, "r": size * lerpf(0.05, 0.20, j / 4.0), "u": u_ * (1.0 - 0.14 * j), "rise": lerpf(1.10, 1.38, j / 4.0), "who": who + m * 7 + j / 16.0, "jet": j, "kind": 0, "lean": atan2(o.z, o.x), "bias": 0.55, "drop": 0.0035})
		_whites.append([q[0] + o * 0.12 * size, 0.30 * size, 1.0])

## the hollow shuts behind it and throws up a last, narrow gush: a real one leans, and comes a moment after (sqrt(2 r / g) and a little)
func _closes(b: Dictionary, t: float) -> void:
	var r: float = b.hole_r; var u: float = b.hole_u; var vol: float = b.hole; b.hole = 0.0; b.hole_r = 0.0; b.hole_u = 0.0; if u < 2.2 or r > 1.2: return      # (a ship leaves no hole that shuts: its bow stays in)
	var wait := 1.15 * sqrt(2.0 * r / 9.81); var up := minf(0.66 * u, 2.6 * sqrt(9.81 * 2.0 * r) + 1.0) * wild(u)
	var way := rng.randf() * TAU; var lean := Vector3(cos(way), 0, sin(way)) * up * rng.randf_range(0.15, 0.45); var who := rng.randi() % 4096      # one column: its tip first and fastest, wider and slower toward its foot, all of it leaning one way
	for k in 7: _later.append({"t": t + wait + k * 0.028, "at": b.hole_at, "v": lean, "r": r * lerpf(0.16, 0.50, k / 6.0), "u": up * (1.0 - 0.11 * k), "rise": lerpf(1.50, 1.32, k / 6.0), "who": who + k / 16.0, "jet": k})
	_later.append({"t": t + wait, "add": vol * 0.5, "at": b.hole_at, "r": r})

func _throw(b: Dictionary, i: int, at: Vector3, t: float, v: Vector3, r: float, u: float, rise: float, kind: int, lean := 0.0, bias := 0.0, wet := 1.0, y := INF) -> void:
	if u < 0.12: return
	if kind != 2: v += b.with      # (thrown off moving water: it goes on with it. What runs off a body goes with the body)
	var last: int = b.row[i] if t - b.row_t[i] < (0.10 if kind == 3 else 0.06) * slow(b.r[i]) and b.row_t[i] > -INF and kind != 2 else -1
	var q := {"at": at, "t": t, "v": v, "r": r, "u": u, "rise": rise, "drop": (0.0030 + 0.011 * minf(b.r[i], 0.6)) * (0.8 if kind == 2 else 1.0) * lerpf(0.5, 1.0, wet), "kind": kind, "before": last if kind != 2 else at.y - y, "who": b.who[i] + (b.nth[i] % 16) / 16.0, "lean": lean, "bias": bias}
	b.nth[i] += 1; var e := _put(q, y); if kind != 2: b.row[i] = e; b.row_t[i] = t

func _put(q: Dictionary, y := INF) -> int:
	if SprayParcels.now and (q.r > 1.0 or CLOUD) and q.kind != 2: SprayParcels.now.throw_(q, LagoonWaterField.SURFACE_Y)      # (a ship's: flown one by one with the storm's own spray)
	touched(q.t); var e := _slot; _slot = (_slot + 1) % ROWS; thrown += 1; _new = true; _when[e] = q.t + SplashFlight.life(q.u); _fly = mini(_fly + 1, ROWS); _flying = maxf(_flying, q.t + SplashFlight.life(q.u)); var at: Vector3 = q.at
	q.clock = q.t - zero; _img.set_pixel(0, e, Color(at.x, at.y, at.z, q.t - zero)); _img.set_pixel(1, e, Color(q.v.x, q.v.y, q.v.z, q.r)); _img.set_pixel(2, e, Color(q.u, q.rise, q.drop, q.kind)); _img.set_pixel(3, e, Color(q.before, q.who, q.lean, q.bias))
	if log_on: q.slot = e; log.append(q)
	if _marks.size() < 200: _marks.append([q, y if is_finite(y) else at.y])
	return e

## where one or two of a row's drops come down: a dimple with its own small ring, and white where it was a clot (a few rows a tick: they are in the air long enough)
var _marks: Array = []
func _mark(m: Array) -> void:
	var q: Dictionary = m[0]; var level: float = m[1]; var j: int = rng.randi() % (4 if SplashFlight.runs(q) else 8) * 3 + (0 if q.kind == 3 or (rng.randf() < 0.5 and q.kind != 2) else 1); var d := SplashFlight.drop(q, j); var s := SplashFlight.lands(d, level); if s > 3.0: return
	var w := SplashFlight.fly(d.p, d.v, d.k, s, d.air); w.y = level; _land.append([q.t + s, w, (0.09 + 1.3 * d.r) * (1.7 if q.kind == 3 else 1.0) if d.clot else 0.042, clampf(9.0 * d.r, 0.08, 0.8) * (0.25 if q.kind == 2 else 0.55 if q.kind == 3 else 1.0) if d.clot else 0.0, clampf(1.4 * d.r, 0.005, 0.02)])

## after every body has moved: once a tick
func tick(dt: float, t: float) -> void:
	var us := Time.get_ticks_usec(); t_ = t; _dt += dt
	for k in mini(_marks.size(), 4): var m: Array = _marks.pop_front(); for j in (4 if m[0].kind == 3 else 3 if m[0].r < 0.6 else 2): _mark(m)      # (what a bow throws off lands in one strip along each side)
	var k0 := 0
	while k0 < _later.size():      # (in their order)
		var q: Dictionary = _later[k0]; if q.t > t: k0 += 1; continue
		_later.remove_at(k0)
		if q.has("add"): _hollows.append([q.at, q.r, -q.add]); continue
		q.merge({"kind": 4, "before": _jet if q.jet > 0 else -1, "lean": 0.0, "bias": 0.0, "drop": 0.004 + 0.012 * minf(q.r, 0.5)}); _jet = _put(q)
	for k in range(_land.size() - 1, -1, -1):
		var q: Array = _land[k]; if q[0] > t: continue
		_land.remove_at(k); _dimples.append([q[1], q[2], q[4]]); if q[3] > 0.0: _whites.append([q[1], q[2] * 1.6, q[3]])
	touch_us = _us + Time.get_ticks_usec() - us; _us = 0

## once a drawn picture: what was gathered goes to the water, the rows to the drops
var _dt := 0.0
func flush() -> void:
	if not _named and pool.ready_ok: _named = true; RenderingServer.global_shader_parameter_set("sea_touch_top", pool.top); RenderingServer.global_shader_parameter_set("sea_touch_white", pool.white)      # (once, while the place loads: handing a picture over anew costs every material that reads it)
	var stay := t_ < until; if stay != awake: _wake(stay)
	if _warm > 0 and not awake: _warm -= 1; _drops.multimesh.visible_instance_count = EACH; _sheet.multimesh.visible_instance_count = 1; _mist.multimesh.visible_instance_count = MIST; _drops.visible = _warm > 0; _sheet.visible = _warm > 0; _mist.visible = _warm > 0      # (drawn with nothing in them while the place loads: their programs are built then, not at her first splash)
	if not awake: _dimples.clear(); _whites.clear(); _patches.clear(); _hollows.clear(); _dt = 0.0; return
	_carried(); _follow()
	for id in _bodies:
		var b: Dictionary = _bodies[id]
		if wash != null and id == _washes:      # (round a rock with a pool of its own the water finds its way there. The room its balls take in the waves stood on the ledge a second time, as a white tower)
			for i in b.fed.size(): _settle(b, i)
			if TouchPool.WAKE and not _skins.has(id): _furrow(b)
			continue
		for i in b.fed.size():
			var q := _load(b, i); var f: Vector4 = b.fed[i]; if absf(q.w - f.w) < 1e-6 and Vector3(q.x - f.x, q.y - f.y, q.z - f.z).length_squared() < 1e-6: continue
			if pool.room() < 2: break
			pool.add(Vector3(f.x, 0, f.y), f.z, -f.w); pool.add(Vector3(q.x, 0, q.y), q.z, q.w); b.fed[i] = q
		if TouchPool.WAKE: _furrow(b)
	for q in _hollows: pool.add(_rests(q[0]), 0.7 * q[1], -q[2]); pool.add(_rests(q[0]), 2.0 * q[1], q[2])
	if TouchPool.WAKE and _dt > 0.0: _stirs(_dt)
	_foam(_dt)
	for q in _dimples: pool.dimple(_rests(q[0]), q[1], q[2])
	_dimples.clear(); _whites.clear(); _hollows.clear(); if _dt > 0.0: pool.step(minf(_dt, 0.05)); _dt = 0.0
	if _new: _tex.update(_img); _new = false
	var flying := t_ < _flying; _drops.visible = flying; _sheet.visible = flying; _mist.visible = flying; var fl_ := 0.0 if SprayParcels.now == null else 2.0 if CLOUD else 1.0
	if flying and fl_ != _flown:
		_flown = fl_
		for m: ShaderMaterial in _mats: m.set_shader_parameter("flown", fl_)      # (only when it changes)
	if not flying: _fly = 0; return
	while _fly > 0 and _when[posmod(_slot - _fly, ROWS)] < t_: _fly -= 1
	_drops.multimesh.visible_instance_count = _fly * EACH; _sheet.multimesh.visible_instance_count = _fly; _mist.multimesh.visible_instance_count = _fly * MIST
	if HazeProgram.ball != _cabin: _cabin = HazeProgram.ball; for m: ShaderMaterial in _mats: m.set_shader_parameter("dry_ball", _cabin)
	for m: ShaderMaterial in _mats: m.set_shader_parameter("now", t_ - zero); m.set_shader_parameter("newest", posmod(_slot - 1, ROWS)); m.set_shader_parameter("wind", SplashFlight.wind)

func _wake(on: bool) -> void:
	awake = on; wear(on)
	if not on: _drops.visible = false; _sheet.visible = false; _mist.visible = false; RenderingServer.global_shader_parameter_set("sea_touch_at2", Vector4.ZERO); return
	if t_ - zero > 600.0: zero = t_; _img.fill(Color(0, 0, 0, 0)); _new = true
	pool.fresh = true; for id in _bodies: for i in _bodies[id].fed.size(): _settle(_bodies[id], i)

## what goes along the top faster than its own waves can run throws the water apart: it leaves a furrow with a rim, and that runs off to both sides as the two arms of a wake. Left behind on every metre of its way, never taken back.
## (A thin body only makes room for itself, _load: each spot sees it for a few hundredths of a second, and at 5 m/s the water stood 2 cm high beside her. Real ones push, and throw)
const FURROW := 0.85         # its depth and width, x those of what lies under water
func _furrow(b: Dictionary) -> void:
	var c := Vector3.ZERO; var under := 0.0; var up := 0.0
	for i in b.p.size(): var q := _load(b, i); c += Vector3(q.x, 0.0, q.y) * q.w; under += q.w; up = maxf(up, 1.0 - maxf(absf(float(b.p[i].y) - float(b.y[i])) - float(b.r[i]), 0.0) / (0.6 * float(b.size)))
	if under < 1e-6: b.dug = false; return
	c /= under; var was: Vector3 = b.dug_at; var on: bool = b.dug; b.dug = true; b.dug_at = c; var d := Vector2(c.x - was.x, c.z - was.z).length(); if not on or d > 1.5 * float(b.size) + 0.5 or d < 1e-4 or pool.room() < 2: return
	var a := FURROW * pow(maxf(under, 1e-6), 0.667) * smoothstep(0.35, 1.5, float(b.way.length()) / sqrt(9.81 * 2.6 * float(b.size))) * maxf(up, 0.0) * d; if a < 1e-6: return
	pool.add(c.lerp(was, 0.5), 0.8 * float(b.size), -a); pool.add(c.lerp(was, 0.5), 2.0 * float(b.size), a)

## what every part of a body stirs on its way since the last picture (look/sea_touch_wake.glsl). At the top it beats air in, from a walk's pace (1.2 m/s) on and fully from 5: slower water closes smoothly behind it. A part that runs deeper sends up a smooth boil only,
## the less the deeper. So nobody says how long or how white a wake is: it comes from how fast what goes along the top
const BEATS := Vector2(1.2, 5.0)
func _stirs(dt: float) -> void:
	for id in _bodies:
		var b: Dictionary = _bodies[id]; var n: int = b.p.size(); var deep := 2.0 * float(b.size); var mid := Vector2.ZERO; var way: Vector2 = b.way.normalized(); var lo := INF; var hi := -INF
		for q0: Vector3 in b.p: var q := _rests(q0); var a := q.x * way.x - q.z * way.y; lo = minf(lo, a); hi = maxf(hi, a)
		for i in n:
			var p: Vector3 = _rests(b.p[i]); var q: Vector3 = b.from[i]; b.from[i] = p; var R: float = b.r[i]; var s: float = (p.y - b.y[i]) / R; mid += Vector2(p.x - q.x, q.z - p.z) / (n * dt)
			if b.n < 2 or s > 0.9 or p.distance_to(q) > 3.0 * dt * (b.v[i] as Vector3).length() + 0.15: continue      # (it has just been woken, or set elsewhere)
			var near := exp(-maxf(-s - 1.0, 0.0) * R / deep) * (1.0 - smoothstep(0.5, 0.9, s)); var v := Vector2(p.x - q.x, p.z - q.z).length() / dt; if near < 0.06 or v < 0.15: continue
			var open := 1.0 - smoothstep(0.6, 2.2, (-s - 1.0) * R / deep); var aft := smoothstep(0.42, 0.88, (hi - p.x * way.x + p.z * way.y) / maxf(hi - lo, 0.3 * float(b.size))) if n > 2 else 1.0      # (0 at her head, 1 behind her hips: before that the water still clings to her, and white there hid her)
			pool.stir(q, p, R, near, pool.law.x * v * near * lerpf(0.5, 1.0, aft), smoothstep(BEATS.x, BEATS.y, v) * open * lerpf(0.15, 1.0, aft))
		b.way += (mid - b.way) * minf(dt / 0.4, 1.0)
		var e_: Array = b.get("edge", []); for j in mini(e_.size(), 14):      # the water boils along its edge, and runs out from it
			var q: Array = e_[(j * 7 + b.n) % e_.size()]; var at := _rests(q[0]); var w: float = q[2]; pool.stir(at, at + (q[1] as Vector3) * (w * dt), 0.22 * float(b.size), -1.0, 0.9 * w, 0.58 * w)

## the two small squares lie round the nearest body that is at the surface (or the last ring), the big one round the eye
## white does not appear, it spreads: what lands gives its foam over SPREAD seconds, wider and wider. What falls near by at the same time is one patch
const SPREAD := 0.45
var _patches: Array = []; var _beat := 0      # [where, radius, cover, age, s it has not been laid for]
func _foam(dt: float) -> void:
	for q in _whites:
		q[0] = _rests(q[0]); var own := true
		for p: Array in _patches: if p[3] < 0.12 and p[0].distance_squared_to(q[0]) < 0.2 * p[1] * p[1] and q[1] < 1.5 * p[1]: p[2] = minf(p[2] + q[2] * minf(q[1] * q[1] / (p[1] * p[1]), 1.5), 1.2); own = false; break
		if own: _patches.append([q[0], q[1], q[2], 0.0, 0.0])
	if dt <= 0.0: return
	for k in range(_patches.size() - 1, -1, -1): var p: Array = _patches[k]; if p[3] >= SPREAD: _patches.remove_at(k)
	# the water takes no more than so many patches a step (TouchPool.FOAM). A big ship makes more: then they take turns, each with what it is owed, or the last ones, her outer lanes, were never laid
	var turns := ceili(_patches.size() / (0.9 * TouchPool.FOAM)); _beat += 1
	for k in _patches.size():
		var p: Array = _patches[k]; var f: float = p[3] / SPREAD; var d := minf(dt, SPREAD - p[3]); p[3] += dt; p[4] += d
		if turns < 2 or (k + _beat) % turns == 0: pool.whiten(p[0], p[1] * lerpf(0.65, 1.25, f), p[2] * p[4] / SPREAD * 1.25); p[4] = 0.0

var _named := false; var _warm := 4; var _on := ""
## where the water rests that the body nearest the eye lies in; one answer for all that is near it
func _carried() -> void:
	var sea := FftSea._published as FftSea; var b: Dictionary = _bodies.get(_on, {}); var rest_: bool = sea != null and not b.is_empty() and b.size <= 2.5 and sea.params.get("breakers", false)
	if rest_ != _at_rest: _at_rest = rest_; _push = Vector2.ZERO; pool.fresh = true
	if rest_: var p: Vector3 = b.p[mini(3, b.p.size() - 1)]; _push = sea.push_at(p.x, p.z)
	RenderingServer.global_shader_parameter_set("sea_touch_rest", Vector4(_push.x, _push.y, 1.0 if rest_ else 0.0, 0.0))
func _follow() -> void:
	var eye := _eye(); var best := INF; var at := Vector3.INF; var was := _on
	for id in _bodies:
		var b: Dictionary = _bodies[id]; var c := Vector3.ZERO; var n := 0
		for i in b.fed.size(): if absf(b.p[i].y - b.y[i]) < 3.0 * b.size + b.r[i]: c += b.p[i]; n += 1
		if n == 0: continue
		c /= n; var d := eye.distance_to(c) * (0.7 if id == was else 1.0); if d < best: best = d; at = c; _on = id
	if _on != was and best < INF: var sc := 4.0 if float(_bodies[_on].size) > 2.5 else 1.0; if sc != pool.scale: pool.scale = sc; pool.fresh = true; for id in _bodies: for i in _bodies[id].fed.size(): _settle(_bodies[id], i)
	if best < REACH * pool.scale * _lens(): _last = t_
	elif not _dimples.is_empty() and t_ - _last > 2.0: var p: Vector3 = _rests(_dimples[-1][0]); if Vector2(p.x - pool.middle[0].x, -p.z - pool.middle[0].y).length() > 1.4: at = _dimples[-1][0]
	if at != Vector3.INF:
		var back := Vector2.ZERO
		if TouchPool.WAKE and best < INF: var b: Dictionary = _bodies[_on]; back = b.way.normalized() * minf(b.way.length() / 2.0, 1.0); pool.wide = clampf((0.8 if _skins.has(_on) else 2.6) * float(b.size), 0.3, 12.0); _age(float(b.size))
		for l in 2: pool.middle[l] = Vector2(at.x, -at.z) - _push - back * TouchPool.SIZE[l] * pool.scale * 0.25      # (most of it behind her: there her wake is)
	var e2 := Vector2(eye.x, -eye.z) - _push; if pool.scale > 1.0 and at != Vector3.INF: var q2 := Vector2(at.x, -at.z) - _push; e2 = q2 + (e2 - q2).limit_length(0.22 * TouchPool.SIZE[2] * pool.scale)      # (a ship is looked at from farther off than the big square reaches: it lies toward her then)
	pool.middle[2] = e2; var m: Array = pool.middle
	RenderingServer.global_shader_parameter_set("sea_touch_at", Vector4(m[0].x, m[0].y, m[1].x, m[1].y)); RenderingServer.global_shader_parameter_set("sea_touch_at2", Vector4(m[2].x, m[2].y, pool.scale, 1.0 + _washed()))
var _last := -INF
## what a rock breaks lives longer than what a swimmer does, the white a little, the air under it much longer: the sea round it stays pale and cloudy where the foam has gone (a critic, beside the photo: "flat white", "clear glassy rock carries on below")
var _aged := false
func _age(size: float) -> void:
	if not _skins.has(_on): if _aged: pool.law = TouchPool.LAW; _aged = false
	if not _skins.has(_on): return
	_aged = true; var k := clampf(pow(size / 0.4, 0.5), 1.0, 5.0) / pow(pool.scale, 1.5); pool.law = Vector4(TouchPool.LAW.x, TouchPool.LAW.y * k * 0.8, TouchPool.LAW.z * clampf(pow(size / 0.4, 0.5), 1.0, 4.0), 0.05 if wash == null else 0.16)
## how hard the thing that stands nearest to the eye is washed, 0..1, the last seconds (look/sea_top: thin water over it is white then)
func _washed() -> float: var b: Dictionary = _bodies.get(_on, {}); return float(b.get("foams", 0.0)) if _skins.has(_on) else 0.0

func _process(_d: float) -> void: flush(); _tell_plane()

# ------------------------------------------------------------------ in the game
var services = null; var girl = null
func plug_ready(s) -> void: services = s; var gr := get_parent(); girl = gr.girl if gr != null and "girl" in gr else null
func plug_tick(dt: float, s) -> void:
	services = s; var t: float = s.clock.t
	if girl != null and not girl.pose.is_empty(): her(girl.pose, dt, t, level_at)
	for v in get_tree().get_nodes_in_group("vessels"): _vessel(v, dt, t)
	for v in get_tree().get_nodes_in_group("sea_stones"): stone("stone %d" % v.get_instance_id(), v, dt, t, level_at)      # a rock, a pillar, a buoy: put into this group it stands in the sea
	for c in get_tree().get_nodes_in_group("companions"):      # Atlas: his round body, and his two long wings behind it
		var a = c.get("atlas"); if a == null or not c.get("begun") or a.get("now_") == null: continue
		var x: Transform3D = a.now_; if absf(level_at(x.origin.x, x.origin.z) - x.origin.y) > 1.5 or _eye().distance_squared_to(x.origin) > 900.0: gone("atlas"); continue
		move("atlas", PackedVector3Array([x.origin, x * Vector3(-0.11, 0.05, 0.10), x * Vector3(0.11, 0.05, 0.10)]), ATLAS_R, ATLAS_V, dt, t, level_at)
	tick(dt, t)
static var ATLAS_R := PackedFloat32Array([0.16, 0.07, 0.07]); static var ATLAS_V := PackedFloat32Array([0.0150, 0.0010, 0.0010])
## a ship (adapters/godot/vessel_rig.gd): the balls it is felt with, gathered into a dozen parts once (parts_of). Until 2 Jan 2027 nobody told the sea that it was there: it ran under the hull as if that were a picture hung over it (Gary: "Water surface not reacting correctly to half submerged objects.")
var _hulls := {}; var _goes := {}      # (where each ship was a step ago)
func _vessel(v: Node3D, dt: float, t: float) -> void:
	var id := "ship %d" % v.get_instance_id(); var x: Transform3D = v.frame() if v.has_method("frame") else v.global_transform; var deep := level_at(x.origin.x, x.origin.z) - x.origin.y
	if deep > 6.0 or deep < -12.0 or _eye().distance_squared_to(x.origin) > 6400.0: gone(id); return
	if v.get("rec") is Dictionary and v.rec.has("hull_balls"):
		hull(id, x, v.rec.hull_balls, dt, t, level_at); var was: Vector3 = _goes.get(id, x.origin); _goes[id] = x.origin; var v_ := (x.origin - was) / maxf(dt, 1e-3); deck(id, v, v_ if v_.length() < 30.0 else Vector3.ZERO, level_at, v.rec.hull_balls, x)
## the same for a hull without the game round it (a workbench, a wreck, a buoy): where it lies now, and the balls [x, y, z, radius] it is made of in its own frame. Call it every step; they are gathered once
func hull(id: String, x: Transform3D, balls: Array, dt: float, t: float, water_y: Callable) -> void:
	if not _hulls.has(id): _hulls[id] = parts_of(balls)
	var h: Array = _hulls[id]; var p := PackedVector3Array(); for q: Vector3 in h[0]: p.append(x * q)
	move(id, p, h[1], h[2], dt, t, water_y)
## many small balls [x, y, z, radius] as a few: the largest stands as it is, the rest by the yard and a half they lie in. Out: places, radii, volumes m3
static func parts_of(balls: Array) -> Array:
	var big: Array = balls[0]; for b: Array in balls: if b[3] > big[3]: big = b
	var cells := {}; var at := PackedVector3Array([Vector3(big[0], big[1], big[2])]); var r := PackedFloat32Array([big[3]]); var vol := PackedFloat32Array([4.189 * pow(maxf(big[3], 0.001), 3.0)])
	for b: Array in balls:
		if b == big: continue
		var k := Vector3i(roundi(b[0] / 1.5), roundi(b[1] / 1.5), roundi(b[2] / 1.5)); var c: Array = cells.get_or_add(k, [Vector3.ZERO, 0.0, 0.0, 0]); var w: float = b[3] * b[3] * b[3]; var p := Vector3(b[0], b[1], b[2]); c[0] += p * w; c[1] += w; c[2] += p.length_squared() * w; c[3] += 1
	for c: Array in cells.values():
		var m: Vector3 = c[0] / c[1]; var R: float = sqrt(maxf(c[2] / c[1] - m.length_squared(), 0.0)) + pow(maxf(c[1] / c[3], 1e-9), 0.3333); var u := minf(4.189 * c[1], 2.5 * R * R * R); if u > 0.04: at.append(m); r.append(R); vol.append(u)
	return [at, r, vol]
func level_at(x: float, z: float) -> float: return LagoonWaterField.SURFACE_Y if services == null or services.water == null else services.water_y(x, z)

## her, as fourteen beads: head, chest (with the pack on it), belly, hips, and along each arm and leg. Together .052 m3
const HER_R := [0.105, 0.15, 0.125, 0.135, 0.075, 0.055, 0.045, 0.075, 0.055, 0.045, 0.040, 0.040, 0.040, 0.040]
const HER_V := [0.0048, 0.0135, 0.0078, 0.0085, 0.0042, 0.0020, 0.0010, 0.0042, 0.0020, 0.0010, 0.0008, 0.0006, 0.0008, 0.0006]
const HER_DEEP := 4.2      # m her hips are down: her highest hand is a metre and a quarter over them, the water makes room for her down to eight times her size (1.9 m, _load), and a metre for the waves. There, and while the water sleeps, she is not followed
func her(o: Dictionary, dt: float, t: float, water_y: Callable) -> void:
	if not (o.has("legL") and o.has("armL") and o.has("pelvisMat") and o.has("chestMat")): return
	var hip: Vector3 = o.pelvisMat.origin
	if not awake and hip.y < water_y.call(hip.x, hip.z) - HER_DEEP: gone("girl"); t_ = t; return
	var chest: Vector3 = o.chestMat.origin; var p := PackedVector3Array([o.headMat.origin + o.headMat.basis.y * 0.06, chest + o.chestMat.basis.z * 0.03, hip.lerp(chest, 0.5), hip])
	for k in ["legL", "legR"]: var ik: Dictionary = o[k].ik; p.append(hip.lerp(ik.mid, 0.62)); p.append((ik.mid as Vector3).lerp(ik.eff, 0.35)); p.append(ik.eff)
	for k in ["armL", "armR"]: var ik: Dictionary = o[k]; p.append(ik.mid); p.append(ik.eff)
	move("girl", p, PackedFloat32Array(HER_R), PackedFloat32Array(HER_V), dt, t, water_y); _wade("girl", p, PackedFloat32Array(HER_R), dt, water_y)

## a bubble opens at the surface: a small ring
func ring(p: Vector3, hard: float) -> void: if _eye().distance_squared_to(p) < 36.0: touched(t_, 2.5); _dimples.append([p, 0.026, 0.0035 * hard])

func touched(t: float, stay := STAY) -> void: until = maxf(until, t + stay)
## a long lens brings what is far off near: how many times nearer than the game's own 70 degrees
func _lens() -> float: var c := get_viewport().get_camera_3d() if is_inside_tree() else null; return maxf(0.70 / tan(deg_to_rad(c.fov) * 0.5), 1.0) if c != null else 1.0
func _eye() -> Vector3: var c := get_viewport().get_camera_3d() if is_inside_tree() else null; return c.global_position if c != null else Vector3.ZERO
