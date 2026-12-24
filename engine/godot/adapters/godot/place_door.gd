## Place door 0.1.0 (thread "Make the calm garden playable", 24 Dec 2026): where a place ends the next one begins. She swims past the mark, the water closes round
## the view, and the next place opens. Until the open world streams, this is the path between finished places.
## Record "doors": [{at: [x, y, z], r: m, to: the next place's scene}]. A GameRoot plug.
class_name PlaceDoor
extends CanvasLayer

signal passed(to: String)
const CLOSE_S := 1.6       # s: the water closes slowly
var at := Vector3.ZERO; var r := 5.0; var to := ""; var gone := -1.0
var veil := ColorRect.new()

func setup(d: Dictionary, surface_y: float) -> void:
	at = Vector3(d.at[0], float(d.at[2]) + surface_y, -float(d.at[1])); r = float(d.get("r", 5.0)); to = d.to; name = "Door"; layer = 50
	veil.set_anchors_preset(Control.PRESET_FULL_RECT); veil.mouse_filter = Control.MOUSE_FILTER_IGNORE; veil.color = Color(0.02, 0.22, 0.32, 0.0); veil.visible = false; add_child(veil)

func plug_tick(dt: float, services) -> void:
	if gone < 0.0:
		var a = services.actors.player()
		if a != null and (a.pos as Vector3).distance_to(at) < r: gone = 0.0; veil.visible = true; passed.emit(to)
		return
	gone += dt; veil.color.a = smoothstep(0.0, CLOSE_S, gone)
	if gone > CLOSE_S + 0.1 and get_tree().current_scene != null and to != "":      # (a test has no scene of its own: there she just swims on)
		var next := to; to = ""; get_tree().change_scene_to_file.call_deferred(next)
