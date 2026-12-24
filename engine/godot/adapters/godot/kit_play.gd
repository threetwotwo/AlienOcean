## Kit play 0.1.0 (adapters/godot, 22 Dec 2026): a test level from a record, ready to play: one GameRoot (the game's own) on the kit
## level in `profile`, with the prompts, the field kit (film, take, hold on) and the viewfinder. The grey sandboxes' scenes are this
## with a profile each (sandboxes/README.md rule 2: a sandbox holds only composition).
class_name KitPlay
extends Node

const Level := preload("res://blockout/blockout_level.gd")
const Viewfinder := preload("res://adapters/godot/ui/viewfinder.gd")

@export_file("*.json") var profile := ""
var g: GameRoot
var ui: PlayerUI
var kit: FieldKit
var view: Viewfinder

static func make_game(record: String) -> GameRoot:
	var gr := GameRoot.new()
	gr.kit_level = Level.load_record(record)
	gr.start_hour = float(gr.kit_level.get("hour", 11.0))
	gr.hours_per_second = float(gr.kit_level.get("hours_per_second", 0.0))
	return gr

func _ready() -> void:
	if g == null: g = make_game(profile)
	add_child(g)
	if g.kit_level.has("place"): g.adopt_grass()      # a real place: the water's sway in all that is soft
	g.cam.yaw = g.level.yaw; g.cam.pitch = -0.08
	g.girl.body.motor.swimmer.yaw = g.level.yaw; g.girl.body.motor.swimmer.target_yaw = g.level.yaw
	if g.reader == null: g.reader = preload("res://adapters/godot/input_reader.gd").new(); add_child(g.reader)
	ui = PlayerUI.new(); ui.name = "PlayerUI"; ui.game = g; ui.reader = g.reader; add_child(ui)
	kit = FieldKit.new(); kit.name = "FieldKit"; add_child(kit); kit.setup(g, ui)
	view = Viewfinder.new(); view.name = "Viewfinder"; view.kit = kit; add_child(view)
