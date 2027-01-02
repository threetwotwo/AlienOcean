## White water 0.1.0 (29 Dec 2026): one player for every event where water breaks. Gary, 29 Dec: "How about one unified splash/wake/foam system". An event is recorded once from water that really moved (tools/white_water) and
## played back wherever the sea or a body calls for it, turned and scaled (a wave k times as long runs sqrt(k) times as slow: Froude). Now: breaking waves. Next: a bow's slam, a body falling in.
## Use: a child of SeaSurface.  play("a", middle (island xy), heading (rad), scale)  or keep(n) = the sea breaks by itself round the eye.
class_name WhiteWater
extends Node3D

const MAX := 12
const DIR := "res://assets/sea/white/"
static var _recs := {}
var events: Array = []            # {rec, at, head, k, f, age, sheet, spray}
var fft: FftSea
var spray_on := true; var _told := {}
var like: ShaderMaterial          # the sea's own top side: an event wears what it wears
func _as_sea(mat: ShaderMaterial) -> void:
	for u in like.shader.get_shader_uniform_list():
		if not (u.name as String).begins_with("ww_"): var v: Variant = like.get_shader_parameter(u.name); if v != null: mat.set_shader_parameter(u.name, v)

class Rec:
	var tex: Texture2DArray; var ride: Texture2DArray; var turns := 14; var fly: Texture2DArray; var n := 0; var s := 0; var r := 0; var fps := 20.0; var len := 40.0; var wide := 30.0; var c := 8.0; var slots := 0; var no := 0; var left := PackedFloat32Array()      # left: the foam it leaves, 8 times x 64 x 64, where the water lies

static func rec(name_: String) -> Rec:
	if _recs.has(name_): return _recs[name_]
	var o := Rec.new(); var b := FileAccess.get_file_as_bytes(DIR + name_ + ".rec"); o.n = b.decode_s32(0); o.s = b.decode_s32(4); o.r = b.decode_s32(8); o.fps = b.decode_float(16); o.len = b.decode_float(20); o.wide = b.decode_float(24); o.c = b.decode_float(28)
	var im: Array[Image] = []; var px := o.s * o.r; o.no = _recs.size(); o.left.resize(8 * 4096)
	for q in 8:
		var at := 32 + roundi(q / 7.0 * (o.n - 1)) * px * 8
		for i in px: var x := float(i % o.s) / (o.s - 1) + b.decode_s16(at + i * 8) * 0.001 / o.len; var g := q * 4096 + (i / o.s * 64 / o.r) * 64 + clampi(int(x * 64.0), 0, 63); o.left[g] = maxf(o.left[g], 1.0 - exp(-4.5 * b.decode_s16(at + i * 8 + 4) * 0.001))
	for f in o.n:
		var h := PackedFloat32Array(); h.resize(px * 4); var at := 32 + f * px * 8
		for i in px: h[i * 4] = b.decode_s16(at + i * 8) * 0.001; h[i * 4 + 1] = b.decode_s16(at + i * 8 + 2) * 0.001; h[i * 4 + 2] = b.decode_s16(at + i * 8 + 4) * 0.001; h[i * 4 + 3] = b.decode_s16(at + i * 8 + 6) * 0.001
		var g := Image.create_from_data(o.s, o.r, false, Image.FORMAT_RGBAF, h.to_byte_array()); g.convert(Image.FORMAT_RGBAH); im.append(g)
	o.tex = Texture2DArray.new(); o.tex.create_from_images(im); o.turns = b.decode_s32(12); var rd: Array[Image] = []; var qx := (o.s / 2) * (o.r / 2)
	for f in o.n:
		var h := PackedFloat32Array(); h.resize(qx * 4); var at := 32 + o.n * px * 8 + f * qx * 8; for i in qx * 4: h[i] = b.decode_s16(at + i * 2) * 0.001
		var g := Image.create_from_data(o.s / 2, o.r / 2, false, Image.FORMAT_RGBAF, h.to_byte_array()); g.convert(Image.FORMAT_RGBAH); rd.append(g)
	o.ride = Texture2DArray.new(); o.ride.create_from_images(rd)
	var t := FileAccess.get_file_as_bytes(DIR + name_ + ".trk"); o.slots = t.size() / 8 / o.n; var fl: Array[Image] = []
	for f in o.n:
		var h := PackedFloat32Array(); h.resize(o.slots * 4); var at := f * o.slots * 8
		for i in o.slots:
			var q := t.decode_u16(at + i * 8 + 6); if q & 255 == 0: continue
			h[i * 4] = t.decode_s16(at + i * 8) * 0.005; h[i * 4 + 1] = t.decode_s16(at + i * 8 + 2) * 0.005; h[i * 4 + 2] = t.decode_s16(at + i * 8 + 4) * 0.005; h[i * 4 + 3] = float(q >> 8) + float(q & 255) / 256.0
		fl.append(Image.create_from_data(128, o.slots / 128, false, Image.FORMAT_RGBAF, h.to_byte_array()))
	o.fly = Texture2DArray.new(); o.fly.create_from_images(fl); _recs[name_] = o; return o

static func declare_globals() -> void:
	if Engine.has_meta("white_globals"): return
	Engine.set_meta("white_globals", true); for q in ["ww_a", "ww_b", "ww_c", "ww_a2", "ww_b2", "ww_c2"]: RenderingServer.global_shader_parameter_add(q, RenderingServer.GLOBAL_VAR_TYPE_MAT4, Projection(Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO))
static var veil := OS.get_environment("AO_FOAM_VEIL") != "0"      # soft foam on the crests alone, as Sea of Thieves has it (29 Dec); 0 = the lace of film 4
var water: SeaWater      # what the breakers leave behind (adapters/godot/sea_water.gd)
static var _made := {}      # (each program is built once: a second storm comes at once)
static func coat(what: String, of: Shader = null) -> Shader:
	SeaWater.declare_globals(); var from := (of if of != null else load("res://look/sea_top.gdshader") as Shader).code; var key := [what, veil, SeaWater.on, from.hash()]
	if not _made.has(key): var sh := Shader.new(); sh.code = from.replace("shader_type spatial;", "shader_type spatial;\n#define " + what + (("\n#define WHITE_VEIL" + ("\n#define SEA_BOIL" if SeaWater.on else "")) if veil and what == "WHITE_HOLE" else "")); _made[key] = sh
	return _made[key]
## A storm's waves are steep and short: 40 m from the eye the calm sea's net has squares of 2 m, and their crests were rows of teeth. This one is NET times as fine
static var net := int(OS.get_environment("AO_STORM_NET")) if OS.has_environment("AO_STORM_NET") else 4
static var blocks := OS.get_environment("AO_SEA_BLOCKS") != "0"      # only the net's blocks that the eye can see (SeaNet); 0 = the whole net, as until 30 Dec
static func finer(sea: SeaSurface) -> void:
	var n := SeaSurface.NQ * net; if net == 1: return
	var levels := SeaSurface.LEVELS - int(log(net) / log(2.0))
	if blocks: sea.net = SeaNet.new(n, levels, SeaSurface.D0); sea.mesh_instance.mesh = null; sea.add_child(sea.net); sea._dress_net()
	else: sea.mesh_instance.mesh = SeaSurface.ring_mesh(n, levels, SeaSurface.D0)
	for m: ShaderMaterial in [sea.top_mat, sea.under_mat, sea.under_map_mat]: m.set_shader_parameter("nq", float(n))
static func coarser(sea: SeaSurface) -> void:
	if sea.net: sea.net.queue_free(); sea.net = null
	sea.mesh_instance.mesh = SeaSurface.ring_mesh(SeaSurface.NQ, SeaSurface.LEVELS, SeaSurface.D0)
	for m: ShaderMaterial in [sea.top_mat, sea.under_mat, sea.under_map_mat]: m.set_shader_parameter("nq", float(SeaSurface.NQ))
## Which hand draws the foam: "foam_veil" (grown: folds the water stirs) or "foam_paint" (laid with a brush, as Sea of Thieves does it). Where foam lies and how it moves is the same with both
static var tile := OS.get_environment("AO_FOAM_TILE") if OS.has_environment("AO_FOAM_TILE") else "foam_cloud"
static func draw_with(sea: SeaSurface, which: String) -> void:
	for m: ShaderMaterial in [sea.top_mat, sea.under_mat, sea.under_map_mat]: m.set_shader_parameter("ww_veil", skin(which)); m.set_shader_parameter("ww_age", skin("foam_age"))
## The sea of this surface makes room for events, and lays the storm's haze over itself (look/spray_haze_air).
func join(sea: SeaSurface) -> Shader:
	fft = sea.fft; like = sea.top_mat; if SeaWater.on: water = SeaWater.new(fft)
	var sh := coat("WHITE_HOLE"); like.shader = SeaTouch.coat(sh);      # (and once more with the touched water in it, for as long as something breaks the surface: without that a ship left no wake in a storm)
	finer(sea)
	for m: ShaderMaterial in [sea.top_mat, sea.under_mat, sea.under_map_mat]: m.set_shader_parameter("ww_skin", skin("foam_near" if SeaWater.on else "foam_skin"))      # (what foam is seen from close by)
	for q in sea.get_children(): if q is SeaSpray: q.sea_hazes(like)
	# from below: no picture of the floor or of a fish in the mirror, a storm's waves break every image and its floor lies 60 m down or deeper (1 Jan 2027: 164 texture reads at every pixel, most of them for that)
	for m: ShaderMaterial in [sea.under_mat, sea.under_map_mat]: m.shader = SeaTouch.coat(coat("WHITE_HOLE", SeaSurface.under_program(3)))
	SeaMirror.rough = true
	draw_with(sea, tile); _wind_sprites(sea, false)
	return sh
func _exit_tree() -> void:
	SeaMirror.rough = false
	if water: water.leave(); water = null
## and back to the everyday sea: its programs, its net, its wind spray
func leave(sea: SeaSurface) -> void:
	if water: water.leave(); water = null
	sea.top_mat.shader = SeaTouch.coat(load("res://look/sea_top.gdshader")); sea.under_mat.shader = SeaTouch.coat(SeaSurface.under_program(1, sea._open)); sea.under_map_mat.shader = SeaTouch.coat(SeaSurface.under_program(2, sea._open))
	SeaMirror.rough = false
	coarser(sea)
	for q in sea.get_children(): if q is SeaSpray: q.sea_hazes(null)
	_wind_sprites(sea, true)
## the everyday sea's wind spray (SeaSpray's sprites) rests while the storm's own is flown
static func _wind_sprites(sea: SeaSurface, on: bool) -> void:
	for q in sea.get_children(): if q is SeaSpray: q.mesh_instance.layers = q.haze_instance.layers if on else 0

static var _skin := {}
static func skin(which: String) -> ImageTexture:      # tools/white_water/foam_skin.py, foam_age.py
	if not _skin.has(which): var im := Image.new(); im.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + which + ".png")); im.generate_mipmaps(); _skin[which] = ImageTexture.create_from_image(im)
	return _skin[which]

static var _sheets := {}; static var _quads := {}
static func sheet(nu: int, nv: int) -> ArrayMesh:
	if _sheets.has(nu * 10000 + nv): return _sheets[nu * 10000 + nv]
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	for j in nv + 1: for i in nu + 1: v.append(Vector3.ZERO); uv.append(Vector2(float(i) / nu, float(j) / nv))
	for j in nv: for i in nu: var a := j * (nu + 1) + i; ix.append_array([a, a + nu + 1, a + 1, a + 1, a + nu + 1, a + nu + 2])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _sheets[nu * 10000 + nv] = m; return m
static func quads(n: int) -> ArrayMesh:
	if _quads.has(n): return _quads[n]
	var v := PackedVector3Array(); v.resize(n * 4); var uv := PackedVector2Array(); uv.resize(n * 4); var u2 := PackedVector2Array(); u2.resize(n * 4); var ix := PackedInt32Array(); ix.resize(n * 6)
	for i in n:
		for k in 4: uv[i * 4 + k] = Vector2(k & 1, k >> 1); u2[i * 4 + k] = Vector2(i, 0)
		var o := [0, 1, 2, 2, 1, 3]; for k in 6: ix[i * 6 + k] = i * 4 + o[k]
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = u2; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); _quads[n] = m; return m

var _top: Shader; var _spr: Shader
func _init() -> void: name = "WhiteWater"; declare_globals(); _top = coat("WHITE_WATER"); _spr = load("res://look/white_spray.gdshader")

func play(name_: String, at: Vector2, head: float, k := 1.0, from := 0.0) -> Dictionary:
	if events.size() >= MAX: return {}
	var r := rec(name_); var e := {"rec": r, "at": at, "head": head, "k": k, "f": from, "sheet": MeshInstance3D.new(), "spray": MeshInstance3D.new()}
	for w in ["sheet", "spray"]:
		var m: MeshInstance3D = e[w]; var mat := ShaderMaterial.new(); mat.shader = _top if w == "sheet" else _spr; mat.render_priority = 1 if w == "sheet" else 4; m.mesh = sheet(256, 160 if r.wide > 50.0 else 96) if w == "sheet" else quads(r.slots)
		mat.set_shader_parameter("ww_rec", r.tex); mat.set_shader_parameter("ww_skin", skin("foam_skin")); mat.set_shader_parameter("ww_age", skin("foam_age")); mat.set_shader_parameter("ww_ride", r.ride); mat.set_shader_parameter("ww_turns", float(r.turns)); mat.set_shader_parameter("ww_fly", r.fly) ; mat.set_shader_parameter("ww_dim", Vector4(r.len, r.wide, r.n, r.s)); m.material_override = mat; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; m.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		if w == "sheet" and like != null: _as_sea(mat)
		m.custom_aabb = AABB(Vector3(-1e5, -1e3, -1e5), Vector3(2e5, 2e3, 2e5)); m.layers = 1 << (SeaFloorMap.SEA_LAYER - 1); add_child(m)
	events.append(e); return e

## The storm breaks by itself: up to n waves at once round the eye (island xy), down the wind (heading, rad), each where the sea stands high just then. The same call at the same times gives the same storm.
const FAR_M := 75.0
const GROW_S := 5.0      # s in which a wave grows out of the crest it rides on before it breaks (Gary's bar, Sea of Thieves: no wave comes out of nothing. It rose in 1.6 s: a lone hump). It holds the record's first picture and runs with it
const FADE_S := 2.4      # s in which it sinks back
var _rng := RandomNumberGenerator.new(); var _wait := 0.0
# would a wave born now at X ever run into e's? (Two sheets over each other cut each other off along a hard straight edge.) Both windows as turned rectangles, now, half way and at the end of the one that ends first
static func _meet(e: Dictionary, X: Vector2, head: float, k: float, r: Rec) -> bool:
	var life := minf((e.rec.n - e.f) / e.rec.fps * sqrt(e.k), (r.n / r.fps + GROW_S) * sqrt(k)); var a1 := Vector2.from_angle(e.head); var a2 := Vector2.from_angle(head); var h1 := Vector2(e.rec.len, e.rec.wide) * 0.5 * float(e.k); var h2 := Vector2(r.len, r.wide) * 0.5 * k
	for q in 3:
		var t := 0.5 * q * life; var d: Vector2 = X + a2 * r.c * sqrt(k) * t - e.at - a1 * float(e.get("v", e.rec.c)) * sqrt(e.k) * t; var apart := false
		for ax in [a1, a1.orthogonal(), a2, a2.orthogonal()]:
			if absf(d.dot(ax)) > h1.x * absf(a1.dot(ax)) + h1.y * absf(a1.orthogonal().dot(ax)) + h2.x * absf(a2.dot(ax)) + h2.y * absf(a2.orthogonal().dot(ax)): apart = true; break
		if not apart: return true
	return false
func keep(n: int, eye: Vector2, wind: float, names: Array, dt: float, reach := 190.0, first := false) -> void:
	_wait -= dt; if events.size() >= mini(n, MAX) or (_wait > 0.0 and not first): return
	_wait = _rng.randf_range(0.15, 0.6); var best := Vector2.INF; var top := -INF; var k := lerpf(0.9, 1.9, pow(_rng.randf(), 1.6)); var nm: String = names[_rng.randi() % names.size()]; var r := rec(nm); var w := Vector2.from_angle(wind)
	var h_ := wind + _rng.randf_range(-0.42, 0.42)
	for q in 60:
		var X := eye + Vector2(sqrt(_rng.randf()) * reach, 0.0).rotated(_rng.randf() * TAU) - w * r.c * sqrt(k) * 2.5; var clear := true
		for e in events: if _meet(e, X, h_, k, r): clear = false; break
		if not clear: continue
		var h := (fft.height_at(X.x, -X.y) if fft != null and fft.has_height() else 0.0) - 0.004 * X.distance_to(eye); if h > top: top = h; best = X
	if best == Vector2.INF: return
	var e := play(nm, best, h_, k); if not e.is_empty(): e.f = lerpf(-GROW_S * r.fps, 0.8 * r.n, _rng.randf()) if first else -GROW_S * r.fps
func step(dt: float) -> void:
	for e in events: e.f += dt * e.rec.fps / sqrt(e.k); e.at += Vector2(cos(e.head), sin(e.head)) * float(e.get("v", e.rec.c)) * sqrt(e.k) * dt
	for e in events.filter(func(q): return q.f >= q.rec.n - 1.0): e.sheet.queue_free(); e.spray.queue_free(); events.erase(e)
	show_()
func show_() -> void:
	var a := []; var b := []; var lay := PackedFloat32Array()
	for i in MAX:
		if i >= events.size(): a.append(Vector4.ZERO); b.append(Vector4.ZERO); continue
		var e: Dictionary = events[i]; var r: Rec = e.rec; var fd := FADE_S * r.fps; var there := (smoothstep(-GROW_S * r.fps, 0.0, e.f) if r.c > 0.0 else smoothstep(0.0, 0.07 * r.fps, e.f)) * smoothstep(0.0, 1.0, (r.n - 1 - e.f) / minf(fd, 0.3 * r.n))
		a.append(Vector4(e.at.x, e.at.y, cos(e.head), sin(e.head))); b.append(Vector4(r.len * e.k, r.wide * e.k, there, 1.0)); lay.append_array([e.at.x, e.at.y, cos(e.head), sin(e.head), r.len * e.k, r.wide * e.k, there, r.no * 8 + roundi(7.0 * maxf(e.f, 0.0) / (r.n - 1.0))])
		if fft != null and r.no < FftSea.WHITE_RECS and not _told.has(r.no): _told[r.no] = true; fft.white_new[r.no] = r.left
		for m in [e.sheet, e.spray]: m.material_override.set_shader_parameter("ww_at", a[i]); m.material_override.set_shader_parameter("ww_run", Vector4(e.f, e.k, there, r.r))
		# far off a quarter of the parcels, each twice as large, and a quarter of the sheet say the same
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null; var far_: bool = cam != null and Vector2(cam.global_position.x, -cam.global_position.z).distance_to(e.at) > FAR_M * float(e.k); if far_ != e.get("far", false):
			e.far = far_; e.sheet.mesh = sheet(128, 48) if far_ else sheet(256, 160 if r.wide > 50.0 else 96); e.spray.mesh = quads(r.slots / 4 if far_ else r.slots); e.spray.material_override.set_shader_parameter("ww_grow", 1.7 if far_ else 1.0)
		e.spray.visible = spray_on and r.fly != null and e.f >= 0.0
		if like != null: _as_sea(e.sheet.material_override)
	if fft != null: fft.white_now = lay
	for q in 3: RenderingServer.global_shader_parameter_set(["ww_a", "ww_b", "ww_c"][q], Projection(a[q * 4], a[q * 4 + 1], a[q * 4 + 2], a[q * 4 + 3])); RenderingServer.global_shader_parameter_set(["ww_a2", "ww_b2", "ww_c2"][q], Projection(b[q * 4], b[q * 4 + 1], b[q * 4 + 2], b[q * 4 + 3]))
