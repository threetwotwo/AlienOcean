## her hand closing on things, without the rest of her: godot --headless --path . -s res://tools/grip_lab.gd -- OUT.json [BIND.json [ROWS.json]]
## Writes the bones' frames for a row of grips; tools/girl_light/grip_view.py draws them on her real hand (10 s).
extends SceneTree
const HandGrip := preload("res://core/m04_body/hand_grip.gd")
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var H := HandGrip.new(JSON.parse_string(FileAccess.get_file_as_string(a[1] if a.size() > 1 else "res://assets/girl/light/girl_bind.json")))
	var rows := [{"kind": "bar", "r": 0.0145, "length": 0.115}, {"kind": "stick", "r": 0.0165, "length": 0.078, "waves": [0.016, 0.016, 0.0155, 0.0155], "top": 0.064}, {"kind": "pull", "r": 0.007, "length": 0.09}, {"kind": "button", "r": 0.011}, {"kind": "bar", "r": 0.025, "length": 0.15}, {"kind": "bar", "r": 0.010, "length": 0.12}]
	if a.size() > 2: rows = JSON.parse_string(FileAccess.get_file_as_string(a[2]))
	var out := []
	for g in rows:
		var t := Time.get_ticks_usec(); var h := H.close(g); t = Time.get_ticks_usec() - t; var s := H.seat("bar" if g.kind in ["fist", "point"] else g.kind, g.get("r", 0.01)); s[0] -= s[1] * HandGrip.slide(g); var b := H.bones(h); var bb := {}
		for k in b: var x: Transform3D = b[k]; bb[k] = [_v(x.basis.x), _v(x.basis.y), _v(x.basis.z), _v(x.origin)]
		print(g, " ", t, " us"); print("   ", h.fingers, " thumb ", h.thumb, " air left mm ", h.miss)
		out.append({"g": g, "seat": [_v(s[0]), _v(s[1]), _v(s[2])], "bones": bb, "miss": h.miss, "thumb": h.thumb, "fingers": h.fingers.values().map(func(q: Vector4) -> Array: return [q.x, q.y, q.z, q.w])})
	var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); quit()
func _v(v: Vector3) -> Array: return [v.x, v.y, v.z]
