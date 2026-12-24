## Program bench 0.3.0 (60 fps thread, 24 Dec 2026): where a frame's shading time goes, asked of the materials' own programs. The game stands still, so a
## reading repeats within some 0.3 ms (while it runs: 5 to 20) and each question needs one timing instead of six. For every question the programs of the
## world's materials are written anew with a part left out, the driver has built them all (_built), and the view is timed; every fifth timing is the
## untouched view again. Materials and meshes stay: only the program text changes. Args as perf_runner.gd, with --part-times 1.
##   all materials:   as_until_23dec   with the light net's checking tool still in every program (what taking it out brings)
##                    sway_sum         every corner of a plant adds the current's 28 waves up itself, as until 24 Dec (look/water_sway_table.gdshader does it once a frame)
##                    sun_own          the full light net and movers' shade in every program beside the screen's pass, as until 24 Dec
##                    no_light_fn      Godot's own light instead of ours        no_paint   one grey, Godot's light       flat   one grey, no light at all: corners and pixels alone
##   numbers as uniforms: the settings that stand still read by every program, as until 24 Dec (adapters/godot/shader_numbers.gd writes them in as numbers)
##   one material:    flat:<shader>    that one flat: what its pixels cost in all
##   then parts of the frame switched off (test level's switches), the mirror at a smaller size, and the picture at a quarter of its pixels
##   several at once, only when named in BENCH: "flat+mirror+grass" = everything flat and the mirror and the grass off: what is left of the frame, step by step; "quarter" in it = a quarter of the pixels
extends "res://tools/perf_runner/perf_runner.gd"

const ALL := ["as_until_23dec", "sway_sum", "sun_own", "no_light_fn", "no_paint", "flat"]
const PARTS := ["mirror", "schools", "grass", "sea", "caustics", "shade_map", "eye_veil", "god_rays", "cortao", "bloom", "shadows", "reef_light"]
var _from := {}          # Shader -> its own text
var _texts := {}         # file -> its text

func _part_times(st: Dictionary) -> void:
	lvl.set_toggle("game_steps", false)
	_collect()
	var only_t := OS.get_environment("BENCH").split(",", false)
	var tests := []
	for v: String in ALL: tests.append([v, _write.bind(v, ""), _write.bind("", "")])
	if ShaderNumbers.ON: tests.append(["numbers as uniforms", ShaderNumbers.uniforms.bind(true), ShaderNumbers.uniforms.bind(false)])
	for f: String in _files(): tests.append(["flat:" + f, _write.bind("flat", f), _write.bind("", "")])
	for t: String in PARTS:
		if t in lvl.toggle_names(): tests.append([t + " off", func(): lvl.set_toggle(t, false), func(): lvl.set_toggle(t, true)])
	for k: float in [0.18, 0.125]: tests.append(["mirror at %.3f" % k, func(): SeaMirror.RES_K = k, func(): SeaMirror.RES_K = 0.25])
	tests.append(["mirror's sun plain", func(): WorldRoot.MIRROR_SUN = false, func(): WorldRoot.MIRROR_SUN = true])      # without the sun pass: the net read plainly, no movers' shade
	tests.append(["depth pictures painted", func(): DepthOnlyEffect.ON = false, func(): DepthOnlyEffect.ON = true])      # the movers' shade map painted in full, as until 24 Dec
	var own: float = root.scaling_3d_scale; tests.append(["a quarter of the pixels", func(): root.scaling_3d_scale = own * 0.5, func(): root.scaling_3d_scale = own])
	var up0 := root.scaling_3d_mode; var aa0 := root.screen_space_aa; var taa0 := root.use_taa
	tests.append(["fsr1 and taa", func(): root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; root.use_taa = true; root.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED,
		func(): root.scaling_3d_mode = up0; root.use_taa = taa0; root.screen_space_aa = aa0])      # the enlarger until 24 Dec: runs one to five were timed with it
	tests.append(["old light", func(): LightFreshEffect.ON = false, func(): LightFreshEffect.ON = true])      # without FSR 2's pass for moving light
	tests.append(["light table still", RenderingServer.viewport_set_update_mode.bind(WaterLightTable.viewport, RenderingServer.VIEWPORT_UPDATE_DISABLED),
		RenderingServer.viewport_set_update_mode.bind(WaterLightTable.viewport, RenderingServer.VIEWPORT_UPDATE_ALWAYS)])      # what its drawing costs each frame
	tests.append(["deep net drawn", func(): CausticsMap.DEEP = true; OS.set_environment("AO_NET_DEEP", "always"), func(): CausticsMap.DEEP = false; OS.set_environment("AO_NET_DEEP", "")])      # the deep places' net of light, which the shallow lagoon does not draw: "saves" below 0 is what drawing it costs
	var soft := int(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	for q: Array in [["soft sun low", RenderingServer.SHADOW_QUALITY_SOFT_LOW], ["soft sun high", RenderingServer.SHADOW_QUALITY_SOFT_HIGH]]:      # 16 and 32 looks a sun shadow; the game's own (Gary, 6 Dec) is medium
		tests.append([q[0], RenderingServer.directional_soft_shadow_filter_set_quality.bind(q[1]), RenderingServer.directional_soft_shadow_filter_set_quality.bind(soft)])
	var fine: float = root.mesh_lod_threshold; _scale = own
	for k: float in [2.0, 4.0]: tests.append(["shapes %d times coarser" % k, func(): root.mesh_lod_threshold = fine * k, func(): root.mesh_lod_threshold = fine])      # every mesh's levels of detail (not the corals' and fish's own lists)
	if not only_t.is_empty():
		for n in only_t:
			if "+" in n: tests.append([n, _several.bind(n.split("+"), true), _several.bind(n.split("+"), false)])
		tests = tests.filter(func(t): return t[0] in only_t)
	var base := await _time(st, "today"); var since := 0
	for t in tests:
		t[1].call(); var ready_ms := await _built(st)
		var r := await _time(st, t[0]); t[2].call()
		var row := {"station": st.name, "part": t[0], "base_ms": base.mean_ms, "ms": r.mean_ms, "base": [base.slow_ms, base.fast_ms], "slow_fast": [r.slow_ms, r.fast_ms], "saves_ms": base.mean_ms - r.mean_ms,
			"saves_slow_fast": [base.slow_ms - r.slow_ms, base.fast_ms - r.fast_ms], "built_ms": ready_ms, "cpu_ms": r.cpu_render_ms}
		results.parts.append(row)
		print("BENCH %-16s %-26s %6.1f -> %6.1f ms (saves %+.1f; mirror's frame %+.1f, the other %+.1f; programs built in %.1f s)" % [st.name, t[0], base.mean_ms, r.mean_ms, row.saves_ms, row.saves_slow_fast[0], row.saves_slow_fast[1], ready_ms / 1000.0])
		_save(); since += 1
		if since % 5 == 0 or t == tests[-1]:
			await _built(st); var again := await _time(st, "today again")
			print("BENCH %-16s %-26s %6.1f -> %6.1f ms (how far today's own reading has moved)" % [st.name, "today again", base.mean_ms, again.mean_ms])
			results.parts.append({"station": st.name, "part": "today again", "base_ms": base.mean_ms, "ms": again.mean_ms, "slow_fast": [again.slow_ms, again.fast_ms]}); base = again
	lvl.set_toggle("game_steps", true)

var _scale := 1.0
func _several(what: PackedStringArray, on: bool) -> void:
	for w in what:
		if w in ALL: _write(w if on else "", "")
		elif w == "quarter": root.scaling_3d_scale = _scale * 0.5 if on else _scale
		elif w in lvl.toggle_names(): lvl.set_toggle(w, not on)
		else: push_error("BENCH: nothing is called " + w)

## Timed again until two readings in a row agree within half a ms (at most five): the last one counts
func _time(st: Dictionary, _what: String) -> Dictionary:
	var r := await _station(st, false, toggle_measure_s, false); var own := settle_s; settle_s = 0.2
	for i in 4:
		var again := await _station(st, false, toggle_measure_s, false); var off: float = absf(again.mean_ms - r.mean_ms); r = again
		if off < 0.5: break
	settle_s = own
	return r

## Until every program asked for has been built, at most BUILD_S seconds. Godot counts a program when it is asked for, not when it stands, so the count alone
## says "ready" while the driver still works and the slow stand-in programs are drawn. The programs are built by the worker pool's low-priority places: when
## tasks of ours hold all of these places at the same moment, nothing is being built any more. Returns how long it took, ms
const BUILD_S := 120
func _built(st: Dictionary) -> float:
	var t0 := Time.get_ticks_msec(); var n := -1
	while Time.get_ticks_msec() - t0 < BUILD_S * 1000:
		var had := n; var t1 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t1 < 500: _aim(lvl.game.cam, st); await process_frame
		var gate := {"in": 0, "open": false, "lock": Mutex.new(), "until": t0 + BUILD_S * 1000}; var ids := []
		var places := clampi(int(OS.get_processor_count() * float(ProjectSettings.get_setting("threading/worker_pool/low_priority_thread_ratio"))), 1, 99)
		for i in places: ids.append(WorkerThreadPool.add_task(_hold.bind(gate, places), false, "all built?"))
		while ids.any(func(i): return not WorkerThreadPool.is_task_completed(i)): _aim(lvl.game.cam, st); await process_frame
		for i in ids: WorkerThreadPool.wait_for_task_completion(i)
		n = 0
		for k in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]: n += RenderingServer.get_rendering_info(k)
		if n == had: break
	return Time.get_ticks_msec() - t0

static func _hold(gate: Dictionary, places: int) -> void:
	gate.lock.lock(); gate["in"] += 1; gate.open = gate["in"] >= places; gate.lock.unlock()
	while not gate.open and Time.get_ticks_msec() < gate.until: OS.delay_msec(5)

# ---------------------------------------------------------------- the materials' programs

func _collect() -> void:
	if not _from.is_empty(): return
	var take := func(m: Material) -> void:
		while m != null:
			if m is ShaderMaterial and m.shader != null and m.shader.get_mode() == Shader.MODE_SPATIAL and not _from.has(m.shader): _from[m.shader] = m.shader.code
			m = m.next_pass
	for x: Node in root.find_children("*", "GeometryInstance3D", true, false):
		take.call(x.material_override); take.call(x.material_overlay)
		var ms: Mesh = x.mesh if x is MeshInstance3D else x.multimesh.mesh if x is MultiMeshInstance3D and x.multimesh else null
		if ms == null: continue
		for s in ms.get_surface_count():
			take.call(ms.surface_get_material(s))
			if x is MeshInstance3D: take.call(x.get_surface_override_material(s))
	for g in root.find_children("*", "Node", true, false):
		if g is GroundSplit:
			for m in g._kinds: for k in g._kinds[m]: take.call(g._kinds[m][k])
	print("BENCH programs of %d shaders" % _from.size())

## A made shader (GroundSplit, a fish's coat) goes by the first file it includes that is its own
static func _name_of(sh: Shader) -> String:
	if sh.resource_path != "" or sh.has_meta("made_from"): return String(sh.get_meta("made_from", sh.resource_path)).get_file().get_basename()
	return "ground_split" if "WS_SAND_ONLY" in sh.code else "creature_school" if "creature_light" in sh.code else "made"

func _files() -> Array:
	var had := {}
	for sh: Shader in _from:
		if _lit(_from[sh]) or _name_of(sh) in ["sea_under", "ribbon_shade"]: had[_name_of(sh)] = 1
	return had.keys()

static func _lit(code: String) -> bool: return RegEx.create_from_string("(?m)^render_mode[^;]*unshaded").search(code) == null

func _write(how: String, file: String) -> void:
	for sh: Shader in _from:
		var c: String = _from[sh]
		if how != "" and (_name_of(sh) == file or (file == "" and _lit(c))): c = _variant(how, c)
		if sh.code != c: sh.code = c

func _variant(how: String, c: String) -> String:
	match how:
		"as_until_23dec": return _head(c, "#define SUN_OWN\n#define CAUS_PER_PIXEL")
		"sun_own": return _head(c, "#define SUN_OWN")
		"sway_sum": WaterSway.sum = true; return _head(c, "#define SWAY_SUM")
		"no_light_fn": return _without(_flat(c, {}), "light", "")
		"no_paint": return _without(_without(_flat(c, {}), "light", ""), "fragment", "ALBEDO = vec3(0.2); ROUGHNESS = 1.0;")
		"flat":
			c = _without(_without(_flat(c, {}), "light", ""), "fragment", "ALBEDO = vec3(0.02);")
			if not _lit(c): return c
			var re := RegEx.create_from_string("(?m)^render_mode ([^;]*);")
			return re.sub(c, "render_mode unshaded, $1;") if re.search(c) else _head(c, "render_mode unshaded;")
	return c

static func _head(c: String, what: String) -> String: return c.replace("shader_type spatial;", "shader_type spatial;\n" + what)

func _flat(c: String, had: Dictionary) -> String:
	var out := PackedStringArray(); var re := RegEx.create_from_string("^\\s*#include \"(.*)\"")
	for l in c.split("\n"):
		var m := re.search(l)
		if m == null: out.append(l); continue
		var p := m.get_string(1); if had.has(p): continue
		had[p] = 1; if not _texts.has(p): _texts[p] = (load(p) as ShaderInclude).code      # as it is built now: with its numbers (ShaderNumbers) and switches (WaterChecks)
		out.append(_flat(_texts[p], had))
	return "\n".join(out)

## the function's body replaced (its braces counted); an empty body takes the function out
static func _without(c: String, fn: String, body: String) -> String:
	var m := RegEx.create_from_string("(?m)^void\\s+%s\\s*\\(\\s*\\)\\s*\\{" % fn).search(c)
	if m == null: return c
	var i := m.get_end(); var deep := 1
	while deep > 0 and i < c.length():
		var ch := c[i]
		if ch == "/" and c[i + 1] == "/": i = c.find("\n", i)
		elif ch == "{": deep += 1
		elif ch == "}": deep -= 1
		i += 1
	return c.substr(0, m.get_start()) + ("void %s() { %s }" % [fn, body] if body != "" else "") + c.substr(i)
