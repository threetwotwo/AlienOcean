## M1 weigher 0.1.3 (60 fps thread, 24 Dec 2026): one material alone on the stand-in M1 driver, what its programs weigh (weigh.sh calls this; README.md)
extends SceneTree
func _init() -> void: _go.call_deferred()
func _go() -> void:
	ShaderNumbers.ON = OS.get_environment("AO_SHADER_NUMBERS") != "0"      # as in the game: the settings that stand still are in the program as numbers
	WorldRoot.declare_globals(); ShaderNumbers.put("water_bathy", Vector4(0, 0, 150, 0))
	for q in OS.get_environment("NUMBERS").split(",", false): ShaderNumbers.put(q.get_slice("=", 0), float(q.get_slice("=", 1)))      # NUMBERS="sky_mood_on=1": weighed with a sky mood on
	ShaderNumbers.settle(); MoverShade.declare_globals(); SeaFloorMap.declare_globals(); SeaMirror.declare_globals(); SeaSurface.globals()
	FftSea.declare_globals()
	root.size = Vector2i(256, 144)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 0, 3)
	var sun := DirectionalLight3D.new(); sun.shadow_enabled = OS.get_environment("SHADOW") != "0"; sun.rotation_degrees = Vector3(-60, 20, 0); sun.light_angular_distance = 0.5; root.add_child(sun)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM)
	var env := WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; root.add_child(env)
	for i in 6: await process_frame
	var p := OS.get_environment("SH"); var code: String = (load(p) as Shader).code
	if OS.get_environment("CODEFILE") != "": code = FileAccess.get_file_as_string(OS.get_environment("CODEFILE"))
	var rep := OS.get_environment("REPL").split(";;", false)
	if not rep.is_empty(): code = _macros_first(_flat(code, {}))
	for r in rep: code = code.replace(r.get_slice("=>", 0), r.get_slice("=>", 1))
	code = code.replace("shader_type spatial;", "shader_type spatial;\n" + OS.get_environment("DEFS").replace("|", "\n") + "\n")
	if OS.get_environment("STD") == "1": code = "shader_type spatial;\nvoid fragment(){ALBEDO=vec3(.5);ROUGHNESS=.8;}\n"
	var sh := Shader.new(); sh.code = code
	var mat := ShaderMaterial.new(); mat.shader = sh
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 4:
		st.set_color(Color.WHITE); st.set_uv(Vector2(k % 2, k / 2)); st.set_uv2(Vector2(k % 2, k / 2)); st.set_normal(Vector3.BACK); st.set_tangent(Plane(1, 0, 0, 1)); st.add_vertex(Vector3(k % 2 - 0.5, k / 2 - 0.5, 0))
	for k in [0, 1, 2, 1, 3, 2]: st.add_index(k)
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = mat; mi.extra_cull_margin = 100.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flat: ColorRect = null      # a canvas program (the sand's step) is drawn on a sheet
	if code.contains("shader_type canvas_item"): flat = ColorRect.new(); flat.size = Vector2(256, 144); flat.material = mat
	printerr("AGXBEGIN"); root.add_child(flat if flat else mi)
	var t := Time.get_ticks_msec(); var n := -1
	while true:
		await process_frame
		var c := 0
		for k in [RenderingServer.PIPELINE_SOURCE_MESH, RenderingServer.PIPELINE_SOURCE_SURFACE, RenderingServer.PIPELINE_SOURCE_DRAW, RenderingServer.PIPELINE_SOURCE_SPECIALIZATION] if ClassDB.class_has_enum("RenderingServer", "PipelineSource") else []: c += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k)
		if c != n: n = c; t = Time.get_ticks_msec()
		if Time.get_ticks_msec() - t > int(OS.get_environment("WAIT") if OS.get_environment("WAIT") != "" else "4000"): break
	printerr("AGXEND"); quit()
## A macro may stand under the function that uses it as long as it comes in through an include (look/god_rays.gdshaderinc GOD_LIT); in one flat file it has to stand above
func _macros_first(c: String) -> String:
	for m in RegEx.create_from_string("(?m)^#define (\\w+)\\(.*$").search_all(c):
		var use := c.find(m.get_string(1) + "("); if use < 0 or use >= m.get_start(): continue
		var i := c.rfind("\n}\n", use) + 3; c = c.erase(m.get_start(), m.get_string().length()); c = c.insert(i, m.get_string() + "\n")
	return c
func _flat(c: String, had: Dictionary) -> String:
	var out := PackedStringArray()
	for l in c.split("\n"):
		var m := RegEx.create_from_string("^\\s*#include \"(.*)\"").search(l)
		if m == null: out.append(l); continue
		if had.has(m.get_string(1)): continue
		had[m.get_string(1)] = 1; out.append(_flat((load(m.get_string(1)) as ShaderInclude).code, had))
	return "\n".join(out)
