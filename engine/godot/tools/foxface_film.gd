## A find behind the stone wave, played 0.1.0 (29 Dec 2026, calm garden thread): she swims slowly through the opening, films a foxface, and Atlas scans it (atlas_meets_film.gd: the same visitor, another way).
## Run as atlas_meets_film.gd, with --script res://tools/foxface_film.gd. Without --film and headless: only the SEEN and BEAT lines.
extends "res://tools/atlas_meets_film.gd"
const Dwell := preload("res://blockout/blockout_dwell.gd")
func _record() -> String: return _arg("--record", "res://sandboxes/grey_foxfaces/garden_foxfaces.json")
func _calm() -> Array:
	return [["mark", "start"], ["go", w(-7.5, -9.2, -7.9), 0.4, 0.8], ["go", w(-11.0, -6.2, -7.9), 0.3, 0.8], ["go", w(-12.6, -4.9, -7.9), 0.28, 0.8], ["mark", "arch"], ["go", w(-14.6, -2.6, -7.9), 0.28, 0.9], ["go", w(-15.6, -1.0, -8.0), 0.22, 0.45], ["mark", "there"], ["film", "foxface", 30.0, 1], ["stay", _shown, 26.0], ["mark", "end"], ["end"]]
var shy_ = null
func _shy():
	if shy_ == null: shy_ = g.level.plugs.filter(func(n): return is_instance_valid(n) and n is Dwell and n.mind != null and n.rec.mind == "shy")[0]
	return shy_
## the one she looks at: the nearest, and she stays with it
var on_ := -1
func _fox() -> Vector3:
	var l: Array = _shy().mind.fish; var eye: Vector3 = g.girl.eye_point()
	if on_ < 0: on_ = 0 if l[0].pos.distance_to(eye) < l[1].pos.distance_to(eye) else 1
	return l[on_].pos
func _one() -> Vector3:
	var k = _meets(); return k.find.cast_at if k != null and k.find != null and k.find.beat == Find.SHOW and k.find.t > 0.6 else _fox()
func _subject(sp: String) -> Dictionary: return _shy().observe_subject(g.girl.eye_point(), g.girl.eye_point().direction_to(_fox())) if sp == "foxface" else super._subject(sp)
## what the camera makes of it, once a second
var _kt := 0
func _physics_process(dt: float) -> bool:
	if g != null and g.get("clock") != null and int(g.clock.t) != _kt and m != null and m.kit != null and m.kit.want_up: _kt = int(g.clock.t); var s: Dictionary = m.kit.cam_core.subject; print("KIT %d %s fill %.2f %s" % [_kt, s.get("doing", "-"), s.get("fill", 0.0), m.kit.cam_core.film])
	return super._physics_process(dt)
## as soon as Atlas has taken it she lowers her camera and watches
func _pad(t: float):
	if i < plan.size() and plan[i][0] == "film" and _meets() != null and _meets().busy() and step_t < float(plan[i][2]): step_t = float(plan[i][2]) + 0.1
	return super._pad(t)
func _start() -> Vector3: return w(-4.6, -12.6, -7.7)
