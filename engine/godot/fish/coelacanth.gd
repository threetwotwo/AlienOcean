## Coelacanth 0.1.0 (cave key frame, 23 Dec): the living fossil that hangs in the sunlit hall, 1.9 m from snout to tail fin, one material, one draw call.
## It hardly swims: it holds its place in slow water with seven fins, each on its own joint, and the tail stays still.
## The stroke is the living animal's (filmed off Grande Comore from a submersible): one stroke lasts 1.9 to 5.8 s; left and right fin of a pair go
## opposite ways; a chest fin moves together with the belly fin of the other side; the second back fin and the anal fin follow a quarter beat later
## (Fricke and Hissmann 1992, doi 10.1007/bf00004739; Fricke and others 1987, Nature 329:331). It can stand on its head over the sand.
## Skin and hulls take the same turns (fish/parted.gdshader), so what you see is what you touch.
## Use: var c := Coelacanth.new(); c.home = Vector3(...); c.heading = 0.6; add_child(c)      c.watch = girl      c.headstand = true
class_name Coelacanth
extends PartedAnimal

const DIR := "res://assets/creatures/coelacanth/"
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
var _tipped := 0.0
var _yaw := 0.0
var _effort := 0.0
var _gaze := [Vector3.LEFT, Vector3.RIGHT]

static func available() -> bool: return files_in(DIR)

func _ready() -> void:
	sync_to_physics = true; collision_layer = 2; collision_mask = 0; _yaw = heading
	if not wear(DIR, LOD_M): push_warning("Coelacanth: no mesh, run tools/fetch_assets.py"); return
	global_transform = _place(); pose()

## A fin's turn at beat ph: it swings about the body's long axis and tilts a quarter beat ahead, so the back edge always trails.
func fin_turn(id: int, ph: float) -> Vector3:
	var j: Dictionary = joints[id]; var n: String = j.name; var pair := n.begins_with("pec") or n.begins_with("pelvic")
	var a: float = SWING["pec" if n.begins_with("pec") else ("pelvic" if pair else "mid")] * (0.75 + 0.25 * _effort); var p: float = ph + PHASE[n]
	var side := (1.0 if n.ends_with("_l") else -1.0) if pair else (1.0 if n == "dorsal2" else -1.0)      # up and down are mirrored left and right; back and anal fin go to the same side
	return Vector3.BACK * (side * a * sin(p)) + (j.out as Vector3) * (side * float(j.twist) * TWIST * cos(p))

## The whole pose for the present beat, to the skin and to the hulls.
func pose() -> void:
	if skin == null: return
	for id in joints:
		var n: String = joints[id].name
		if n.begins_with("eye"): _turn[id] = eye_turn(joints[id], _gaze[0 if n == "eye_l" else 1], EYE_TURN); _tip[id] = _turn[id]
		else: _turn[id] = fin_turn(id, beat); _tip[id] = fin_turn(id, beat - TRAIL) * 1.3
	var a := SWAY * _len * (1.0 + 1.5 * _effort); _sway = Vector2(a * sin(beat - 0.8), a * sin(beat - 0.8 + PI * 0.5))
	put_on()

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
