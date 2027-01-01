## Her sleeves keep their shape however she moves her arms (28 Dec 2026, Gary: "Make her do some poses with arms flailing about , elbows bent to see what needs fixing", "the shoulder bicep area seems off").
##   A1 in the twelve extreme poses of tools/girl_clip_dump.gd COURSE=flail (up, out, on her head, behind her, across, elbows shut ...) no ring of the upper sleeve, shoulder to elbow, keeps less than 85 % of its girth
##   A2 the bones that share her arm's turn have 0, 1/3 and 2/3 of it, and half of its swing, half of the elbow's bend, in every one of them
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_arms.gd      planted fault: SHARE=0 (the whole turn in one joint, main of 28 Dec): A1 and A2 must fail (79 %)
extends SceneTree
const Flail := preload("res://tools/girl_clip_dump.gd")
var bad := 0
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1

var g
func _initialize() -> void: g = load("res://adapters/godot/girl_model.gd").new(); root.add_child(g)
func _process(_d: float) -> bool:
	g.room = null; if g.arm_share.is_empty(): _say(false, "her arms' own bones are missing in girl_bind.json"); quit(1); return true
	var suit: MeshInstance3D = g.skel.get_node("girl_suit_LOD0"); var a: Array = suit.mesh.surface_get_arrays(0); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var per := B.size() / P.size()
	var names := []; for i in suit.skin.get_bind_count(): names.append(g.skel.get_bone_name(suit.skin.get_bind_bone(i)))
	var rings := []; var least := INF; var at := ""; var off := 0.0
	for s: String in ["_l", "_r"]:
		var o: Vector3 = g.rest["upperarm" + s].origin; var e: Vector3 = g.rest["lowerarm" + s].origin; var ax := (e - o).normalized(); var long := o.distance_to(e)
		for k in 9: rings.append({"side": s, "u": 0.1 + 0.1 * k, "on": PackedInt32Array(), "girth": 0.0})
		for i in P.size():
			var u := (P[i] - o).dot(ax) / long; if u < 0.04 or u > 0.96 or (P[i] - o - ax * u * long).length() > 0.12: continue
			var arm := 0.0; for j in per: arm += W[i * per + j] if String(names[B[i * per + j]]).ends_with(s) and String(names[B[i * per + j]]).contains("arm") else 0.0
			if arm > 0.9: rings[rings.size() - 9 + clampi(roundi(u * 10.0) - 1, 0, 8)].on.append(i)
	for n in Flail.FLAIL.size():      # 0 = the made pose
		if n > 0: g.apply(Flail._flail(g, (n - 1) * Flail.EACH + 0.5))
		if OS.get_environment("SHARE") == "0": for s in ["_l", "_r"]: for q in [["round", "upperarm"], ["tw0", "upperarm"], ["tw1", "upperarm"], ["tw2", "upperarm"], ["bend", "lowerarm"]]: g._put(q[1] + "_" + q[0] + s, g._pose(q[1] + s))
		var X := []; for b in names: X.append(Transform3D() if n == 0 else g._pose(b) * (g.rest[b] as Transform3D).affine_inverse())
		for r in rings:
			var now := PackedVector3Array(); var mid := Vector3.ZERO; var ax := Vector3.ZERO; var made: Vector3 = (g.rest["lowerarm" + r.side].origin - g.rest["upperarm" + r.side].origin).normalized()      # ax: the way the sleeve runs at this ring now
			for i in r.on:
				var v := Vector3.ZERO; for j in per: v += (X[B[i * per + j]] * P[i]) * W[i * per + j]; ax += X[B[i * per + j]].basis * made * W[i * per + j]
				now.append(v); mid += v / r.on.size()
			ax = ax.normalized(); var x := ax.cross(Vector3(0.3, 0.5, 0.8)).normalized(); var y := ax.cross(x); var flat := PackedVector2Array(); for v in now: flat.append(Vector2((v - mid).dot(x), (v - mid).dot(y)))
			var hull := Geometry2D.convex_hull(flat); var long := 0.0; for i in range(1, hull.size()): long += hull[i].distance_to(hull[i - 1])
			if n == 0: r.girth = long
			elif long / r.girth < least: least = long / r.girth; at = "%s, %s arm, %d %% of the way to the elbow" % [Flail.FLAIL[n - 1][0], "left" if r.side == "_l" else "right", roundi(r.u * 100.0)]
		if n == 0: continue
		for s: String in ["_l", "_r"]:
			var q := func(b: String) -> Quaternion: return (g._pose(b + s).basis * (g.rest[b + s] as Transform3D).basis.inverse()).get_rotation_quaternion()
			var chest: Quaternion = (g._pose("spine_03").basis * (g.rest["spine_03"] as Transform3D).basis.inverse()).get_rotation_quaternion(); var whole: float = q.call("upperarm_tw0").angle_to(q.call("upperarm"))
			for i in 3: off = maxf(off, absf(q.call("upperarm_tw%d" % i).angle_to(q.call("upperarm")) - whole * (1.0 - i / 3.0)))
			off = maxf(off, absf(q.call("upperarm_round").angle_to(chest) - 0.5 * q.call("upperarm_tw0").angle_to(chest))); off = maxf(off, absf(q.call("lowerarm_bend").angle_to(q.call("upperarm")) - 0.5 * q.call("lowerarm").angle_to(q.call("upperarm"))))
			var turned: Vector3 = (q.call("upperarm_tw0") as Quaternion) * ((g.rest["lowerarm" + s] as Transform3D).origin - (g.rest["upperarm" + s] as Transform3D).origin); off = maxf(off, turned.angle_to(g._pose("lowerarm" + s).origin - g._pose("upperarm" + s).origin))
	_say(least >= 0.85, "A1 the upper sleeve keeps %d %% of its girth at least (85): %s" % [roundi(least * 100.0), at])
	_say(off <= 0.02, "A2 the bones share the turn as they should, %.3f rad off at most" % off)
	# drawn small she keeps her arms: none of the coarser copies Godot makes by itself is drawn unless it has all the cloth
	var lost := 0.0; var who := "none"
	for m: MeshInstance3D in g.find_children("girl_suit_*", "MeshInstance3D", true, false):
		if m.lod_bias >= 100.0: continue
		var V: PackedVector3Array = m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]; var whole := _sleeve(V, m.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX])
		for l: Dictionary in RenderingServer.mesh_get_surface(m.mesh.get_rid(), 0).get("lods", []):
			var raw: PackedByteArray = l.index_data; var I := PackedInt32Array(); var by := 4 if V.size() > 65535 else 2; for k in range(0, raw.size(), by): I.append(raw.decode_u32(k) if by == 4 else raw.decode_u16(k))
			var gone := 1.0 - _sleeve(V, I) / whole; if gone > lost: lost = gone; who = m.name
	_say(lost <= 0.05, "A3 drawn small, her upper sleeves lose %d %% of their cloth at most (5): %s" % [roundi(lost * 100.0), who])
	print("ARMS ", "ok" if bad == 0 else "%d failed" % bad); quit(1 if bad > 0 else 0); return true

static func _sleeve(V: PackedVector3Array, I: PackedInt32Array) -> float:      # m2 of cloth round both upper arms, in the made pose
	var s := 0.0
	for t in range(0, I.size(), 3):
		var c := (V[I[t]] + V[I[t + 1]] + V[I[t + 2]]) / 3.0; if absf(c.x) > 0.17 and absf(c.x) < 0.33 and c.y > 0.95: s += (V[I[t + 1]] - V[I[t]]).cross(V[I[t + 2]] - V[I[t]]).length() * 0.5
	return s
