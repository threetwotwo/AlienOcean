## Coelacanth 0.1.0 (cave key frame, 23 Dec): the living fossil that hangs in the sunlit hall, 1.9 m from snout to tail fin, one material, one draw call.
## It hardly swims: it holds its place in slow water with seven fins, each on its own joint, and the tail stays still.
## The stroke is the living animal's (filmed off Grande Comore from a submersible): one stroke lasts 1.9 to 5.8 s; left and right fin of a pair go
## opposite ways; a chest fin moves together with the belly fin of the other side; the second back fin and the anal fin follow a quarter beat later
## (Fricke and Hissmann 1992, doi 10.1007/bf00004739; Fricke and others 1987, Nature 329:331). It can stand on its head over the sand.
## Skin and hulls take the same turns (fish/parted.gdshader), so what you see is what you touch.
## Use: var c := Coelacanth.new(); c.home = Vector3(...); c.heading = 0.6; add_child(c)      c.watch = girl      c.headstand = true
class_name Coelacanth
extends AnimatableBody3D

const DIR := "res://assets/creatures/coelacanth/"
const FILES := ["body.glb", "body_LOD1.glb", "body_LOD2.glb"]
const LOD_M := [7.0, 18.0]           # where each finer level hands over (m)
const STROKE_S := [5.0, 2.2]         # s a stroke lasts: at rest, and when it turns or goes somewhere
const SWING := {"pec": 0.40, "pelvic": 0.34, "mid": 0.36}      # rad to either side of the resting pose
const TWIST := 0.30                  # rad: the blade tilts into its stroke, which is what makes it push
const TRAIL := 0.75                  # rad of the beat by which the soft edge follows the arm
const PHASE := {"pec_l": 0.0, "pec_r": PI, "pelvic_l": PI, "pelvic_r": 0.0, "dorsal2": -1.66, "anal": -1.66}      # 95 degrees behind
const SWAY := 0.012                  # tail end to each side at rest, in body lengths
const EYE_TURN := 0.50               # rad an eye can turn in its socket
const SEE := 6.0                     # m within which it looks at `watch`

var home := Vector3.ZERO             # the place it keeps
var heading := 0.0                   # rad, the way it faces when nothing holds its interest
var headstand := false               # true: it tips over slowly until it hangs head down
var watch: Node3D = null             # what it looks at when near
var paused := false
var t := 0.0                         # s it has lived
var beat := 0.0                      # rad, the fins' clock
var skin: ShaderMaterial
var joints: Dictionary = {}          # part number -> {name, root, out, back, twist}
var _hulls: Array = []               # [CollisionShape3D, part number, u where it rides the body]
var _turn := PackedVector3Array()
var _tip := PackedVector3Array()
var _len := 1.6
var _sway := Vector2.ZERO
var _tipped := 0.0
var _yaw := 0.0
var _effort := 0.0
var _gaze := [Vector3.LEFT, Vector3.RIGHT]

static func available() -> bool: return ResourceLoader.exists(DIR + FILES[0])

func _ready() -> void:
	sync_to_physics = true; collision_layer = 2; collision_mask = 0; _yaw = heading
	_turn.resize(16); _tip.resize(16)
	if not available(): push_warning("Coelacanth: no mesh, run tools/fetch_assets.py"); return
	skin = ShaderMaterial.new(); skin.shader = preload("res://fish/parted.gdshader")
	skin.set_shader_parameter("cl_own_fill", 1.0); skin.set_shader_parameter("cl_veil_bounce", 1.0); skin.set_shader_parameter("cl_shadow", 0.6)
	for i in FILES.size():
		var scene: Node = (load(DIR + FILES[i]) as PackedScene).instantiate()
		var src: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
		var mi := MeshInstance3D.new(); mi.name = "skin%d" % i; mi.mesh = src.mesh; mi.material_override = skin; mi.extra_cull_margin = 0.25
		if i > 0: mi.visibility_range_begin = LOD_M[i - 1]
		if i < FILES.size() - 1: mi.visibility_range_end = LOD_M[i]
		add_child(mi)
		if i == 0:
			var m := src.mesh.surface_get_material(0) as BaseMaterial3D; skin.set_shader_parameter("albedo_tex", m.albedo_texture); skin.set_shader_parameter("normal_tex", m.normal_texture)
			_read(src.get_meta("extras").alien_ocean)
		scene.free()
	global_transform = _place(); pose()

func _read(x: Dictionary) -> void:
	_len = x.length_m; skin.set_shader_parameter("len_m", _len); var roots := PackedVector3Array(); roots.resize(16)
	for k in x.joints:
		var j: Dictionary = x.joints[k]; var o := _v(j.out); var b := _v(j.back); var up := Vector3.BACK.cross(o)      # the way the fin's end moves when it swings
		joints[int(k)] = {"name": String(j.name), "root": _v(j.root), "out": o, "back": b, "twist": -signf(up.dot(o.cross(b)))}
		roots[int(k)] = _v(j.root)
	skin.set_shader_parameter("part_root", roots)
	for h in x.hulls:
		var pts := PackedVector3Array(); var mid := 0.0
		for p in h.points: pts.append(_v(p)); mid += p[2] / h.points.size()
		var sh := ConvexPolygonShape3D.new(); sh.points = pts; var cs := CollisionShape3D.new(); cs.shape = sh; add_child(cs)
		_hulls.append([cs, int(h.part), (joints[int(h.part)].root.z if int(h.part) > 0 else mid) / _len + 0.5])

static func _v(a: Array) -> Vector3: return Vector3(a[0], a[1], a[2])

## A fin's turn at beat ph: it swings about the body's long axis and tilts a quarter beat ahead, so the back edge always trails.
func fin_turn(id: int, ph: float) -> Vector3:
	var j: Dictionary = joints[id]; var n: String = j.name; var pair := n.begins_with("pec") or n.begins_with("pelvic")
	var a: float = SWING["pec" if n.begins_with("pec") else ("pelvic" if pair else "mid")] * (0.75 + 0.25 * _effort); var p: float = ph + PHASE[n]
	var side := (1.0 if n.ends_with("_l") else -1.0) if pair else (1.0 if n == "dorsal2" else -1.0)      # up and down are mirrored left and right; back and anal fin go to the same side
	return Vector3.BACK * (side * a * sin(p)) + (j.out as Vector3) * (side * float(j.twist) * TWIST * cos(p))

## How far the body is bent sideways at u (m): fish/parted.gdshader bent(), line for line
func bent(u: float) -> float: var s := clampf((u - 0.42) / 0.58, 0.0, 1.0); return s * s * lerpf(_sway.y, _sway.x, s)

## The whole pose for the present beat, to the skin and to the hulls.
func pose() -> void:
	if skin == null: return
	for id in joints:
		var n: String = joints[id].name
		if n.begins_with("eye"): _turn[id] = _eye_turn(joints[id], _gaze[0 if n == "eye_l" else 1]); _tip[id] = _turn[id]
		else: _turn[id] = fin_turn(id, beat); _tip[id] = fin_turn(id, beat - TRAIL) * 1.3
	var a := SWAY * _len * (1.0 + 1.5 * _effort); _sway = Vector2(a * sin(beat - 0.8), a * sin(beat - 0.8 + PI * 0.5))
	skin.set_shader_parameter("part_turn", _turn); skin.set_shader_parameter("part_tip", _tip); skin.set_shader_parameter("sway", _sway.x); skin.set_shader_parameter("sway_lag", _sway.y)
	for h in _hulls:
		var id: int = h[1]; var b := Basis.IDENTITY; var r := Vector3.ZERO
		if id > 0: var w := _turn[id].lerp(_tip[id], 0.5); r = joints[id].root; b = Basis(w.normalized(), w.length()) if w.length() > 1e-5 else b
		h[0].transform = Transform3D(b, r - b * r + Vector3(bent(h[2]), 0, 0))

func _eye_turn(j: Dictionary, look: Vector3) -> Vector3:
	var ax := (j.out as Vector3).cross(look); return ax.normalized() * minf((j.out as Vector3).angle_to(look), EYE_TURN) if ax.length() > 1e-4 else Vector3.ZERO

## Where it hangs: it drifts about its place by a hand's breadth or two and tips head down when asked.
func _place() -> Transform3D:
	var off := Vector3(0.22 * sin(t * 0.13), 0.14 * sin(t * 0.21 + 1.0) + 0.006 * sin(beat), 0.18 * sin(t * 0.17 + 2.0))
	var b := Basis(Vector3.UP, _yaw + 0.10 * sin(t * 0.09)) * Basis(Vector3.RIGHT, -1.35 * smoothstep(0.0, 1.0, _tipped) + 0.03 * sin(t * 0.31)) * Basis(Vector3.BACK, 0.035 * sin(beat + 0.5))
	return Transform3D(b, home + off)

func _physics_process(dt: float) -> void:
	if not paused: step(dt)

func step(dt: float) -> void:
	t += dt; _tipped = move_toward(_tipped, 1.0 if headstand else 0.0, dt / 9.0)
	var want := heading; var seen := false; var to := Vector3.ZERO
	if watch != null: to = watch.global_position - global_position; seen = to.length() < SEE and to.length() > 0.3
	if seen: want = atan2(-to.x, -to.z) + 0.6 * signf(angle_difference(atan2(-to.x, -to.z), _yaw))      # it turns to show its side, never straight at her
	var gap := angle_difference(_yaw, want); _yaw += clampf(gap, -0.10 * dt, 0.10 * dt)
	_effort = move_toward(_effort, clampf(absf(gap) * 1.5 + (1.0 if _tipped > 0.0 and _tipped < 1.0 else 0.0), 0.0, 1.0), dt / 2.0)
	beat = fposmod(beat + TAU / lerpf(STROKE_S[0], STROKE_S[1], _effort) * dt, TAU)
	var local := global_basis.inverse() * to
	for i in 2:
		var rest := Vector3.LEFT if i == 0 else Vector3.RIGHT; var aim := local.normalized() if seen and local.normalized().dot(rest) > -0.2 else (rest + Vector3(0, 0.10 * sin(t * 0.4), 0.14 * sin(t * 0.23 + i))).normalized()
		_gaze[i] = (_gaze[i] as Vector3).slerp(aim, 1.0 - exp(-dt * 3.0)).normalized()
	global_transform = _place(); pose()
