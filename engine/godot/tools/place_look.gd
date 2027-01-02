## Place look 0.1.0 (crustacean thread, 1 Jan 2027): still pictures of a real place as the game draws it, its animals and stories alive, from wherever one likes. One loading, then about a minute a picture.
## PLACE=res://sandboxes/calm_garden/profile.json   HER=x,y,z: where the girl waits (what lives there wakes round her)   EYES=name:x,y,z,x,y,z[,view angle];...: where from, where to, in the place's own measure (x right, y away, z over the sea)
## OUT=dir W HH   AFTER=game seconds before the first picture   SETTLE=pictures drawn before one is kept   LIVE=file: stays open and takes orders, KEY=value lines (EYES=…, TAG=…, QUIT=1)   SHUT=0..1: the clownfish family's anemone folded in so far
## FLOOR=x,y,z: how high the firm ground lies round that spot, cm over it, every 5 cm (rows: farther away first), to seat something that grows
## SEAT=x,y,z SEAT_OUT=file.json [SEAT_R=metres]: the rock round that spot as something that grows flat on it needs it (creatures/soft/carpet.py `ground`): its frame (y out of the rock, z downhill) and heights every 2.5 cm. Needs no picture: --headless
## FRESH=dir KIND=anemone_magnifica: that soft animal's bodies and skin read anew there with every order (tools/soft_fresh.gd)
## FRESH_SHELL=anemone_shrimp: the shell animals of that kind get their bodies anew with the order (import the new .glb first)
## The calm garden needs about 33 GB in the cloud: nothing beside it.
## Run: GALLIVM_PERF=no_aos_sampling VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tools/place_look.gd
extends SceneTree
const Fresh := preload("res://tools/soft_fresh.gd")
const Packet := preload("res://core/m01_input/input_packet.gd")
static func _env(k: String, d: String) -> String: return OS.get_environment(k) if OS.get_environment(k) != "" else d
var g: GameRoot; var cam: Camera3D; var t := 0.0; var i := -1; var wait := 0; var eyes: Array = []; var idle := false

func _initialize() -> void:
	root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "800"))); root.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA; DirAccess.make_dir_recursive_absolute(_env("OUT", "/tmp/place_look"))
	g = preload("res://adapters/godot/kit_play.gd").make_game(_env("PLACE", "res://sandboxes/calm_garden/profile.json")); g.input_source = func(_t: float): return Packet.new()
	root.add_child(g); _read()

static func _at(q: PackedFloat64Array, i_: int) -> Vector3: return Vector3(q[i_], q[i_ + 2] + LagoonWaterField.SURFACE_Y, -q[i_ + 1])
func _read() -> void:
	if cam != null: root.size = Vector2i(int(_env("W", "1280")), int(_env("HH", "800")))
	if cam != null and _env("FRESH", "") != "":
		for l in g.find_children("*", "Node3D", true, false):
			if l is SoftLife: print("FRESH ", Fresh.into(l, _env("KIND", "anemone_magnifica"), _env("FRESH", "")))
	if cam != null and _env("FRESH_SHELL", "") != "": _shells(_env("FRESH_SHELL", ""))
	if cam != null and _env("HER", "") != "": _her = _at(_env("HER", "").split_floats(","), 0); g.girl.body.started = false      # (a level puts her where its record says: she is moved once it stands, and kept there)
	if cam != null and _env("SHUT", "") != "":
		for q in g.level.plugs: if is_instance_valid(q) and q.name == "Family": var o: Dictionary = q.soft.animals[0]; o.shut = float(_env("SHUT", "0")); o.was = o.shut; o.vel = 0.0; o.wait = 1e6 if o.shut > 0.0 else 0.0; q.soft._folded.append(0)
	eyes = Array(_env("EYES", "").split(";", false)); i = -1; wait = 0; idle = false

## The shell animals of one kind get their bodies anew (after the import of the new .glb): everyone stands on its own spot again
func _shells(kind: String) -> void:
	for p in ["res://fish/shell.gdshader", "res://fish/shell_hair.gdshader"] + ["body.glb", "body_LOD1.glb", "body_LOD2.glb"].map(func(f: String) -> String: return "res://assets/creatures/%s/%s" % [kind, f]): ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_REPLACE_DEEP)
	for l in g.find_children("Shells*", "Node3D", true, false):
		for o in l.ones:
			if o.d.body != kind: continue
			var b: Node3D = o.body.get_script().new(); o.body.queue_free(); o.body = b; l.add_child(b); b.top_level = true; b.dress("", int(o.d.seed), float(o.d.get("size", 1.0))); b.ground = func(p: Vector3, _up: Vector3) -> Vector3: return o.relief.at(p).p
			b.eye_at = func() -> Vector3: return l._eye
			o.own_way(kind); print("FRESH ", o.d.label)

func _physics_process(dt: float) -> bool:
	if g.ready_done: t += dt
	if _her != Vector3.INF: var b = g.girl.body; b.global_position = _her; b.velocity = Vector3.ZERO; b.motor.swimmer.vel = Vector3.ZERO
	return false

var _soft := false; var _her := Vector3.INF
func _process(_d: float) -> bool:
	if not _soft and g.is_node_ready(): _soft = true; if g.kit_level.has("place"): g.adopt_grass()      # (the water sways all that is soft)
	if not g.ready_done or t < float(_env("AFTER", "2")): return false
	if cam == null: cam = Camera3D.new(); root.add_child(cam); g.world_root.attach_camera(cam); cam.near = 0.03; cam.make_current(); g.girl.visible = _env("GIRL", "") == "1"; _read(); print("PLACE ready ", Time.get_ticks_msec() / 1000)
	if idle:
		var f := _env("LIVE", ""); if not FileAccess.file_exists(f): OS.delay_msec(100); return false
		OS.delay_msec(100); for l in FileAccess.get_file_as_string(f).split("\n", false): var kv := l.split("=", true, 1); OS.set_environment(kv[0], kv[1])
		DirAccess.remove_absolute(f); if _env("QUIT", "") == "1": quit(); return true
		_read()
	if wait > 0: wait -= 1; _lens(); return false
	if i >= 0:
		var n := String(eyes[i]).get_slice(":", 0); if DisplayServer.get_name() != "headless": root.get_texture().get_image().save_png("%s/%s%s.png" % [_env("OUT", "/tmp/place_look"), n, _env("TAG", "")])
		print("LOOK ", n, " ", Time.get_ticks_msec() / 1000, ", game second %.1f" % g.clock.t); if _env("TELL", "") == "1": _tell()
		if _env("SEAT", "") != "": _seat(_at(_env("SEAT", "").split_floats(","), 0), float(_env("SEAT_R", "0.4")), _env("SEAT_OUT", "/tmp/seat.json"))
		if _env("FLOOR", "") != "": _floor(_at(_env("FLOOR", "").split_floats(","), 0))
	i += 1
	if i >= eyes.size():
		print("DONE"); if _env("LIVE", "") == "": quit(); return true
		idle = true; return false
	var e := String(eyes[i]).get_slice(":", 1).split_floats(","); cam.look_at_from_position(_at(e, 0), _at(e, 3)); angle = e[6] if e.size() > 6 else 60.0; _lens(); wait = int(_env("SETTLE", "24")); return false

## The lens is this eye's own: the girl's eye sets the game's lens anew in every picture, and each view came out as wide as hers. Its light stays the game's.
var angle := 60.0
func _lens() -> void: var a = g.world_root.cam_attr.duplicate(); a.frustum_focal_length = 12.0 / tan(deg_to_rad(angle) * 0.5); cam.attributes = a

## TELL=1: who of the clownfish family and of the sitters is where, and what they do (in the place's own measure)
func _tell() -> void:
	var own := func(v: Vector3) -> String: return "%.2f,%.2f,%.2f" % [v.x, -v.z, v.y - LagoonWaterField.SURFACE_Y]
	print("  she ", own.call(g.girl.eye_point()))
	for q in (g.level.plugs if g.get("level") != null and g.level != null else []):
		if not is_instance_valid(q): continue
		if q.name == "Family": for f in q.family.fish: print("  clownfish ", f.i, " ", q.family.DOING[f.state], " at ", own.call(f.pos), " ticks ", q.ticks, " drawn ", q.drawn)
		if q.name == "Perch": for o in q.ones: print("  ", o.d.animal, " at ", own.call(o.body.global_position), " seen " if o.body.visible else " not seen ", o.mind.act if o.mind != null else "-")

func _seat(at: Vector3, r: float, file: String) -> void:
	var space := root.world_3d.direct_space_state; var ask := func(a: Vector3, b: Vector3): return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 0xFFFFFFFF, [g.girl.body.get_rid()]))
	var up := Vector3.ZERO; var mid := Vector3.ZERO; var n := 0
	for i in 400:
		var a := i * 2.39996; var q := sqrt(i / 400.0) * r; var p := at + Vector3(cos(a) * q, 0, sin(a) * q); var h = ask.call(p + Vector3.UP * 0.9, p - Vector3.UP * 0.9); if h: up += h.normal; if q < 0.12: mid += h.position; n += 1
	up = up.normalized(); mid /= maxi(n, 1); var z := (Vector3.DOWN - up * Vector3.DOWN.dot(up)).normalized(); var b := Basis(up.cross(z), up, z); var st := 0.025; var k := int(ceil(1.5 * r / st)); var rows := []; var miss := 0
	for i in range(-k, k + 1):
		var row := []
		for j in range(-k, k + 1):
			var p := mid + b.x * (i * st) + b.z * (j * st); var h = ask.call(p + up * 0.5, p - up * 0.8); row.append(snappedf((h.position - mid).dot(up), 0.0005) if h else -0.8); miss += 0 if h else 1
		rows.append(row)
	FileAccess.open(file, FileAccess.WRITE).store_string(JSON.stringify({"at": [mid.x, mid.y - LagoonWaterField.SURFACE_Y, mid.z], "x": [b.x.x, b.x.y, b.x.z], "y": [up.x, up.y, up.z], "z": [z.x, z.y, z.z], "up": [b.x.y, up.y, z.y], "x0": -k * st, "z0": -k * st, "step": st, "rows": rows})); print("SEAT ", file, " leans %.0f degrees, missed %d of %d" % [rad_to_deg(up.angle_to(Vector3.UP)), miss, rows.size() * rows.size()])

func _floor(at: Vector3) -> void:
	var space := root.world_3d.direct_space_state
	for j in range(-6, 7):
		var s := ""
		for i in range(-6, 7):
			var p := at + Vector3(i * 0.05, 0.0, j * 0.05); var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.30, p - Vector3.UP * 0.8, 0xFFFFFFFF, [g.girl.body.get_rid()])); s += ("%5.0f" % ((h.position.y - at.y) * 100.0)) if h else "    ."
		print("FLOOR ", s)
