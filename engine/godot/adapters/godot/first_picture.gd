## First picture 0.2.1 (27 Dec 2026, speed thread): what a place hands to the graphics card before its first picture, in several goes.
## Godot 4.7 on a Mac (Metal, _copy_queue_copy_to_buffer) collects a picture's new hand-over lists (uniform sets) in a buffer of 64 KB and empties it when the next list does not fit. It asks how much is free before it
## rounds its place up to 16 bytes: filled to the very last byte, "free" comes out below zero, reads as endless, and the next list goes past the end. The game dies there without a word (SIGBUS). Runs of lists of 8
## bytes fill it so for certain: one thing's places (a MultiMesh), and the calm garden's first picture had 4,344 of them. It died there each time. The buffer is emptied for good at a picture's end, so while a place
## loads, rest() ends a picture now and then: one of a few pixels, with nothing in it, seen by nobody. Every picture must stay below 64 KB: tools/perf_runner/handover_count counts them.
class_name FirstPicture
extends RefCounted

const SHARE := 1500      # new batches (MultiMesh) between two rests: 16 bytes each, so 24 of the 64 KB
static var on := OS.get_environment("AO_FIRST_PICTURE") != "0"
## Will the eye's own pictures be drawn with motion? Where the picture is drawn small and enlarged (every preset on a fine screen, Graphics.apply) or smoothed over time, yes; a plain picture never asks for it, and then the kinds
## with motion are left out: in the cloud a garden's programs take 28 GB, 40 MB each (29 Dec 2026). want: 1 / 0 = a test or tool that knows better; AO_FIRST_MOTION the same from outside.
static var want := int(OS.get_environment("AO_FIRST_MOTION")) if OS.get_environment("AO_FIRST_MOTION") != "" else -1
static func moves(root: Window) -> bool:
	return want == 1 if want >= 0 else root.use_taa or Graphics.fine_screen() or OS.get_environment("AO_SCALE") != ""
static var rests := 0; static var resting := false      # pictures drawn so, and: one is being drawn
## The same for what works at the screen's size (the shade, the sun's edges, the shafts): they stay out of a loading picture. It is 16 x 16, and until 2 Jan 2027 they took it for a new screen: every material of the finished place
## went to the graphics card again for it, and once more for the true size (61 and 69 of a Mac's 64 KB in the calm garden's first two pictures of play). AO_SCREEN_FIRST=0 = as before
static var screen_first := OS.get_environment("AO_SCREEN_FIRST") != "0"
static var small: bool:
	get: return resting and screen_first
## A picture that every material reads, just made (not from within a picture that is being drawn): named now. "Deferred", as Godot wants it from a thread that draws, came only when the whole loading was over, and then the finished
## place was handed over anew for the sea's waves, the reef's light, the shafts and the plankton
static func hand_out(name_it: Callable) -> void:
	if screen_first and OS.get_thread_caller_id() == OS.get_main_thread_id(): name_it.call()
	else: name_it.call_deferred()

## Hands over what is there so far. The tree's own views stand still meanwhile: they would draw a half-built place. eye: the finished place through this camera, for what each thing gets when it is first seen
## with motion (its places of the picture before, a list again).
## Every such picture is drawn with motion, as the eye's own are (use_taa): Godot builds a thing's programs only for what some picture has asked for so far. Without it, what was drawn here "so that it is built while the place loads"
## (the haze's and the sea's four programs, the sand's small ones) lacked the kinds the eye asks for, and those were built in mid-swim after all: a stop of 80 ms 73 m along the garden's way in (28 Dec 2026; tests/test_haze_programs.gd HP3).
static func rest(tree: SceneTree, eye: Camera3D = null) -> void:
	if not on or tree == null or RenderingServer.get_rendering_device() == null: return
	ShaderNumbers.settle()      # what is drawn is built: with the level's own numbers, not twice
	var rs := RenderingServer; var quiet: Array[RID] = [tree.root.get_viewport_rid()]
	for v: Viewport in tree.root.find_children("*", "Viewport", true, false): quiet.append(v.get_viewport_rid())
	for v in quiet: rs.viewport_set_active(v, false)
	var world := rs.scenario_create(); var cam := rs.camera_create(); var view := rs.viewport_create()
	rs.viewport_set_size(view, 16, 16); rs.viewport_set_scenario(view, world); rs.viewport_attach_camera(view, cam); rs.viewport_set_update_mode(view, rs.VIEWPORT_UPDATE_ALWAYS); rs.viewport_set_active(view, true); rs.viewport_set_use_taa(view, moves(tree.root))      # (a view is needed: only for one does Godot make the lists of new things, all of them, whatever it shows)
	if eye != null:
		for c: ReefCell in tree.root.find_children("*", "ReefCell", true, false): c.settle()
		rs.viewport_set_scenario(view, eye.get_world_3d().scenario); rs.camera_set_perspective(cam, eye.fov, eye.near, eye.far); rs.camera_set_transform(cam, eye.global_transform); rs.camera_set_cull_mask(cam, eye.cull_mask)
	resting = true; rs.force_draw(true); resting = false; rests += 1
	for r in [view, cam, world]: rs.free_rid(r)
	for v in quiet: rs.viewport_set_active(v, true)
