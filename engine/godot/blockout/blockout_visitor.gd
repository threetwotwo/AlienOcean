## Blockout visitor 0.2.0 (blockout kit, 2 Jan 2027: with its real skin, where it has one: fish/giant_swimmer.gd; else the stand-in of blockout_rider.gd, its body, swim and grab slots
## unchanged) that comes to a place and goes on its way instead of swimming a fixed loop: core/m08_wary/visitor.gd decides, this
## carries the body along. A GameRoot plug; a thing she can film; and while it knows her, a thing she can hold (holdable()).
extends "res://fish/giant_swimmer.gd"

const Visitor := preload("res://core/m08_wary/visitor.gd")

var brain = Visitor.new()
var label := "Green turtle"
var doing := "being cleaned"            # what it does at its station
var second := ""                         # and what it does there once it knows her (as blockout_colony.gd)
var pose := 0.0                          # 0..1: how far it has stretched up for the cleaners
var rolls := false                       # true: `second` is done on the move, a roll that shows the belly (a feeding ray), not at the station
var on_way := "on its way"
var carrying := false                    # set by whoever lets her hold on (adapters/godot/field_kit.gd)
const SEEN := 90.0                       # m: farther from her than this the water hides it whole, and its strokes, a function of time alone, are not worked out
var far := false
signal shed(at: Vector3)                 # a flake comes loose as it leaves the station

func _ready() -> void:
	super._ready()
	name = "Visitor_" + species
	set_physics_process(false)           # the game root steps it, in tick order
	add_to_group("observe_subjects"); add_to_group("holdable")
	_carry()

func plug_ready(services) -> void:
	if not services.actors.has(String(name)): services.actors.add(String(name), "creature", RADIUS, {"label": label, "half_len": LENGTH * 0.5, "axis": Vector3.FORWARD, "priority": 0.9})

func plug_tick(dt: float, services) -> void:
	t += dt
	var a = services.actors.player()
	brain.ridden = carrying
	if a != null: brain.step(dt, a.pos, a.pace)
	far = a != null and not carrying and brain.pos.distance_squared_to(a.pos) > SEEN * SEEN
	pose = lerpf(pose, 1.0 if second != "" and brain.trust > 0.6 and not brain.spooked and (rolls or brain.state == Visitor.STAY) else 0.0, 1.0 - exp(-0.8 * dt))
	if brain.dropped and doing == "being cleaned": shed.emit(brain.pos)
	_carry()

func plug_write_actors(services) -> void:
	services.actors.move(String(name), global_position, velocity, -global_transform.basis.z, LENGTH * 0.5)

func _physics_process(_d: float) -> void: pass
func _apply() -> void: pass

func _carry() -> void:
	var away: bool = brain.state == Visitor.AWAY
	visible = not away
	var f: Vector3 = brain.fwd
	var x := f.cross(Vector3.UP).normalized()
	if x.length() < 0.5: x = Vector3.RIGHT
	var lean := Basis(Vector3.BACK, pose * (0.55 + 0.45 * sin(t * 0.7))) if rolls else Basis(Vector3.RIGHT, 0.42 * pose) * Basis(Vector3.BACK, 0.16 * pose * sin(t * 0.5))
	# one write a tick: the body is synced to physics, so what is read back here is still last tick's place
	global_transform = Transform3D(Basis(x, x.cross(f), -f) * lean * _lean_more(), brain.pos + (Vector3(0, -60, 0) if away else _rise()))
	velocity = Vector3.ZERO if away else brain.vel
	if species != "" and not away and not far: _swim(_beat())

func _lean_more() -> Basis: return Basis.IDENTITY
func _rise() -> Vector3: return Vector3.ZERO
func _beat() -> float: return t         # how far its stroke has gone
func holdable() -> bool: return brain.holdable()

func observe_subject(_eye: Vector3, _fwd: Vector3) -> Dictionary:
	if brain.state == Visitor.AWAY: return {}
	return {"id": name, "species": species, "name": label, "pos": brain.pos, "radius": LENGTH * 0.55, "calm": 0.2 if brain.spooked else 1.0,
		"doing": second if pose > 0.5 else (doing if brain.state == Visitor.STAY else on_way)}

## half its length or its span, whichever is more: how far the lens stands back while it carries her
func half_size() -> float: return 0.5 * maxf(LENGTH, float(prof.get("span", 0.0)) * scale_k)
