## Ground under a patch 0.1.0 (thread "Make the grass react to her", 2 Jan 2027): what lies on top, every 10 cm in a 12 m square of a place, for grow_kinds.py --patch (it keeps off rock and corals).
## godot --headless --path . -s res://tools/lagoon_dress/patch_ground.gd -- x z out.json [profile]
extends SceneTree
func _initialize() -> void: _go.call_deferred()
func _go() -> void:
	var a := OS.get_cmdline_user_args(); var m := KitPlay.new(); m.g = KitPlay.make_game(a[3] if a.size() > 3 else "res://sandboxes/calm_garden/profile.json"); root.add_child(m)
	for i in 60: await physics_frame
	var o := []; var c := Vector2(float(a[0]), float(a[1])); var R := 6.0; var n := 121; var who := {}
	for j in n:
		for i in n:
			var p := c + Vector2(i, j) * 0.1 - Vector2(R, R); var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 3, p.y), Vector3(p.x, -14, p.y)); var h: Dictionary = m.g.get_world_3d().direct_space_state.intersect_ray(q)
			var nm := String(h.collider.name) if h else "-"; if not who.has(nm): who[nm] = who.size()
			o.append([who[nm], snappedf(h.position.y, 0.001) if h else -99.0])
	FileAccess.open(a[2], FileAccess.WRITE).store_string(JSON.stringify({"who": who, "n": n, "g": o, "c": [c.x, c.y]})); print(who); quit()
