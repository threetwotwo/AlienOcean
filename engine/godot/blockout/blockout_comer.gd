## Blockout comer 0.1.0 (blockout kit, ecosystem thread, 23 Dec 2026): draws a shark that comes and goes by its own day (core/m35_lives/comer.gd) with the soft body of
## blockout_heap.gd. A GameRoot plug and a thing she can film. In the dark it, and she, stir up light.
extends Node3D

const Heap := preload("res://blockout/blockout_heap.gd")
const DARK := 60.0                       # lux on the sea (as blockout_heap.gd)
var species := "nurse_shark"; var label := ""
var brain = null                         # Comer
var look := {}                           # {torn, shade}
var height: Callable
var doing := ""; var on_way := ""; var second := ""
var heap = Alone.new()                   # what the skin asks about the others in a heap: there are none here
var stir = preload("res://blockout/blockout_stir.gd").new()
var skin; var _eye := Vector3.ZERO

class Alone:
	var sharks: Array = []
	func in_bed(_a) -> bool: return false
	func _lie(a) -> Vector3: return a.body.pos

class SoloSkin:
	extends "res://blockout/blockout_heap.gd".SharkSkin
	func observe_subject(eye: Vector3, _fwd: Vector3) -> Dictionary:
		if a.state == 0: return {}
		var m: Vector3 = a.body.back(a.length * 0.35)
		if m.distance_to(eye) > 22.0: return {}
		return {"id": name, "species": owner_.species, "name": label, "pos": m, "radius": a.length * 0.5, "calm": 0.1 if a.spooked else 1.0, "doing": owner_.doing if a.there and a.poked > 0.0 else owner_.on_way}

func floor_at(x: float, z: float) -> float: return height.call(x, z)

func _ready() -> void:
	SeaFloorMap.mark_mover(self); add_child(stir); skin = SoloSkin.new(); skin.make(brain, look, self); skin.label = label; skin.visible = false; add_child(skin)

func plug_ready(services) -> void: services.actors.add(String(name), "creature", 0.2, {"label": label, "half_len": brain.length * 0.5, "axis": Vector3.FORWARD, "priority": 0.8})

func plug_tick(dt: float, services) -> void:
	var a = services.actors.player(); stir.tick(dt); _eye = a.pos if a != null else _eye
	brain.step(dt, a.pos if a != null else Vector3(0, 1e6, 0), (a.vel as Vector3).length() if a != null else 0.0)
	if float(services.world_root.state.get("total", 1e4)) < DARK:
		if brain.state != 0 and brain.pos.distance_to(_eye) < 30.0: for k in 5: stir.stir(brain.body.back(brain.length * 0.2 * k), brain.vel * (1.0 + 0.18 * k), 0.24, dt)
		if a != null: for k in 5: stir.stir(a.pos + Vector3(sin(k * 1.3), 0.4 * cos(k * 2.1), cos(k * 1.3)) * 0.3, a.vel, 0.22, dt)

func _process(dt: float) -> void:
	if brain.state == 0: skin.visible = false
	else: skin.draw(dt, _eye)

func plug_write_actors(services) -> void: services.actors.move(String(name), brain.pos, brain.vel, -brain.fwd, brain.length * 0.5)
