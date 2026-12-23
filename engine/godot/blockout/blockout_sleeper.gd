## Blockout sleeper 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): a visitor (blockout_visitor.gd) that lies asleep at its station until it needs
## air (core/m35_lives/sleeper.gd). It lies in the dark: she can film it only while living lights shine on it, or once it is on its way.
extends "res://blockout/blockout_visitor.gd"

const Sleeper := preload("res://core/m35_lives/sleeper.gd")
var lights: Array = []                   # the colonies whose light falls on it
var lit := 0.0
var up := 0.0                            # 0..1 it has lifted its head
var _stroke := 0.0

func lie(route: PackedVector3Array, station_i: int, rec: Dictionary, plugs: Array) -> void:
	brain = Sleeper.new(); brain.lie(route, station_i, rec.get("params", {}), int(rec.sleeps.get("seed", 1))); scale_k = float(rec.get("scale", 1.0))
	lights = plugs.filter(func(n): return n.get("species") == rec.sleeps.get("lit_by", "") and n.has_method("shine"))

func plug_tick(dt: float, services) -> void:
	lit = 0.0
	for l in lights: lit += l.shine() / lights.size()
	brain.seen = lit > 0.5
	up = lerpf(up, 1.0 if brain.waking > 0.0 or brain.state == Visitor.LEAVE and brain.state_t < 2.0 else 0.0, 1.0 - exp(-1.1 * dt))
	_stroke += dt * clampf(brain.v / 0.7, 0.0, 1.4) * smoothstep(0.02, 0.3, brain.v)
	super.plug_tick(dt, services)

func _beat() -> float: return _stroke
func _carry() -> void:
	super._carry()
	if up > 0.001: global_transform.basis = global_transform.basis * Basis(Vector3.RIGHT, 0.32 * up)      # the head end comes up
	var b := 0.012 * sin(t * 0.5) if brain.state == Visitor.STAY else 0.0
	global_position.y += b

func observe_subject(eye: Vector3, fwd: Vector3) -> Dictionary:
	if brain.state == Visitor.STAY and lit < 0.3: return {}
	var s: Dictionary = super.observe_subject(eye, fwd)
	if brain.state == Visitor.STAY: s.doing = "lifting its head" if brain.waking > 0.0 else "asleep beside her"
	elif brain.state == Visitor.LEAVE: s.doing = "going up to breathe"
	return s
