## Single fish of a school that wear another body (adapters/godot/school_node.gd Body, `forms`): young, old, egg-full, rare, male. 2 Jan 2027, fish lives thread.
##   L1 a school without `forms` is as it was: one body, every fish in it
##   L2 each fish is drawn once, in its own body and in no other, by the eye and by the maps, near and far, while the view swings and after
##   L3 what the shader reads of a fish (its number in the lamp's row) stands in the block of rows its own body reads, at the place it is drawn from
##   L4 how long it is: the young one as its export is beside the grown one's, or as the place says
##   L5 a form that is not in the store leaves its fish in the common body
##   L6 every form that a place in the game names is in the store, with the levels its species has
##   L7 a young batfish stays by the flank of its own grown one on their round, when they flee and when they go round before her, never touches it, and makes no jump
##   godot --headless --path . --script res://tests/test_school_lives.gd [-- --fault]     --fault: all bodies write their words where the first does (L3 must fail)
extends SceneTree

const CreatureMesh := preload("res://fish/creature_school_mesh.gd")
const HeadMotion := preload("res://fish/head_motion.gd")
const N := 12
var bad := 0
func _say(id: String, ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", id, " ", what); bad += int(not ok)
func _initialize() -> void: _go.call_deferred()

func _school(forms: Dictionary) -> FishSchool:
	var s := FishSchool.new(); s.species_id = "batfish"; s.count = N; s.home = Vector3(0, -4, 0); s.forms = forms; return s

func _go() -> void:
	SeaMirror.LIGHT = true; root.size = Vector2i(1600, 900)
	var g := Node3D.new(); root.add_child(g); var l := DirectionalLight3D.new(); g.add_child(l); var cam := Camera3D.new(); g.add_child(cam); cam.fov = 90.0; g.add_child(MoverShade.new(l)); g.add_child(SeaMirror.new())
	var plain := _school({}); g.add_child(plain); await process_frame
	_say("L1", plain._bodies.size() == 1 and plain._whose.is_empty() and plain.get_children().filter(func(c): return c is MultiMeshInstance3D).size() == 9, "one body, %d things to draw" % plain.get_children().filter(func(c): return c is MultiMeshInstance3D).size())
	plain.queue_free()
	var s := _school({2: {"form": "young"}, 5: {"form": "old"}, 7: {"form": "young", "k": 0.5}, 9: {"form": "never_made"}}); g.add_child(s); await process_frame
	if s._bodies.size() != 3: _say("L2", false, "asset missing: tools/fetch_assets.py, then --import"); quit(1); return
	_say("L5", s._whose[9] == 0, "the one whose body is not there wears the common one")
	var young: float = CreatureMesh.load_species("platax_teira_nemo/young").bl_m / s.asset.bl_m; var old: float = CreatureMesh.load_species("platax_teira_nemo/old").bl_m / s.asset.bl_m
	var once := true; var words := true; var size := true; var seen := 0; var levels := {}; var near := 0
	for f in 120:
		cam.position = Vector3(0, -4, 1.5 if f < 40 else 6.0 if f < 80 else 50.0); cam.rotation.y = 0.7 * sin(f * 0.21) if f < 80 else 0.0
		await process_frame
		var in_ := [0, 0, 0]; var maps := 0; var drawn := 0
		for b in s._bodies.size():
			for q in 6: in_[b] += s._bodies[b].place[q].fish
			maps += s._bodies[b].ns + s._bodies[b].nf
		var want := [0, 0, 0]; for i in N: if s._shown[i] >= 0: want[s._whose[i]] += 1; drawn += 1
		once = once and in_ == want and maps == drawn; seen += drawn
		for i in N:
			var lod := s._shown[i]; if lod < 0: continue
			var b := s._bodies[s._whose[i]]; var k: int = b.place[lod].of[i]; var row: int = b.own[lod].get_instance_shader_parameter("head_row"); levels[lod] = true
			if "--fault" in OS.get_cmdline_user_args(): row = row % HeadMotion.ALL_ROWS
			words = words and k >= 0 and k < b.mms[lod].visible_instance_count and roundi(s.head._img.get_pixel(k, row + 2 * HeadMotion.ROWS).g) == i; near += int(lod == 3 or lod == 0)
			var long: float = s.sim.bl * s.sim.L[i] * s._p_size[i] * {2: young, 5: old, 7: 0.5}.get(i, 1.0); size = size and absf(s._size[i] / long - 1.0) < 1e-3
	_say("L2", once and seen > 600, "%d fish drawn over 120 pictures, each once and in its own body" % seen)
	_say("L3", words and near > 50 and levels.size() >= 4, "each body reads its own fish's words (levels seen: %s)" % [levels.keys()])
	_say("L4", size and young < 0.4 and old > 1.05, "young %.2f, old %.2f of a grown one" % [young, old])
	g.free(); _places(); _young()
	print("SCHOOL LIVES %s" % ("PASS" if bad == 0 else "FAIL")); quit(int(bad > 0))

## Everything that a level's record calls "forms", wherever it stands in it.
func _find(q, out: Array) -> void:
	if q is Dictionary:
		if q.get("forms") is Dictionary or q.get("wears", "") != "": out.append(q)
		for k in q: _find(q[k], out)
	elif q is Array: for k in q: _find(k, out)
func _places() -> void:
	var all := 0; var lost := []
	for d in DirAccess.get_directories_at("res://sandboxes"):
		var at := "res://sandboxes/%s/profile.json" % d
		if not FileAccess.file_exists(at): continue
		var got := []; _find(JSON.parse_string(FileAccess.get_file_as_string(at)), got)
		for r: Dictionary in got:
			if r.get("wears", "") != "": all += 1; if not CreatureMesh.available(r.wears): lost.append("%s %s" % [d, r.wears])
			if not r.has("forms"): continue
			for i in r.forms:
				all += 1
				if not CreatureMesh.available("%s_nemo/%s" % [_latin(r), r.forms[i].form]): lost.append("%s %s" % [d, r.forms[i].form])
	_say("L6", lost.is_empty(), "%d fish of the game's places wear another body; not in the store: %s" % [all, lost])
func _latin(r: Dictionary) -> String: return String(preload("res://core/m31_school/school_species.gd").params(String(r.get("body", r.get("species", "clownfish")))).get("asset", ""))

func _young() -> void:
	var rec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://sandboxes/coral_trees/profile.json")).round
	var r = preload("res://core/m35_lives/round.gd").new(); r.free = func(_a: Vector3, _b: Vector3, _w: float) -> bool: return true
	r.setup(PackedVector3Array(rec.way.map(func(q: Array) -> Vector3: return Vector3(q[0], q[2], -q[1]))), int(rec.gate), func(_q: Vector3) -> float: return 1.8, int(rec.seed), rec.params)
	var who := int(rec.params.young_of.keys()[0]); var f = r.fish[who]; var far := 0.0; var near := INF; var jump := 0.0; var apart := 0; var n := 0; var saw := {}; var her: Vector3 = r.at(r.gate) + Vector3(0, 0.2, 2.0); var was: Vector3 = f.pos
	for k in 60 * 400:
		var v := 0.0
		if k > 60 * 250 and k < 60 * 256: v = 2.4; her = her.move_toward(r.mid(), v / 60.0)      # a rush at them
		elif k > 60 * 256: her = r.at(r.gate) + Vector3(0, 0.2, 2.0)
		r.gaze = (r.mid() - her).normalized(); r.step(1.0 / 60.0, her, v); saw[r.state] = saw.get(r.state, 0) + 1
		var d: float = f.pos.distance_to(f.by.pos); far = maxf(far, d); near = minf(near, d); n += 1; apart += int(d > 0.7); jump = maxf(jump, was.distance_to(f.pos) * 60.0); was = f.pos
	_say("L7", near > 0.12 and far < 1.6 and apart < 0.03 * n and jump < 8.0 and saw.has(3) and saw.has(4), "the young one is %.2f to %.2f m from its grown one, over 0.7 m in %.1f %% of 400 s, fastest %.1f m/s (what they did: %s)" % [near, far, 100.0 * apart / n, jump, saw])
