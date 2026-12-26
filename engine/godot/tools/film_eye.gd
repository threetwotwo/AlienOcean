## A film's own camera, placed at the right moment (thread "Design and build the ships", 26 Dec 2026, after Gary saw the girl jitter in a film).
## The game draws her, the sub and its own camera between its fixed steps (adapters/godot/view_smoother.gd), in the nodes' _process. A film tool's SceneTree._process
## runs BEFORE all nodes: a camera copied or placed there stands on the last whole step, she does not, and at 24 pictures a second she shakes 15 px in the picture.
## So: hand the placing to this node (it comes right after the smoother and before whoever draws from the camera), and ask it, not the game, where she and the sub are drawn.
##   eye = preload("res://tools/film_eye.gd").new(g, func(): _aim(...)); root.add_child(eye)          her place: eye.her()     the sub's: eye.sub(v)
## Checked by tests/test_view_smooth.gd V7 (fault --early).
extends Node
var g: GameRoot; var place: Callable; var _a := Vector3.INF; var _b := Vector3.INF

func _init(game: GameRoot, placing: Callable) -> void:
	name = "FilmEye"; process_priority = -999; g = game; place = placing; g.ticked.connect(func(_k: int) -> void: _a = _b; _b = g.girl.body.motor.swimmer.pos)

func _process(_d: float) -> void: place.call()

static func _part() -> float: return Engine.get_physics_interpolation_fraction() if ViewSmoother.on else 1.0
func her() -> Vector3: return g.girl.body.motor.swimmer.pos if not _b.is_finite() else (_b if not _a.is_finite() or _a.distance_to(_b) > ViewSmoother.JUMP_M else _a.lerp(_b, _part()))
func sub(v: VesselRig) -> Transform3D: return v._x0.interpolate_with(v._x1, _part()) if v._x0.origin.distance_to(v._x1.origin) < 1.0 else v._x1
