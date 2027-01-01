## Kit play 0.1.0 (adapters/godot, 22 Dec 2026): a test level from a record, ready to play: one GameRoot (the game's own) on the kit
## level in `profile`, with the prompts, the field kit (film, take, hold on) and the viewfinder. The grey sandboxes' scenes are this
## with a profile each (sandboxes/README.md rule 2: a sandbox holds only composition).
class_name KitPlay
extends Node

const Level := preload("res://blockout/blockout_level.gd")
const BodyLen := preload("res://core/m04_body/body_lengths.gd")
const Viewfinder := preload("res://adapters/godot/ui/viewfinder.gd")

@export_file("*.json") var profile := ""
const OwnLightPlace := preload("res://adapters/godot/own_light_place.gd")
var g: GameRoot
var ui: PlayerUI
var kit: FieldKit
var view: Viewfinder
var _preset := "quality"

static func make_game(record: String) -> GameRoot:
	var gr := GameRoot.new()
	gr.kit_level = Level.load_record(record)
	BodyLen.choose(str(gr.kit_level.get("swimmer", "")))      # who swims here: "girl" = the finished girl
	gr.start_hour = float(gr.kit_level.get("hour", 11.0))
	gr.hours_per_second = float(gr.kit_level.get("hours_per_second", 0.0))
	return gr

func _ready() -> void:
	if g == null: g = make_game(profile)
	add_child(g)
	if g.kit_level.has("place"): g.adopt_grass()      # a real place: the water's sway in all that is soft
	var beds := OS.get_environment("AO_GRASS_GARDEN") if OS.get_environment("AO_GRASS_GARDEN") != "" else str(g.kit_level.get("grass", ""))      # meadows of its own (GrassField.plant_file); AO_GRASS_GARDEN: a file to try
	if beds != "" and g.grass != null: g.grass.plant_file(beds)
	g.cam.yaw = g.level.yaw; g.cam.pitch = -0.08
	g.girl.body.motor.swimmer.yaw = g.level.yaw; g.girl.body.motor.swimmer.target_yaw = g.level.yaw
	if g.reader == null: g.reader = preload("res://adapters/godot/input_reader.gd").new(); add_child(g.reader)
	ui = PlayerUI.new(); ui.name = "PlayerUI"; ui.game = g; ui.reader = g.reader; add_child(ui)
	if DisplayServer.get_name() != "headless" and get_viewport() == get_tree().root:      # the same presets as the lagoon's (a tool that sizes its own picture sits on a plain screen: only the Mac's is drawn at a share)
		_preset = Graphics.wanted(); Graphics.apply(get_viewport(), g.world_root.light, _preset)
		ui.graphics_get = func(): return _preset
		ui.graphics_set = func(n: String): _preset = n; Graphics.apply(get_viewport(), g.world_root.light, n); Graphics.save(n)
	kit = FieldKit.new(); kit.name = "FieldKit"; add_child(kit); kit.setup(g, ui)
	view = Viewfinder.new(); view.name = "Viewfinder"; view.kit = kit; add_child(view)
	KeptShade.at_once(get_tree(), g.girl.eye_point())
	# corals, rock and sand without Godot's light while the one sun is all that shines; both kinds of program are built while the place loads (a lamp may come on)
	var wait := get_tree().root.find_children("Dwell_*", "Node3D", true, false); for n: Node3D in wait: n.visible = false      # the corals in one picture, the animals that live among them in the next: together 49.6 of 64 KB (1 Jan 2027, tools/perf_runner/handover_count)
	if ReefCell.light_ours:
		for own in [false, true]:
			ReefCell.light_ours = own
			for c: ReefCell in get_tree().root.find_children("*", "ReefCell", true, false): c.settle(); c._wear_far(true)
			FirstPicture.rest(get_tree(), g.cam)
	for n: Node3D in wait: n.visible = true
	if OwnLightPlace.on:
		for p in get_tree().root.find_children("*", "ScenePlace", true, false):
			var o := OwnLightPlace.follow(p); var draw := FirstPicture.rest.bind(get_tree(), g.cam)
			for want in [false, true]: o.wear(want); (p.sand_split.all_kinds(draw) if p.sand_split != null else draw.call())
	if g.kit_level.has("place"): FirstPicture.rest(get_tree(), g.cam)
