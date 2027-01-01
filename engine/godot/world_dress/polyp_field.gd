class_name PolypField
extends MultiMeshInstance3D
## Polyps 0.2.0 (hero corals thread, 25 Dec 2026; Gary, on the garden from a hand's breadth: "the scene/assets look unfinished. Compared to a movie still"): the small living bodies on a coral's skin, real shapes.
## Cause of the plasticine look: from the swimmer's distance a coral's arm was one smooth skin with pits shaded on it. A second mesh a coral (dress_cell's <piece>_near.glb) can't mend it here: colonies stand at .2 to 2.7 times
## their size, so its polyps would be ten times as big on one as on the next. So there is one field round the eye: every polyp the same real size, sown on the arms of whatever stands within REACH_M, and only on
## the side she can see. They grow out of the skin as she comes near (look/seabed_surface.gdshader fade_r) and are gone behind her. No files: a kind's places are found once, from its own mesh, when she first comes close (on the worker).
## Sowing runs on a worker; the main thread only hands over the finished list, each time the eye has moved STEP_M.

## 0.2.0 (26 Dec; the ecosystem thread, from her eyes by the grazing stones: "grey spikes", "rivets or screws"). Three causes: a body was a square peg with a pointed end, twice as tall as wide; it wore the file's raw paint, while the
## arm under it has its living colour from coral_life.gdshaderinc; and all stood open alike, as far apart at the foot as at the tips. Now each is a soft open cup in the coral's own deep hue, a little lighter than its arm and lightest at its thin rim, some closed
## and slim, some wide open and low, close together where the arm grows and thin toward the old wood. As many triangles a polyp as before (12).

const REACH_M := 2.8            # from the eye, which swims about 2 m behind the girl
const CLOSE := 0.30             # each has a reach of its own, from all of it down to this share, by its turn in the kind's even order: they thin out evenly with distance and never end in a ring
const STEP_M := 0.12
const GAP_M := 0.0100           # from one polyp to the next, where they stand closest (the growing ends)
const OLD_SHARE := 0.40         # of them stand on the old part of an arm
const WIDE_M := Vector2(0.0040, 0.0088)      # across, closed and wide open
const TALL_M := Vector2(0.0080, 0.0042)      # how far it stands out of the skin, closed and wide open
const PALE := 0.70              # a rim's paint against the file's: the arm under its fuzz has .42 to .51 of it (coral_life.gdshaderinc life_body), so a little lighter than the arm; from 1 up they lay on it as white grains
const RICH := 0.90              # how far its hue goes to the deep hue of the whole coral (coral_life_rich), as the arms' own ends do
const MOST := 30000             # polyps drawn at once
const MOST_ON := 26000          # places on one colony
const LUMA := Vector3(0.30, 0.59, 0.11)
const KINDS := ["bush", "thicket", "staghorn", "elkhorn"]
static var on := OS.get_environment("AO_POLYPS") != "0"      # may change while the game runs

var kinds := []                 # {mesh, xf, of: [Transform3D], tint: [Color], reach, big, mass, places: its faces until it first comes near, then its polyps' places}
var _from: ShaderMaterial = null      # the corals' own material: how much each colony is bent (own_k) is asked of it
var _eye := Vector3(1e9, 0, 0)
var _task := -1
var _out := {}
var drawn := 0

static func bears(name: String) -> bool:
	var n := name.trim_prefix("kf_").trim_prefix("kit_"); return KINDS.any(func(k): return n.begins_with(k))

func _init(mat: ShaderMaterial = null) -> void:
	multimesh = MultiMesh.new(); multimesh.transform_format = MultiMesh.TRANSFORM_3D; multimesh.use_colors = true; multimesh.mesh = body()
	cast_shadow = SHADOW_CASTING_SETTING_OFF; extra_cull_margin = 100.0; name = "Polyps"; layers = 1 << (SeaFloorMap.FINE_MOVER_LAYER - 1)      # the eye's own layer: no floor map, light map or mirror draws them (speed thread)
	_from = mat
	if mat != null:
		var m := mat.duplicate() as ShaderMaterial
		for q in [["life_k", 0.0], ["skirt_k", 0.0], ["own_k", 0.0], ["reef_tier", -1], ["morph_band", Vector2.ZERO], ["fade_r", REACH_M], ["coral_macro_k", 0.0], ["skin_k", 0.0], ["velvet_edge", 0.6], ["fade_own", 1.0]]: ProgramFit.set_value(m, q[0], q[1])
		material_override = m; set_instance_shader_parameter(&"skin_kind", 1.0)      # hard coral: lit evenly up to its edge, as the arm it stands on

## one polyp, 1 across and 1 tall: a cup that opens upward out of the skin; its rim is thin and light, its mouth lies a little deeper and darker
static func body(sides := 6) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	for k in sides: var a := TAU * k / sides; var o := Vector3(cos(a), 0.0, sin(a)); v.append(o * 0.5 + Vector3.UP * (1.0 if k % 2 == 0 else 0.86)); n.append((o * 0.8 + Vector3.UP * 0.6).normalized()); c.append(Color(1.0, 1.0, 1.0))
	v.append(Vector3.UP * 0.74); n.append(Vector3.UP); c.append(Color(0.74, 0.74, 0.74)); v.append(Vector3.DOWN * 0.7); n.append(Vector3.UP); c.append(Color(0.60, 0.60, 0.60))
	for k in sides: var j := (k + 1) % sides; ix.append_array([k, j, sides, j, k, sides + 1])
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## tint = what each colony's paint is multiplied by (ReefCell.own_light)
func sow(mesh: Mesh, xf: Transform3D, of: Array, tint: Array) -> void:
	var b := xf * mesh.get_aabb(); var reach := 0.0; var big := 0.0
	for k in 8: reach = maxf(reach, b.get_endpoint(k).length())
	for t: Transform3D in of: big = maxf(big, t.basis.x.length())
	kinds.append({"mesh": mesh, "xf": xf, "of": of, "tint": tint, "reach": reach, "big": big, "places": {"faces": _faces(mesh)}})

func _exit_tree() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1

func _process(_d: float) -> void:
	visible = on; if not on and _task < 0: return
	if _task >= 0:
		if not WorkerThreadPool.is_task_completed(_task): return
		WorkerThreadPool.wait_for_task_completion(_task); _task = -1
		drawn = _out.n; StillRows.hand(multimesh, _out.buf, drawn); custom_aabb = AABB(global_transform.affine_inverse() * _eye - Vector3.ONE * (REACH_M + 1.0), Vector3.ONE * (REACH_M + 1.0) * 2.0)
		_out = {}
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var eye := cam.global_position; if eye.distance_to(_eye) < STEP_M: return
	var near := []
	for k: Dictionary in kinds:
		for i in k.of.size():
			var t: Transform3D = k.of[i]; if t.origin.distance_to(eye) > REACH_M + STEP_M + k.reach * t.basis.x.length(): continue
			near.append([k, i])
	_eye = eye
	_task = WorkerThreadPool.add_task(_pick.bind(near, global_transform.affine_inverse(), eye, float(_from.get_shader_parameter("own_k")) if _from != null and _from.get_shader_parameter("own_k") != null else 0.0), true, "polyps")

static func _faces(m: Mesh) -> Array:
	var out := []
	for s in m.get_surface_count(): var q := m.surface_get_arrays(s); if q[Mesh.ARRAY_COLOR] != null: out.append([q[Mesh.ARRAY_VERTEX], q[Mesh.ARRAY_NORMAL], q[Mesh.ARRAY_COLOR], q[Mesh.ARRAY_INDEX]])
	return out

## Places on a kind's skin, even by area and in an order whose every beginning is even too (golden steps): a small colony takes the first few, a big one more, and the gap stays the same
static func _places(k: Dictionary) -> void:
	var sum := PackedFloat32Array(); var area := 0.0; var mean := Vector3.ZERO; var all: Array = k.places.faces; var tri := PackedInt32Array(); var part := PackedInt32Array(); var xf: Transform3D = k.xf
	for s in all.size():
		var v: PackedVector3Array = all[s][0]; var ix: PackedInt32Array = all[s][3]
		for t in range(0, ix.size() - 2, 3):
			var one := 0.5 * (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length(); var q: Color = all[s][2][ix[t]]; mean += one * Vector3(q.r, q.g, q.b); area += one; sum.append(area); tri.append(t); part.append(s)
	var u := xf.basis.x.length(); var big: float = k.big; var n := mini(MOST_ON, int(area * u * u * big * big / (GAP_M * GAP_M))); var p := PackedVector3Array(); var d := PackedVector3Array(); var c := PackedColorArray(); p.resize(n); d.resize(n); c.resize(n)
	for i in n:
		var j := mini(sum.bsearch(fposmod(0.5 + i * 0.6180339887498949, 1.0) * area), tri.size() - 1); var f: Array = all[part[j]]; var ix: PackedInt32Array = f[3]; var a := ix[tri[j]]; var b := ix[tri[j] + 1]; var e := ix[tri[j] + 2]
		var x := fposmod(0.5 + i * 0.7548776662466927, 1.0); var y := fposmod(0.5 + i * 0.5698402909980532, 1.0); if x + y > 1.0: x = 1.0 - x; y = 1.0 - y
		var z := 1.0 - x - y; var fp: PackedVector3Array = f[0]; var fd: PackedVector3Array = f[1]; var fc: PackedColorArray = f[2]
		p[i] = xf * (fp[a] * z + fp[b] * x + fp[e] * y); d[i] = (xf.basis * (fd[a] * z + fd[b] * x + fd[e] * y)).normalized(); c[i] = fc[a] * z + fc[b] * x + fc[e] * y
	k.places = {"p": p, "d": d, "c": c, "mean": mean / maxf(area, 1e-9), "per": area * u * u / (GAP_M * GAP_M)}

func _pick(near: Array, back: Transform3D, eye: Vector3, own_k := 0.0) -> void:
	var buf := PackedFloat32Array(); buf.resize(MOST * 16); var n := 0
	near.sort_custom(func(a, b): return a[0].of[a[1]].origin.distance_squared_to(eye) < b[0].of[b[1]].origin.distance_squared_to(eye))
	for q: Array in near:
		var k: Dictionary = q[0]; if k.places.has("faces"): _places(k)
		var t: Transform3D = k.of[q[1]]; var tint: Color = k.tint[q[1]]; var s := t.basis.x.length(); var turn := t.basis.orthonormalized(); var pp: PackedVector3Array = k.places.p; var dd: PackedVector3Array = k.places.d; var cc: PackedColorArray = k.places.c
		var mean: Vector3 = k.places.mean; var rich := mean / maxf(maxf(mean.x, maxf(mean.y, mean.z)), 1e-3); rich *= Vector3.ONE.lerp(rich, clampf(0.27 + 1.2 * (1.0 - rich.x), 0.27, 0.90)); var grey := mean.dot(LUMA)      # as coral_life_rich and coral_skin_under in look/coral_life.gdshaderinc: a cold coral's arm goes deeper than its file's hue, and a polyp left behind reads as grey sand; a red one hardly, or it turns crimson
		var reach: float = k.reach; var bend: Bend = Bend.new(t.origin, reach * s, s, own_k) if own_k > 0.0 else null
		var many := mini(pp.size(), int(float(k.places.per) * s * s))
		for i in many:
			var share := lerpf(1.0, CLOSE, sqrt(float(i) / many)); var w := t * (bend.of(pp[i]) if bend else pp[i]); var to := eye - w; if to.length_squared() > pow(REACH_M * share + STEP_M, 2.0): continue
			var up := turn * dd[i]; if up.dot(to) < -0.45 * to.length(): continue      # (one that stands a little behind the arm still looks over its edge)
			var low: float = pp[i].length() / reach; if low < 0.18: continue      # the old foot is bare
			up = (up + 0.55 * (turn * pp[i]).normalized()).normalized()      # they lean the way the arm grows
			var c := cc[i]; var own := Vector3(c.r, c.g, c.b); var h := fposmod(i * 0.4142135, 1.0); if h > lerpf(OLD_SHARE, 1.0, smoothstep(0.85, 1.35, own.dot(LUMA) / maxf(grey, 1e-3))): continue      # an arm's end is where its paint is lighter than the coral's mean
			var open := smoothstep(0.1, 0.9, fposmod(i * 0.7320508, 1.0)); var tall := lerpf(TALL_M.x, TALL_M.y, open) * smoothstep(0.15, 0.45, low); var x := up.cross(Vector3(0.36, 0.48, 0.8)).normalized(); var z := x.cross(up); w = back * w
			var o := n * 16; var wide := lerpf(WIDE_M.x, WIDE_M.y, open)
			buf[o] = x.x * wide; buf[o + 1] = up.x * tall; buf[o + 2] = z.x * wide; buf[o + 3] = w.x; buf[o + 4] = x.y * wide; buf[o + 5] = up.y * tall; buf[o + 6] = z.y * wide; buf[o + 7] = w.y; buf[o + 8] = x.z * wide; buf[o + 9] = up.z * tall; buf[o + 10] = z.z * wide; buf[o + 11] = w.z
			var top := maxf(own.x, maxf(own.y, own.z)); own = own.lerp(rich * top, RICH) * Vector3(tint.r, tint.g, tint.b) * PALE * (0.88 + 0.24 * fposmod(i * 0.2360680, 1.0)); own *= minf(1.0, 0.50 / maxf(own.x, maxf(own.y, own.z)))      # (paler in its own hue: each channel capped by itself went grey)
			buf[o + 12] = own.x; buf[o + 13] = own.y; buf[o + 14] = own.z; buf[o + 15] = share
			n += 1; if n >= MOST: break
		if n >= MOST: break
	buf.resize(n * 16); _out = {"n": n, "buf": buf}

## look/coral_own.gdshaderinc on the processor (a point only), so that polyps stay on the arm of a colony that is bent on its own
class Bend:
	var h: Vector3; var g: Vector3; var r := 1.0; var s := 1.0; var a := 0.0; var z := Vector3.ONE
	func _init(at: Vector3, reach: float, big: float, own_k: float) -> void:
		var k := own_k * smoothstep(0.10, 0.16, reach); h = seed_of(at) * 6.2832; g = seed_of(Vector3(at.z, at.x, at.y) + Vector3.ONE * 7.7); r = reach; s = big; a = 0.07 * k
		var q := 0.055 * k * (2.0 * g.x - 1.0); z = Vector3(1.0 - 0.7 * q, 1.0 + q, 1.0 - 0.7 * q)
	static func seed_of(at: Vector3) -> Vector3:
		var p := at * Vector3(0.7313, 0.6137, 0.8719) + Vector3(0.137, 0.713, 0.391); p -= p.floor(); p += Vector3.ONE * p.dot(Vector3(p.y, p.z, p.x) + Vector3.ONE * 19.19)
		var o := Vector3((p.x + p.y) * p.z, (p.x + p.z) * p.y, (p.y + p.z) * p.x); return o - o.floor()
	func of(v: Vector3) -> Vector3:
		var q := v * s / r; var u := a * maxf(q.y, 0.0); return (q * z + u * Vector3(sin(q.y * 3.0 + h.x), 0.45 * sin(q.z * 3.0 + h.y), sin(q.x * 3.0 + h.z))) * r / s
