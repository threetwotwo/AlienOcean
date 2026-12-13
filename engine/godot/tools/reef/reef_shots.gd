## Reef life turnaround (Grow reef life across the atoll thread, 5 Dec 2026): the pilot reef cell in the game's own streamed world
## (GameRoot world "island", the game's look), from all sides (project rule: side, top, bottom, front, back, 3/4 above and below) plus
## close views. Same mechanics as tools/stream_shots.gd (the girl is the streaming viewer; a camera of our own frames each view).
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/reef/reef_shots.gd \
##   -- <out_dir> [w h] [cells_dir] [views]      (cells_dir "none" = the bare ground, for the before pictures)
## views (round 8, style A/B): comma list of the world descriptor's named views (island.json views, e.g. from_blue = r01) shot instead of
## the turnaround, with the coherence shot settings: settle 48 frames, MSAA 4x, rendered at 1.5x and downsampled. AO_STYLE picks the cells.
extends SceneTree

var g: GameRoot
var cam: Camera3D
var out := "/tmp/reef_shots"
var shots := []
var si := -1
var wait := 0
var settled := 0
var views := ""
var ss := 1.0
var out_size := Vector2i.ZERO

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	var w := int(a[1]) if a.size() > 2 else 1280
	var h := int(a[2]) if a.size() > 2 else 720
	var cells := a[3] if a.size() > 3 else "res://assets/world/reef/cells"
	views = a[4] if a.size() > 4 else ""
	DirAccess.make_dir_recursive_absolute(out)
	if views != "":
		ss = 1.5; out_size = Vector2i(w, h); root.msaa_3d = Viewport.MSAA_4X
	root.size = Vector2i(int(w * ss), int(h * ss))
	g = GameRoot.new()
	g.world = "island"
	g.cells_dir = "res://nowhere" if cells == "none" else cells
	var TL := preload("res://adapters/godot/test_level/test_level.gd")
	if DirAccess.dir_exists_absolute(TL.DEFAULT_PIECES): g.pieces_dir = TL.DEFAULT_PIECES
	if DirAccess.dir_exists_absolute(TL.DEFAULT_WORLDTEX): g.worldtex_dir = TL.DEFAULT_WORLDTEX
	g.use_camera = false
	g.bubbles_on = false
	g.with_mannequin = false
	g.spawn_feet = Vector3(24.0, 1.2, 22.0)
	g.ready.connect(func(): await physics_frame; await physics_frame; _setup())     # round 5: rock colliders registered before framing
	root.add_child(g)
	process_frame.connect(_tick)

func _setup() -> void:
	cam = Camera3D.new(); cam.near = 0.1; cam.fov = 60.0; cam.far = 4000.0
	g.add_child(cam); cam.current = true
	g.world_root.attach_camera(cam)
	var wh: WorldHeight = g.world_height
	var sy := wh.surface_y
	var cz := -96.0
	var wx := 128.0      # the wall face: the steepest drop along the cell's middle row
	for s in 64:
		var px := 128.0 + s
		if wh.y_at(px, cz, 2.0) - wh.y_at(px + 1.0, cz, 2.0) > wh.y_at(wx, cz, 2.0) - wh.y_at(wx + 1.0, cz, 2.0): wx = px
	var crest := wh.y_at(wx - 8.0, cz, 2.0)
	var y := func(x: float, z: float, up: float) -> float: return wh.y_at(x, z, 2.0) + up
	# the face is not vertical: find where the ground crosses each depth along the row, and frame that (the first round framed
	# fixed x offsets and looked into open water, 5 Dec)
	var face := func(depth: float, z: float) -> float:
		for s in 400:
			var px := wx - 20.0 + s * 0.5
			if wh.y_at(px, z, 2.0) < sy - depth: return px
		return wx
	# round 5: World Maker's 3-D rock stands out over the recessed ground (spurs reach 8.7 m): the face is the farther out of the
	# ground crossing and the first rock hit of a ray from open water (the rock pieces' collider)
	var space := g.get_world_3d().direct_space_state
	var face_h: Callable = face
	face = func(depth: float, z: float) -> float:
		var fx: float = face_h.call(depth, z)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(wx + 80.0, sy - depth, z), Vector3(wx - 20.0, sy - depth, z)))
		return maxf(fx, hit.position.x) if hit else fx
	var f12: float = face.call(12.0, cz); var f22: float = face.call(22.0, cz); var f30: float = face.call(30.0, cz); var f40: float = face.call(40.0, cz); var f50: float = face.call(50.0, cz)
	if views != "":
		var vlist: Array = []
		var rk = wh.get("rock")
		if rk is Dictionary and rk.get("views") is Array: vlist = rk.views     # World Maker keeps its named views in the rock block
		if vlist.is_empty():
			var meta = JSON.parse_string(FileAccess.get_file_as_string(String(wh.get("source_dir")).path_join("island.json")))
			if meta is Dictionary: vlist = meta.get("views", [])
		for v in vlist:
			if not String(v.name) in views.split(","): continue
			var e: Array = v.eye; var l: Array = v.look     # island frame (x east, y north, z up) -> Godot
			shots.append([String(v.name), Vector3(e[0] + wh.origin.x, sy + e[2], -e[1] + wh.origin.y), Vector3(l[0] + wh.origin.x, sy + l[2], -l[1] + wh.origin.y)])
		print("REEF_SHOTS views ", shots.map(func(x): return x[0]))
		_next(); return
	shots = [
		["1_front_from_open_water", Vector3(f22 + 14, sy - 22, cz), Vector3(f22, sy - 22, cz)],
		["2_side_along_the_wall", Vector3(f22 + 4, sy - 20, cz + 16), Vector3(face.call(24.0, cz - 8) , sy - 24, cz - 8)],
		["3_back_from_the_crest", Vector3(wx - 3, y.call(wx - 3, cz, 6.0), cz), Vector3(f22 + 6, sy - 26, cz)],   # round 9: eye up over the lip (at 2.5 m the crest hid the face: sand only)
		["4_top_down", Vector3(f12 + 2, sy - 1.0, cz + 0.5), Vector3(f12 + 2, sy - 30.0, cz)],
		["5_bottom_up_the_face", Vector3(f40 + 6, sy - 42, cz - 3), Vector3(f22, sy - 20, cz)],
		["6_threequarter_above", Vector3(f22 + 10, sy - 12, cz + 10), Vector3(f22, sy - 22, cz - 2)],
		["7_threequarter_below", Vector3(f30 + 10, sy - 36, cz - 10), Vector3(f22, sy - 24, cz)],
		["8_close_crest", Vector3(wx - 10, y.call(wx - 10, cz, 1.6), cz - 3), Vector3(wx - 5, y.call(wx - 5, cz, 0.0), cz + 1)],
		["9_close_face", Vector3(f30 + 3.5, sy - 30, cz - 1.5), Vector3(f30, sy - 30.5, cz + 1.5)],
		["10_deep_face_50m", Vector3(f50 + 5, sy - 49, cz - 3), Vector3(f50, sy - 51, cz + 2)],     # round 4 (critique r3): black coral lives below 42 m, no view reached it
	]
	print("REEF_SHOTS face x at 12/22/30/40 m: %.1f %.1f %.1f %.1f" % [f12, f22, f30, f40])
	var look := OS.get_environment("AO_LOOK")     # "ex,ey,ez,lx,ly,lz" (Godot metres): one extra frame "look" from eye to target
	if look != "":
		var v := look.split_floats(","); shots.append(["look", Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5])])
	var only := OS.get_environment("AO_ONLY")     # comma list of frame-name prefixes (e.g. "9_,1_"): only those frames
	if only != "": shots = shots.filter(func(sh): return Array(only.split(",")).any(func(o): return String(sh[0]).begins_with(o)))
	_next()

func _next() -> void:
	si += 1
	if si >= shots.size():
		print("SHOTS done -> ", out); quit(0); return
	var sh: Array = shots[si]
	var b = g.girl.body
	b.global_position = sh[1]; b.velocity = Vector3.ZERO
	b.motor.swimmer.vel = Vector3.ZERO; b.motor.mode = b.motor.Mode.SWIM; b.started = false
	cam.global_position = sh[1]
	cam.look_at(sh[2], Vector3.UP if absf((sh[2] - sh[1]).normalized().y) < 0.98 else Vector3.FORWARD)
	g.mounts.set_mount("sea", true)
	wait = 0; settled = 0

func _tick() -> void:
	if si < 0 or si >= shots.size(): return
	wait += 1
	var quiet: bool = g.streamer == null or (g.streamer.pending.is_empty() and g.streamer.queue.is_empty())
	if quiet:   # reef cells too (ReefCell.idle: draws made, pick done at this eye), as tools/stream_shots.gd
		for c in _reef_cells(root):
			if not c.idle(): quiet = false; break
	if quiet: settled += 1
	else: settled = 0
	if settled < 16 or wait < (48 if views != "" else 30): return
	var p: String = out.path_join(shots[si][0] + ".png")
	var img := root.get_texture().get_image()
	if ss != 1.0: img.resize(out_size.x, out_size.y, Image.INTERPOLATE_LANCZOS)
	img.save_png(p)
	var reef := 0
	for n in root.find_children("Reef_*", "", true, false): reef += 1
	print("SHOT %s (reef cells %d, after %d frames)" % [p, reef, wait])
	_next()

func _reef_cells(n: Node, out_l := []) -> Array:
	if n is ReefCell: out_l.append(n)
	for k in n.get_children(): _reef_cells(k, out_l)
	return out_l
