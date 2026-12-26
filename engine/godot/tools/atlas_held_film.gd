## Does she hold Atlas well? She reaches for his two grips, holds him while he sways, lets go; prints CUT for every moment a finger stands in a wing (0 = good).
## Run as tools/girl_hold_film.gd (THING=atlas_0.glb GRIPS=atlas.json, project files plans/companions/lop_dec26/), with -s res://tools/atlas_held_film.gd
extends "res://tools/girl_hold_film.gd"
const Look := preload("res://tools/companion_look.gd")
const ARig := preload("res://adapters/godot/atlas_rig.gd")
var tm := {}; var hits := {}; var deepest := 0
func _initialize() -> void:
	super._initialize(); for mi in thing.find_children("*", "MeshInstance3D", true, false):
		for k in mi.mesh.get_surface_count(): mi.set_surface_override_material(k, Look.skinned(OS.get_environment("THING")))
		if String(mi.get_parent().name).begins_with("ear") or String(mi.name).begins_with("ear"): tm[mi] = mi.mesh.generate_triangle_mesh()
	ARig.new(thing.get_child(0)); print("PARTS ", tm.keys())
func _process(d: float) -> bool:
	var r := super._process(d)
	if wait <= 0 and rig.mq.skin_body != null:
		var girl = rig.mq.skin_body
		for s in ["l", "r"]:
			var n := 0; var who := {}
			for f in ["index", "middle", "ring", "pinky", "thumb"]:
				var P := [(girl._pose("hand_" + s) as Transform3D).origin]
				for i in 3: P.append((girl._pose("%s_0%d_%s" % [f, i + 1, s]) as Transform3D).origin)
				var last := (girl._pose("%s_03_%s" % [f, s]) as Transform3D); P.append(last.origin + (P[3] - P[2]).normalized() * 0.018)
				for mi: MeshInstance3D in tm:
					var inv: Transform3D = mi.global_transform.affine_inverse() * girl.skel.global_transform
					for i in 4:
						if not tm[mi].intersect_segment(inv * P[i], inv * P[i + 1]).is_empty(): n += 1; who[f + str(i)] = 1
			if n > 0: hits[s] = hits.get(s, 0) + 1; print("CUT t %.2f %s %s" % [t, s, who.keys()])
	return r
func _aim(v: String, at: Vector3, turn: float) -> void:
	super._aim(v, at, turn); if _env("CAM", "both") != "both": return
	var o := Vector3(0, BASE, 8); sun.rotation.y = 3.6; cam.look_at_from_position(o + Vector3(-1.45, 1.50, -1.55), o + Vector3(-0.02, 1.06, -0.24), Vector3.UP); wr.set_fov(37.0); wr.apply(cam.global_position.y)
