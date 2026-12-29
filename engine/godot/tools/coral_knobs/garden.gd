## The real garden, whole, from chosen spots, for a pair to show: once as it is, once with AO_KNOBS=0 (no coral wears a picture). Kept beside the speed test, whose place it draws. About 5 minutes a run in the cloud and 18 GB: one at a time.
##   xvfb-run -a -s "-screen 0 1600x1000x24" godot --path . --rendering-driver vulkan --resolution 1600x1000 --script res://tools/coral_knobs/garden.gd -- --windowed --record <the garden's profile.json> --out <folder> --look "ledge x,y,z@metres:heading:up ..."      (x,y,z = a coral's seat, census.gd with AO_NEAR says it)
extends "res://tools/perf_runner/place_time.gd"
const OwnLightPlace := preload("res://adapters/godot/own_light_place.gd")
var light_ := ReefCell.light_ours
func _run() -> void:
	root.add_child(m); var look := OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--look") + 1].split(" ", false)
	while not g.ready_done or m.kit == null: await process_frame
	while Kept._busy >= 0 or not Kept._todo.is_empty(): await process_frame
	m.ui.visible = false; if g.girl.mq: g.girl.mq.visible = false
	for n in root.find_children("AtlasPlug", "Node", true, false): n.visible = false
	print("GARDEN ready, %d s" % (Time.get_ticks_msec() / 1000)); process_frame.connect(_pin); hold = true; pinned = true; var views := {}
	for v in JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")): views[v[0]] = v
	for q in look:
		if views.has(q): at_ = _v(views[q][1]); to_ = _v(views[q][2])
		else:
			var s := q.get_slice("@", 0).split_floats(","); var w := q.get_slice("@", 1).split_floats(":"); var yaw := deg_to_rad(w[1]); var up := deg_to_rad(w[2])
			to_ = Vector3(s[0], s[1], s[2]) + Vector3(0, 0.9, 0); at_ = to_ + Vector3(sin(yaw) * cos(up), sin(up), cos(yaw) * cos(up)) * w[0]
		stand_ = at_ + Vector3(0, 0.3, 0) + (at_ - to_).normalized() * 2.0      # (she waits behind the lens)
		for i in 14: _aim(); await process_frame
		KeptShade.at_once(self, root.get_camera_3d().global_position)      # (after a jump of the eye the kept sun shadows need a hundred pictures: all at once here)
		for c: ReefCell in root.find_children("*", "ReefCell", true, false): c._last_eye = Vector3(1e9, 0, 0)
		for i in 12: _aim(); await process_frame
		var pair := "--pair-light" in OS.get_cmdline_user_args(); var names := ["_plain", "", "_plain2"] if pair else [""]      # --pair-light: Godot's light, ours, Godot's once more: what the two plain ones differ by is the sea's and the haze's own settling, not the light
		if pair: Engine.time_scale = 0.00001; for k in 16: _aim(); await process_frame
		for name_: String in names:
			var own := name_ == "" and light_
			ReefCell.light_ours = own; OwnLightPlace.on = own
			for i in 8 if pair else 1: _aim(); await process_frame
			await RenderingServer.frame_post_draw; root.get_texture().get_image().save_png(a["--out"].path_join(q.replace(",", "_").replace(":", "_").replace("@", "_at_") + name_ + ".png")); print("GARDEN ", q, " %d s" % (Time.get_ticks_msec() / 1000)); _own_light()
		Engine.time_scale = 1.0
	print("GARDEN done"); OS.kill(OS.get_process_id())
## which corals, stones and sand leave Godot's light out just now, and what holds the others back
func _own_light() -> void:
	print("GARDEN own light: corals %s, rock and sand %s; lamps %s; told %s, shade kept %s" % [root.find_children("*", "ReefCell", true, false).map(func(c): return c._ours_now), root.find_children("OwnLight", "Node3D", true, false).map(func(o): return [o.ours, o.mats.size()]), root.find_children("*", "Light3D", true, false).filter(func(l): return l.is_visible_in_tree() and l.light_energy > 0.0).map(func(l): return [l.name, l.get("omni_range"), l.get("spot_range"), l.light_energy, l.light_intensity_lumens]), load("res://look/own_light.gd").told, KeptShade.live])
