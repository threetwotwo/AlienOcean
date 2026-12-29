## A stand-in for the girl in tests/test_sound.gd S13: one hand where it is told to be, all the rest of her far above everything.
extends RefCounted
var pose := {}; var mq = null
func hold(hand: Vector3) -> void:      # hand: where her palm is (the ear looks 7 cm beyond the wrist)
	var far := Vector3(0, 9, 0); var limb := {"root": far, "mid": far, "eff": far, "len1": 0.3, "len2": 0.3}; var leg := {"ik": limb, "finDir": Vector3.UP}
	pose = {"handLMat": Transform3D(Basis.IDENTITY, hand - Vector3(0, 0.07, 0)), "handRMat": Transform3D(Basis.IDENTITY, far), "armL": limb, "armR": limb, "legL": leg, "legR": leg}
