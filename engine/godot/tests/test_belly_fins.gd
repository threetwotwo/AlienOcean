## The pair of belly fins (pelvics) of every school fish: laid back along the belly at a cruise, standing when it hangs (creature_school_mesh.gd belly_fins, creature_school.gdshader fan_pose, head_motion.gd belly).
## Until 2 Jan 2027 they stood straight down on every fish at every speed: under each small fish of a school hung two white threads.
## Run: godot --headless --path . --script res://tests/test_belly_fins.gd [-- --fault still | deep]      (still: they never fold, as before; deep: they fold half as far)
##   BF1 every species whose pack has the two fins folds them, both alike, and none that has not
##   BF2 laid back they stand off the belly by less than OFF, on the near level and on the school's small ones
##   BF3 a cruise lays them back, a hanging fish lets them stand, a turn and a brake bring them out, a fright shuts them, no jump between two pictures
##   BF5 side fins clear as glass draw in to their root on a small fish (read off each fish's own paint), coloured ones stay
##   BF4 the shader turns them as this file does: the same numbers stand in both
extends SceneTree

const CM := preload("res://fish/creature_school_mesh.gd"); const Hm := preload("res://fish/head_motion.gd")
const OFF := 0.015      # body lengths
var bad := 0

func _say(id: String, ok: bool, what: String) -> void: print("PASS  " if ok else "FAIL  ", id, " ", what); bad += 0 if ok else 1

func _initialize() -> void:
	var a := OS.get_cmdline_user_args(); var fault := String(a[a.find("--fault") + 1]) if "--fault" in a else ""; var seen := 0; var wrong := []; var far := []; var worst := 0.0
	for dir in DirAccess.get_directories_at("res://assets/creatures"):
		if not dir.ends_with("_nemo") or not CM.available(dir): continue
		var d := CM.load_species(dir); if not d.swim.has("head_motion"): continue
		var turn := float(d.swim.get("belly_fold", 0.0)); var has := false; var b := PackedVector3Array()
		for l: int in d.meshes.size():
			var m: ArrayMesh = d.meshes[l]; var faces := PackedVector3Array(); var fins := []
			for s in m.get_surface_count():
				var mt: ShaderMaterial = m.surface_get_material(s); var ar := m.surface_get_arrays(s)
				if float(mt.get_shader_parameter("fan_on") if mt.get_shader_parameter("fan_on") != null else 0.0) > 0.5: fins.append(ar); var far_ := mt.get_shader_parameter("fan_far") as PackedVector3Array; var p := mt.get_shader_parameter("fan_pv") as PackedVector3Array; var x := mt.get_shader_parameter("fan_axes") as PackedVector3Array; b = PackedVector3Array([p[2], x[2], x[3], far_[1]])
				elif mt.get_shader_parameter("eye_gaze") == null: for k in ar[Mesh.ARRAY_INDEX]: faces.append(ar[Mesh.ARRAY_VERTEX][k] * 1000.0)
			if fins.is_empty(): continue
			if fault == "still": b[3].x = 0.0
			if fault == "deep": b[3].x *= 0.5
			var skin := TriangleMesh.new(); skin.create_from_faces(faces); var built := 0.0; var laid := 0.0
			for ar in fins:
				var c: PackedByteArray = ar[Mesh.ARRAY_CUSTOM2]; var v: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
				for k in range(0, v.size(), 7 if l == 3 else 1):
					var w := (c[4 * k + 2] + c[4 * k + 3]) / 255.0; if w <= 0.0: continue
					has = true; built = maxf(built, _under(skin, v[k])); laid = maxf(laid, _under(skin, v[k] if fault == "still" else CM.belly_posed(v[k], w, 0.0, b)))
			if has and laid > OFF: far.append("%s level %d: %.3f of %.3f" % [dir.left(14), l, laid, built])
			worst = maxf(worst, laid)
		if has: seen += 1
		if has != (turn > 0.1): wrong.append("%s %.2f" % [dir, turn])
	_say("BF1", wrong.is_empty() and seen >= 14, "%d species fold their belly fins %s" % [seen, wrong])
	_say("BF2", far.is_empty(), "laid back they stand at most %.3f body lengths off the belly %s" % [worst, far])
	var h := Hm.new({"belly_fold": 0.6, "head_motion": {"drives": ["jaw", "throat", "cover", "skull"], "clips": {"startle": {"tempo": 1.0}}}}, 4); h.hold_acts(); var jump := 0.0; var was := h.fins(1, 0.0, 0.0).b; var hang := was
	for k in 120: var now := h.fins(1, 2.0 * k / 120.0, 0.2 * k).b; jump = maxf(jump, absf(now - was)); was = now      # (from a stand to a cruise in two seconds)
	var cruise := 1.0 if fault == "still" else was; var turned := h.fins(1, 2.0, 0.0, 0.6).b; var al := PackedFloat64Array([0.0, 1.0, 0.0, 0.0]); for k in 30: h.advance(1.0 / 60.0, al)
	_say("BF3", hang > 0.9 and cruise < 0.05 and turned > 0.4 and jump < 0.06 and h.fins(1, 0.0, 0.0).b < 0.05, "standing %.2f, cruise %.2f, hard turn %.2f, fright %.2f, widest step %.3f" % [hang, cruise, turned, h.fins(1, 0.0, 0.0).b, jump])
	var clear := {}
	for w in {"abudefduf_vaigiensis": 1, "chaetodon_auriga": 1, "acanthurus_triostegus": 1, "caranx_melampygus": 0, "amphiprion_ocellaris": 0, "lutjanus_kasmira": 0}: for me: ArrayMesh in CM.load_species(w + "_nemo").meshes.slice(1, 3): for s in me.get_surface_count(): var q = me.surface_get_material(s).get_shader_parameter("side_clear"); if q != null: clear[w] = float(q)
	_say("BF5", clear.size() == 6 and clear.abudefduf_vaigiensis > 0.9 and clear.chaetodon_auriga > 0.9 and clear.acanthurus_triostegus > 0.6 and clear.caranx_melampygus < 0.1 and clear.amphiprion_ocellaris < 0.1 and clear.lutjanus_kasmira < 0.4, "how clear the side fins are: %s" % clear)
	var code := FileAccess.get_file_as_string("res://fish/creature_school.gdshader"); var same := code.contains("BELLY_ROOT = %.1f;" % CM.BELLY_ROOT) and code.contains("BELLY_SHUT = %.1f;" % CM.BELLY_SHUT) and code.contains("BELLY_IN = %.1f;" % CM.BELLY_IN) and code.contains("|| fan_far[1].x != 0.0)")
	_say("BF4", same, "the shader has the same three numbers, and asks even where every number is 0")
	print("BELLY FINS: ", "ALL PASS" if bad == 0 else "%d FAILED" % bad); quit(1 if bad else 0)

func _under(skin: TriangleMesh, p: Vector3) -> float: var y := CM._belly_y(skin, p.x, p.z); return y - p.y if y < INF else 0.0
