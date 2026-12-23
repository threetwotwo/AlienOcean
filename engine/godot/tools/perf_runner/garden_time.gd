## Garden key frame, timed 0.2.0 (60 fps thread, 23 Dec 2026): the locked garden built in Godot (tools/keyframe_stage.gd), full screen at the
## Quality preset's render size, vsync off. It is a still scene, one node a thing, so read it as "what this picture costs today", not as a level.
## Env as keyframe_stage.gd (PACK, SWAP, SWAP_DIR, GIRL, SAND, PLANTS, OUT) + SECS=4 of timing at each render scale. Writes OUT/garden_time.json (a set of rows for each entry of BOX) and the pictures.
## PARTS=1: for the first entry of BOX also what each part costs: hidden and shown in turn, each time between two untouched readings, because a warm
## Mac drifts by more than a part costs. "sun_shadows" is all that a lighter shadow could ever bring.
extends "res://tools/keyframe_stage.gd"

const SCALES := [0.42, 0.21, 0.42, 0.5, 0.42]   # Quality's own between the others: the drift shows
const ROUNDS := 3
const MOVER := 1 << (SeaFloorMap.MOVER_LAYER - 1)

func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); Engine.max_fps = 0
	super()
	if DisplayServer.get_name() != "headless" and _env("AO_WINDOWED") != "1": DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR; _scale(SCALES[0])

func _scale(s: float) -> void:
	root.scaling_3d_scale = s; root.mesh_lod_threshold = 1.0 / SCALES[0]

var _all := []
var _light := []          # _light_shadows, read once as built

## [mean, 95 of 100, processor's drawing work, frames], in ms, over so many seconds after a pause
func _clock(pause: float, secs: float) -> Array:
	var vp := root.get_viewport_rid(); var t := Time.get_ticks_usec() + int(pause * 1e6)
	while Time.get_ticks_usec() < t: await process_frame
	var ms := []; var cpu := 0.0; var prev := Time.get_ticks_usec(); var end := prev + int(secs * 1e6); var sum := 0.0
	while Time.get_ticks_usec() < end or ms.size() < 6 or ms.size() % 2 == 1:      # an even number: the mirror draws every second frame
		await process_frame
		var now := Time.get_ticks_usec(); ms.append((now - prev) / 1000.0); sum += ms[-1]; prev = now
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	var so := ms.duplicate(); so.sort()
	return [sum / ms.size(), so[int(ms.size() * 0.95)], cpu / ms.size(), ms.size()]

## The garden's sand reads its noise from a bake, as the game's sand does (GameRoot._bake_sand); the stage alone hashes it for every fragment, and the garden
## would be charged for what no level pays (AO_SAND_BAKE=0 = the stage's way).
func _sand_from_bake() -> void:
	if _env("AO_SAND_BAKE") == "0" or not ground is ShaderMaterial: return
	var gs := SandBake.grounds(root, ground.shader); var lies := func(m) -> bool: return m.material_override in gs or range(m.get_surface_override_material_count()).any(func(q): return m.get_surface_override_material(q) in gs)
	var floors := root.find_children("*", "MeshInstance3D", true, false).filter(func(m): return m.mesh != null and lies.call(m) and maxf(m.get_aabb().size.x, m.get_aabb().size.z) < 80.0)
	if floors.is_empty(): print("GARDEN no sand to bake"); return
	var b := SandBake.new(); await b.bake(root, SandBake.island_rect(floors))
	for m in gs: b.apply(m)
	print("GARDEN sand baked: %d materials, %.0f x %.0f m" % [gs.size(), b.box.z, b.box.w])

func _shoot(s: Array) -> void:
	if _all.is_empty(): _light = _light_shadows(); await _sand_from_bake()
	_lighter(false)      # built with both, timed as it is
	await super(s)
	var rows := []; var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true); var secs := float(_env("SECS", "4"))
	for sc in SCALES:
		_scale(sc); var c := await _clock(1.5, secs)
		rows.append({"scale": sc, "mean_ms": c[0], "p95_ms": c[1], "cpu_render_ms": c[2], "frames": c[3]})
		print("GARDEN %s scale %.2f: mean %.1f ms, p95 %.1f, processor's drawing work %.1f ms" % [s[0], sc, c[0], c[1], c[2]])
	var one := {"name": s[0], "rows": rows, "geometry": await _geometry()}; _all.append(one)
	if _env("PARTS") == "1" and _all.size() == 1: one["parts"] = await _time_parts(secs * 0.5)
	var f := FileAccess.open(_env("OUT").path_join("garden_time.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"window": [root.size.x, root.size.y], "shots": _all}, " ")); f.close()

## what a frame draws
func _geometry() -> Dictionary:
	var R := RenderingServer; var vp := root.get_viewport_rid(); var info := {}
	for k in [["main", R.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadow", R.VIEWPORT_RENDER_INFO_TYPE_SHADOW]]:
		info[k[0] + "_tris"] = R.viewport_get_render_info(vp, k[1], R.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		info[k[0] + "_draws"] = R.viewport_get_render_info(vp, k[1], R.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	info["all_tris"] = 0; info["all_draws"] = 0
	for k in 2:      # the mean of two frames: the mirror is drawn in every second one
		await process_frame; info.all_tris += R.get_rendering_info(R.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME); info.all_draws += R.get_rendering_info(R.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	info.all_tris /= 2; info.all_draws /= 2
	return info

## name -> the nodes that make it up. A thing's kind is read from what the stage set on it: movers (fish), what plants may stand on (sand and stones), the rest is reef life.
func _groups() -> Dictionary:
	var out := {"girl": [], "fish": [], "ground": [], "life": [], "plants": []}
	for n in sets[0].get_children():
		if n is GrassField: out.plants.append(n)
		elif n is MeshInstance3D: out["fish" if n.layers & MOVER else "ground" if n.has_meta("substrate") else "life"].append(n)
		elif n is Node3D and n.get_child_count() > 0: out.girl.append(n)
	return out

func _time_parts(secs: float) -> Dictionary:
	_scale(SCALES[0]); var parts := {}; var groups := _groups()      # name -> what sets it: true = as the picture has it
	for k in groups: if not groups[k].is_empty(): parts[k] = _show.bind(groups[k])
	parts["sea"] = _show.bind([wr._surface]); parts["mirror"] = func(on: bool) -> void: SeaMirror.SHOW = on
	parts["motes"] = _show.bind(root.find_children("*", "Motes", true, false))
	parts["sun_shadows"] = func(on: bool) -> void: wr.light.shadow_enabled = on
	if not _light.is_empty(): parts["lighter_shadows"] = func(on: bool) -> void: _lighter(not on)
	var out := {}
	for k: String in parts:
		var d := []; var cpu := []; var was := await _clock(0.4, secs); var tris := {}
		for r in ROUNDS:
			parts[k].call(false); var off := await _clock(0.4, secs); tris = await _geometry()
			parts[k].call(true); var now := await _clock(0.4, secs)
			d.append(0.5 * (was[0] + now[0]) - off[0]); cpu.append(0.5 * (was[2] + now[2]) - off[2]); was = now
		d.sort(); cpu.sort(); var full := await _geometry()
		out[k] = {"ms": d[ROUNDS / 2], "least": d[0], "most": d[-1], "cpu_ms": cpu[ROUNDS / 2], "base_ms": was[0], "tris": full.all_tris - tris.all_tris, "draws": full.all_draws - tris.all_draws}
		print("GARDEN PART %s: %.1f ms (%.1f to %.1f), processor %.1f ms, %.2f M triangles, %d draws" % [k, out[k].ms, d[0], d[-1], out[k].cpu_ms, out[k].tris / 1e6, out[k].draws])
	return out

func _show(on: bool, nodes: Array) -> void:
	for n in nodes: n.visible = on

func _lighter(use: bool) -> void:
	for q in _light:
		q[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if use else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if q[1] != null: q[1].visible = use

## [the thing, its lighter caster (null: it throws none then)] for each pair the stage was built with (CAST=1, plans/look/keyframe_in_game/lighter_dec23), or nothing
func _light_shadows() -> Array:
	var out := []; var last: MeshInstance3D = null
	if _env("CAST") == "": return out
	for n in sets[0].get_children():
		if not n is MeshInstance3D: continue
		if n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: out.append([last, n]); continue
		last = n
		if n.get_meta("lv", 0) == 2 and n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and not n.has_meta("substrate") and not n.layers & MOVER: out.append([n, null])   # far soft life
		for c in n.get_children(): if c is MeshInstance3D and c.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: out.append([n, c])
	return out
