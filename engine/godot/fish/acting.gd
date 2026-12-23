## Fish acting 0.1.0 (faces thread, 23 Dec 2026; ported from the acting layer v10 of 9 Nov 2026, plans/handover/fish_acting_v10.tar.gz: its moods, acts and numbers): what a fish feels and why,
## played on the whole animal over the way it swims. Moods last and mix by weight, eased by a spring; acts are done once and end. Every act has a reason: nothing here happens by itself.
##   show(head, i, reason, strength, toward)  something happened to fish i: food, strike, her, rival, fright, rest, effort, ask, clean. false = it is still busy with the last thing
##   calm(i)                            let go of it, gently
## Subtle on purpose (style A over real behaviour): STYLE 0 = as measured on real fish, 1 = a touch more in fins, covers and roll. It never touches speed or the limits of the anatomy.
## A calm fish costs nothing: only fish that feel something are stepped. head_motion.gd asks for face, eyes and fins; body() is for whoever moves the fish.
extends RefCounted

enum { JAW, THROAT, COVER, BREATH, SCULL, SIDE, SPINY, SOFT, BELLY, TAIL, YAW, PITCH, ROLL, BEAT, STROKE, SPEED, EYE_X, EYE_Y, ROAM, LOOKS, N }
# jaw, throat, cover: share of the species' own reach. breath: x its rate. scull: x how hard the side fins row, side: how far they stand out (-1 clapped shut). spiny, soft, belly, tail: folded
# (0 = as built, 1 = flat, below 0 raised). yaw toward the thing, pitch (+ nose up), roll: deg. beat, stroke: x the tail's rate and swing, speed: x. eye: where the eyes tend (toward the nose, up),
# roam: x how far they wander, looks: x how often they jump
const CALM := {JAW: 0.0, THROAT: 0.0, COVER: 0.0, BREATH: 1.0, SCULL: 1.0, SIDE: 0.0, SPINY: 0.5, SOFT: 0.5, BELLY: 0.5, TAIL: 0.2, YAW: 0.0, PITCH: 0.0, ROLL: 0.0, BEAT: 1.0, STROKE: 1.0, SPEED: 1.0, EYE_X: 0.1, EYE_Y: 0.0, ROAM: 1.0, LOOKS: 1.0}
const MOODS := {
	"curious": {BREATH: 1.15, SCULL: 2.0, SIDE: 0.35, SPINY: 0.1, SOFT: 0.1, BELLY: 0.3, TAIL: 0.0, YAW: 10.0, PITCH: 3.0, BEAT: 0.5, STROKE: 0.55, SPEED: 0.25, EYE_X: 0.45, EYE_Y: -0.1, ROAM: 0.6, LOOKS: 1.9},
	"wary": {BREATH: 1.8, SCULL: 0.5, SIDE: -0.7, SPINY: 0.05, SOFT: 0.05, BELLY: 0.2, TAIL: 0.4, BEAT: 1.15, STROKE: 0.8, SPEED: 1.1, EYE_X: -0.1, ROAM: 1.25, LOOKS: 3.5},
	"threat": {JAW: 0.28, COVER: 0.85, BREATH: 1.5, SCULL: 0.7, SIDE: 0.9, SPINY: -0.15, SOFT: -0.15, BELLY: -0.15, TAIL: 0.0, PITCH: -8.0, BEAT: 0.45, STROKE: 0.9, SPEED: 0.08, EYE_X: 0.7, EYE_Y: -0.05, ROAM: 0.2, LOOKS: 0.6},
	"content": {BREATH: 0.85, SIDE: 0.3, SPINY: 0.2, SOFT: 0.2, BELLY: 0.2, TAIL: 0.0, BEAT: 0.75, STROKE: 0.85, SPEED: 0.65, EYE_X: 0.15, ROAM: 0.8, LOOKS: 0.7},
	"sleepy": {JAW: 0.1, BREATH: 0.65, SCULL: 0.7, SIDE: -0.3, SPINY: 1.0, SOFT: 1.0, BELLY: 1.0, TAIL: 0.5, PITCH: -6.0, BEAT: 0.2, STROKE: 0.3, SPEED: 0.04, EYE_X: 0.0, EYE_Y: -0.55, ROAM: 0.35, LOOKS: 0.35},
}
# acts: channel -> [(seconds, how much)], laid over the mood
const ACTS := {
	"inspect": {YAW: [[0, 0], [0.45, 22], [1.6, 22], [2.2, 0]], ROLL: [[0, 0], [0.5, 24], [1.6, 24], [2.2, 0]], SPINY: [[0, 0], [0.4, -0.4], [1.6, -0.4], [2.2, 0]]},      # one eye brought to bear
	"look_back": {YAW: [[0, 0], [0.22, -10], [0.7, -10], [0.95, 0]], COVER: [[0, 0], [0.2, 0.15], [0.95, 0]], SPINY: [[0, 0], [0.15, -0.25], [0.95, 0]], EYE_X: [[0, 0], [0.08, -0.6], [0.7, -0.6], [0.95, 0]]},
	"notice": {SPINY: [[0, 0], [0.25, -0.35], [0.75, 0]], BELLY: [[0, 0], [0.3, -0.15], [0.75, 0]], TAIL: [[0, 0], [0.22, -0.25], [0.7, 0]]},
	"cough": {JAW: [[0, 0], [0.06, 0.55], [0.16, 0.2], [0.3, 0]], COVER: [[0, 0], [0.06, 0], [0.14, 0.8], [0.32, 0]], THROAT: [[0, 0], [0.06, 1], [0.16, 0], [0.4, 0]]},
	"flick": {ROLL: [[0, 0], [0.13, -2], [0.46, 12], [1.03, -2.5], [1.43, 0]], BEAT: [[0, 0], [0.13, 0], [0.17, 1], [0.63, 1], [0.73, -0.85], [1.53, -0.85], [1.73, 0]], SIDE: [[0, 0], [0.13, 0], [0.23, -0.8], [0.63, -0.6], [1.23, 0.7], [1.73, 0]], SPINY: [[0, 0], [0.23, 0.6], [0.63, 0.6], [1.13, -0.4], [1.73, 0]]},
	"bolt": {SPINY: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], SOFT: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], BELLY: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], TAIL: [[0, 0], [0.07, 0.4], [0.3, -0.4], [0.9, 0]], SIDE: [[0, 0], [0.07, -1], [1.0, -1], [1.3, 0]],
		YAW: [[0, 0], [0.08, -22], [0.2, 6], [0.5, 0]], BEAT: [[0, 0], [0.1, 0], [0.14, 1.4], [0.7, 0.6], [1.3, 0]], STROKE: [[0, 0], [0.1, 0], [0.14, 0.6], [1.3, 0]]},      # everything clapped shut, the head thrown away from it (the start itself is the school's)
	"snap": {JAW: [[0, 0], [0.9, 0], [1.02, 0.5], [1.1, 0], [1.25, 0.5], [1.33, 0], [1.48, 0.55], [1.56, 0], [2.4, 0], [2.52, 0.5], [2.6, 0], [2.75, 0.5], [2.83, 0], [3.0, 0]],
		YAW: [[0, 0], [0.9, 0], [1.02, 7], [1.15, -7], [1.3, 7], [1.45, -7], [1.65, 0], [2.4, 0], [2.52, 6], [2.67, -6], [2.85, 0]], PITCH: [[0, 0], [0.9, 0], [1.1, -4], [1.6, -4], [1.9, 0]]},      # clownfish and other damsels warn by clacking the jaws shut, in short bursts, the head jerking with it
	"shake": {YAW: [[0, 0], [0.12, 9], [0.3, -9], [0.48, 8], [0.66, -7], [0.84, 4], [1.05, 0]], ROLL: [[0, 0], [0.12, 4], [0.3, -4], [0.48, 4], [0.66, -3], [1.05, 0]], SPINY: [[0, 0], [0.2, -0.5], [0.8, -0.5], [1.05, 0]]},      # a grouper asking an eel along shakes itself
}
# why -> the mood it brings (and for how long: the last thing seen fades), the act, the clip of the export (mouth, throat, covers) and how far that goes
const REASONS := {
	"food": {"mood": "curious", "hold": 1.6, "bite": 0.55}, "strike": {"mood": "curious", "hold": 0.8, "bite": 1.0}, "her": {"mood": "curious", "hold": 4.0, "act": "inspect"},
	"rival": {"mood": "threat", "hold": 4.0, "clip": "threat", "act": "snap"}, "fright": {"mood": "wary", "hold": 5.0, "clip": "startle", "act": "bolt", "after": "look_back"}, "rest": {"mood": "sleepy", "hold": 12.0},
	"effort": {"mood": "wary", "hold": 4.0, "weight": 0.5, "act": "cough"}, "ask": {"mood": "curious", "hold": 2.5, "act": "shake"}, "clean": {"mood": "content", "hold": 3.0, "open": Vector2(0.55, 0.7)},
}
const STYLE := 0.6        # DEFAULT: between a real fish (0) and a drawn one (1)
const PUSHED := [COVER, SIDE, SPINY, SOFT, BELLY, TAIL, ROLL]      # what style pushes: never speed, never the mouth's limits
const MOST := 12          # DEFAULT: no more fish of a school than this feel something at a time (a look at each costs; the eye follows two or three)
const EASE := 8.0         # DEFAULT (1/s): how fast a mood comes over a fish

var _x := {}              # fish -> its channels now
var _v := {}              # ... and how fast they move
var _on := {}             # fish -> {mood, w, left, act, t, side, toward, open, after}

func feels(i: int) -> String: return _on[i].mood if _on.has(i) else ""
func doing(i: int) -> String: return _on[i].act if _on.has(i) else ""

## Something happened to fish i. strength 0 .. 1; toward: where, in its own frame (x ahead, y up, z its side).
func show(head, i: int, reason: String, strength := 1.0, toward := Vector3.ZERO) -> bool:
	var r: Dictionary = REASONS[reason]; var s := clampf(strength, 0.0, 1.0); var o: Dictionary = _on.get(i, {})
	if o.is_empty() and _on.size() >= MOST: return false
	if reason != "fright" and not o.is_empty() and (o.act != "" or (o.mood != r.mood and o.left > 0.0)):
		return false
	if reason != "fright" and head.doing(i) != "" and (r.has("clip") or r.has("bite")): return false
	if r.has("clip") and not head.play(i, r.clip, s) and reason != "fright": return false
	if r.has("bite"): head.bite(i, r.bite * lerpf(0.6, 1.0, s))
	if o.is_empty(): var z := PackedFloat32Array(); z.resize(N); _x[i] = _rest(); _v[i] = z
	_on[i] = {"mood": r.mood, "w": s * float(r.get("weight", 1.0)), "left": float(r.hold), "act": r.get("act", ""), "t": 0.0, "far": s, "side": signf(toward.z) if toward.z != 0.0 else 1.0, "toward": toward, "open": r.get("open", Vector2.ZERO) * s, "after": r.get("after", "")}
	return true

func calm(i: int) -> void:
	if _on.has(i): _on[i].left = 0.0; _on[i].after = ""

static func _rest() -> PackedFloat32Array:
	var a := PackedFloat32Array(); a.resize(N)
	for c in N: a[c] = CALM[c]
	return a

static func at_(k: Array, t: float) -> float:
	if t <= k[0][0]: return k[0][1]
	for j in k.size() - 1:
		if t < k[j + 1][0]: return lerpf(k[j][1], k[j + 1][1], smoothstep(0.0, 1.0, (t - k[j][0]) / (k[j + 1][0] - k[j][0])))
	return k[-1][1]

static func seconds(act: String) -> float:
	var m := 0.0
	for c in ACTS[act]: m = maxf(m, ACTS[act][c][-1][0])
	return m

## Time runs for the fish that feel something.
func step(head, dt: float) -> void:
	for i in _on.keys():
		var o: Dictionary = _on[i]; o.left -= dt; var x: PackedFloat32Array = _x[i]; var v: PackedFloat32Array = _v[i]; var m: Dictionary = MOODS[o.mood] if o.left > 0.0 else {}; var off := 0.0
		if o.toward != Vector3.ZERO and o.left > 0.0: head.look(i, o.toward)
		for c in N:
			var to: float = CALM[c]
			if m.has(c): to = lerpf(to, float(CALM[c]) + (float(m[c]) - float(CALM[c])) * (1.0 + 0.15 * STYLE if c in PUSHED else 1.0), o.w)
			var a := EASE * EASE * (to - x[c]) - 2.0 * EASE * v[c]; v[c] += a * dt; x[c] += v[c] * dt; off = maxf(off, absf(x[c] - float(CALM[c])) / (10.0 if c in [YAW, PITCH, ROLL] else 1.0))
		_x[i] = x; _v[i] = v
		if o.act != "":
			o.t += dt
			if o.t >= seconds(o.act): o.act = ""; o.t = 0.0
		elif o.after != "" and o.left < 3.2: o.act = o.after; o.after = ""; o.t = 0.0      # (once it has slowed)
		if o.left <= 0.0 and o.act == "" and off < 0.01: _on.erase(i); _x.erase(i); _v.erase(i)

## Channel c of fish i now: its mood with the act over it. Toward the thing: yaw and roll are turned to its side by body().
func ch(i: int, c: int) -> float:
	if not _on.has(i): return CALM[c]
	var o: Dictionary = _on[i]; var y: float = _x[i][c]
	if o.act != "" and ACTS[o.act].has(c): y += at_(ACTS[o.act][c], o.t) * o.far
	return y

## Its face over what head_motion gives (jaw, throat, covers, skull). A mouth or cover already further open stays so.
func face(i: int, d: Color) -> Color:
	if not _on.has(i): return d
	var k := smoothstep(0.0, 0.4, _on[i].left) if _on[i].open != Vector2.ZERO else 0.0; var op: Vector2 = _on[i].open * k
	return Color(clampf(maxf(d.r, maxf(ch(i, JAW), op.x)), 0, 1), clampf(maxf(d.g, maxf(ch(i, THROAT), 0.7 * op.x)), 0, 1), clampf(maxf(d.b, maxf(ch(i, COVER), op.y)), 0, 1), d.a)

## Back (spiny, soft), belly and tail fins, for head.unpaired; only asked of a fish that feels something.
func fins(i: int) -> Color: return Color(ch(i, SPINY), ch(i, SOFT), ch(i, BELLY), ch(i, TAIL))

## How its body turns away from its path (deg: yaw, pitch, roll) ...
func body(i: int) -> Vector3:
	if not _on.has(i): return Vector3.ZERO
	var s: float = _on[i].side; return Vector3(clampf(ch(i, YAW), -30, 30) * s, ch(i, PITCH), ch(i, ROLL) * s)
## ... and how it swims (x speed, x the tail's rate, x its swing).
func swims(i: int) -> Vector3: return Vector3(ch(i, SPEED), maxf(ch(i, BEAT), 0.0), maxf(ch(i, STROKE), 0.0))
func feeling() -> Array: return _on.keys()
