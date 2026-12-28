## Does the cockpit fit her body? (thread "Design and build the ships", 28 Dec 2026, Gary: "everything that can interact or be touch with her feels safe, ergonomic"): she sits in it, moves lever and stick over their whole way and reaches for every switch,
## and at each moment her skin and clothes are written out where they are, in the cabin's own frame. tools/small_sub/fit.py measures them against the forms the cabin is built from: where she touches, where she would bump, how her forearms lie.
## BOARD=1: her way in instead, from the ring to the seat, every sixth tick (in00, in01, ...): does her pack find its window in the chair's back?
## OUT=dir   godot --headless --path . --fixed-fps 60 -s res://tools/ship_fit.gd      (AO_GIRL_BODY=girl)
extends SceneTree
const Packet := preload("res://core/m01_input/input_packet.gd")
## what she does: name, from (s), move forward, look aside, look up, rise, reach
const ACTS := [["rest", 1.0, 0.0, 0.0, 0.0, 0.0, ""], ["ahead", 1.6, 1.0, 0.0, 0.0, 0.0, ""], ["back", 3.4, -1.0, 0.0, 0.0, 0.0, ""], ["left", 5.2, 0.5, -1.0, 0.0, 0.0, ""], ["right", 6.4, 0.5, 1.0, 0.0, 0.0, ""], ["climb", 7.6, 1.0, 0.0, -1.0, 1.0, ""],
	["dive", 9.4, 1.0, 0.0, 1.0, -1.0, ""], ["lamps", 11.2, 0.0, 0.0, 0.0, 0.0, "lamps"], ["sonar", 13.2, 0.0, 0.0, 0.0, 0.0, "sonar"], ["call", 15.2, 0.0, 0.0, 0.0, 0.0, "call"], ["watch", 17.2, 0.0, 0.0, 0.0, 0.0, "watch"]]
const END := 19.2
var g: GameRoot; var v: VesselRig; var t := 0.0; var on := false; var out := "/tmp/fit"; var i := 0; var asked := false; var said := {}; var way := OS.get_environment("BOARD") != ""; var n := 0; var ticks := 0; var still := 0

func _initialize() -> void:
	if OS.get_environment("OUT") != "": out = OS.get_environment("OUT")
	DirAccess.make_dir_recursive_absolute(out); g = GameRoot.new(); g.input_source = _inp; g.spawn_feet = Vector3(112, -1.6, 139); g.spawn_swim = true; g.schools = []; g.tide_on = false; root.add_child(g)

func _inp(_t: float):
	var k = Packet.new()
	if way: k.board_pressed = on and absf(t - 0.5) < 0.009; return k
	if on and i < ACTS.size(): var a: Array = ACTS[i]; k.move = Vector2(0, a[2]); k.look = Vector2(a[3], a[4]); k.ascend = a[5] > 0.0; k.descend = a[5] < 0.0; k.descend_amount = maxf(-a[5], 0.0)
	return k

func _physics_process(dt: float) -> bool:
	if not g.ready_done: return false
	if not on:
		on = true; g.lagoon.find_child("StandInFloor", true, false).position.y = -60.0; g.world_root.floor_y = -60.0; v = VesselRig.new(); v.game = g; v.start = Transform3D(Basis(), Vector3(110, -20, 110)); g.add_child(v); g.register_plug(v)
		if OS.get_environment("VIA") != "": v.rec.seats[0].via = JSON.parse_string(OS.get_environment("VIA"))      # another way round the chair, to try
		if way: var at: Vector3 = v.frame() * Vector3(1.4, -0.4, 4.0); g.girl.body.motor.swimmer.set_pose(at, v.sub.yaw, 0.0); g.girl.body.global_position = at - Vector3(0, 0.42, 0); return false
		var ab = preload("res://core/m09_vessel/aboard.gd").new(); ab.vessel = v; ab.seat = 0; ab._go("seated"); var a = g.girl.body.motor.act; a.aboard = ab; a.kind = "aboard"; a._go("seated"); g.girl.body.motor.swimmer.target_yaw = v.sub.yaw
	t += dt
	if way:
		var b = g.girl.body.motor.act
		if b.kind == "aboard" and b.aboard.phase in ["enter", "seated"]:
			if ticks % 6 == 0: _write("in%02d" % n); n += 1
			ticks += 1
			still += int(b.aboard.phase == "seated")
			if still > 36: quit()
		if t > 25.0: print("SHE NEVER SAT DOWN"); quit()
		return false
	while i + 1 < ACTS.size() and t >= ACTS[i + 1][1]: i += 1; asked = false
	var act: Array = ACTS[i]; var till: float = ACTS[i + 1][1] if i + 1 < ACTS.size() else END
	if act[6] != "":
		if not asked: asked = v.reach(act[6]) if act[6] != "call" or is_instance_valid(v.atlas) else true; if not asked and till - t < 0.5: push_error("she never reached for " + act[6])
		for h in v._busy: if v._busy[h].done >= 0.0 and v._busy[h].what == act[6]: v._busy[h].done = v._busy[h].t      # the hand stays on it
	if till - t < 1.5 * dt and not said.has(act[0]): said[act[0]] = true; _write(act[0])
	if t > END: quit()
	return false

func _write(what: String) -> void:      # each mesh once as it was made, with its weights; then only where its bones stand
	var to: Transform3D = v.cabin().affine_inverse(); var stand := {}; var flat := func(x: Transform3D) -> Array: return [x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x, x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y, x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z]
	for mi: MeshInstance3D in g.girl.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var id := "%s_%d" % [mi.name, mi.get_instance_id()]; var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D if mi.skin != null else null; var x := []
		if sk == null: x.append(flat.call(to * mi.global_transform))
		else:
			for b in mi.skin.get_bind_count():
				var k := mi.skin.get_bind_bone(b); if k < 0: k = sk.find_bone(mi.skin.get_bind_name(b))
				x.append(flat.call(to * sk.global_transform * sk.get_bone_global_pose(k) * mi.skin.get_bind_pose(b)))
		stand[id] = x
		if said.has(id): continue
		said[id] = true; var p := PackedVector3Array(); var ix := PackedInt32Array(); var w := PackedFloat32Array(); var tri := PackedInt32Array(); var many := 4
		for q in mi.mesh.get_surface_count():
			var r := mi.mesh.surface_get_arrays(q); var o := p.size(); p.append_array(r[Mesh.ARRAY_VERTEX])
			for k in (r[Mesh.ARRAY_INDEX] as PackedInt32Array): tri.append(k + o)
			if sk != null: ix.append_array(r[Mesh.ARRAY_BONES]); w.append_array(r[Mesh.ARRAY_WEIGHTS]); many = (r[Mesh.ARRAY_BONES] as PackedInt32Array).size() / (r[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for q in [["p", p.to_byte_array()], ["b", ix.to_byte_array()], ["w", w.to_byte_array()], ["f", tri.to_byte_array()]]: FileAccess.open("%s/%s.%s" % [out, id, q[0]], FileAccess.WRITE).store_buffer(q[1])
	var bones := {}
	for sk: Skeleton3D in g.girl.find_children("*", "Skeleton3D", true, false):
		for b in sk.get_bone_count(): var o: Vector3 = to * (sk.global_transform * sk.get_bone_global_pose(b).origin); bones[sk.get_bone_name(b)] = [o.x, o.y, o.z]
	var l: Vector3 = v.handles.lever; FileAccess.open(out + "/" + what + ".json", FileAccess.WRITE).store_string(JSON.stringify({"stand": stand, "bones": bones, "stick": [v.handles.stick.x, v.handles.stick.y], "lever": [l.x, l.y, l.z]}))
