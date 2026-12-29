## A stand-in for the ship in tests/test_sound.gd S14: everything the ship's ear asks of vessel_rig.gd, and nothing that moves unless the test moves it.
extends Node3D
const WINDOW := 0.62
var velocity := Vector3.ZERO; var watch := 0.0; var lamps_on := false; var calls := false; var cockpit = null; var atlas = null; var _flap := 0.0; var aboard := true; var phase := "seated"
var wake_t := -1.0; var wake_all := 1.0; var wake_did: Array = []
var moves := {"spin": [0.0, 0.0], "engine": [0.0, 0.0], "tail": 0.0}; var sub := {"throttle": Vector3.ZERO, "is_boosting": false, "silent": false, "bumped": false, "last_impact": 0.0}
var cradle := {"dive": {"mv": 0.0}, "lean": {"mv": 0.0}}; var mind := {"nods": 0, "byes": 0, "_answer": 0.0}; var handles := {"_was": 0, "_past": false, "_lv": Vector3.ZERO, "_sv": Vector2.ZERO}
func frame() -> Transform3D: return Transform3D(Basis(), Vector3(0, -4, 0))
func cabin() -> Transform3D: return frame()
func jets_now() -> Dictionary: return {}
func vents_now() -> Dictionary: return {"open": false, "at": []}
func act() -> Dictionary: return {"kind": "aboard" if aboard else "", "phase": phase}
func girl_aboard() -> bool: return aboard
func air_at(_p: Vector3) -> float: return 1.0
