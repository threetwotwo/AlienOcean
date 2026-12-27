## Atlas's moving parts in the game against the poses he was designed and checked in (tools/atlas/lop_pose.py; no two parts cross there).
## Run: godot --headless --path . --script res://tests/test_atlas_rig.gd [-- --fault swing|order|mood|tuck]     exit 0 = pass
extends SceneTree
const Rig := preload("res://adapters/godot/atlas_rig.gd")
var bad := 0
func ok(what: String, yes: bool, more := "") -> void:
	print(("PASS " if yes else "FAIL ") + what + (" " + more if more != "" else "")); bad += int(not yes)
func tf(a: Array) -> Transform3D: return Transform3D(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8]), Vector3(a[9], a[10], a[11]))
func world(n: Node3D) -> Transform3D:
	var t := n.transform; var p := n.get_parent()
	while p is Node3D: t = p.transform * t; p = p.get_parent()
	return t

func _initialize() -> void:
	var args := OS.get_cmdline_user_args(); var fault := args[1] if args.size() > 1 and args[0] == "--fault" else ""
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/golden/atlas_lop_poses.json"))
	var root := Node3D.new(); var part := {}
	for n: String in g.rest: part[n] = Node3D.new(); part[n].name = n
	for n: String in g.rest:
		var up: String = g.parent[n]; (part[up] if up != "" else root).add_child(part[n]); part[n].transform = (tf(g.rest[up]).affine_inverse() if up != "" else Transform3D()) * tf(g.rest[n])
	for n: String in g.axis: part[n].set_meta("extras", {"axis": g.axis[n]})
	var rig = Rig.new(root); var worst := 0.0; var who := ""; var turn := 0.0
	for p in g.poses:
		p.merge({"work": false}); var l: Dictionary = Rig.REACH_OUT.duplicate() if p.work else {}; var r: Dictionary = Rig.HOLD_UP.duplicate() if p.work else {}
		if fault == "swing": l["swing"] = 20.0
		if p.has("mood"): rig.mood(p.mood if fault != "mood" else "ease")
		elif p.has("blade"):
			rig.lids(0.0); rig.turn("eye", Basis())
			for s in ["l", "r"]: rig.blade(s, p.blade[0], p.blade[1], p.blade[2], p.blade[3] if fault != "tuck" else 0.0)
		else: rig.lids(0.0); rig.blades(p.blades[0], p.blades[1])
		rig.arms(minf(p.t + (0.1 if fault == "order" else 0.0), 1.0), l, r)
		for n: String in p.at:
			var a := world(part[n]); var b := tf(p.at[n]); var d := a.origin.distance_to(b.origin)
			if d > worst: worst = d; who = "%s at %.2f" % [n, p.t]
			for k in 3: turn = maxf(turn, a.basis[k].distance_to(b.basis[k]))
	ok("A1 every joint stands where it was designed", worst < 0.0005, "worst %.2f mm %s" % [worst * 1000.0, who])
	ok("A2 and is turned the same way", turn < 0.002, "worst %.4f" % turn)
	rig.arms(0.0); var hid: bool = rig.folded and part["arm_l"].visible and not part["fore_l"].visible and not part["fore_r"].visible; rig.arms(0.01); ok("A3 tucked in, the forearms are not drawn but his skin is closed; they come back with the first movement", hid and part["fore_l"].visible and part["fore_r"].visible)
	root.free(); print("ATLAS RIG ", "PASS" if bad == 0 else "FAIL %d" % bad); quit(int(bad > 0))
