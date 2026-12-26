## Atlas, the Lop (26 Dec 2026, companions thread; picked by Gary 26 Dec 05:40Z): his moving parts. Port of tools/atlas/lop_pose.py, same numbers, game axes.
## blades(up, back): degrees; 0, 0 hang (to be held), 78, -8 listen, 25, 62 folded back for speed.
## arms(t, left, right): 0 = folded inside his belly, 1 = out and ready. First the belly plate sinks on its posts, then the elbows open outward, then the arms spread and the hands slide out.
## left / right: joint numbers that replace those of READY: swing, dip (shoulder), fold, lift (elbow), nod, yaw, turn (wrist), open (fingers) in degrees, reach in metres.
class_name AtlasRig
extends RefCounted
const DROP := 0.078
const READY := {"swing": 12.0, "dip": -3.0, "fold": 160.0, "lift": -6.0, "reach": 0.040, "nod": -22.0, "yaw": 0.0, "turn": 0.0, "open": 26.0}
const REACH_OUT := {"swing": 16.0, "dip": -4.0, "fold": 172.0, "lift": -8.0, "reach": 0.070, "nod": -20.0, "turn": 30.0, "open": 30.0}
const HOLD_UP := {"swing": 10.0, "dip": -3.0, "fold": 192.0, "lift": -8.0, "reach": 0.030, "nod": -34.0, "turn": -20.0, "open": 8.0}
var rest := {}; var node := {}
var folded := true      # the arms are inside: nothing of them is drawn

func _init(root: Node3D) -> void:
	for n: Node3D in root.find_children("*", "Node3D", true, false): node[String(n.name)] = n; rest[String(n.name)] = n.transform
	arms(0.0)

static func ease_(t: float, a: float, b: float) -> float: return smoothstep(a, b, t)
func _put(n: String, b: Basis, at := Vector3.ZERO) -> void:
	if node.has(n): node[n].transform = Transform3D(rest[n].basis * b, rest[n].origin + at)

func blades(up: float, back: float) -> void:
	for e in [["blade_l", -1.0], ["blade_r", 1.0]]: _put(e[0], Basis(Vector3.BACK, deg_to_rad(up * e[1])) * Basis(Vector3.RIGHT, deg_to_rad(-back)))

func arms(t: float, left := {}, right := {}) -> void:
	_put("cradle", Basis(), Vector3(0, -DROP * ease_(t, 0.0, 0.35), 0)); var a := ease_(t, 0.35, 0.80); var b := ease_(t, 0.55, 0.95); var c := ease_(t, 0.75, 1.0); folded = t <= 0.0
	for e in [["l", -1.0, left], ["r", 1.0, right]]:
		var s: String = e[0]; var q: float = e[1]; var p := READY.duplicate(); p.merge(e[2], true)
		if node.has("arm_" + s): node["arm_" + s].visible = not folded
		_put("arm_" + s, Basis(Vector3.UP, deg_to_rad(-q * p.swing * b)) * Basis(Vector3.RIGHT, deg_to_rad(-p.dip * b)))
		_put("fore_" + s, Basis(Vector3.UP, deg_to_rad(q * p.fold * a)) * Basis(Vector3.RIGHT, deg_to_rad(p.lift * b)))
		_put("tele_" + s, Basis(), Vector3(0, 0, p.reach * c))
		_put("wrist_" + s, Basis(Vector3.RIGHT, deg_to_rad(p.nod * c)) * Basis(Vector3.UP, deg_to_rad(p.yaw * c)) * Basis(Vector3.BACK, deg_to_rad(-p.turn * c)))
		for k in 3:
			var u := Vector3(cos(k * TAU / 3.0) * q, sin(k * TAU / 3.0), 0); var ax := Vector3(0, 0, 1).cross(u)
			_put("finger_%s_%d" % [s, k], Basis(ax, deg_to_rad(p.open * c))); _put("tip_%s_%d" % [s, k], Basis(ax, deg_to_rad(-0.9 * p.open * c)))
