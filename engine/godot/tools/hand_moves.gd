## her hand on its way to a thing and back, without the rest of her: godot --headless --path . -s res://tools/hand_moves.gd -- OUT.json BIND.json ROWS.json [STEPS]
## Every step is arm_hold.gd's own: the bones' frames in the hand's space and how far off the thing still is ("off", in the hand's space). For measuring that no finger or
## thumb goes through another on the way, and for close films. kind "free": the free hand of hand_rig.gd, opening and closing.
extends SceneTree
const ArmHold := preload("res://core/m04_body/arm_hold.gd")
const HandRig := preload("res://core/m04_body/hand_rig.gd")
func _init() -> void:
	var a := OS.get_cmdline_user_args(); var bind: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1])); var A := ArmHold.new(bind); var n := int(a[3]) if a.size() > 3 else 24; var out := []
	for g in JSON.parse_string(FileAccess.get_file_as_string(a[2])):
		var s: Array = A.grip.seat(g.kind, g.r); s[0] -= s[1] * A.grip.slide(g); var t0 := Time.get_ticks_usec(); var close: Dictionary = A.grip.close(g); print("MS ", g.kind, " ", g.r, " ", (Time.get_ticks_usec() - t0) / 1000); var rows := []; A.known["k"] = close; var deep: bool = float(g.get("through", 0.0)) > 0.0
		for way in ["there", "hold", "back"]:
			for i in n + 1:
				var h := {"g": g, "key": "k", "way": way, "s": i / float(n), "held": i / float(n) * 6.5 * 3.0}
				rows.append({"way": way, "s": h.s, "off": _v(A.grip.before(g, Vector3(0, 1, 0), s[1], s[2], A.apart(way, h.s, deep))), "bones": frames(A.grip.bones(A._hand(h)))})
		out.append({"g": g, "seat": [_v(s[0]), _v(s[1]), _v(s[2])], "rows": rows})
	var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify(out)); f.close(); quit()
static func frames(b: Dictionary) -> Dictionary:
	var o := {}
	for k in b: var x: Transform3D = b[k]; o[k] = [_v(x.basis.x), _v(x.basis.y), _v(x.basis.z), _v(x.origin)]
	return o
static func _v(v: Vector3) -> Array: return [v.x, v.y, v.z]
