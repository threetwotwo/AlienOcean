## The whole landing without a sea, written down for pictures and for the touch check (tools/atlas_dock/clear.py): godot --headless --path . --script res://tools/atlas_dock/play.gd -- OUT.json [frames a second] [lod]
## For each frame: where every node of the dock and of Atlas stands, from the dish point.
extends SceneTree
const Flight := preload("res://core/m39_companion/companion_flight.gd"); const Mind := preload("res://core/m39_companion/atlas_mind.gd"); const Perch := preload("res://core/m39_companion/atlas_perch.gd")
const Rig := preload("res://adapters/godot/atlas_rig.gd"); const DockRig := preload("res://adapters/godot/atlas_dock_rig.gd"); const Atlas := preload("res://adapters/godot/atlas.gd")
func _initialize() -> void: go.call_deferred()
func go() -> void:
	var a := OS.get_cmdline_user_args(); var fps := int(a[1]) if a.size() > 1 else 15; var lod := int(a[2]) if a.size() > 2 else 1
	var body: Node3D = (load(Atlas.FILES % lod) as PackedScene).instantiate(); root.add_child(body); var r := Rig.new(body); var dock := DockRig.new(); root.add_child(dock)
	var f = Flight.new(); var m = Mind.new(); var p = Perch.new(); var c := Vector3(0, -8, 0); var lid := Vector3(0, 1.303, 0); f.place(f.seat({"pos": c, "yaw": 0.0, "hull": 2.45}, 1.0)); var out := []; var said := "" ; var dish := Transform3D(Basis(), c + lid)
	for i in 60 * 20:
		var t := i / 60.0; var at := Transform3D(Basis(), c + lid); var her := {"pos": c, "vel": Vector3.ZERO, "yaw": 0.0, "look": Vector3.FORWARD, "busy": true, "hull": 2.45}
		var finds := [{"id": "fish", "pos": c + Vector3(sin(t * 0.5) * 5.0, 0.2, -2.0 + cos(t * 0.5) * 5.0), "study": false}, {"id": "low", "pos": c + Vector3(-3.0, -3.0, -4.5), "study": false}, {"id": "high", "pos": c + Vector3(4.0, 3.0, 4.0), "study": false}]
		m.step(1.0 / 60, f, her, finds, null); var pad := {"at": at, "vel": Vector3.ZERO, "turn": 0.0, "wants": t > 1.0 and t < 15.0, "lean": dish.basis}
		if p.step(1.0 / 60, f, m, pad, null):
			if not p.own: f.face(1.0 / 60, her, Vector3.ZERO, p.share())
		else: f.step(1.0 / 60, her, null)
		dish = at * Transform3D(Basis(Vector3.BACK, 0.06 * sin(t * 1.1)) * Basis(Vector3.RIGHT, 0.05 * sin(t * 0.8)), Vector3.ZERO)
		var now := "%s%s%s" % [p.state, " held" if p.dock.held else "", " clear" if p.dock.clear else ""]
		if now != said: said = now; print("%.2f s %s" % [t, now])
		if i % (60 / fps) != 0: continue
		body.global_transform = p.drawn(Transform3D(f.basis(), f.pos), dish, 1.0) if p.held else Transform3D(f.basis(), f.pos); dock.global_transform = dish; dock.show_pose(p.dock.pose())
		r.blade("l", m.blade[0].x, m.blade[0].y, m.bend[0], m.laid); r.blade("r", m.blade[1].x, m.blade[1].y, m.bend[1], m.laid); r.lids(m.lids.x, m.lids.y); r.arms(m.arms, Rig.READY, Rig.READY); r.turn("eye", Basis(Vector3.UP, m.eye.x) * Basis(Vector3.RIGHT, m.eye.y))
		var q := {"t": t, "say": now, "lamp": p.dock.lamp, "pose": p.dock.pose(), "n": {}}
		for k in [["a:", body], ["d:", dock.lods[0][0]]]:
			for o: Node3D in [k[1]] + k[1].find_children("*", "Node3D", true, false): var x := Transform3D(Basis(), c + lid).affine_inverse() * o.global_transform; q.n[k[0] + String(o.name)] = [x.basis.x.x, x.basis.x.y, x.basis.x.z, x.basis.y.x, x.basis.y.y, x.basis.y.z, x.basis.z.x, x.basis.z.y, x.basis.z.z, x.origin.x, x.origin.y, x.origin.z].map(func(v): return snappedf(v, 0.00001))
		out.append(q)
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify(out)); quit()
