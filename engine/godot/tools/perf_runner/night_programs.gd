## Which things bring new drawing programs on a swim at night: walks the way in by metres and says, for each picture that built one, what came into view or changed its material since the picture before.
extends "res://tools/perf_runner/place_time.gd"
const K := preload("res://tools/perf_runner/slow_notes.gd")
var had := {}; var state := ""; var env_ := ""; var built_ := ""; var nums := {}; const Own := preload("res://look/own_light.gd")
var worn := {}; var fresh := []
func _worn(q: Shader, by: String) -> void: if not worn.has(q): worn[q] = true; fresh.append("%s %d (%s)" % [String(q.get_meta("made_from", q.resource_path)).get_file(), q.get_instance_id() % 100000, by])
func corals() -> void:
	for c: ReefCell in root.find_children("*", "ReefCell", true, false):
		for i in c.draw_mm.size():
			if c.draw_mm[i].mesh == null: continue
			var w: Material = c._wear(i, c.mat_of(CoralSkin.of(c._file(i)), c._file(i)), c._far_now[i] == 1)
			if w is ShaderMaterial: _worn(w.shader, "%s %s far %d ours %s" % [c.name, c._file(i), c._far_now[i], c._ours_now])
func sig() -> Dictionary:
	var o := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		if not n.is_visible_in_tree(): continue
		var s: Array = [n.material_override, n.material_overlay]; var me: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if me: for i in me.get_surface_count(): s.append(me.surface_get_material(i)); if n is MeshInstance3D: s.append(n.get_surface_override_material(i))
		s.append(me); if n is MultiMeshInstance3D and n.multimesh: s.append(0 if n.multimesh.visible_instance_count == 0 else 1)
		if s.any(func(q): return q is Object): for q in s: if q is ShaderMaterial and q.shader: _worn(q.shader, String(n.name))
		o[str(n.get_path())] = s.map(func(q): return "-" if q == null else (str(q) if q is int else (("%s %s" % [q.resource_path.get_file(), q.shader.resource_path.get_file() if q is ShaderMaterial and q.shader else q.get_class()]) + str(q.get_instance_id() % 100000))))
	return o
func step_(what: String, t0: int, b: Array) -> Array:
	var now := K._built(); var ms := (Time.get_ticks_usec() - t0) / 1000.0; var s := sig(); var new := range(4).map(func(k): return now[k] - b[k])
	if str(ShaderNumbers.builds) != built_:
		print("NP %s numbers written anew %s: %s" % [what, ShaderNumbers.builds, ShaderNumbers._now.keys().filter(func(k): return nums.get(k) != ShaderNumbers._now[k]).map(func(k): return "%s %s to %s" % [k, nums.get(k), ShaderNumbers._now[k]])]); built_ = str(ShaderNumbers.builds); nums = ShaderNumbers._now.duplicate()
	corals(); var en: Array = [root.find_children("*", "WorldEnvironment", true, false).map(func(q): return [q.environment.sdfgi_enabled, q.environment.ssil_enabled, q.environment.ssao_enabled, q.environment.ssr_enabled]), root.find_children("*", "Camera3D", true, false).filter(func(q): return q.environment != null).map(func(q): return [q.name, q.environment.sdfgi_enabled, q.environment.ssil_enabled, q.environment.ssao_enabled]), root.find_children("*", "Light3D", true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return [l.name, l.get_class().left(4), l.shadow_enabled]), root.find_children("*", "ReflectionProbe", true, false).size()]
	if str(en) != env_: print("NP %s env %s" % [what, en]); env_ = str(en)
	if not fresh.is_empty(): print("NP %s first worn: %s" % [what, fresh]); fresh.clear()
	var st := str([root.find_children("*", "ReefCell", true, false).map(func(c): return c._ours_now), root.find_children("OwnLight", "Node3D", true, false).map(func(o): return o.ours)])
	if st != state: print("NP %s own light now %s; lamps %s" % [what, st, root.find_children("*", "Light3D", true, false).filter(func(l): return not l is DirectionalLight3D and l.is_visible_in_tree()).map(func(l): return [l.name, snappedf(l.light_intensity_lumens * WorldRoot.live_exposure, 0.01)])]); state = st
	if new.max() > 0:
		print("NP %s %.0f ms built %s" % [what, ms, new])
		if new[1] > 0 or new[0] > 0 or new[2] > 0:
			for k in s: if not had.has(k): print("NP     in  ", k.right(90), " ", s[k])
			for k in s: if had.has(k) and had[k] != s[k]: print("NP     new ", k.right(90), " ", s[k], " was ", had[k])
	had = s; return now
func _run() -> void:
	root.add_child(m)
	while not g.ready_done or m.kit == null: await process_frame
	while Kept._busy >= 0 or not Kept._todo.is_empty(): await process_frame
	m.ui.visible = false; var e := OS.get_environment; print("NP ready %d s" % (Time.get_ticks_msec() / 1000)); stand_ = at_
	var view: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")).filter(func(v): return v[0] == "arrival")[0]; at_ = _v(view[1]); to_ = _v(view[2])
	if "--from-way" in OS.get_cmdline_user_args(): var w: Array = JSON.parse_string(FileAccess.get_file_as_string(a["--record"])).ways["in"]; at_ = _v(w[0]); to_ = _v(w[1])
	stand_ = at_; hold = true; g.cam.shot = "explore"; g.clock.paused = false
	if DisplayServer.get_name() == "headless": Own.any_shade = true      # (nothing is drawn there: which programs are worn, and when first)
	var b := K._built(); had = sig()
	for i in 4: var t := Time.get_ticks_usec(); _aim(); await process_frame; b = step_("day %d" % i, t, b)
	if not "--no-mood" in OS.get_cmdline_user_args(): g.world_root.set_sky_mood("star_night")
	g.clock.set_hours(24.0 if "--no-mood" in OS.get_cmdline_user_args() else g.world_root.hours); g.world_root.lit_anew.emit()
	for i in (5 if "--short" in OS.get_cmdline_user_args() else 14): var t := Time.get_ticks_usec(); _aim(); await process_frame; b = step_("night, still %d" % i, t, b)
	if "--short" in OS.get_cmdline_user_args(): print("NP done short"); OS.kill(OS.get_process_id())
	print("NP still done %d s, awake %.1f" % [Time.get_ticks_msec() / 1000, g.plankton.awake])
	var way: Array = JSON.parse_string(FileAccess.get_file_as_string(a["--record"])).ways["in"].map(func(q): return _v(q)); var c := Curve3D.new(); for q in way: c.add_point(q)
	var long := c.get_baked_length(); var x := 0.0
	for i in 6: stand_ = c.sample_baked(0.0); at_ = stand_; to_ = c.sample_baked(6.0); var t := Time.get_ticks_usec(); _aim(); await process_frame; b = step_("start %d" % i, t, b)
	var hop := float(OS.get_environment("HOP")) if OS.has_environment("HOP") else 1.5
	while x < long - 1.0: x += hop; stand_ = c.sample_baked(x); at_ = stand_; to_ = c.sample_baked(minf(x + 6.0, long)); var t := Time.get_ticks_usec(); _aim(); await process_frame; b = step_("way %.1f m" % x, t, b)
	print("NP done %d s" % (Time.get_ticks_msec() / 1000)); OS.kill(OS.get_process_id())
