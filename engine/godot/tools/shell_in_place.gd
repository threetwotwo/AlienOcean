## Shell in place 0.1.0: the shell animals (fish/shell_animal.gd) in a real place's light: tools/blockout/giant_look.gd, kept open (--live), with animals stood on what is there.
## a try's "stand": [{"kind": script in fish/, "at": [x, y, z] in the shot's metres (a ray falls from here), "face": [x, y, z], "size": 1, "mood": "calm", "fall": metres the ray looks down}, ...] They stay until a try names others.
## Run: as giant_look.gd, --script res://tools/shell_in_place.gd
extends "res://tools/blockout/giant_look.gd"
var _shells: Array = []
var _said := {}
var _idle := 0
## --scan x0,y0,x1,y1,step,z0,z1 (shot's metres): says every place on wood or stone flatter than 22 degrees there, for five feet round, and leaves. Works with --headless
func _process(dt: float) -> bool:
	var u := OS.get_cmdline_user_args()
	if "--scan" in u and g != null and g.ready_done:
		_idle += 1; if _idle < 5: return false
		var q := u[u.find("--scan") + 1].split_floats(","); var x := q[0]
		while x < q[2]:
			var y := q[1]
			while y < q[3]:
				var h := _ray(p([x, y, q[6]]), p([x, y, q[5]])); y += q[4]
				if h.is_empty() or h.normal.y < 0.92: continue
				var far := 0.0; for i in 8: var a0: Vector3 = h.position + Vector3(cos(i * PI / 4), 0, sin(i * PI / 4)) * 0.045; var o := _ray(a0 + Vector3.UP * 0.05, a0 - Vector3.UP * 0.06); far = maxf(far, 9.0 if o.is_empty() else absf(o.position.y - h.position.y))
				if far < 0.022: print("FLAT %.2f %.2f %.2f slope %.0f rough %.0f mm %s" % [x, y - q[4], (F.affine_inverse() * (h.position as Vector3)).y, rad_to_deg(acos(h.normal.y)), far * 1000, h.collider.name])
			x += q[4]
		quit(); return true
	if g != null and g.ready_done and m.kit != null and shot < tries.size() and tries[shot].has("stand") and _said != tries[shot]: _said = tries[shot]; _stand_shells(_said.stand)
	for q in _shells: q[0].pose(q[1], q[2], q[3], dt); q[0].feel(q[4], 1.0, g.cam.global_position)
	return super._process(dt)
func _stand_shells(L: Array) -> void:
	for q in _shells: q[0].free()
	_shells.clear()
	for i in L.size():
		var q: Dictionary = L[i]; var h: Node3D = load("res://fish/%s.gd" % q.kind).new(); root.add_child(h); h.dress(String(q.get("who", "")), i + 1, float(q.get("size", 1.0))); h.ground = _wood
		var hit := _ray(p(q.at), p(q.at) + Vector3.DOWN * float(q.get("fall", 0.6))); var up := Vector3.UP; var at := p(q.at)
		if hit.is_empty(): print("STAND nothing under ", q.at)
		else: at = hit.position; up = Vector3.UP.slerp(hit.normal, 0.7); print("STAND ", q.kind, " drop ", p(q.at).y - at.y, " on ", hit.collider.name, " slope ", rad_to_deg(hit.normal.angle_to(Vector3.UP)))
		_shells.append([h, at, d(q.face), up, String(q.get("mood", "calm"))])
func _ray(a0: Vector3, b0: Vector3) -> Dictionary: return root.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a0, b0))
func _wood(q: Vector3, up: Vector3) -> Vector3: var hit := _ray(q + up * 0.04, q - up * 0.05); return hit.position if not hit.is_empty() else q
