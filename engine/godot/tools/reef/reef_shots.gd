## Reef life turnaround (Grow reef life across the atoll thread, 5 Dec 2026): the pilot reef cell in the game's own streamed world
## (GameRoot world "island", the game's look), from all sides (project rule: side, top, bottom, front, back, 3/4 above and below) plus
## close views. Same mechanics as tools/stream_shots.gd (the girl is the streaming viewer; a camera of our own frames each view).
## VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . --rendering-driver vulkan --script res://tools/reef/reef_shots.gd \
##   -- <out_dir> [w h] [cells_dir]      (cells_dir "none" = the bare ground, for the before pictures)
extends SceneTree

var g: GameRoot
var cam: Camera3D
var out := "/tmp/reef_shots"
var shots := []
var si := -1
var wait := 0
var settled := 0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0: out = a[0]
	var w := int(a[1]) if a.size() > 2 else 1280
	var h := int(a[2]) if a.size() > 2 else 720
	var cells := a[3] if a.size() > 3 else "res://assets/world/reef/cells"
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(w, h)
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
	g.ready.connect(_setup)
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
	shots = [
		["1_front_from_open_water", Vector3(wx + 24, sy - 22, cz), Vector3(wx + 7, sy - 22, cz)],
		["2_side_along_the_wall", Vector3(wx + 5, sy - 18, cz + 26), Vector3(wx + 1, sy - 26, cz - 10)],
		["3_back_from_the_crest", Vector3(wx - 14, y.call(wx - 14, cz, 2.5), cz), Vector3(wx + 12, sy - 25, cz)],
		["4_top_down", Vector3(wx - 4, sy - 1.0, cz + 0.5), Vector3(wx - 4, crest - 10.0, cz)],
		["5_bottom_up_the_face", Vector3(wx + 9, sy - 62, cz - 4), Vector3(wx, sy - 20, cz)],
		["6_threequarter_above", Vector3(wx + 16, sy - 6, cz + 18), Vector3(wx, sy - 22, cz - 4)],
		["7_threequarter_below", Vector3(wx + 18, sy - 50, cz - 18), Vector3(wx, sy - 25, cz)],
		["8_close_crest", Vector3(wx - 10, y.call(wx - 10, cz, 1.6), cz - 3), Vector3(wx - 5, y.call(wx - 5, cz, 0.0), cz + 1)],
		["9_close_face", Vector3(wx + 4.5, sy - 28, cz - 2), Vector3(wx, sy - 30, cz + 2)],
	]
	print("REEF_SHOTS wall face x %.1f crest y %.1f" % [wx, crest])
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
	if g.streamer == null or (g.streamer.pending.is_empty() and g.streamer.queue.is_empty()): settled += 1
	else: settled = 0
	if settled < 16 or wait < 30: return
	var p: String = out.path_join(shots[si][0] + ".png")
	root.get_texture().get_image().save_png(p)
	var reef := 0
	for n in root.find_children("Reef_*", "", true, false): reef += 1
	print("SHOT %s (reef cells %d, after %d frames)" % [p, reef, wait])
	_next()
