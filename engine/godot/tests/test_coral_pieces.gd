## Coral pieces test (level design R5, World Maker S3 heads): the Giant Heads forest loads from the stamped world, in budget, with
## collision, and every approved trunk stands where the layout puts it.
##   CP1 loads: pieces built, lod 1 (collision) <= 350k tris, load <= 8 s (lod 0 = the approved mesh, reported)
##   CP2 crowns: a ray straight down over each trunk (from 0.3 m under the surface) hits coral, not empty water
##   CP4 rubble clasts (R7): >= 1200 load, one collision box each (merged shape), <= 3 s
##   CP3 trunks: a level ray at 1.5 m over the drawn ground through each trunk centre (from 12 m south) hits coral
## Run: godot --headless --path . --script res://tests/test_coral_pieces.gd
extends SceneTree

func _init() -> void:
	var w := WorldHeight.new(); w.keep_under = Rect2()
	if not w.load_dir("res://assets/world/island"): print("RESULT FAIL no world"); quit(1); return
	var root := Node3D.new(); get_root().add_child.call_deferred(root)
	await process_frame
	var cp := CoralPieces.new(); root.add_child(cp)
	var ok := cp.build(w, StandardMaterial3D.new())
	var p1: bool = ok and cp.tris[0] > 0 and cp.tris[1] > 0 and cp.tris[1] <= 350000 and cp.load_ms <= 8000
	print("CP1 heads load: %s (lod0 %d, lod1 %d tris, %d ms)" % [p1, cp.tris[0], cp.tris[1], cp.load_ms])
	for k in 3: await physics_frame
	var space := root.get_world_3d().direct_space_state
	var trunks: Array = w.heads.get("trunks", [])
	var down := 0; var level := 0; var miss_d := []; var miss_l := []
	for t in trunks:
		var gx: float = float(t[1]) + w.origin.x; var gz: float = -float(t[2]) + w.origin.y
		var hd := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(gx, w.surface_y - 0.3, gz), Vector3(gx, w.surface_y - 30.0, gz)))
		if not hd.is_empty(): down += 1
		else: miss_d.append(t[0])
		var gy := w.y_at(gx, gz, 2.0) + 1.5
		var hl := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(gx, gy, gz + 12.0), Vector3(gx, gy, gz)))
		if not hl.is_empty(): level += 1
		else: miss_l.append(t[0])
	var n := trunks.size()
	print("CP2 crowns over every trunk: %s (%d of %d; missed %s)" % [n > 0 and down == n, down, n, str(miss_d)])
	print("CP3 trunks where the layout puts them: %s (%d of %d; missed %s)" % [n > 0 and level == n, level, n, str(miss_l)])
	var cf := ClastField.new(); root.add_child(cf)
	var has_cl: bool = not (w.heads.get("clasts", {}) as Dictionary).is_empty()
	var cok := cf.build(w, StandardMaterial3D.new()) if has_cl else true
	var p4: bool = (not has_cl) or (cok and cf.count >= 1200 and (cf.get_node("ClastBodies").get_child(0).shape as ConcavePolygonShape3D).get_faces().size() == cf.count * 36 and cf.load_ms <= 3000)
	print("CP4 rubble clasts load with collision: %s (%d clasts, %d tris, %d ms)" % [p4, cf.count, cf.tris, cf.load_ms])
	var pass_all: bool = p1 and n > 0 and down == n and level == n and p4
	print("RESULT " + ("PASS" if pass_all else "FAIL"))
	quit(0 if pass_all else 1)
