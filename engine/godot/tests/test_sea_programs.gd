## The sea from below has two programs (adapters/godot/sea_surface.gd under_program): one mirrors the mirror camera's picture, one the floor map alone.
##   SP1 the one drawn is the one its mirror needs: 2 m down the camera's, 25 m down the map's, back again, and the top side alone from the air
##   SP2 both were built while the sea came in: going down and up again asks the driver for no new program of the sea's
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sea_programs.gd [-- --fault [cold]]
##   --fault: the pick held at the first one: SP1 must fail. --fault cold: neither built ahead: SP2 must fail
extends SceneTree
const AT := [2.0, 25.0, 2.0, 25.0, -4.0, 2.0]      # m under the still level
var wr: WorldRoot; var cam: Camera3D; var sea: SeaSurface; var n := 0; var i := 0; var bad := 0; var built := -1; var more := 0; var note := []

func _initialize() -> void:
	root.size = Vector2i(320, 180); SeaMirror.ON = true
	if "cold" in OS.get_cmdline_user_args(): SeaSurface.WARM = 0
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); sea = wr.make_surface(); root.add_child(sea)

func _count() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)      # programs asked of the driver as things are drawn

func _process(_d: float) -> bool:
	n += 1
	cam.position = Vector3(0, wr.water.level - AT[i], 0); cam.rotation_degrees = Vector3(20.0 if AT[i] > 0.0 else -20.0, 0, 0)
	if n == 2: wr.apply(cam.position.y)
	if "--fault" in OS.get_cmdline_user_args() and not "cold" in OS.get_cmdline_user_args() and i > 0: SeaMirror.shown = true; sea.mirror.set_process(false)
	if n % 8 != 7: return false
	var got := sea.mesh_instance.material_override; var want := sea.top_mat if AT[i] < 0.0 else sea.under_mat if AT[i] < SeaMirror.DEEP_M else sea.under_map_mat
	if got != want: bad += 1; note.append("%s m" % AT[i])
	if i == 0: built = _count()
	i += 1
	if i < AT.size(): return false
	more = _count() - built
	print("PASS" if bad == 0 else "FAIL", " SP1 the program its mirror needs, at %d of %d depths %s" % [AT.size() - bad, AT.size(), " ".join(note)])
	print("PASS" if more == 0 else "FAIL", " SP2 %d programs built in the middle of the swim" % more)
	quit(0 if bad == 0 and more == 0 else 1); return true
