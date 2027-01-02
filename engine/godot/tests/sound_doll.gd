## A stand-in for the girl in tests/test_sound.gd S13: the fingertips of one hand where they are told to be, its palm a hand's breadth over them as when she trails it (heard at the palm, that touch was silent), all the rest of her far above everything.
extends RefCounted
class Fingers: var dbg := {}
class Rig: var fingers := Fingers.new()
var pose := {}; var mq = null; var brig := Rig.new()
func hold(tips: Vector3) -> void:
	var far := Vector3(0, 9, 0); var limb := {"root": far, "mid": far, "eff": far, "len1": 0.3, "len2": 0.3}; var leg := {"ik": limb, "finDir": Vector3.UP}; var f := [tips, tips, tips, tips]
	brig.fingers.dbg = {"L": {"pts": [f, f, f, f, f]}}
	pose = {"handLMat": Transform3D(Basis.IDENTITY, tips + Vector3(0, 0.10, 0)), "handRMat": Transform3D(Basis.IDENTITY, far), "armL": limb, "armR": limb, "legL": leg, "legR": leg}
