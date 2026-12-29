## Shell in place 0.1.0: the shell animals (fish/shell_animal.gd) in a real place's light: tools/blockout/giant_look.gd, kept open (--live), with animals stood on what is there.
## a try's "stand": [{"kind": script in fish/, "at": [x, y, z] in the shot's metres (a ray falls from here), "face": [x, y, z], "size": 1, "mood": "calm", "fall": metres the ray looks down}, ...] They stay until a try names others.
## a try's "shell": {parameter: number} sets that on every animal's skin, to see what one part of the light does.
## An animal of the level's own has its shade and its small movements only while SHE is within 5 m of it: put "her" beside it, not where the picture's frame had her.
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
				if far < 0.022: print("FLAT %.2f %.2f %.2f slope %.0f rough %.0f mm %s open %d/16 sun %s eyes %s" % ([x, y - q[4], (F.affine_inverse() * (h.position as Vector3)).y, rad_to_deg(acos(h.normal.y)), far * 1000, h.collider.name] + _open(h.position)) + _seen(h.position))
			x += q[4]
		quit(); return true
	if g != null and g.ready_done and m.kit != null and shot < tries.size() and tries[shot].has("stand") and _said != tries[shot]: _said = tries[shot]; _stand_shells(_said.stand)
	if g != null and g.ready_done and shot < tries.size() and tries[shot].has("shell"): for q in _shells: for mi: MeshInstance3D in q[0].find_children("*", "MeshInstance3D", true, false): for k in tries[shot].shell: if mi.material_override is ShaderMaterial: mi.material_override.set_shader_parameter(k, tries[shot].shell[k])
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
## what is drawn, not what is touched: a tree's touch mesh lies up to some centimetres off its skin, and an animal of 9 cm would float or sink. Only what is drawn close up: the coarse skins for far off lie elsewhere (one held a shrimp in mid-water), as do those that only throw shade
var _drawn := {}
func _ray(a0: Vector3, b0: Vector3) -> Dictionary:
	var best := {}; var far := INF; var box := AABB(a0, Vector3.ZERO).expand(b0)
	if _drawn.is_empty():
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh != null and mi.is_visible_in_tree() and mi.visibility_range_begin < 0.5 and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and mi.layers & g.cam.cull_mask != 0 and not (mi.get_parent() is Skeleton3D) and absf(mi.global_basis.determinant()) > 1e-9: _drawn[mi] = [mi.global_transform * mi.mesh.get_aabb(), null]
	for mi in _drawn:
		if not is_instance_valid(mi) or not (_drawn[mi][0] as AABB).intersects(box.grow(0.001)) or not mi.is_visible_in_tree(): continue
		if _drawn[mi][1] == null: _drawn[mi][1] = mi.mesh.generate_triangle_mesh()
		if _drawn[mi][1] == null: continue
		var inv: Transform3D = mi.global_transform.affine_inverse(); var h: Dictionary = (_drawn[mi][1] as TriangleMesh).intersect_segment(inv * a0, inv * b0)
		if h.is_empty(): continue
		var at: Vector3 = mi.global_transform * (h.position as Vector3)
		if at.distance_to(a0) < far: far = at.distance_to(a0); var no: Vector3 = (mi.global_basis.inverse().transposed() * (h.normal as Vector3)).normalized(); best = {"position": at, "normal": no if no.dot(a0 - b0) > 0.0 else -no, "collider": mi}
	return best
func _wood(q: Vector3, up: Vector3) -> Vector3: var hit := _ray(q + up * 0.04, q - up * 0.05); return hit.position if not hit.is_empty() else q
## --way x,y,z;x,y,z;... (shot's metres): from how many of these points an eye sees an animal there, and how far off the nearest of them is
func _seen(at: Vector3) -> String:
	var u := OS.get_cmdline_user_args(); if not "--way" in u: return ""
	var n := 0; var near := INF; var c := at + Vector3.UP * 0.05; var W := u[u.find("--way") + 1].split(";")
	for w in W: var e := w.split_floats(","); var q: Vector3 = p([e[0], e[1], e[2]]); if _ray(q, c).is_empty(): n += 1; near = minf(near, q.distance_to(c))
	return " seen %d/%d nearest %.1f m" % [n, W.size(), near]
## how free a place lies: ways up from it that meet nothing within 3 m, whether the sun reaches it, and from which compass ways (deg, shot's frame: 0 = x, 90 = y) an eye 0.9 m off, 20 deg up, sees an animal there
func _open(at: Vector3) -> Array:
	var c := at + Vector3.UP * 0.04; var free := 0; var eyes := []
	for i in 16: var w := i * 2.399963; var z := 0.35 + 0.6 * i / 16.0; free += int(_ray(c, c + Vector3(sqrt(1 - z * z) * cos(w), z, sqrt(1 - z * z) * sin(w)) * 3.0).is_empty())
	for i in 24: var w := i * TAU / 24.0; var e := p([0, 0, 0]) - p([0, 0, 0]) + F.basis * Vector3(cos(w), 0.36, -sin(w)) * 0.85; if _ray(c + e, c).is_empty() and _ray(c, c + e).is_empty(): eyes.append(i * 15)
	var sun: DirectionalLight3D = root.find_children("*", "DirectionalLight3D", true, false)[0]; return [free, "yes" if _ray(c, c + sun.global_basis.z * 40.0).is_empty() else "no", str(eyes)]
