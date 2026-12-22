## Grey garden sandbox (S4, 22 Dec 2026) main scene: one GameRoot (the game's own) on the kit level in profile.json, with the
## prompts, the field kit (film, take, hold on) and the viewfinder. No logic of its own (sandboxes/README.md rule 2).
extends Node

const Level := preload("res://blockout/blockout_level.gd")
const Viewfinder := preload("res://adapters/godot/ui/viewfinder.gd")

var g: GameRoot
var ui: PlayerUI
var kit: FieldKit
var view: Viewfinder

static func make_game(profile := "res://sandboxes/grey_garden/profile.json") -> GameRoot:
	var gr := GameRoot.new()
	gr.kit_level = Level.load_record(profile)
	gr.start_hour = float(gr.kit_level.get("hour", 11.0))
	return gr

func _ready() -> void:
	if g == null: g = make_game()
	add_child(g)
	g.cam.yaw = g.level.yaw; g.cam.pitch = -0.08
	g.girl.body.motor.swimmer.yaw = g.level.yaw; g.girl.body.motor.swimmer.target_yaw = g.level.yaw
	if g.reader == null: g.reader = preload("res://adapters/godot/input_reader.gd").new(); add_child(g.reader)
	ui = PlayerUI.new(); ui.name = "PlayerUI"; ui.game = g; ui.reader = g.reader; add_child(ui)
	kit = FieldKit.new(); kit.name = "FieldKit"; add_child(kit); kit.setup(g, ui)
	view = Viewfinder.new(); view.name = "Viewfinder"; view.kit = kit; add_child(view)
