## The sea from below has two programs (adapters/godot/sea_surface.gd under_program): one mirrors the mirror camera's picture, one the floor map alone.
##   SP1 the one drawn is the one its mirror needs: 2 m down the camera's, 25 m down the map's, back again, and the top side alone from the air
##   SP2 both were built while the sea came in: going down and up again asks the driver for no new program of the sea's
##   SP3 the haze and the sea never sum the light shafts anew for a small picture from another eye (what Atlas sees): that sum stands in the program of her picture too, and was two fifths of the haze's work
##   SP4 each of the two has a shorter one for an eye over the deep's water in a place without a light grid (that it draws the same: tests/test_haze_programs.gd HP2)
##   SP5 the touched water (SEA_TOUCH) is in the sea's programs only while something touches it, and waking asks for no new program (adapters/godot/sea_touch.gd)
##   SP6 the open sea's top side draws its finest waves (SEA_AIR), the lagoon's does not carry them, touched or not (SeaSurface.top_program)
##   GALLIVM_PERF=no_aos_sampling xvfb-run -a godot --path . --rendering-driver vulkan --fixed-fps 15 -s res://tests/test_sea_programs.gd [-- --fault [cold]]
##   --fault: the pick held at the first one: SP1 must fail. --fault cold: neither built ahead: SP2 must fail. --fault own: such a sum written in, as from 26 to 28 Dec 2026: SP3 must fail
extends SceneTree
const AT := [2.0, 25.0, 2.0, 25.0, -4.0, 2.0]      # m under the still level
var wr: WorldRoot; var cam: Camera3D; var sea: SeaSurface; var n := 0; var i := 0; var bad := 0; var built := -1; var more := 0; var note := []; var dull := 0

func _initialize() -> void:
	root.size = Vector2i(320, 180); SeaMirror.ON = true
	if "cold" in OS.get_cmdline_user_args(): SeaSurface.WARM = 0
	wr = WorldRoot.new(); root.add_child(wr); wr.hours = 12.0; wr.tide_on = false
	cam = Camera3D.new(); root.add_child(cam); wr.attach_camera(cam); sea = wr.make_surface(); root.add_child(sea)

func _sums() -> bool:      # does what gives a small picture its shafts sum them itself?
	var t: String = (load("res://look/god_rays.gdshaderinc") as ShaderInclude).code; if "own" in OS.get_cmdline_user_args(): t = t.replace("return vec3(0.0);\n\treturn god_sum_auto", "return god_sum(cam, dir, L, 0.5);\n\treturn god_sum_auto")
	var i := t.find("vec3 god_sum_view("); return i < 0 or "god_sum(" in t.substr(i, t.find("\n}", i) - i)
var wet_at := -1; var quiet := false
func _wet() -> bool: return [sea.under_mat, sea.under_map_mat, sea.top_mat].all(func(m): return "#define SEA_TOUCH" in m.shader.code)
func _count() -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION)      # programs asked of the driver as things are drawn

func _process(_d: float) -> bool:
	n += 1
	cam.position = Vector3(0, wr.water.level - AT[i], 0); cam.rotation_degrees = Vector3(20.0 if AT[i] > 0.0 else -20.0, 0, 0)
	if n == 2: WorldRoot.light_neutral_z = 17.0; wr.apply(cam.position.y)      # the garden's own
	if "--fault" in OS.get_cmdline_user_args() and not "cold" in OS.get_cmdline_user_args() and not "own" in OS.get_cmdline_user_args() and i > 0: SeaMirror.shown = true; sea.mirror.set_process(false)
	if n % 8 != 7 or n < 2 * SeaSurface.WARM + 2: return false      # (first all four programs of each underside are drawn: whole and short, with touched water and without)
	var got := sea.mesh_instance.material_override; var want := sea.top_mat if AT[i] < 0.0 else sea.under_mat if AT[i] < SeaMirror.DEEP_M else sea.under_map_mat
	if got != want: bad += 1; note.append("%s m" % AT[i])
	if AT[i] > 0.0 and sea._open != (AT[i] < 20.0): dull += 1
	if i == 0: built = _count()
	i += 1
	if i < AT.size(): return false
	if wet_at < 0: wet_at = 0; more = _count() - built; quiet = not _wet(); SeaTouch.wear(true); i -= 1; return false      # the last depth once more, with something in the water
	var woke := _wet(); var asked := _count() - built - more; SeaTouch.wear(false); var ok4 := not SeaTouch.ON or (quiet and woke and not _wet() and asked == 0)
	print("PASS" if ok4 else "FAIL", " SP5 touched water: left out while it is still %s, there when it is touched %s, programs built for that %d" % [quiet, woke, asked])
	var calm := "#define SEA_AIR" in sea.top_mat.shader.code; var lagoon := sea.fft.params; sea.fft.set_params(SeaSpectrum.young_storm()); sea._pick_sides(); var open_ := "#define SEA_AIR" in sea.top_mat.shader.code; SeaTouch.wear(true); open_ = open_ and "#define SEA_AIR" in sea.top_mat.shader.code; SeaTouch.wear(false)
	sea.fft.set_params(lagoon); sea._pick_sides(); var ok6 := not calm and open_ and sea.top_mat.shader == load("res://look/sea_top.gdshader")
	print("PASS" if ok6 else "FAIL", " SP6 the finest waves from the air: in the lagoon's program %s, in the open sea's %s" % [calm, open_])
	print("PASS" if bad == 0 else "FAIL", " SP1 the program its mirror needs, at %d of %d depths %s" % [AT.size() - bad, AT.size(), " ".join(note)])
	print("PASS" if more == 0 else "FAIL", " SP2 %d programs built in the middle of the swim" % more)
	var ok3 := not _sums() and [wr.under_mat, sea.under_mat, sea.under_map_mat].all(func(m): return "god_sum_view(" in m.shader.code and not " god_sum(" in m.shader.code)
	print("PASS" if ok3 else "FAIL", " SP3 a small picture from another eye sums no shafts of its own")
	print("PASS" if dull == 0 else "FAIL", " SP4 over the deep, in a place without a light grid, the short program; from 25 m down the whole one")
	quit(0 if bad == 0 and more == 0 and ok3 and ok4 and ok6 and dull == 0 else 1); return true
