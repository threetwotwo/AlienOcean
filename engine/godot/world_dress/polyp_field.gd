class_name PolypField
extends MultiMeshInstance3D
## Polyps 0.1.0 (hero corals thread, 25 Dec 2026; Gary, on the garden from a hand's breadth: "the scene/assets look unfinished. Compared to a movie still"): the small living bodies on a coral's skin, real shapes.
## Cause of the plasticine look: from the swimmer's distance a coral's arm was one smooth skin with pits shaded on it. A second mesh a coral (dress_cell's <piece>_near.glb) can't mend it here: colonies stand at .2 to 2.7 times
## their size, so its polyps would be ten times as big on one as on the next. So there is one field round the eye: every polyp the same real size, sown on the arms of whatever stands within REACH_M, and only on
## the side she can see. They grow out of the skin as she comes near (look/seabed_surface.gdshader fade_r) and are gone behind her. No files: a kind's places are found once, from its own mesh, when she first comes close (on the worker).
## Sowing runs on a worker; the main thread only hands over the finished list, each time the eye has moved STEP_M.

const REACH_M := 2.8            # from the eye, which swims about 2 m behind the girl
const CLOSE := 0.65             # most polyps are gone at this share of it;
const FAR_SHARE := 0.4          # these stay (three pixels tall there): evenly spread, the first of every kind's places
const STEP_M := 0.12
const GAP_M := 0.0135           # from one polyp to the next
const TALL_M := 0.0125
const PALE := 1.35              # how much lighter than the arm a polyp's tip is
const MOST := 30000             # polyps drawn at once
const MOST_ON := 14000          # places on one colony
const KINDS := ["bush", "thicket", "staghorn"]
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

## one polyp, 1 tall: a short finger that swells and closes to a round tip; deep in colour at its foot, pale where the light is
static func body(sides := 4) -> ArrayMesh:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	var rings := [[-0.15, 0.34, 0.5, 0.38], [0.72, 0.28, 0.9, 0.66]]      # height, half width, how far the normal looks up, how light
	for r in rings.size():
		for k in sides:
			var a := TAU * (k + 0.5 * (r % 2)) / sides; var o := Vector3(cos(a), 0.0, sin(a)); v.append(o * rings[r][1] + Vector3.UP * rings[r][0]); n.append((o + Vector3.UP * rings[r][2]).normalized()); c.append(Color(rings[r][3], rings[r][3], rings[r][3]))
			if r > 0:
				var p: int = (r - 1) * sides; var q := r * sides; var j := (k + 1) % sides
				if r % 2 == 1: ix.append_array([p + k, p + j, q + k, p + j, q + j, q + k])
				else: ix.append_array([p + k, q + j, q + k, p + k, p + j, q + j])
	v.append(Vector3.UP); n.append(Vector3.UP); c.append(Color(0.80, 0.80, 0.80))
	for k in sides: ix.append_array([(rings.size() - 1) * sides + k, (rings.size() - 1) * sides + (k + 1) % sides, rings.size() * sides])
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
		drawn = _out.n; multimesh.instance_count = 0
		if drawn > 0: multimesh.instance_count = drawn; multimesh.buffer = _out.buf
		_out = {}
	var cam := get_viewport().get_camera_3d(); if cam == null: return
	var eye := cam.global_position; if eye.distance_to(_eye) < STEP_M: return
	var near := []
	for k: Dictionary in kinds:
		for i in k.of.size():
			var t: Transform3D = k.of[i]; if t.origin.distance_to(eye) > REACH_M + STEP_M + k.reach * t.basis.x.length(): continue
			near.append([k, i])
	_eye = eye
	_task = WorkerThreadPool.add_task(_pick.bind(near, global_transform.affine_inverse(), eye, float(_from.get_shader_parameter("own_k")) if _from != null and _from.get_shader_parameter("own_k") != null else 0.0), false, "polyps")

static func _faces(m: Mesh) -> Array:
	var out := []
	for s in m.get_surface_count(): var q := m.surface_get_arrays(s); if q[Mesh.ARRAY_COLOR] != null: out.append([q[Mesh.ARRAY_VERTEX], q[Mesh.ARRAY_NORMAL], q[Mesh.ARRAY_COLOR], q[Mesh.ARRAY_INDEX]])
	return out

## Places on a kind's skin, even by area and in an order whose every beginning is even too (golden steps): a small colony takes the first few, a big one more, and the gap stays the same
static func _places(k: Dictionary) -> void:
	var sum := PackedFloat32Array(); var area := 0.0; var all: Array = k.places.faces; var tri := PackedInt32Array(); var part := PackedInt32Array(); var xf: Transform3D = k.xf
	for s in all.size():
		var v: PackedVector3Array = all[s][0]; var ix: PackedInt32Array = all[s][3]
		for t in range(0, ix.size() - 2, 3):
			area += 0.5 * (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length(); sum.append(area); tri.append(t); part.append(s)
	var u := xf.basis.x.length(); var n := mini(MOST_ON, int(area * u * u * k.big * k.big / (GAP_M * GAP_M))); var p := PackedVector3Array(); var d := PackedVector3Array(); var c := PackedColorArray(); p.resize(n); d.resize(n); c.resize(n)
	for i in n:
		var j := mini(sum.bsearch(fposmod(0.5 + i * 0.6180339887498949, 1.0) * area), tri.size() - 1); var f: Array = all[part[j]]; var ix: PackedInt32Array = f[3]; var a := ix[tri[j]]; var b := ix[tri[j] + 1]; var e := ix[tri[j] + 2]
		var x := fposmod(0.5 + i * 0.7548776662466927, 1.0); var y := fposmod(0.5 + i * 0.5698402909980532, 1.0); if x + y > 1.0: x = 1.0 - x; y = 1.0 - y
		var z := 1.0 - x - y; p[i] = xf * (f[0][a] * z + f[0][b] * x + f[0][e] * y); d[i] = (xf.basis * (f[1][a] * z + f[1][b] * x + f[1][e] * y)).normalized(); c[i] = f[2][a] * z + f[2][b] * x + f[2][e] * y
	k.places = {"p": p, "d": d, "c": c, "per": area * u * u / (GAP_M * GAP_M)}

func _pick(near: Array, back: Transform3D, eye: Vector3, own_k := 0.0) -> void:
	var buf := PackedFloat32Array(); buf.resize(MOST * 16); var n := 0; var far := (REACH_M + STEP_M) * (REACH_M + STEP_M); var close := pow(REACH_M * CLOSE + STEP_M, 2.0)
	near.sort_custom(func(a, b): return a[0].of[a[1]].origin.distance_squared_to(eye) < b[0].of[b[1]].origin.distance_squared_to(eye))
	for q: Array in near:
		var k: Dictionary = q[0]; if k.places.has("faces"): _places(k)
		var t: Transform3D = k.of[q[1]]; var tint: Color = k.tint[q[1]]; var s := t.basis.x.length(); var turn := t.basis.orthonormalized(); var pp: PackedVector3Array = k.places.p; var dd: PackedVector3Array = k.places.d; var cc: PackedColorArray = k.places.c
		var bend: Bend = Bend.new(t.origin, k.reach * s, s, own_k) if own_k > 0.0 else null
		var many := mini(pp.size(), int(k.places.per * s * s)); var stay := int(many * FAR_SHARE)
		for i in many:
			var w := t * (pp[i] if bend == null else bend.of(pp[i])); var to := eye - w; if to.length_squared() > (far if i < stay else close): continue
			var up := turn * dd[i]; if up.dot(to) < -0.45 * to.length(): continue      # (one that stands a little behind the arm still looks over its edge)
			var low: float = pp[i].length() / k.reach; if low < 0.18: continue      # the old foot is bare
			up = (up + 0.55 * (turn * pp[i]).normalized()).normalized()      # they lean the way the arm grows
			var h := fposmod(i * 0.4142135, 1.0); var tall := TALL_M * (0.65 + 0.6 * h) * smoothstep(0.15, 0.45, low); var x := up.cross(Vector3(0.36, 0.48, 0.8)).normalized(); var z := x.cross(up); w = back * w
			var c := cc[i]; var o := n * 16; var wide := TALL_M * (0.9 + 0.2 * h)
			buf[o] = x.x * wide; buf[o + 1] = up.x * tall; buf[o + 2] = z.x * wide; buf[o + 3] = w.x; buf[o + 4] = x.y * wide; buf[o + 5] = up.y * tall; buf[o + 6] = z.y * wide; buf[o + 7] = w.y; buf[o + 8] = x.z * wide; buf[o + 9] = up.z * tall; buf[o + 10] = z.z * wide; buf[o + 11] = w.z
			var r := c.r * tint.r; var g := c.g * tint.g; var b := c.b * tint.b; var pale := minf(PALE * (0.9 + 0.2 * h), 0.62 / maxf(r, maxf(g, b)))      # (paler in its own hue: each channel capped by itself went grey)
			buf[o + 12] = r * pale; buf[o + 13] = g * pale; buf[o + 14] = b * pale; buf[o + 15] = 1.0 if i < stay else CLOSE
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
