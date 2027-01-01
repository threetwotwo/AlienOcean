## Corals that wear a picture of their bumps (ReefCell.knobs, tools/coral_knobs, 29 Dec 2026; Gary: "Can't you use normals", "Yes, use them"). Headless, half a minute:
##   KN1 every body lies beside its picture and says from where on it is worn and up to which level; its place in the picture stays inside it; the picture's sides divide by four (else it can't be packed for the card)
##   KN2 a body has fewer triangles than the finest level it stands in for, and stands where the coral stands (its box within 6 % of the coral's size); its triangles lie in the graphics chip's order
##   KN3 the calm garden wears them: at least a sixth fewer coral triangles at the pink ledge than without
##   godot --headless --path . --script res://tests/test_knob_maps.gd [-- --fault]      --fault: the bodies are moved half a size aside: KN2 must fail
extends SceneTree

const LIB := "res://assets/world/lagoon_keyframe/style_nemo/"
const DIR := "res://sandboxes/calm_garden/"
var bad := 0
func _init() -> void: _run.call_deferred()
func _say(id: String, ok: bool, what: String) -> void: print("%s %s %s" % ["PASS" if ok else "FAIL", id, what]); bad += int(not ok)
func _p(q: Array) -> Vector3: return Vector3(q[0], q[2] + LagoonWaterField.SURFACE_Y, -q[1])

func _mesh_of(path: String) -> Mesh:
	var n := GlbLoader.load_scene(path); var best: Mesh = null
	for q: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): if best == null or q.mesh.surface_get_array_index_len(0) > best.surface_get_array_index_len(0): best = q.mesh
	n.free(); return best

func _ledge(on: bool) -> int:
	ReefCell.knobs_on = on; ReefCell.knobs.clear(); var place := ScenePlace.new(); root.add_child(place); place.setup(DIR + "scene.json", [], LagoonWaterField.SURFACE_Y); var cell := place.cell; cell.set_process(false)
	if cell._task >= 0: WorkerThreadPool.wait_for_task_completion(cell._task); cell._task = -1; cell._apply()
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 60.0; cam.make_current(); var v: Array = JSON.parse_string(FileAccess.get_file_as_string("res://tools/perf_runner/views_calm_garden.json")).filter(func(q): return q[0] == "ledge")[0]
	cam.look_at_from_position(_p(v[1]), _p(v[2])); var view := cell._view(); cell._fpx = 0.0; cell._set_fpx(view); cell._pick(cam.global_position, view); cell._apply(); var n := 0
	for m in cell.draw_mm.size(): n += cell.draw_mm[m].mesh.surface_get_array_index_len(0) / 3 * cell._eye_rows[m].size()
	place.free(); cam.free(); return n

func _run() -> void:
	var fault := "--fault" in OS.get_cmdline_user_args(); var odd := []; var off := []; var n := 0
	for f in DirAccess.get_files_at(LIB):
		if not f.ends_with("_knobs.res"): continue
		n += 1; var name := f.trim_suffix("_knobs.res"); var b: ArrayMesh = load(LIB + f); var im := Image.load_from_file(LIB + name + "_knobs.png"); var A := b.surface_get_arrays(0); var at = A[Mesh.ARRAY_CUSTOM0]
		if im == null or not b.has_meta("from_m") or not b.has_meta("to_level") or at == null or im.get_width() % 4 + im.get_height() % 4 > 0: odd.append(name); continue
		for q: float in at: if q < 0.0 or q > 1.0: odd.append(name); break
		var from := LIB + name + ("_fine.glb" if FileAccess.file_exists(LIB + name + "_fine.glb") else ".glb"); var fine := _mesh_of(from); var box := b.get_aabb(); var is_ := fine.get_aabb()
		if fault: box.position.x += is_.size.x * 0.5
		var far := maxf((box.position - is_.position).length(), (box.end - is_.end).length()) / is_.size.length()
		if far > 0.06 or b.surface_get_array_index_len(0) >= fine.surface_get_array_index_len(0) or CornerOrder.runs(A[Mesh.ARRAY_INDEX], A[Mesh.ARRAY_VERTEX].size()) > 1.2: off.append("%s %.2f" % [name, far])
	_say("KN1", odd.is_empty() and n > 0, "%d corals wear a picture; not in order: %s" % [n, odd]); _say("KN2", off.is_empty(), "not where the coral stands, no lighter, or its triangles jumbled: %s" % str(off))
	if FileAccess.file_exists("res://assets/world/calm_garden/ground_near.glb"):
		var without := _ledge(false); var with := _ledge(true); _say("KN3", with < without * 5 / 6, "pink ledge, coral triangles in view: %d thousand, without %d" % [with / 1000, without / 1000])
	print("KNOB MAPS ", "GREEN" if bad == 0 else "RED"); quit(mini(bad, 1))
