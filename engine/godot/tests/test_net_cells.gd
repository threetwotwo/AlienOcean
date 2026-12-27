## The light net's strength (look/caustics.gdshaderinc caustic_at): a level may make the bright lines stronger, never the cells between them darker
## than the waves leave them (24 Dec: stretched cells were round blue holes on the calm garden's sand).
##   N1 at a strength over 1 the cells keep the net's own light, the lines grow      N2 up to 1 light and dark change alike, as before (the lagoon)
##   xvfb-run -a godot --path . --rendering-driver vulkan -s res://tests/test_net_cells.gd [-- --fault]      --fault: the old, even stretch: N1 must fail
## The law is taken out of its file alone, so the two shader numbers it reads (a level's "net_knots", "net_dark") stand here at their defaults: the lagoon's net.
extends SceneTree
const CS := [0.2, 0.5, 0.8, 1.0, 1.3, 1.5]
const SS := [0.9, 1.0, 1.76]
var vp: SubViewport; var n := 0

func _initialize() -> void:
	var inc := FileAccess.get_file_as_string("res://look/caustics.gdshaderinc")
	var at := inc.find("float caustic_at("); var law := inc.substr(at, inc.find("}", at) - at + 1)
	if "--fault" in OS.get_cmdline_user_args(): law = law.replace("min(s, 1.0)", "s")
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nuniform float nets[6]; uniform float ks[3];\nconst float water_net_knots = 0.0; const float water_net_dark = 1.0; const float NET_ROLL = 2.0;\n%s\nvoid fragment() { COLOR = vec4(vec3(caustic_at(nets[int(UV.x * 6.0)], ks[int(UV.y * 3.0)], 2.0) * 0.5), 1.0); }" % law
	var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("nets", PackedFloat32Array(CS)); m.set_shader_parameter("ks", PackedFloat32Array(SS))
	vp = SubViewport.new(); vp.size = Vector2i(60, 30); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var r := ColorRect.new(); r.size = Vector2(60, 30); r.material = m; vp.add_child(r)

func _process(_d: float) -> bool:
	n += 1
	if n < 4: return false
	var img := vp.get_texture().get_image(); var bad := [0.0, 0.0]
	for y in 3:
		for x in 6:
			var d: float = CS[x] - 1.0; var s: float = SS[y]
			var want := clampf(1.0 + (minf(s, 1.0) if d < 0.0 else s) * d, 0.0, 2.0)
			var k := 0 if s > 1.0 else 1
			bad[k] = maxf(bad[k], absf(img.get_pixel(x * 10 + 5, y * 10 + 5).r * 2.0 - want))
	print("%s N1 over full strength the cells keep the waves' own light, the lines grow: off by %.3f (limit 0.02)" % ["PASS" if bad[0] < 0.02 else "FAIL", bad[0]])
	print("%s N2 up to full strength light and dark change alike: off by %.3f (limit 0.02)" % ["PASS" if bad[1] < 0.02 else "FAIL", bad[1]])
	quit(0 if maxf(bad[0], bad[1]) < 0.02 else 1)
	return true
