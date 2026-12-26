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
	for s in ["l", "r"]:
		if node.has("ear_" + s) and node["ear_" + s].has_meta("extras"): var x: Array = node["ear_" + s].get_meta("extras").axis; ear[s] = Vector3(x[0], x[1], x[2]).normalized()
	arms(0.0); mood("ease")

static func ease_(t: float, a: float, b: float) -> float: return smoothstep(a, b, t)
func _put(n: String, b: Basis, at := Vector3.ZERO) -> void:
	if node.has(n): node[n].transform = Transform3D(rest[n].basis * b, rest[n].origin + at)      # at: in the frame of the part it hangs on

func blades(up: float, back: float) -> void: blade("l", up, back); blade("r", up, back)
## bend: the second joint, half way along a wing; + swings its tip outward
var ear := {}
## laid: 0 as told, 1 tucked in for a seat on a ship: down along his flanks like a resting bird's, below the top of his head (found with the fine body, tools/atlas/lop_tuck.py; same numbers in lop_pose.py)
const TUCK := Vector3(-0.847, -0.214, 0.904); const TUCK_BEND := -8.8      # left wing: axis times angle, radians; the right one is its mirror
func blade(s: String, up: float, back: float, bend := 0.0, laid := 0.0) -> void:
	bend = lerpf(bend, TUCK_BEND, laid)
	if node.has("ear_" + s) and ear.has(s): _put("ear_" + s, Basis(ear[s], deg_to_rad(bend)))
	var b := Basis(Vector3.BACK, deg_to_rad(up * (-1.0 if s == "l" else 1.0))) * Basis(Vector3.RIGHT, deg_to_rad(-back))
	if laid > 0.0:
		var a := TUCK * (Vector3.ONE if s == "l" else Vector3(1, -1, -1)); b = Basis(b.get_rotation_quaternion().slerp(Quaternion(a.normalized(), a.length()), laid))
	_put("blade_" + s, b)
## his eyelids, degrees. up: the upper one comes down from under his brow (0 wide open, 8 at ease, 62 nearly asleep); low: the lower one lifts (26 = a smiling cheek); roll: both lean (a question)
func lids(up: float, low := 0.0, roll := 0.0) -> void:
	var r := Basis(Vector3.BACK, deg_to_rad(-roll)); _put("lid_u", r * Basis(Vector3.RIGHT, deg_to_rad(-up))); _put("lid_l", r * Basis(Vector3.RIGHT, deg_to_rad(low)))
## what he feels, told by eyelids and wings together (Gary 26 Dec 12:43Z: "We are also using the wings as means to emote"): eyelids (up, low, roll), left wing, right wing (up, back, bend), where the eye looks (left, up). Same numbers as tools/atlas/lop_pose.py
const MOODS := {"ease": [Vector3(8, 4, 0), Vector3.ZERO, Vector3.ZERO], "curious": [Vector3(12, 4, 0), Vector3(10, 0, 0), Vector3(70, -8, 8)], "happy": [Vector3(22, 26, 0), Vector3(52, 4, -30), Vector3(52, 4, -30)],
	"sad": [Vector3(36, 4, 0), Vector3(12, -12, -20), Vector3(12, -12, -20), Vector2(0, -9)], "alarmed": [Vector3.ZERO, Vector3(72, -8, 24), Vector3(72, -8, 24)], "sleepy": [Vector3(66, 4, 0), Vector3(0, 14, 0), Vector3(0, 44, 0), Vector2(0, -6)]}
func mood(m: String, k := 1.0) -> void:
	var q: Array = MOODS[m]; lids(q[0].x * k, q[0].y * k, q[0].z * k); blade("l", q[1].x * k, q[1].y * k, q[1].z * k); blade("r", q[2].x * k, q[2].y * k, q[2].z * k)
	var e: Vector2 = q[3] if q.size() > 3 else Vector2.ZERO; turn("eye", Basis(Vector3.UP, deg_to_rad(e.x * k)) * Basis(Vector3.RIGHT, deg_to_rad(e.y * k)))
## the eye in its socket, a prop round its axis (local z)
func turn(n: String, b: Basis) -> void: _put(n, b)

func arms(t: float, left := {}, right := {}) -> void:
	var a := ease_(t, 0.0, 0.50); var b := ease_(t, 0.28, 0.84); var c := ease_(t, 0.52, 0.94); var d := ease_(t, 0.72, 1.0); folded = t <= 0.0
	for e in [["l", -1.0, left], ["r", 1.0, right]]:
		var s: String = e[0]; var q: float = e[1]; var p := READY.duplicate(); p.merge(e[2], true)
		if node.has("fore_" + s): node["fore_" + s].visible = not folded
		_put("arm_" + s, Basis(Vector3.RIGHT, deg_to_rad(-(DEEP * a + (p.swing - DEEP) * c))))
		_put("fore_" + s, Basis(Vector3.RIGHT, deg_to_rad(-p.fold * b)) * Basis(Vector3.UP, deg_to_rad(q * p.yaw * d)))
		if node.has("ram_" + s):      # the push rod: its eye sits on the forearm's knuckle, off the pin; the ram looks at it
			var o: Vector3 = rest["ram_" + s].origin; var from: Vector3 = rest["rod_" + s].origin; var pin: Vector3 = rest["fore_" + s].origin; var to := pin + Basis(Vector3.RIGHT, deg_to_rad(-p.fold * b)) * (from - pin)
			var turn_ := Basis(Vector3.RIGHT, atan2(to.y - o.y, o.z - to.z) - atan2(from.y - o.y, o.z - from.z)); _put("ram_" + s, turn_); _put("rod_" + s, turn_, to - from)
		_put("tele_" + s, Basis(), Vector3(0, 0, p.reach * d))
		_put("wrist_" + s, Basis(Vector3.RIGHT, deg_to_rad(p.nod * d)) * Basis(Vector3.BACK, deg_to_rad(-p.turn * d)))
		for k in 3:
			var g := TAU / 4.0 + k * TAU / 3.0; var ax := Vector3(0, 0, 1).cross(Vector3(cos(g) * q, sin(g), 0))
			_put("finger_%s_%d" % [s, k], Basis(ax, deg_to_rad(p.open * d))); _put("tip_%s_%d" % [s, k], Basis(ax, deg_to_rad(-0.9 * p.open * d)))
