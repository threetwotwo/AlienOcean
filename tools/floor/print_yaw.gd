## Prints the yaw a dress manifest is built at (its anchor's match_sun_hour through SkyClock), for tools/floor/game_floor.py --yaw.
## godot --headless --path engine/godot --script <repo>/tools/floor/print_yaw.gd -- res://world_dress/lagoon_v8.json
extends SceneTree
func _init() -> void:
	var d := DressCell.new(); d.setup(OS.get_cmdline_user_args()[0], "")
	print("%.7f" % rad_to_deg(d.anchor_xform.basis.get_euler().y)); d.free(); quit()
