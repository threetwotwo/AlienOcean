## View smoother 0.2.0 (migration audit, 23 Dec 2026): the camera and the girl drawn between the game's fixed steps.
## The game steps 60 times a second (GameRoot._physics_process), the picture is drawn whenever it is ready. Both the camera and the girl
## were left where the last step put them, so a frame showed 1 step of movement and the next 2 (Mac, 23 Dec, swim: 61 % of neighbouring
## frames differ, at an even 27 ms the camera went 1, 2, 1, 2 steps): a stutter that no frame rate but an exact 60 cures. The fish, the
## bubbles and the grass already drew themselves between steps; now what they are seen from does too.
## Before each picture: place = last step but one -> last step, by Engine.get_physics_interpolation_fraction() (at most one step, 17 ms, late,
## the same clock the bubbles and WaterSway draw on). Before each step everything is put back where the step left it, so the game never reads a drawn place.
## What a part tells its shaders (her jacket's cloth, her eyes) goes the same way: a part under the figure with keep_step() and draw_between(f) is asked to keep it at every step and to draw it between two (28 Dec 2026).
## A jump (teleport, cut) is drawn as a jump. Whoever places the camera himself (stills, films) keeps his place. AO_VIEW_SMOOTH=0 = as before.
class_name ViewSmoother
extends Node

const JUMP_M := 1.0                  # a step further than this is a jump, not a movement (60 m/s)
const JUMP_COS := 0.94               # and a turn of more than 20 degrees in one step

static var on := OS.get_environment("AO_VIEW_SMOOTH") != "0"
var cam: Camera3D = null
var figure: Node3D = null            # everything under it that moves is drawn between steps (the girl's body, not her collision shape)
var _cam := [Transform3D(), Transform3D(), Transform3D()]      # last step but one, last step, as last written here
var _nodes: Array[Node3D] = []; var _n0: Array[Transform3D] = []; var _n1: Array[Transform3D] = []
var _skels: Array[Skeleton3D] = []; var _b0 := []; var _b1 := []      # per skeleton: every bone's local pose
var _own: Array[Node3D] = []         # parts that draw something of their own between steps
var _count := -1
var _steps := 0                      # steps kept: 0 none, 1 = nothing to draw between yet
var _drawn := false

func _init() -> void:
	name = "ViewSmoother"; process_priority = -1000; process_physics_priority = -1000      # before whoever draws from the camera, before whoever steps

func _ready() -> void:
	# Godot by itself moves steps between frames to get an even count (jitter fix, 0.5), which bends the fraction everything here is drawn by:
	# its manual asks for 0 with drawing between steps. Without it the camera's movement per frame still varied by 11 % (tests/test_view_smooth.gd)
	if on: Engine.physics_jitter_fix = 0.0

func _physics_process(_dt: float) -> void: put_back()

func _process(_dt: float) -> void: draw(Engine.get_physics_interpolation_fraction())

## After a step has placed the camera and the figure. still = the game is paused: nothing moves, nothing to draw between.
func keep(still := false) -> void:
	if not on: return
	if cam != null:
		_cam[0] = _cam[1]; _cam[1] = cam.global_transform; _cam[2] = _cam[1]
	_list()
	_n0 = _n1; _n1 = []
	for n in _nodes: _n1.append(n.transform)
	_b0 = _b1; _b1 = []
	for s in _skels:
		var a: Array[Transform3D] = []
		for i in s.get_bone_count(): a.append(s.get_bone_pose(i))
		_b1.append(a)
	for n in _own: n.keep_step()
	_steps = mini(_steps + 1, 2); _drawn = false
	if still or _jumped(): _steps = 1

func _jumped() -> bool:
	if cam == null or _steps < 2: return false
	var a: Transform3D = _cam[0]; var b: Transform3D = _cam[1]
	return a.origin.distance_to(b.origin) > JUMP_M or a.basis.z.dot(b.basis.z) < JUMP_COS

## The nodes to draw between steps: looked up again when the figure gained or lost a part.
func _list() -> void:
	if figure == null: return
	var all := figure.find_children("*", "Node3D", true, false)
	if all.size() == _count: return
	_count = all.size(); _nodes = [figure]; _skels = []; _own = []; _n1 = []; _b1 = []; _steps = 0
	for n in all:
		if n is BoneAttachment3D or n is CollisionObject3D or n is CollisionShape3D: continue      # follow by themselves, or belong to the game
		_nodes.append(n)
		if n is Skeleton3D: _skels.append(n)
		if n.has_method("draw_between"): _own.append(n)

static func between(a: Transform3D, b: Transform3D, f: float) -> Transform3D:
	if absf(a.basis.determinant()) < 1e-12 or absf(b.basis.determinant()) < 1e-12: return b      # a hidden part shrunk to nothing has no turn to blend
	return a.interpolate_with(b, f)

## f: 0 = the last step but one, 1 = the last step.
func draw(f: float) -> void:
	if not on or _steps < 2: return
	if cam != null:
		if cam.global_transform != _cam[2]: _steps = 0; put_back_figure(); return      # someone else placed it since the step: his picture
		cam.global_transform = between(_cam[0], _cam[1], f); _cam[2] = cam.global_transform
	for i in _nodes.size():
		if _n0[i] != _n1[i]: _nodes[i].transform = between(_n0[i], _n1[i], f)
	for k in _skels.size():
		var a: Array = _b0[k]; var b: Array = _b1[k]
		for i in b.size():
			if a[i] != b[i]: _skels[k].set_bone_pose(i, between(a[i], b[i], f))
	for n in _own: n.draw_between(f)
	_drawn = true

func put_back() -> void:
	if not _drawn: return
	if cam != null and cam.global_transform == _cam[2]: cam.global_transform = _cam[1]; _cam[2] = _cam[1]
	put_back_figure()

func put_back_figure() -> void:
	if not _drawn: return
	_drawn = false
	for i in _nodes.size():
		if _n0[i] != _n1[i] and is_instance_valid(_nodes[i]): _nodes[i].transform = _n1[i]
	for k in _skels.size():
		for i in _b1[k].size():
			if _b0[k][i] != _b1[k][i]: _skels[k].set_bone_pose(i, _b1[k][i])
