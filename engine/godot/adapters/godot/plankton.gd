## Plankton 1.0.0 (thread "Make creatures glow through the plankton", 29 Dec 2026; Gary: "Creatures moving through water would shine and leave light trails"): glowing plankton in the dark sea.
## Ported from the Unreal era's fluid lab (openocean/fluidlab/fluidlab_vortex_v47.py): a box of water round the eye that what swims pushes about (look/plankton_water.glsl), the soft light of it
## (look/plankton_haze.glsl) and its sparks (look/plankton_spark.gdshader). Nothing is drawn on a body: whatever shines is water that was touched or torn, so each animal is told by how it moves.
##   actors, schools, parts_fn   who swims here, as LeafMovers has them (parts_fn: id -> Callable() -> Array of [front, back, radius])
##   lux       Callable() -> the light on the sea: over DARK nothing of it could be seen, and nothing is worked out
##   strength  how much plankton is in the water, 0 to 1
## It adds nothing to a day's picture and costs nothing there. Environment: AO_PLANKTON=0 = off.
class_name Plankton
extends Node3D

const DARK := 60.0                                  # lux on the sea (as blockout/blockout_night.gd)
const WATER := Vector3i(64, 32, 64)                 # cells of water, and twice as many each way of plankton
static var CELL := 0.15                                  # m
const SPARKS := 8192                                # 128 a row
const BODIES := 96
const ROUNDS := 14                                  # of the pressure (it starts from the last frame's)
const LONGEST := 1.0 / 30.0
const AHEAD := 0.30                                 # of the box's width: its middle lies that far before the eye
const REACH := 8.0                                  # s after the last stir it is dark again
const HUE := Vector3(0.0, 0.6976, 11.3244)          # the tank's plankton blue (hue 233), luminance 1
const SPARK := Vector3(0.0, 0.70, 11.3)              # a spark's: the glow's own blue; white hot only in the heart of the brightest (look/agx_post living()). It had more green and some red in it, was no longer taken for living light and went pale and icy (Gary, 30 Dec 2026: "should they be neon blue/white hot too")
const THICK := 0.30                                 # m: a thicker body than this takes less of its cells' water along
const LAYER := 1 << 3                               # the eye's own layer, as the marine snow
static var frame8 := 0.0      # WorldRoot.noise_frame, each frame
static var lit := -99      # the picture in which the water glows (look/agx_post living())
static var marked := -1      # the picture whose alpha tells what covers the sky (Haze, look/agx_post)
static var ON := OS.get_environment("AO_PLANKTON") != "0"

var actors = null; var schools: Array = []; var parts_fn := {}; var lux := Callable(); var strength := 1.0; var water_y := 1e4
var haze_gain := 0.017; var trail_gain := 0.0034; var spark_gain := 0.6      # cd/m2 (v47: haze 0.12 x 0.07, after-glow 0.12 x 0.02 x 0.25 x 2, sparks 0.8; sparks up from 0.45 on 30 Dec, a pure blue looks darker)
var eye_most := 24.0                                # the eye's opening counts up to here (the tank's night eye was 11.6): in deeper dark the glow stays a glow
var skin_v := Vector2(0.06, 1.0); var after_s := 1.9; var sparks_m3 := 1600.0; var flash_s := 0.28; var tires_s := 0.35      # (v47: 0.3 and 2.5 m/s, 1.5 s, 0.6 s, 0.5 s; short since 29 Dec, Gary: "the overall glow should hug them more tightly. Maybe shorten the half life?")
var rows_of := {}      # id -> its parts as they go now, four rows each, for whoever has points on its skin (plankton_skin.gd put_boned)
var skin_gain := 0.045; var see_ := 0.0; var water_tex := Texture3DRD.new(); var map_tex := Texture3DRD.new()      # what PlanktonSkin asks for
const SLIM := {"girl": 0.85, "atlas": 0.9}      # whose trail is kept slim, and how much (look/plankton_water.glsl): they are in every picture, and the eye belongs to the animals. AO_SLIM=0 = as on 30 Dec
static var SLIM_ON := OS.get_environment("AO_SLIM") != "0"
static func slim(id) -> float: return float(SLIM.get(id, 0.0)) if SLIM_ON else 0.0
const SPLASH := Vector3(0.0005, 0.026, 0.19) # nits
var _glows := false; var _was_mid := Vector3.ONE * 1e6; var awake := 0.0; var bodies := 0; var _ticks := 1; var middle := Vector3.ZERO; var eye: Camera3D = null
var fx: Haze; var _t := 0.0; var _frame := 0; var _last := {}; var _seen := {}; var _at := -1; var _quad: MeshInstance3D; var _pts: MultiMeshInstance3D; var _mq: ShaderMaterial; var _mp: ShaderMaterial; var _spark_tex := Texture2DRD.new()
var rd: RenderingDevice; var _sh := {}; var _pipe := {}; var _tex := {}; var _all: Array[RID] = []; var _sets := {}; var _now: RID; var _buf: RID; var _spk: RID; var _lin: RID; var _side := 0; var bad := false

func _init() -> void: name = "Plankton"; top_level = true

## Animals no list of the game names tell of themselves (blockout/blockout_stir.gd: the anemone's fish, what hunts in the caves): this one, here, goes so fast, for this tick
static var live: Plankton = null
static func lives() -> bool: return is_instance_valid(live) and live.is_inside_tree() and not live.bad
var _told := []; var _told_at := -1
func tell(p: Vector3, v: Vector3, r: float) -> void:
	var tick := Engine.get_physics_frames()
	if tick != _told_at: _told = []; _told_at = tick
	_told.append([p, v, r])
func _ready() -> void:
	if not ON or RenderingServer.get_rendering_device() == null: set_process(false); return
	RenderingServer.call_on_render_thread(func(): build(RenderingServer.get_rendering_device()); FirstPicture.hand_out(_give))
	fx = Haze.new(self)
	# after the stars seen from below (adapters/godot/star_field.gd, 4): they multiply what is behind them, and the glow is before them, not behind
	_mq = ShaderMaterial.new(); _mq.shader = load("res://look/plankton_haze.gdshader"); _mq.render_priority = 5; _mq.set_shader_parameter("haze", fx.tex)
	_quad = MeshInstance3D.new(); _quad.mesh = QuadMesh.new(); _quad.material_override = _mq; _quad.extra_cull_margin = 16384.0
	_mp = ShaderMaterial.new(); _mp.shader = load("res://look/plankton_spark.gdshader"); _mp.render_priority = 6; _mp.set_shader_parameter("sparks", _spark_tex)
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = QuadMesh.new(); mm.instance_count = SPARKS; mm.custom_aabb = AABB(Vector3.ONE * -1e4, Vector3.ONE * 2e4); _pts = MultiMeshInstance3D.new(); _pts.multimesh = mm; _pts.material_override = _mp
	for g: GeometryInstance3D in [_quad, _pts]: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED; g.layers = LAYER; g.visible = false; add_child(g)

var _home: Node = null
## her hands shine where the water shears at them: once, as soon as she has been built (her model comes later than this). Her suit and face have no points: tried 29 Dec, their belts, seams and
## goggles count as edges and lit up like strings of beads; without them she is a clear dark shape in her own light
func _dress() -> void:
	if not _home.ready_done: return
	var g := _home; _home = null
	for mi in g.find_children("girl_hands_LOD0", "MeshInstance3D", true, false): PlanktonSkin.put_boned(mi, self, "girl", 3500)
	for mi: MeshInstance3D in g.girl.find_children("girl_*", "MeshInstance3D", true, false): PlanktonSkin.light(mi, self, {"share": 0.35})      # (she swims in the middle of her own glow: lit as fully as it, her suit melted into the water)

func _give() -> void: if not bad: _spark_tex.texture_rd_rid = _tex.sparks; water_tex.texture_rd_rid = _tex.w2; map_tex.texture_rd_rid = _tex.map

## the game's own sea: its eye, its light, everyone in it
func live_in(g: Node) -> void:
	live = self
	actors = g.actors; schools = g.school_nodes; parts_fn["girl"] = func() -> Array: var a = g.girl.body.motor.act; return [] if a.kind == "aboard" and a.phase == "seated" else g.girl.parts()      # (in the ship she stirs no sea)
	lux = func() -> float: return float(g.world_root.state.get("total", 1e6)); live_eye = func() -> float: return g.world_root.exposure
	_home = g
	water_y = g.world_root.water.level; join(g.world_root.compositor())

## the pass that looks along the view rays goes to the camera's own list (WorldRoot's compositor)
func join(c: Compositor) -> void: if fx != null and c != null and not fx in c.compositor_effects: c.compositor_effects = c.compositor_effects + [fx]

static func _vol(d: RenderingDevice, n: Vector3i, f: int) -> RID:
	var q := RDTextureFormat.new(); q.texture_type = RenderingDevice.TEXTURE_TYPE_3D; q.width = n.x; q.height = n.y; q.depth = n.z; q.format = f
	q.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var t := d.texture_create(q, RDTextureView.new()); d.texture_clear(t, Color(0, 0, 0, 0), 0, 1, 0, 1); return t

func build(device: RenderingDevice) -> void:
	rd = device; var code := FileAccess.get_file_as_string("res://look/plankton_water.glsl")
	for s: String in ["CARRY", "BODIES", "PILED", "PRESS", "TURN", "DRIFT", "FLOW", "GLOW", "SPARKS", "MAP", "NOISE"]:
		var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = code.replace("#version 450\n", "#version 450\n#define STEP_%s\n" % s)
		var sp := rd.shader_compile_spirv_from_source(src)
		if sp.compile_error_compute != "": push_error("plankton_water.glsl %s: %s" % [s, sp.compile_error_compute]); bad = true; return
		_sh[s] = rd.shader_create_from_spirv(sp, "plankton " + s); _pipe[s] = rd.compute_pipeline_create(_sh[s]); _all.append_array([_pipe[s], _sh[s]])
	const H := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; const F := RenderingDevice.DATA_FORMAT_R32_SFLOAT
	for k: String in ["w0", "w1", "w2"]: _tex[k] = _vol(rd, WATER, H)
	for k: String in ["d0", "d1", "d2", "f0", "f1"]: _tex[k] = _vol(rd, WATER * 2, H)
	for k: String in ["p0", "p1", "pile"]: _tex[k] = _vol(rd, WATER, F)
	_tex.map = _vol(rd, WATER / 2, F); _tex.noise = _vol(rd, Vector3i(64, 64, 64), F)
	var q := RDTextureFormat.new(); q.width = 128; q.height = SPARKS / 128 * 2; q.format = RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT; q.usage_bits = RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	_tex.sparks = rd.texture_create(q, RDTextureView.new()); rd.texture_clear(_tex.sparks, Color(0, 0, 0, 0), 0, 1, 0, 1)
	var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; ss.repeat_w = RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT; _lin = rd.sampler_create(ss)
	_now = rd.uniform_buffer_create(160 + 512); _buf = rd.storage_buffer_create(BODIES * 64); var no := PackedByteArray(); no.resize(16 + SPARKS * 32); _spk = rd.storage_buffer_create(no.size(), no)
	_all.append_array([_lin, _now, _buf, _spk]); for k in _tex: _all.append(_tex[k])
	for i in 2:      # which of the two holds the water / the glow of the last frame
		var w := "w%d" % i; var w2 := "w%d" % (1 - i); var d := "d%d" % i; var d2 := "d%d" % (1 - i)
		_sets["CARRY%d" % i] = _bind("CARRY", {2: w}, "w2"); _sets["BODIES%d" % i] = _bind("BODIES", {2: w, 4: "w2"}, w2, true); _sets["PILED%d" % i] = _bind("PILED", {2: w2}, "pile")
		_sets["PRESS%d" % i] = _bind("PRESS", {2: "p%d" % i, 4: "pile"}, "p%d" % (1 - i))
		_sets["TURN%d" % i] = _bind("TURN", {2: w2, 4: "p0"}, "w2")
		_sets["DRIFT%d" % i] = _bind("DRIFT", {2: "w2", 4: d, 7: "map"}, "d2")
		_sets["FLOW%d" % i] = _bind("FLOW", {2: "w2", 4: "f%d" % i, 5: d, 7: "map"}, "f%d" % (1 - i))
		_sets["SPARKS%d" % i] = _bind("SPARKS", {2: "w2", 4: d2}, "sparks", false, true); _sets["MAP%d" % i] = _bind("MAP", {2: d2}, "map")
	_touch(RID())
	var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe.NOISE); rd.compute_list_bind_uniform_set(l, _bind("NOISE", {}, "noise"), 0); rd.compute_list_dispatch(l, 16, 16, 16); rd.compute_list_end()

## the white of the touched sea, for what glows under splashes and wakes (SeaTouch's pool; an empty picture as long as there is none)
var _white := RID(); var _blank := RID()
func _touch(t: RID) -> void:
	if not _blank.is_valid():
		var q := RDTextureFormat.new(); q.texture_type = RenderingDevice.TEXTURE_TYPE_2D_ARRAY; q.width = 4; q.height = 4; q.array_layers = 3; q.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; q.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
		_blank = rd.texture_create(q, RDTextureView.new()); rd.texture_clear(_blank, Color(0, 0, 0, 0), 0, 1, 0, 3); _all.append(_blank)
	if not t.is_valid(): t = _blank
	if t == _white: return
	_white = t; _tex.white = t
	for i in 2: var o: RID = _sets.get("GLOW%d" % i, RID()); (func(): if o.is_valid() and rd.uniform_set_is_valid(o): rd.free_rid(o)).call(); _sets["GLOW%d" % i] = _bind("GLOW", {2: "w2", 4: "d%d" % i, 5: "d2", 7: "map", 8: "white"}, "d%d" % (1 - i), true, true)

func _bind(s: String, from: Dictionary, to: String, with_bodies := false, with_sparks := false) -> RID:
	var us := []; var add := func(b: int, kind: int, ids: Array) -> void: var u := RDUniform.new(); u.binding = b; u.uniform_type = kind; (func(): for r in ids: u.add_id(r)).call(); us.append(u)
	add.call(0, RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER, [_now])
	if with_bodies: add.call(1, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [_buf])
	if with_sparks: add.call(6, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, [_spk])
	for b in from: add.call(b, RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE, [_lin, _tex[from[b]]])
	add.call(3, RenderingDevice.UNIFORM_TYPE_IMAGE, [_tex[to]]); return rd.uniform_set_create(us, _sh[s], 0)

func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE or _all.is_empty(): return
	if _alive_on: RenderingServer.global_shader_parameter_set(&"water_alive", 0.0)
	_spark_tex.texture_rd_rid = RID(); water_tex.texture_rd_rid = RID(); map_tex.texture_rd_rid = RID(); var ids := _all; var d := rd; var go := func(): for r in ids: if r.is_valid(): d.free_rid(r)
	if d == RenderingServer.get_rendering_device(): RenderingServer.call_on_render_thread(go)
	else: go.call()

# ---- who swims here
func _parts() -> Dictionary:
	var o := {}
	for id in parts_fn: o[id] = parts_fn[id].call()
	if actors != null: for ac in actors.order: if not o.has(ac.id) and ac.kind != "fish": var h: Vector3 = ac.axis * ac.half_len; o[ac.id] = [[ac.pos + h, ac.pos - h, ac.radius]]
	if is_inside_tree():
		for n in get_tree().get_nodes_in_group("vessels"):      # the ship: its round hull, its tail, the engine at each side (small_sub.json)
			var f: Transform3D = n.frame(); o[n.id] = SHIP.map(func(q): return [f * (q[0] as Vector3), f * (q[1] as Vector3), q[2], SHIP_STIRS])
		for n in get_tree().get_nodes_in_group("companions"):
			if n.get("atlas") != null and n.atlas.visible: var p: Vector3 = n.atlas.flight.pos; var b: Vector3 = n.atlas.flight.basis().z * 0.14; o["atlas"] = [[p - b, p + b, 0.24]]
	return o
const SHIP_STIRS := 0.4      # a smooth hull at 5 to 6 m/s: with all its speed the whole view goes white-blue and the ship is lost in it
const SHIP := [[Vector3(0, 0, 0), Vector3(0, -0.3, 1.1), 1.2], [Vector3(0, -0.2, 1.5), Vector3(0, -0.2, 2.7), 0.3], [Vector3(1.8, -0.3, -0.12), Vector3(1.8, -0.3, 0.6), 0.38], [Vector3(-1.8, -0.3, -0.12), Vector3(-1.8, -0.3, 0.6), 0.38]]

## every body near enough as four rows: front end and radius, back end and radius, how fast each end goes; the nearest first
func gather(at: Vector3) -> PackedVector4Array:
	var tick := Engine.get_physics_frames(); var f := Engine.get_physics_interpolation_fraction(); var hz := float(Engine.physics_ticks_per_second); var half := Vector3(WATER) * CELL * 0.5; var box := AABB(at - half, half * 2.0).grow(-CELL)
	if tick != _at: _ticks = tick - _at; _last = _seen if _ticks <= 12 else {}; _seen = _parts(); _shed(hz / _ticks); _at = tick      # (under 60 pictures a second several ticks lie between two looks)
	hz /= _ticks; f = 1.0 - (1.0 - f) / _ticks
	var list := []
	for id in rows_of: rows_of[id] = PackedVector4Array()
	for id in _seen:
		var now: Array = _seen[id]; var was: Array = _last.get(id, [])
		if was.size() != now.size(): was = now
		for i in now.size():
			var n: Array = now[i]; var p: Array = was[i]
			if (p[0] as Vector3).distance_to(n[0]) > 1.0 * _ticks: p = n      # it was put there and did not swim
			var a := (p[0] as Vector3).lerp(n[0], f); var b := (p[1] as Vector3).lerp(n[1], f)
			if box.grow(n[2]).has_point((a + b) * 0.5): var thin := clampf(sqrt(THICK / maxf(n[2], 0.01)), 0.4, 1.0) * (float(n[3]) if n.size() > 3 else 1.0); list.append([-1.0, a, b, n[2], n[2], (n[0] - p[0]) * hz * thin, (n[1] - p[1]) * hz * thin, 1.0, slim(id)])      # the layer a large hull drags along is thin for its size: our cells would let it tear all the water round it (the ship drowned in its own light)
			if rows_of.has(id): var va: Vector3 = (n[0] - p[0]) * hz; var vb: Vector3 = (n[1] - p[1]) * hz; var rw: PackedVector4Array = rows_of[id]; rw.append_array([Vector4(a.x, a.y, a.z, n[2]), Vector4(b.x, b.y, b.z, n[2]), Vector4(va.x, va.y, va.z, 0), Vector4(vb.x, vb.y, vb.z, 0)]); rows_of[id] = rw
	for sc in schools:
		if not is_instance_valid(sc) or not "_cur" in sc or (sc._cur as PackedVector3Array).is_empty() or sc.sim == null: continue
		var cur: PackedVector3Array = sc._cur; var prv: PackedVector3Array = sc._prev
		if cur.size() != prv.size(): continue
		var k := clampf(float(sc._acc) / float(sc.sim.dt), 0.0, 1.0); var bl: float = float(sc.params.get("bl_m", 0.25))
		for i in cur.size():
			var p := prv[i].lerp(cur[i], k)
			if not box.has_point(p): continue
			var v := (cur[i] - prv[i]) / float(sc.sim.dt); var fwd: Vector3 = sc.drawn_heading(i) if sc.has_method("drawn_heading") else v.normalized()
			var size: float = bl * (sc._p_size[i] if i < sc._p_size.size() else 1.0); var side := fwd.cross(Vector3.UP).normalized(); var beat := cos(float(sc._swim_ph[i])) if i < sc._swim_ph.size() else 0.0
			# its tail goes from side to side and draws the wake: about a fifth of its length each way, faster as it swims faster
			list.append([p.distance_to(at), p + fwd * 0.36 * size, p - fwd * 0.44 * size, 0.13 * size, 0.06 * size, v, v + side * beat * 0.9 * v.length(), 1.0, 0.0])
	if tick - _told_at < 3:
		for q in _told:
			var p: Vector3 = q[0]; var v: Vector3 = q[1]; var r: float = q[2]; var to := v.normalized() * r
			if box.has_point(p): list.append([p.distance_to(at), p + to, p - to, r, r * 0.6, v, v, 1.0, 0.0])
	if list.size() > BODIES: list.sort_custom(func(x, y): return x[0] < y[0])
	var o := PackedVector4Array(); bodies = mini(list.size(), BODIES)
	for i in bodies:
		var e: Array = list[i]; var a: Vector3 = e[1]; var b: Vector3 = e[2]; var va: Vector3 = e[5]; var vb: Vector3 = e[6]
		o.append(Vector4(a.x, a.y, a.z, e[3])); o.append(Vector4(b.x, b.y, b.z, e[4])); o.append(Vector4(va.x, va.y, va.z, e[7])); o.append(Vector4(vb.x, vb.y, vb.z, e[8]))
		if maxf(va.length(), vb.length()) > skin_v.x: awake = REACH
	return o

## SWIRLS: whenever a tail (a wing's tip, a foot, a hand) turns back at the end of its stroke it lets go of a turning ring of water (a swimmer's wake is a street of them, each turning against the last). As wide as the stroke was
static var RAGGED := float(OS.get_environment("AO_RAGGED")) if OS.has_environment("AO_RAGGED") else 1.0      # how patchy the glow is (look/plankton_haze.glsl clouds)
const RING_S := 2.6
var _strokes := {}; var _rings: Array = []; var whirls := _no_whirls()
static func _no_whirls() -> PackedFloat32Array: var o := PackedFloat32Array(); o.resize(128); return o
func _shed(hz: float) -> void:
	for id in _seen:
		var now: Array = _seen[id]; var was: Array = _last.get(id, []); if now.is_empty() or was.size() != now.size() or rows_stir(now) < 1.0: continue
		var go: Vector3 = (now[0][0] - was[0][0]) * hz; var sp := go.length(); if sp < 0.15 or sp > 40.0: continue
		var fwd := go / sp; var side := fwd.cross(Vector3.UP).normalized(); var ends := []; var aft := 0; var out_ := [-1, -1]; var far := [0.0, 0.0]; var long := 0.0; var mid: Vector3 = now[0][0]
		for i in now.size():
			var q: Vector3 = now[i][1] - mid; if q.dot(fwd) < (now[aft][1] - mid).dot(fwd): aft = i
			long = maxf(long, -q.dot(fwd)); var x := q.dot(side); var k := int(x > 0.0); if absf(x) > far[k]: far[k] = absf(x); out_[k] = i
		if id == "girl": for i in now.size(): if now[i][2] < 0.1: ends.append(i)
		if id != "girl": ends = [aft]; for k in 2: if far[k] > 0.45 * long and not out_[k] in ends: ends.append(out_[k])
		for i in ends:
			var p: Vector3 = now[i][1]; var v: Vector3 = (p - was[i][1]) * hz - go; v -= fwd * v.dot(fwd); var key := "%s/%d" % [id, i if id == "girl" or i != aft else -1]; var st: Array = _strokes.get(key, [])
			if v.length() < 0.12: continue
			if st.is_empty(): _strokes[key] = [v.normalized(), 0.0, 0.0]; continue
			st[1] += v.length() / hz; st[2] = maxf(st[2], v.length())
			if v.dot(st[0]) >= 0.0: st[0] = (st[0] as Vector3).lerp(v.normalized(), 0.2).normalized(); continue
			var r := clampf(1.15 * st[1], 0.0, 0.22 * long + 0.05) * (1.0 - 0.5 * slim(id));      # (how far the stroke went, not where the whole animal went meanwhile)
			var ax := fwd.cross(st[0]).normalized()
			if r > 0.07 and ax != Vector3.ZERO: _rings.append([p - fwd * 0.4 * r, ax, r, _t, go * 0.06 + (st[0] as Vector3) * 0.10, clampf(1.1 * st[2], 0.2, 4.0)])
			_strokes[key] = [v.normalized(), 0.0, 0.0]
static func rows_stir(parts: Array) -> float: return float(parts[0][3]) if (parts[0] as Array).size() > 3 else 1.0
func _whirl(dt: float) -> void:
	_rings = _rings.filter(func(q): return _t - q[3] < RING_S); var at := eye.global_position if eye else middle
	for q in _rings: q[0] += q[4] * dt
	if _rings.size() > 16: _rings.sort_custom(func(x, y): return (x[0] as Vector3).distance_squared_to(at) / (x[2] * x[2]) < (y[0] as Vector3).distance_squared_to(at) / (y[2] * y[2]))
	var o := _no_whirls()
	for i in mini(_rings.size(), 16):
		# it comes up while the tail turns and runs down as real ones do, wider and slower; never faster than the cells can follow
		var q: Array = _rings[i]; var age: float = _t - q[3]; var on := smoothstep(0.0, 0.25, age) * exp(-age / 0.9) * (1.0 - smoothstep(0.7 * RING_S, RING_S, age)); var c: Vector3 = q[0]; var x: Vector3 = q[1]; var r: float = q[2] * (1.0 + 0.30 * age)
		for k in 8: o[i * 8 + k] = [c.x, c.y, c.z, r, x.x, x.y, x.z, minf(q[5], 6.0 * r) * on][k]
	whirls = o

func _process(delta: float) -> void:
	if _home != null: _dress()
	if bad: return
	eye = get_viewport().get_camera_3d(); var dark := (not lux.is_valid() or float(lux.call()) < DARK) and strength > 0.0; awake -= delta
	if dark != _glows and Engine.has_meta("touch_globals"): _glows = dark; RenderingServer.global_shader_parameter_set("plankton_glow", SPLASH if dark else Vector3.ZERO)      # what is thrown up is torn water too (look/splash_events.gdshaderinc)
	if eye == null or not dark: awake = 0.0; _show(false); return
	var fwd := -eye.global_basis.z; middle = eye.global_position + (Vector3(fwd.x, 0.0, fwd.z) * AHEAD * WATER.x + Vector3(0.0, fwd.y * 0.32 * WATER.y, 0.0)) * CELL
	middle.y = minf(middle.y, water_y + 0.3 - 0.5 * WATER.y * CELL)      # from over the sea: the box stays in it
	var rows := gather(middle)
	var sea := SeaTouch.now; var beaten := sea != null and is_instance_valid(sea) and sea.awake and sea.pool.ready_ok
	if beaten: awake = maxf(awake, 1.0)
	if awake <= 0.0: _show(false); return
	if PlanktonLamps.ON:
		if lamps == null: lamps = PlanktonLamps.new(); add_child(lamps)
		lamps.go(rows, eye.global_position, water_y, minf(delta, LONGEST))
	_whirl(minf(delta, LONGEST)); _show(true); step(rows, minf(delta, LONGEST)); var see := minf(float(live_eye.call()) if live_eye.is_valid() else 11.6, eye_most) * strength; see_ = see
	_mq.set_shader_parameter("level", see); _mq.set_shader_parameter("hue", HUE); _mq.set_shader_parameter("whole", haze_gain); _mp.set_shader_parameter("level", see * spark_gain); _mp.set_shader_parameter("hue", SPARK)
var live_eye := Callable()      # Callable() -> the eye's opening now (WorldRoot.exposure)

var lights: Array = []      # [mesh, its overlay]: whoever is lit by the glow (PlanktonSkin.light)
var lit_gain := 0.0035; var _lit_on := false
func _light(on: bool) -> void:
	if on != _lit_on:
		lights = lights.filter(func(q): return is_instance_valid(q[0])); _lit_on = on
		for q in lights: q[0].material_overlay = q[1] if on else null
	if on: for q in lights: var l: ShaderMaterial = q[1]; l.set_shader_parameter("map", map_tex); l.set_shader_parameter("box_mid", middle); l.set_shader_parameter("box", Vector3(WATER) * CELL); l.set_shader_parameter("level", see_ * lit_gain * 11.3); l.set_shader_parameter("sea_y", water_y); if q[0].material_overlay == null: q[0].material_overlay = l

var lamps: PlanktonLamps = null
var _alive_on := false      # (the game's own fish are bent in their shader: they take the light from water_alive, fish/creature_school.gdshader)
func _show(on: bool) -> void:
	_light(on)
	if on or _alive_on: RenderingServer.global_shader_parameter_set(&"water_alive", see_ * lit_gain * 11.3 if on else 0.0); _alive_on = on
	if not on and lamps != null and _quad.visible: lamps.rest()
	if _quad.visible != on: _quad.visible = on; _pts.visible = on; fx.active = on

func step(rows: PackedVector4Array, dt: float) -> void:
	if dt <= 0.0: return
	_t += dt; _frame += 1; var L := Vector3(WATER) * CELL
	var fine := pow(maxf(0.15 / CELL, 1.0), 1.4)      # finer cells (a film of small fish) hold steeper shear for the same swimming
	var now := PackedFloat32Array([middle.x, middle.y, middle.z, dt, L.x, L.y, L.z, _t, CELL, CELL * 0.5, rows.size() / 4, _frame % 65536, 0.12, tires_s, 20.0, after_s, 0.06, flash_s, 0.8 * fine, 6.0 * fine, skin_v.x, skin_v.y, 7.0, sparks_m3, water_y, SPARKS, 4.0, 40.0, _was_mid.x, _was_mid.y, _was_mid.z, 0.0]); _was_mid = middle
	var sea := SeaTouch.now; var white := RID()
	if sea != null and is_instance_valid(sea) and sea.awake and sea.pool.ready_ok: var m: Array = sea.pool.middle; white = sea.pool._fa; now.append_array([m[0].x, m[0].y, m[1].x, m[1].y, m[2].x, m[2].y, sea.pool.scale, 1.0])
	else: now.append_array([0, 0, 0, 0, 0, 0, 1, 0])
	now.append_array(whirls)
	if rd != null and rd != RenderingServer.get_rendering_device(): run(now, rows)
	else: RenderingServer.call_on_render_thread(run.bind(now, rows, white))

func run(now: PackedFloat32Array, rows: PackedVector4Array, white := RID()) -> void:
	if bad or rd == null: return
	if now.size() < 168: now.resize(168)
	if white.is_valid(): _touch(white)
	var b := now.to_byte_array(); rd.buffer_update(_now, 0, b.size(), b)
	if not rows.is_empty(): var d := rows.to_byte_array(); rd.buffer_update(_buf, 0, d.size(), d)
	var i := _side; var l := rd.compute_list_begin(); var W := WATER / 4; var D := WATER / 2
	var go := func(s: String, set_: String, n: Vector3i) -> void: rd.compute_list_bind_compute_pipeline(l, _pipe[s]); rd.compute_list_bind_uniform_set(l, _sets[set_], 0); rd.compute_list_dispatch(l, n.x, n.y, n.z); rd.compute_list_add_barrier(l)
	go.call("CARRY", "CARRY%d" % i, W); go.call("BODIES", "BODIES%d" % i, W); go.call("PILED", "PILED%d" % i, W)
	for k in ROUNDS: go.call("PRESS", "PRESS%d" % (k % 2), W)
	go.call("TURN", "TURN%d" % i, W); go.call("DRIFT", "DRIFT%d" % i, D); go.call("FLOW", "FLOW%d" % i, D); go.call("GLOW", "GLOW%d" % i, D); go.call("SPARKS", "SPARKS%d" % i, Vector3i(SPARKS / 64, 1, 1)); go.call("MAP", "MAP%d" % i, WATER / 8)
	rd.compute_list_end(); rd.texture_copy(_tex.w2, _tex["w%d" % (1 - i)], Vector3.ZERO, Vector3.ZERO, Vector3(WATER), 0, 0, 0, 0); _side = 1 - i


## The look along the view rays: a compositor pass, because it has to know how far each ray goes
class Haze extends CompositorEffect:
	const SMALL := 2      # pixels of the picture to one here
	const SKY_GLSL := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D depth;
layout(set = 0, binding = 1, rgba16f) uniform restrict image2D pic;
void main() { ivec2 p = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(p, imageSize(pic)))) return; if (texelFetch(depth, p, 0).r <= 0.0) imageStore(pic, p, vec4(imageLoad(pic, p).rgb, 0.0)); }
"""      # the sky's alpha to 0 before anything see-through is drawn over it (look/agx_post: glowing spray is no sky)
	var _sky: RID; var _sky_pipe: RID
	var own: WeakRef; var active := false; var tex := Texture2DRD.new(); var rd: RenderingDevice; var _sh: RID; var _pipe: RID; var _ubo: RID; var _near: RID; var out := RID(); var size := Vector2i.ZERO; var _old := RID()
	func _init(o = null) -> void:
		own = weakref(o); effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT; RenderingServer.call_on_render_thread(_make)
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE and rd: for r in [_sky_pipe, _sky, _pipe, _sh, _ubo, _near, out, _old]: if r.is_valid(): rd.free_rid(r)
	func _make() -> void:
		rd = RenderingServer.get_rendering_device(); var src := RDShaderSource.new(); src.language = RenderingDevice.SHADER_LANGUAGE_GLSL; src.source_compute = FileAccess.get_file_as_string("res://look/plankton_haze.glsl"); var sp := rd.shader_compile_spirv_from_source(src)
		if sp.compile_error_compute != "": push_error("plankton_haze.glsl: " + sp.compile_error_compute); return
		_sh = rd.shader_create_from_spirv(sp, "plankton haze"); _pipe = rd.compute_pipeline_create(_sh); _ubo = rd.uniform_buffer_create(208); _near = rd.sampler_create(RDSamplerState.new())
		src.source_compute = SKY_GLSL; _sky = rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(src), "sky mark"); _sky_pipe = rd.compute_pipeline_create(_sky)
	func _render_callback(_type: int, data: RenderData) -> void:
		var o = own.get_ref()
		if not active or not _pipe.is_valid() or o == null or o.bad or o.rd != rd: return
		var rsb := data.get_render_scene_buffers() as RenderSceneBuffersRD; var rsd := data.get_render_scene_data(); if rsb == null or rsd == null: return
		var full := rsb.get_internal_size(); var hs := Vector2i((full.x + SMALL - 1) / SMALL, (full.y + SMALL - 1) / SMALL); if hs.x < 1 or hs.y < 1: return
		if hs != size:
			var f := RDTextureFormat.new(); f.width = hs.x; f.height = hs.y; f.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT; f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
			if _old.is_valid(): rd.free_rid(_old)
			_old = out; out = rd.texture_create(f, RDTextureView.new()); size = hs; tex.set_deferred("texture_rd_rid", out)
		Plankton.lit = Engine.get_frames_drawn()
		var a := PackedFloat32Array(); for m: Projection in [rsd.get_view_projection(0).inverse(), Projection(rsd.get_cam_transform())]: for c in 4: a.append_array([m[c].x, m[c].y, m[c].z, m[c].w])
		var L := Vector3(Plankton.WATER) * Plankton.CELL
		a.append_array([o.middle.x, o.middle.y, o.middle.z, Plankton.CELL * 0.5, L.x, L.y, L.z, o._t, full.x, full.y, SMALL, Plankton.frame8, o.water_y, Plankton.RAGGED, 0.0, 0.0]); a.append_array([o.haze_gain, o.trail_gain, 0.75, 0.08]); var by := a.to_byte_array(); rd.buffer_update(_ubo, 0, by.size(), by)
		var us := []; var k := 0
		for t: RID in [rsb.get_depth_layer(0), o._tex["d%d" % o._side], o._tex.w2, o._tex.map, o._tex.noise]: var u := RDUniform.new(); u.binding = k; u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; u.add_id(_near if k == 0 else o._lin); u.add_id(t); us.append(u); k += 1
		var fw := RDUniform.new(); fw.binding = 7; fw.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; fw.add_id(o._lin); fw.add_id(o._tex["f%d" % o._side]); us.append(fw)
		var im := RDUniform.new(); im.binding = 5; im.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; im.add_id(out); us.append(im); var ub := RDUniform.new(); ub.binding = 6; ub.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER; ub.add_id(_ubo); us.append(ub)
		var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, _pipe); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sh, 0, us), 0); rd.compute_list_dispatch(l, (hs.x + 7) / 8, (hs.y + 7) / 8, 1)
		if rsd.get_cam_transform().origin.y > o.water_y - 0.5 and rsb.get_msaa_3d() == RenderingServer.VIEWPORT_MSAA_DISABLED:
			var de := RDUniform.new(); de.binding = 0; de.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; de.add_id(_near); de.add_id(rsb.get_depth_layer(0)); var pic := RDUniform.new(); pic.binding = 1; pic.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE; pic.add_id(rsb.get_color_layer(0))
			rd.compute_list_bind_compute_pipeline(l, _sky_pipe); rd.compute_list_bind_uniform_set(l, UniformSetCacheRD.get_cache(_sky, 0, [de, pic]), 0); rd.compute_list_dispatch(l, (full.x + 7) / 8, (full.y + 7) / 8, 1); Plankton.marked = Engine.get_frames_drawn()
		rd.compute_list_end()
