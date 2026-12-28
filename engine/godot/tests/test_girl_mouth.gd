## Her closed lips meet in one deep line, and her open mouth shows clean teeth (28 Dec 2026, Gary: "Check close ups of face again perhaps").
## How shut in each point of her skin lies was measured with her mouth closed (tools/girl_light/suit_fine/folds.py); on her teeth that shade must let go as her lips part, else they turn red and dull.
##   F1 the points of her mouth have it in the green alone (the shader lets that go), not in the blue (which stays)
##   F2 nothing outside her mouth is in the green: ears, brows and lashes do not change when she speaks or breathes
##   F3 mouth closed: 0; at half of the opening she breathes with when she is worn out: 1; closed again: 0
## Run: AO_GIRL_BODY=girl godot --headless --path . --fixed-fps 60 -s res://tests/test_girl_mouth.gd      planted fault: STUCK=1 (the shade never told that her lips part): F3 must fail
extends SceneTree
const Flail := preload("res://tools/girl_clip_dump.gd")
const Rig := preload("res://core/m04_body/body_rig.gd")
var bad := 0; var g
func _say(ok: bool, what: String) -> void: print("PASS " if ok else "FAIL ", what); bad += 0 if ok else 1
func _initialize() -> void: g = load("res://adapters/godot/girl_model.gd").new(); root.add_child(g)
func _part(share: float) -> float:
	var b: Dictionary = Flail._flail(g, 0.5); var hd: Transform3D = b["head"]
	b["jaw"] = Transform3D(hd.basis * Basis(Vector3.RIGHT, -share * Rig.JAW_MAX), hd.origin)
	if OS.get_environment("STUCK") == "1" and share > 0.0: g._parted = 1.0      # she believes she has told her skin already
	g.apply(b); var v: Variant = g.mats["skin"].get_shader_parameter("parted"); return float(v) if v != null else 0.0
func _process(_d: float) -> bool:
	g.room = null
	var skin: MeshInstance3D = g.skel.get_node("girl_skin_LOD0"); var a: Array = skin.mesh.surface_get_arrays(0); var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var mouth := 0; var stays := 0; var away := 0
	for i in P.size():
		var near := absf(P[i].x) < 0.055 and P[i].y > 1.29 and P[i].y < 1.368 and P[i].z < -0.07
		if near: mouth += 1 if C[i].g > 0.5 else 0; stays += 1 if C[i].b > 0.1 else 0
		elif C[i].g > 0.0: away += 1
	_say(mouth > 1500 and stays == 0, "F1 her mouth's shade is in the green alone: %d points, %d in the blue" % [mouth, stays])
	_say(away == 0, "F2 no green outside her mouth: %d points" % away)
	var got := [_part(0.0), _part(0.5), _part(0.0)]
	_say(got[0] == 0.0 and got[1] == 1.0 and got[2] == 0.0, "F3 closed, half open, closed: the shade has let go by %s" % [got])
	quit(1 if bad else 0); return true
