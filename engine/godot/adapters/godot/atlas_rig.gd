## Atlas, the Lop (26 Dec 2026, companions thread; picked by Gary 26 Dec 05:40Z): his moving parts. Port of tools/atlas/lop_pose.py, same numbers, game axes.
## blades(up, back): degrees; 0, 0 hang (to be held), 78, -8 listen, 25, 62 folded back for speed.
## arms(t, left, right): 0 = tucked into their slots, the upper arms' outside is his skin; 1 = out and ready. The arm swings down from its rear pin, the forearm unfolds over it, the arm comes up, the hand slides out and opens.
## left / right: joint numbers that replace those of READY: swing (rear pin), fold, yaw (elbow), nod, turn (wrist), open (fingers) in degrees, reach in metres.
class_name AtlasRig
extends RefCounted
const DEEP := 80.0      # so far down on the way that the forearm clears him
const READY := {"swing": 40.0, "fold": 136.0, "yaw": 4.0, "reach": 0.030, "nod": 10.0, "turn": 0.0, "open": 26.0}
const REACH_OUT := {"swing": 30.0, "fold": 136.0, "yaw": 2.0, "reach": 0.045, "nod": 6.0, "turn": 30.0, "open": 30.0}
const HOLD_UP := {"swing": 48.0, "fold": 112.0, "yaw": -14.0, "reach": 0.030, "nod": 6.0, "turn": -20.0, "open": 8.0}
var rest := {}; var node := {}
var folded := true      # the arms are in their slots: only the upper arms are drawn, they close his skin

func _init(root: Node3D) -> void:
	for n: Node3D in root.find_children("*", "Node3D", true, false): node[String(n.name)] = n; rest[String(n.name)] = n.transform
	arms(0.0)

static func ease_(t: float, a: float, b: float) -> float: return smoothstep(a, b, t)
func _put(n: String, b: Basis, at := Vector3.ZERO) -> void:
	if node.has(n): node[n].transform = Transform3D(rest[n].basis * b, rest[n].origin + at)      # at: in the frame of the part it hangs on

func blades(up: float, back: float) -> void: blade("l", up, back); blade("r", up, back)
func blade(s: String, up: float, back: float) -> void: _put("blade_" + s, Basis(Vector3.BACK, deg_to_rad(up * (-1.0 if s == "l" else 1.0))) * Basis(Vector3.RIGHT, deg_to_rad(-back)))
## the eye in its socket, a prop round its axis (local z)
func turn(n: String, b: Basis) -> void: _put(n, b)

func arms(t: float, left := {}, right := {}) -> void:
	var a := ease_(t, 0.0, 0.50); var b := ease_(t, 0.28, 0.84); var c := ease_(t, 0.52, 0.94); var d := ease_(t, 0.72, 1.0); folded = t <= 0.0
	for e in [["l", -1.0, left], ["r", 1.0, right]]:
		var s: String = e[0]; var q: float = e[1]; var p := READY.duplicate(); p.merge(e[2], true)
		if node.has("fore_" + s): node["fore_" + s].visible = not folded
		_put("arm_" + s, Basis(Vector3.RIGHT, deg_to_rad(-(DEEP * a + (p.swing - DEEP) * c))))
		_put("fore_" + s, Basis(Vector3.RIGHT, deg_to_rad(-p.fold * b)) * Basis(Vector3.UP, deg_to_rad(q * p.yaw * d)))
		_put("tele_" + s, Basis(), Vector3(0, 0, p.reach * d))
		_put("wrist_" + s, Basis(Vector3.RIGHT, deg_to_rad(p.nod * d)) * Basis(Vector3.BACK, deg_to_rad(-p.turn * d)))
		for k in 3:
			var g := TAU / 4.0 + k * TAU / 3.0; var ax := Vector3(0, 0, 1).cross(Vector3(cos(g) * q, sin(g), 0))
			_put("finger_%s_%d" % [s, k], Basis(ax, deg_to_rad(p.open * d))); _put("tip_%s_%d" % [s, k], Basis(ax, deg_to_rad(-0.9 * p.open * d)))
