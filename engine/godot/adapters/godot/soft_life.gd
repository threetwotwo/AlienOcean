## Soft life 0.5.1 (key frame thread, 22 Dec 2026): anemones, leather coral and pulsing coral in a level. One node holds them all.
## Each animal is three detail levels of creatures/soft/soft_life.py that turn into one another (look/soft_life.gdshader), so nothing pops.
## They sway with the water (WaterSway), give way to what swims by (LeafMovers: set `movers`, the meadow's own) and fold in when something in
## `touch_fn` touches them, then open again slowly. A soft body is no wall: only the firm part (foot and stalk) has a collision shape.
## Use: var s := SoftLife.new(); add_child(s); s.add("anemone_magnifica", Transform3D(...)); each game tick s.tick(dt)
class_name SoftLife
extends Node3D

const DIR := "res://assets/life/soft/%s/"
const FILES := ["soft.glb", "soft_LOD1.glb", "soft_LOD2.glb"]
const CLOSE := "soft_close.glb"      # the same arms, rounder, for an eye that comes near (kinds with `close`); it is the last of an animal's levels, so the others keep their numbers
## close: metres within which the rounder arms are drawn (at size 1); lod: metres at which a finer level has become the next one (at size 1); share: the arms the next level has (soft_life.py lod rows); size: how much thicker they are there;
## crown: a great anemone (soft_life.py SPECIES crown, purse): height of the arms' middle, half the crown's width, half its height, the disc's radius, the foot's radius (share of it); folded in: the lip's radius (share), its height, how deep the disc sinks, the belly's radius (share)
## tau: s, how slowly its arms come back; reach: how near (m) a touch counts; core: the firm part as a capsule [radius, height] (m); wall: the light left on its body where the mesh says none comes (0.35 = not worked out); wet: the sheen of its skin (leather coral: nearly none)
const KINDS := {
	"anemone_magnifica": {"close": 1.6, "lod": [3.2, 9.0], "share": [0.42, 0.16], "size": [1.44, 1.64], "tau": 0.55, "reach": 0.26, "core": [0.14, 0.30], "far": 60.0, "wall": 0.12, "rooted": 1.0, "crown": [0.20, 0.33, 0.22, 0.205, 0.80, 0.46, 0.20, 0.075, 1.04]},
	# blue carpet anemone: a folded sheet of short fingers (creatures/soft/carpet.py). crown: only the second number counts: m at size 1 beyond which a shadow is somebody else's
	"anemone_carpet": {"close": 1.2, "lod": [4.6, 10.0], "share": [0.34, 0.096], "size": [1.573, 1.672], "tau": 0.40, "reach": 0.36, "core": [0.0, 0.0], "far": 60.0, "wall": 0.12, "carpet": true, "seat_shade": 0.8, "stain": [0.42, 0.46, 0.86], "crown": [0.10, 0.20, 0.12, 0.36, 1.0, 1.0, 0.2, 0.0, 1.0]},
	"anemone_long": {"close": 1.0, "lod": [3.0, 8.0], "share": [0.35, 0.22], "size": [1.34, 1.22], "tau": 0.9, "reach": 0.22, "core": [0.10, 0.21], "far": 45.0, "wall": 0.12},
	"leather_toadstool": {"paint": 0.492, "lod": [3.6, 8.0], "share": [0.185, 0.0], "size": [1.81, 1.0], "wet": 0.03, "tau": 0.35, "reach": 0.20, "core": [0.085, 0.22], "far": 60.0},
	"pulse_xenia": {"lod": [2.5, 7.0], "share": [0.6, 0.25], "size": [1.17, 1.30], "tau": 0.5, "reach": 0.14, "core": [0.0, 0.0], "far": 35.0, "pulse": 2.4},
	"sun_coral": {"lod": [2.5, 7.0], "share": [0.6, 0.25], "size": [1.17, 1.30], "tau": 0.3, "reach": 0.15, "core": [0.065, 0.13], "far": 40.0},      # needs no sun: for caves and under ledges
	# feather stars (creatures/soft/feather_star.py): all arms stay at every level, only their side branches grow fewer and wider; it is no wall at all
	"feather_star_gold_a": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
	"feather_star_gold_b": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
	"feather_star_gold_c": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
	"feather_star_wine_a": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
	"feather_star_wine_b": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
	"feather_star_wine_c": {"close": 1.8, "lod": [5.0, 11.0], "share": [0.58, 0.40], "size": [1.30, 1.23], "shade_far": 3.5, "shade": 0.8, "foot_shade": [0.095, 0.05, 0.045], "tau": 0.7, "reach": 0.26, "core": [0.0, 0.0], "far": 30.0, "wet": 0.10},
}
const CLOSE_S := 0.28        # s: how quickly it folds in when touched
const OPEN_S := 2.6          # and how slowly it opens
const STAY_S := 2.5          # s it stays folded after the last touch
const ROOM := 1.0            # m round the bodies for which the list of who stands by them is made

var movers = null            # LeafMovers (adapters/godot/leaf_movers.gd): what swims by; ticked and framed by whoever owns it
var touch_fn := Callable()   # -> Array of [a: Vector3, b: Vector3, radius]: the bodies whose touch it feels (the girl's limbs). Fish are not felt: they live here
var sitters: Array = []        # {i: which animal, mats: its own skins, on, said: not yet told to the skins} (sit)
var time_fn := Callable()    # -> game time at the drawn frame (s), as WaterSway's
var animals: Array = []      # {kind, at, k, parts, shut, was, vel, wait}
var _by := PackedInt32Array(); var _room := AABB(); var _listed := -1      # who stands by the bodies, the room that list was made for, and how many animals there were then
var _folded := PackedInt32Array()      # who has not come to rest yet
static var _mats := {}       # kind -> [ShaderMaterial per level]
static var _meshes := {}
static var _pulsing: Shader
static var _sat := {}
static var _crowns := {}
static var _foot: SphereMesh      # throws the shade under a fine crown (KINDS foot_shade)

static func available(kind: String) -> bool:
	return KINDS.has(kind) and ResourceLoader.exists(DIR % kind + FILES[0])

## The skin's program. Only a kind that pulses gets the one with the pulse in it: that line names TIME, and Godot draws whatever does so in its vertex() twice in every picture, now and a picture ago.
## Until 28 Dec 2026 every anemone and feather star was drawn twice for it (58 animals in the calm garden), and not one of those pulses.
static func program(pulses: bool, sat_in := false, crowned := false, carpet := false) -> Shader:
	var plain: Shader = preload("res://look/soft_life.gdshader")
	if crowned:      # a great anemone: lit as one soft body, and it closes like a purse
		var key := [sat_in, carpet]; if not _crowns.has(key): var p := Shader.new(); p.code = plain.code.replace("shader_type spatial;", "shader_type spatial;\n#define CROWN" + ("\n#define CARPET" if carpet else "") + ("\n#define SITS" if sat_in else "")); p.set_meta("made_from", plain.resource_path); _crowns[key] = p
		return _crowns[key]
	if sat_in:      # who sits there is asked for at every corner and every point: only the one animal somebody sits in pays for it. Kept, so that it is built while the place loads
		if not _sat.has(pulses): var p := Shader.new(); p.code = plain.code.replace("shader_type spatial;", "shader_type spatial;\n#define SITS" + ("\n#define PULSES" if pulses else "")); p.set_meta("made_from", plain.resource_path); _sat[pulses] = p
		return _sat[pulses]
	if not pulses: return plain
	if _pulsing == null: _pulsing = Shader.new(); _pulsing.code = plain.code.replace("shader_type spatial;", "shader_type spatial;\n#define PULSES"); _pulsing.set_meta("made_from", plain.resource_path)
	return _pulsing

static func files_of(kind: String) -> Array: return FILES + ([CLOSE] if KINDS[kind].has("close") and ResourceLoader.exists(DIR % kind + CLOSE) else [])

static func _load(kind: String) -> void:
	if _mats.has(kind): return
	var K: Dictionary = KINDS[kind]; var ms := []; var gs := []
	var files := files_of(kind)
	for i in files.size():
		var scene: Node = (load(DIR % kind + files[i]) as PackedScene).instantiate()
		gs.append((scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh); scene.free()
		var m := ShaderMaterial.new(); m.shader = program(K.has("pulse"), false, K.has("crown"), K.has("carpet"))
		if i != 2:
			var j := 0 if i == 3 else i      # the close level thins out exactly as the near one does, so the two are alike where one takes over from the other
			m.set_shader_parameter("lod_a", K.lod[j] * 0.6); m.set_shader_parameter("lod_b", K.lod[j] * 0.97)
			m.set_shader_parameter("lod_share", K.share[j]); m.set_shader_parameter("lod_size", K.size[j])
		if K.has("shade"): m.set_shader_parameter("shade_k", K.shade)
		m.set_shader_parameter("shade_far", float(K.get("shade_far", 0.0))); m.set_shader_parameter("pulse_s", float(K.get("pulse", 0.0))); m.set_shader_parameter("wall_min", float(K.get("wall", 0.35))); m.set_shader_parameter("wet", float(K.get("wet", 0.35))); m.set_shader_parameter("rooted", float(K.get("rooted", 0.0)))
		if K.has("crown"): var C: Array = K.crown; m.set_shader_parameter("crown", Vector4(C[0], C[1], C[2], C[3])); m.set_shader_parameter("foot_r", C[4]); m.set_shader_parameter("purse", Vector4(C[5], C[6], C[7], C[8]))
		if K.has("stain"): m.set_shader_parameter("stain", Vector3(K.stain[0], K.stain[1], K.stain[2]))
		WaterSway.join(m, K.tau); ms.append(m)
	_mats[kind] = ms; _meshes[kind] = gs

## A broad low body keeps the light of the whole sky from the rock along its edge, finer than the kept shade's texels: how dark it is there is read from the body's own outline (its far level seen from above), softened over a finger's length. Laid on what stands under it, never on the animal itself (its layers).
static var _seats := {}
static func _seat_shade(kind: String, at: Transform3D, K: Dictionary) -> Decal:
	const N := 64; var me: ArrayMesh = _meshes[kind][2]; var box := me.get_aabb(); var w := maxf(box.size.x, box.size.z) + 0.36; var mid := box.get_center()
	if not _seats.has(kind):
		var v: PackedVector3Array = me.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var a := PackedFloat32Array(); a.resize(N * N); var im := Image.create(N, N, true, Image.FORMAT_RGBA8)
		for p in v:
			var x := int(((p.x - mid.x) / w + 0.5) * N); var z := int(((p.z - mid.z) / w + 0.5) * N)
			for i in range(-2, 3):
				for j in range(-2, 3): a[clampi(z + j, 0, N - 1) * N + clampi(x + i, 0, N - 1)] = 1.0
		for pass_ in 2:
			for step in [1, N]:
				var b := a.duplicate()
				for i in N * N:
					var s := 0.0
					for o in range(-3, 4): s += b[clampi(i + o * step, 0, N * N - 1)]
					a[i] = s / 7.0
		for i in N * N: im.set_pixel(i % N, i / N, Color(0.05, 0.03, 0.06, smoothstep(0.0, 0.75, a[i])))
		im.generate_mipmaps(); _seats[kind] = ImageTexture.create_from_image(im)
	var d := Decal.new(); d.texture_albedo = _seats[kind]; d.albedo_mix = K.seat_shade; d.size = Vector3(w, box.size.y + 0.30, w); d.transform = at * Transform3D(Basis(), mid); d.upper_fade = 0.02; d.lower_fade = 0.02; d.normal_fade = 0.0
	d.cull_mask = 1; d.distance_fade_enabled = true; d.distance_fade_begin = 16.0; d.distance_fade_length = 6.0; return d

## What the shader's `dye` takes for this colour on this kind (alpha 0 = its own paint). "paint" in KINDS = the mean lightness of its file (tools/reef/kit/dye.py --mean); a kind without it cannot be dyed.
static func dye_of(kind: String, colour: Color) -> Vector4:      # not a Color: the engine would make an instance colour linear once more
	if colour.a <= 0.0 or not KINDS[kind].has("paint"): return Vector4.ZERO
	var c := colour.srgb_to_linear(); return Vector4(c.r, c.g, c.b, KINDS[kind].paint)

## Puts one animal down. at: its foot, y = the way it stands; its scale = its size (0.4 to 1.8); colour: a field's colour for a kind that can wear one. Returns its number.
func add(kind: String, at: Transform3D, tone := 0.0, colour := Color(0, 0, 0, 0)) -> int:
	_load(kind)
	var K: Dictionary = KINDS[kind]; var k := at.basis.get_scale().y; var parts := []
	var near: float = K.close if _meshes[kind].size() > FILES.size() else 0.0
	for i in _meshes[kind].size():
		var mi := MeshInstance3D.new(); mi.mesh = _meshes[kind][i]; mi.material_override = _mats[kind][i]; mi.transform = at; mi.extra_cull_margin = 0.2
		if i == 0 and near > 0.0: mi.visibility_range_begin = near * k
		elif i in [1, 2]: mi.visibility_range_begin = K.lod[i - 1] * k      # as big in view at every hand-over, whatever its size: the shader's fade uses the same metres
		mi.visibility_range_end = (near if i == 3 else K.lod[i] if i < 2 else float(K.far)) * k
		mi.set_instance_shader_parameter("tone", clampf(tone, -1.0, 1.0)); mi.set_instance_shader_parameter("shut", 0.0); mi.set_instance_shader_parameter("dye", dye_of(kind, colour))
		if i != 1 or K.has("shade_far"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi); parts.append(mi)
	# near by too the middle level throws the shadow: the finest have 28,000 to 87,000 triangles, and every shadow split drew them all again
	var low := (parts[1] as MeshInstance3D).duplicate() as MeshInstance3D; low.visibility_range_begin = 0.0; low.visibility_range_end = minf(K.lod[0], K.get("shade_far", INF)) * k; low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	for q in ["tone", "shut", "dye"]: low.set_instance_shader_parameter(q, parts[1].get_instance_shader_parameter(q))
	add_child(low); parts.append(low)
	if K.has("foot_shade"):      # radius, height, how high: where all its arms begin they stand so close that hardly any sun comes through, so a crown whose single arms are finer than the shadow map still sits in its own shade, near and far
		var F: Array = K.foot_shade; if _foot == null: _foot = SphereMesh.new(); _foot.radius = 0.5; _foot.height = 1.0; _foot.radial_segments = 14; _foot.rings = 6
		var under := MeshInstance3D.new(); under.mesh = _foot; under.transform = at * Transform3D(Basis.from_scale(Vector3(2.0 * F[0], F[1], 2.0 * F[0])), Vector3(0, F[2], 0)); under.visibility_range_end = K.lod[1] * k; under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; add_child(under)
	if K.has("seat_shade"): add_child(_seat_shade(kind, at, K))
	# the maps from above (SeaFloorMap, RockShade: a texel is 9 to 19 cm) have the far level alone: their cameras pass close over the bodies and drew the finest
	var flat := MeshInstance3D.new(); flat.mesh = _meshes[kind][2]; flat.material_override = _mats[kind][2]; flat.transform = at; flat.layers = 1 << (SeaFloorMap.MAP_LAYER - 1); flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in ["tone", "shut", "dye"]: flat.set_instance_shader_parameter(q, parts[2].get_instance_shader_parameter(q))
	for q in parts.slice(0, -1): q.layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1) | 1 << (SeaMirror.MIRROR_LAYER - 1)
	add_child(flat)
	if K.core[0] > 0.0:
		var sh := CapsuleShape3D.new(); sh.radius = K.core[0] * k; sh.height = maxf(K.core[1], 2.0 * K.core[0]) * k
		var cs := CollisionShape3D.new(); cs.shape = sh; var b := StaticBody3D.new(); b.name = "firm%d" % animals.size(); b.add_child(cs); add_child(b)
		b.transform = Transform3D(at.basis.orthonormalized(), at.origin + at.basis.orthonormalized().y * (sh.height * 0.5 - 0.05 * k))
	animals.append({"kind": kind, "at": at, "k": k, "parts": parts, "shut": 0.0, "was": 0.0, "vel": 0.0, "wait": 0.0, "mid": at.origin + at.basis.orthonormalized().y * (0.13 * k), "reach": K.reach * k})      # (they stand still: where a touch is felt is worked out once)
	return animals.size() - 1

## Once a game tick: who is touched, and how far each has folded in (a critically damped spring, so it never overshoots or jitters).
## Only who stands by the bodies (within ROOM) or is still folded is looked at: the list is made again when the bodies leave the room it was made for.
func tick(dt: float) -> void:
	var bodies: Array = touch_fn.call() if touch_fn.is_valid() else []; var box := AABB(bodies[0][0], Vector3.ZERO) if not bodies.is_empty() else AABB(); var thick := 0.0
	for q in bodies: box = box.expand(q[0]).expand(q[1]); thick = maxf(thick, q[2])      # who stands outside the box round all of them needs no closer look
	box = box.grow(thick)
	if not bodies.is_empty() and (_listed != animals.size() or not _room.encloses(box)):
		_room = box.grow(ROOM); _listed = animals.size(); _by.clear()
		for i in animals.size(): if _room.grow(animals[i].reach).has_point(animals[i].mid): _by.append(i)
	var asked := _by.duplicate() if not bodies.is_empty() else PackedInt32Array()
	for i in _folded: if not asked.has(i): asked.append(i)
	_folded.clear()
	for i in asked:
		var o: Dictionary = animals[i]; var mid: Vector3 = o.mid; var hit := false; var near: bool = not bodies.is_empty() and box.grow(o.reach).has_point(mid)
		if not near and o.wait == 0.0 and o.shut == 0.0 and o.was == 0.0: continue      # open, and nobody by
		if near:
			for q in bodies: if (Geometry3D.get_closest_point_to_segment(mid, q[0], q[1]) as Vector3).distance_to(mid) < o.reach + q[2]: hit = true; break
		o.wait = STAY_S if hit else maxf(o.wait - dt, 0.0); o.was = o.shut
		var aim := 1.0 if o.wait > 0.0 else 0.0
		if aim == 0.0 and o.shut < 1e-4:
			o.shut = 0.0; o.vel = 0.0
			if o.was != 0.0: _folded.append(i)      # once more, so that `was` comes to rest too
			continue
		_folded.append(i)
		var w := 2.0 / (CLOSE_S if aim > o.shut else OPEN_S); var x: float = o.shut - aim; var e := exp(-w * dt); var v: float = o.vel
		o.shut = aim + (x + (v + w * x) * dt) * e; o.vel = (v - (v + w * x) * w * dt) * e      # the spring's exact step: the same at any tick rate

## Once a drawn frame: frac = where it stands between the last two ticks.
func frame(frac := 1.0) -> void:
	for o in animals:
		if o.was == o.shut and o.shut == 0.0 and o.get("sent", 0.0) == 0.0: continue
		var s: float = clampf(lerpf(o.was, o.shut, clampf(frac, 0.0, 1.0)), 0.0, 1.0); o["sent"] = s
		for p in o.parts: p.set_instance_shader_parameter("shut", s)
	var t: float = time_fn.call() if time_fn.is_valid() else Time.get_ticks_msec() * 0.001
	for kind in _mats:
		for m: ShaderMaterial in _mats[kind]:
			_send(m, t)
	for q in sitters:
		if not q.on: continue
		for m: ShaderMaterial in q.mats:
			_send(m, t)
			if not q.said.is_empty(): m.set_shader_parameter("rest_a", q.said.a); m.set_shader_parameter("rest_b", q.said.b); m.set_shader_parameter("rest_bound", q.said.bound); m.set_shader_parameter("rest_tube", q.said.tube); m.set_shader_parameter("rest_up", q.said.get("up", Vector3.UP)); m.set_shader_parameter("rests", q.said.a.size())
		q.said = {}

func _send(m: ShaderMaterial, t: float) -> void:
	m.set_shader_parameter("clock", fposmod(t, 3600.0))
	if movers != null:
		m.set_shader_parameter("mover_a", movers.a); m.set_shader_parameter("mover_b", movers.b); m.set_shader_parameter("mover_c", movers.c)
		m.set_shader_parameter("mover_bound", movers.bound); m.set_shader_parameter("movers", movers.count)

## Someone sits among the arms of animal i (adapters/godot/soft_perch.gd): it gets a skin of its own whose arms lie against him and which he shades. -> tell(rests), to be called when he has moved: {a, b: PackedVector4Array, bound: Vector4, tube: float, up: Vector3, which way it stands}
func sit(i: int) -> Dictionary:
	var o: Dictionary = animals[i]; var K: Dictionary = KINDS[o.kind]; var q := {"i": i, "mats": [], "plain": [], "on": false, "said": {}}
	for j in _mats[o.kind].size():
		var m: ShaderMaterial = _mats[o.kind][j].duplicate(); m.shader = program(K.has("pulse"), true, K.has("crown"), K.has("carpet")); WaterSway.join(m, K.tau); q.mats.append(m)
	sitters.append(q); sit_on(q, true); return q
## ... and only while he is near enough to be seen
func sit_on(q: Dictionary, yes: bool) -> void:
	if q.on == yes: return
	q.on = yes; var o: Dictionary = animals[q.i]; var ms: Array = q.mats if yes else _mats[o.kind]; for j in ms.size(): o.parts[j].material_override = ms[j]
	o.parts[-1].material_override = ms[1]      # (its shadow)

func _process(_dt: float) -> void: frame(Engine.get_physics_interpolation_fraction())
