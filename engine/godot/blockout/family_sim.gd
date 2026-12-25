## Family sim 0.1.0 (ecosystem thread, 24 Dec 2026): lets core/m35_lives/family.gd move the fish of a FishSchool (adapters/godot/school_node.gd), in place of the school's rules. The school still draws them: bodies, swimming, eyes, faces.
extends "res://core/m31_school/school_sim.gd"

var brain = null                        # family.gd
var her := Vector3(0, 1e6, 0); var her_v := 0.0; var felt: Array = []      # feelings since they were last fetched

func step(_env: Dictionary = {}) -> void:
	t += dt; steps += 1; x_prev = x.duplicate()
	if brain == null: return
	brain.step(dt, her, her_v); felt.append_array(brain.feels)
	var gone: int = brain.State.get("HIDE", brain.State.get("FLEE", -1))      # what it is called when one has fled
	for i in N:
		var f = brain.fish[i]; var was: Vector3 = e[i]; x[i] = (f.pos - origin) / bl; e[i] = f.face; v[i] = f.vel.length() / (bl * L[i])
		s[i] = maxf(s[i] - 1.6 * dt, 1.0 if f.state == gone and f.quiet == 0.0 else 0.0); yaw_rate[i] = clampf(wrapf(atan2(-f.face.z, f.face.x) - atan2(-was.z, was.x), -PI, PI) / dt, -6.0, 6.0)
func guard(_seg: Callable) -> void: pass
