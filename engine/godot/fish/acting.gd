## Fish acting 0.1.0 (faces thread, 23 Dec 2026; ported from the acting layer v10 of 9 Nov 2026, plans/handover/fish_acting_v10.tar.gz: its moods, acts and numbers): what a fish feels and why,
## played on the whole animal over the way it swims. Moods last and mix by weight, eased by a spring; acts are done once and end. Every act has a reason: nothing here happens by itself.
##   show(head, i, reason, strength, toward)  something happened to fish i: food, strike, her, rival, fright, rest, effort, ask, clean. false = it is still busy with the last thing
##   calm(i)                            let go of it, gently
## Subtle on purpose (style A over real behaviour): STYLE 0 = as measured on real fish, 1 = a touch more in fins, covers and roll. It never touches speed or the limits of the anatomy.
## A calm fish costs nothing: only fish that feel something are stepped. head_motion.gd asks for face, eyes and fins; body() is for whoever moves the fish.
extends RefCounted

enum { JAW, THROAT, COVER, BREATH, SCULL, SIDE, SPINY, SOFT, BELLY, TAIL, YAW, PITCH, ROLL, BEAT, STROKE, SPEED, EYE_X, EYE_Y, ROAM, LOOKS, BEND, STAND, CORNER, N }
# jaw, throat, cover: share of the species' own reach. breath: x its rate. scull: x how hard the side fins row, side: how far they stand out (-1 clapped shut). spiny, soft, belly, tail: folded
# (0 = as built, 1 = flat, below 0 raised). yaw toward the thing, pitch (+ nose up), roll: deg. beat, stroke: x the tail's rate and swing, speed: x. eye: where the eyes tend (toward the nose, up),
# roam: x how far they wander, looks: x how often they jump. bend: the whole body curved toward the thing, as a turn curves it (1 = a tight turn, minus = away). stand: how far the
# eye and the soft skin round it stand out of the head (1 = as far as they go, -1 = sunk in). ESTIMATE: frogs, rays and mudskippers draw their eyes in; how far a bony fish does is not measured. Lids and brows went 28 Dec (Gary: "Maybe we should not have eyelids at all")
# corner: the mouth's corners (1 = up, -1 = down), a hint: no living fish does it, a drawn one tells its mood by it (24 Dec). A warning pulls them down: up, it was a smile
const CALM := {JAW: 0.0, THROAT: 0.0, COVER: 0.0, BREATH: 1.0, SCULL: 1.0, SIDE: 0.0, SPINY: 0.5, SOFT: 0.5, BELLY: 0.5, TAIL: 0.2, YAW: 0.0, PITCH: 0.0, ROLL: 0.0, BEAT: 1.0, STROKE: 1.0, SPEED: 1.0, EYE_X: 0.1, EYE_Y: 0.0, ROAM: 1.0, LOOKS: 1.0, BEND: 0.0, STAND: 0.0, CORNER: 0.0}
const MOODS := {
	"curious": {BREATH: 1.15, SCULL: 2.0, SIDE: 0.35, SPINY: 0.1, SOFT: 0.1, BELLY: 0.3, TAIL: 0.0, YAW: 10.0, PITCH: 3.0, BEAT: 0.5, STROKE: 0.55, SPEED: 0.25, EYE_X: 0.45, EYE_Y: -0.1, ROAM: 0.6, LOOKS: 1.9, STAND: 0.5, CORNER: 0.55},
	"wary": {BREATH: 1.8, SCULL: 0.5, SIDE: -0.7, SPINY: 0.05, SOFT: 0.05, BELLY: 0.2, TAIL: 0.4, BEAT: 1.15, STROKE: 0.8, SPEED: 1.1, EYE_X: -0.1, ROAM: 1.25, LOOKS: 3.5, STAND: 0.9, CORNER: -0.5},
	"threat": {JAW: 0.28, COVER: 0.85, BREATH: 1.5, SCULL: 0.7, SIDE: 0.9, SPINY: -0.15, SOFT: -0.15, BELLY: -0.15, TAIL: 0.0, PITCH: 4.0, BEAT: 0.45, STROKE: 0.9, SPEED: 0.08, EYE_X: 0.7, EYE_Y: -0.05, ROAM: 0.2, LOOKS: 0.6, STAND: 0.6, CORNER: -0.85},
	"content": {BREATH: 0.85, SIDE: 0.3, SPINY: 0.2, SOFT: 0.2, BELLY: 0.2, TAIL: 0.0, BEAT: 0.75, STROKE: 0.85, SPEED: 0.65, EYE_X: 0.15, ROAM: 0.8, LOOKS: 0.7, STAND: -0.1, CORNER: 0.8},
	"sleepy": {JAW: 0.1, BREATH: 0.65, SCULL: 0.9, SIDE: 0.0, SPINY: 1.0, SOFT: 1.0, BELLY: 1.0, TAIL: 0.5, PITCH: -10.0, BEAT: 0.2, STROKE: 0.3, SPEED: 0.04, EYE_X: -0.1, EYE_Y: -0.8, ROAM: 0.5, LOOKS: 0.5, STAND: -0.8, CORNER: 0.15},
}
# acts: channel -> [(seconds, how much)], laid over the mood
const ACTS := {
	"inspect": {YAW: [[0, 0], [0.3, 0], [0.8, 24], [1.5, 20], [2.0, 23], [2.7, 0]], ROLL: [[0, 0], [0.4, 0], [0.95, 24], [2.0, 24], [2.7, 0]], SPINY: [[0, 0], [0.15, 0], [0.4, -0.5], [2.0, -0.4], [2.7, 0]], BELLY: [[0, 0], [0.3, 0], [0.6, -0.4], [2.0, -0.3], [2.7, 0]],
		BEND: [[0, 0], [0.25, 0], [0.6, 1.5], [1.1, 0.35], [2.0, 0.35], [2.35, -0.6], [2.8, 0]], BEAT: [[0, 0], [0.3, -0.4], [0.5, 0.5], [1.0, 0]], COVER: [[0, 0], [1.1, 0], [1.35, 0.3], [1.8, 0]]},      # the eye first, then one side brought to bear: the body curves into the turn and out of it again
	"look_back": {YAW: [[0, 0], [0.22, -10], [0.7, -10], [0.95, 0]], COVER: [[0, 0], [0.2, 0.15], [0.95, 0]], SPINY: [[0, 0], [0.15, -0.25], [0.95, 0]], EYE_X: [[0, 0], [0.08, -0.6], [0.7, -0.6], [0.95, 0]]},
	"notice": {SPINY: [[0, 0], [0.25, -0.35], [0.75, 0]], BELLY: [[0, 0], [0.3, -0.15], [0.75, 0]], TAIL: [[0, 0], [0.22, -0.25], [0.7, 0]]},
	"cough": {JAW: [[0, 0], [0.06, 0.55], [0.16, 0.2], [0.3, 0]], COVER: [[0, 0], [0.06, 0], [0.14, 0.8], [0.32, 0]], THROAT: [[0, 0], [0.06, 1], [0.16, 0], [0.4, 0]]},
	"flick": {ROLL: [[0, 0], [0.13, -2], [0.46, 12], [1.03, -2.5], [1.43, 0]], BEAT: [[0, 0], [0.13, 0], [0.17, 1], [0.63, 1], [0.73, -0.85], [1.53, -0.85], [1.73, 0]], SIDE: [[0, 0], [0.13, 0], [0.23, -0.8], [0.63, -0.6], [1.23, 0.7], [1.73, 0]], SPINY: [[0, 0], [0.23, 0.6], [0.63, 0.6], [1.13, -0.4], [1.73, 0]]},
	"bolt": {SPINY: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], SOFT: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], BELLY: [[0, 0], [0.07, 1.0], [0.8, 1.0], [1.3, 0]], TAIL: [[0, 0], [0.07, 0.4], [0.3, -0.4], [0.9, 0]], SIDE: [[0, 0], [0.07, -1], [1.0, -1], [1.3, 0]],
		YAW: [[0, 0], [0.1, -26], [0.22, 10], [0.5, 0]], BEND: [[0, 0], [0.1, -2.4], [0.24, 1.6], [0.4, -0.6], [0.6, 0]], JAW: [[0, 0], [0.08, 0.5], [0.3, 0.1], [0.6, 0]], BEAT: [[0, 0], [0.1, 0], [0.14, 1.4], [0.7, 0.6], [1.3, 0]], STROKE: [[0, 0], [0.1, 0], [0.14, 0.6], [1.3, 0]]},      # everything clapped shut, the body coils away from it (a C), then the tail kicks it straight (the dash itself is the school's)
	"snap": {JAW: [[0, -0.2], [0.7, -0.2], [0.82, 0.75], [0.92, -0.28], [1.07, 0.75], [1.17, -0.28], [1.32, 0.8], [1.42, -0.28], [2.3, -0.2], [2.42, 0.75], [2.52, -0.28], [2.67, 0.8], [2.77, -0.28], [3.1, 0]],
		PITCH: [[0, 0], [0.76, 0], [0.92, 9], [1.02, 2], [1.17, 9], [1.27, 2], [1.42, 10], [1.7, 0], [2.36, 0], [2.52, 9], [2.62, 2], [2.77, 10], [3.05, 0]], SPEED: [[0, 0], [0.45, 0], [0.65, 3.5], [1.1, 0], [2.05, 0], [2.25, 3.5], [2.7, 0]], BEAT: [[0, 0], [0.45, 0], [0.6, 1.8], [1.1, 0], [2.05, 0], [2.2, 1.8], [2.7, 0]],
		BEND: [[0, 0], [0.4, 0.5], [0.6, 0], [1.4, 0.1], [1.8, 0.5], [2.1, 0.1], [2.8, 0.1], [3.3, 0]], ROLL: [[0, 0], [0.5, 8], [2.9, 8], [3.4, 0]]},      # clownfish and other damsels warn in short charges and clack the jaws: they open, the head lifts and the jaws slam shut (Parmentier 2007). No shaking of the head: that is how the weaker one gives in (Colleye & Parmentier 2012). Seen from above an open mouth is a grin, so the head stays up
	"quiver": {YAW: [[0, 0], [0.1, 5], [0.2, -5], [0.3, 6], [0.4, -6], [0.5, 6], [0.6, -6], [0.7, 6], [0.8, -5], [0.9, 4], [1.0, -3], [1.2, 0]], BEND: [[0, 0], [0.15, -0.5], [0.25, 0.5], [0.35, -0.6], [0.45, 0.6], [0.55, -0.6], [0.65, 0.6], [0.75, -0.6], [0.85, 0.5], [0.95, -0.4], [1.2, 0]], ROLL: [[0, 0], [0.3, -18], [1.1, -18], [1.8, 0]], SPINY: [[0, 0], [0.2, 0.9], [1.4, 0.9], [1.9, 0]], SOFT: [[0, 0], [0.2, 0.9], [1.4, 0.9], [1.9, 0]]},      # the weaker one gives in: a shiver from the head back, belly turned to the other, fins down (Colleye & Parmentier 2012)
	"settle": {JAW: [[0, 0], [0.9, 0], [1.4, 0.45], [1.9, 0.35], [2.5, 0]], COVER: [[0, 0], [1.2, 0], [1.8, 0.75], [2.4, 0.5], [3.1, 0]], THROAT: [[0, 0], [0.9, 0], [1.6, 0.9], [2.6, 0]], SIDE: [[0, 0], [0.9, 0], [1.6, 0.5], [2.8, 0]]},      # one long breath out as it lets go
	"offer": {ROLL: [[0, 0], [0.5, 0], [1.4, 8], [2.6, 8], [3.6, 0]], PITCH: [[0, 0], [0.4, 0], [1.3, 6], [2.6, 5], [3.6, 0]], COVER: [[0, 0], [0.3, 0.0], [0.9, 0.3], [1.3, 0.05], [1.8, 0.3], [3.0, 0]], SPINY: [[0, 0], [0.5, -0.6], [2.4, -0.5], [3.4, 0]], BELLY: [[0, 0], [0.6, -0.4], [2.4, -0.3], [3.4, 0]], BEND: [[0, 0], [0.6, 0.0], [1.5, 0.5], [2.6, 0.4], [3.6, 0]]},      # a guest leans in and lifts its chin and covers to what cleans it
	"shake": {YAW: [[0, 0], [0.12, 9], [0.3, -9], [0.48, 8], [0.66, -7], [0.84, 4], [1.05, 0]], ROLL: [[0, 0], [0.12, 4], [0.3, -4], [0.48, 4], [0.66, -3], [1.05, 0]], SPINY: [[0, 0], [0.2, -0.5], [0.8, -0.5], [1.05, 0]]},      # a grouper asking an eel along shakes itself
}
# (stare false: its eyes are not on anything) why -> the mood it brings (and for how long: the last thing seen fades), the act, the clip of the export (mouth, throat, covers) and how far that goes
const REASONS := {
	"food": {"mood": "curious", "hold": 1.6, "bite": 0.55}, "strike": {"mood": "curious", "hold": 0.8, "bite": 1.0}, "her": {"mood": "curious", "hold": 4.0, "act": "inspect"},
	"rival": {"mood": "threat", "hold": 4.0, "clip": "threat", "act": "snap"}, "fright": {"mood": "wary", "hold": 5.0, "clip": "startle", "act": "bolt", "after": "look_back"}, "yield": {"mood": "wary", "hold": 2.5, "weight": 0.7, "act": "quiver", "face": {STAND: -0.7, EYE_Y: -0.45}}, "rest": {"mood": "sleepy", "hold": 12.0, "act": "settle", "stare": false},
	"effort": {"mood": "wary", "hold": 4.0, "weight": 0.5, "act": "cough", "stare": false, "face": {STAND: -0.5}}, "ask": {"mood": "curious", "hold": 2.5, "act": "shake"}, "clean": {"mood": "content", "hold": 3.0, "open": Vector2(0.8, 0.7), "stare": false, "face": {SCULL: 0.6}},
	"tended": {"mood": "content", "hold": 7.0, "open": Vector2(0.85, 0.8), "stare": false, "act": "offer", "face": {SCULL: 0.6}},      # its cleaner has just begun at a new place
}
const OPENS := Vector2(3.0, 6.0)      # DEFAULT, ESTIMATE (1/s): a mouth and covers held open for a cleaner open on a spring this quick, and shut on the second: half open in .6 s, open in a good second and a half (Gary, 28 Dec: "Open slower", on 7 a second; before that: whole in one picture, and shut in one if let go early)
const OPENS_OUT := 0.7    # DEFAULT, ESTIMATE (s): the mouth begins to shut this long before the feeling goes, so its contentment still shows on a mouth that is shut. (Under what is left when a cleaner's guest is asked again: clean.gd every 2.2 s, for 3)
const STYLE := 0.6        # DEFAULT: between a real fish (0) and a drawn one (1)
const PUSHED := [COVER, SIDE, SPINY, SOFT, BELLY, TAIL, ROLL]      # what style pushes: never speed, never the mouth's limits
const MOST := 12          # DEFAULT: no more fish of a school than this feel something at a time (a look at each costs; the eye follows two or three)
const SWAY := Vector3(3.0, 3.5, 6.5)      # DEFAULT (deg yaw, pitch, roll): how far a fish that hangs still rocks to and fro as its side fins row, one and then the other
const SWAY_HZ := 0.55     # DEFAULT: ... this often, faster when it rows harder
const EASE := 8.0         # DEFAULT (1/s): how fast a mood comes over a fish
## The face moves as one, but not all at once (24 Dec, "have animation in mind"): the eye leads, the skin it sits in follows, the mouth and throat answer and the gill covers settle last.
## Per channel: the wait before it stirs (s), how fast it goes then (1/s). It all leaves together, at LEAVE of that speed: a feeling fades, it is not switched off.
const FACE := {EYE_X: Vector2(0.0, 14.0), EYE_Y: Vector2(0.0, 14.0), STAND: Vector2(0.06, 9.0), CORNER: Vector2(0.13, 7.0), JAW: Vector2(0.16, 7.0), THROAT: Vector2(0.20, 6.0), COVER: Vector2(0.24, 5.5)}
const LEAVE := 0.55
const FRIGHT_WAIT := 0.25 # DEFAULT: ... x the waits when it is startled: the whole face at once, nearly

var _x := {}              # fish -> its channels now
var _v := {}              # ... and how fast they move
var _is := {}             # ... and with the act over them, as ch() is asked for them two dozen times a frame (worked out when time runs or something new is felt)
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
	_on[i] = {"mood": r.mood, "w": s * float(r.get("weight", 1.0)), "left": float(r.hold), "act": r.get("act", ""), "row": o.get("row", 0.0), "t": 0.0, "far": s, "side": signf(toward.z) if toward.z != 0.0 else 1.0, "toward": toward if r.get("stare", true) else Vector3.ZERO, "open": r.get("open", Vector2.ZERO) * s, "held": o.get("held", Vector2.ZERO), "held_v": o.get("held_v", Vector2.ZERO), "after": r.get("after", "")}
	var to := _rest(); var m: Dictionary = MOODS[r.mood]
	for c in m: to[c] = lerpf(to[c], to[c] + (float(m[c]) - to[c]) * (1.0 + 0.15 * STYLE if c in PUSHED else 1.0), _on[i].w)
	var f: Dictionary = r.get("face", {})
	for c in f: to[c] = lerpf(CALM[c], f[c], s)      # (what this reason does to the eyes, in place of the mood's)
	_on[i].to = to; _on[i].was = o.get("to", _calm) if o.get("left", 0.0) > 0.0 else _calm; _on[i].age = 0.0; _on[i].wait = FRIGHT_WAIT if reason == "fright" else 1.0; _is[i] = _with_act(_on[i], _x[i]); head.glance_soon(i, 0.03); return true      # (the eyes go with the mood, not when the next glance happens to be due)

func calm(i: int) -> void:
	if _on.has(i): _on[i].left = 0.0; _on[i].after = ""

static var _calm := _rest()
static var _fine := _fineness()      # how near counts as calm again: angles are ten times coarser
static func _fineness() -> PackedFloat32Array:
	var a := PackedFloat32Array(); a.resize(N); a.fill(1.0)
	for c in [YAW, PITCH, ROLL]: a[c] = 0.1
	return a

static var _wait := _timing(0, 0.0)
static var _pace := _timing(1, EASE)
static func _timing(k: int, other: float) -> PackedFloat32Array:
	var a := PackedFloat32Array(); a.resize(N); a.fill(other)
	for c in FACE: a[c] = FACE[c][k]
	return a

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
	if _on.is_empty(): return
	var calm_ := _calm; var fine := _fine; var wait := _wait; var pace := _pace
	for i in _on.keys():
		var o: Dictionary = _on[i]; o.left -= dt; o.row = fposmod(o.row + TAU * SWAY_HZ * ch(i, SCULL) * dt, 2.0 * TAU); var x: PackedFloat32Array = _x[i]; var v: PackedFloat32Array = _v[i]; var off := 0.0
		if o.toward != Vector3.ZERO and o.left > 0.0: head.look(i, o.toward)
		var stay: bool = o.left > 0.0; o.age += dt
		var goal: PackedFloat32Array = o.to if stay else calm_; var was: PackedFloat32Array = o.was if stay else calm_; var age: float = o.age; var late: float = o.wait; var ease := 1.0 if stay else LEAVE
		for c in N:
			var to := goal[c] if age >= wait[c] * late else was[c]; var w := pace[c] * ease
			var u := (v[c] + w * w * dt * (to - x[c])) / (1.0 + 2.0 * w * dt + w * w * dt * dt); v[c] = u; x[c] += u * dt
		if not stay: for c in N: off = maxf(off, absf(x[c] - calm_[c]) * fine[c])      # (is it calm again?)
		var op2: Vector2 = o.open if o.left > OPENS_OUT else Vector2.ZERO; var w2 := OPENS.x if op2.x > o.held.x else OPENS.y; var u2: Vector2 = (o.held_v + w2 * w2 * dt * (op2 - o.held)) / (1.0 + 2.0 * w2 * dt + w2 * w2 * dt * dt); o.held_v = u2; o.held += u2 * dt; off = maxf(off, maxf(o.held.x, o.held.y))
		_x[i] = x; _v[i] = v
		if o.act != "":
			o.t += dt
			if o.t >= seconds(o.act): o.act = ""; o.t = 0.0
		elif o.after != "" and o.left < 3.2: o.act = o.after; o.after = ""; o.t = 0.0      # (once it has slowed)
		if o.left <= 0.0 and o.act == "" and off < 0.01: _on.erase(i); _x.erase(i); _v.erase(i); _is.erase(i)
		else: _is[i] = _with_act(o, x)

## Channel c of fish i now: its mood with the act over it. Toward the thing: yaw and roll are turned to its side by body().
func ch(i: int, c: int) -> float:
	return _is[i][c] if _is.has(i) else float(CALM[c])

static func _with_act(o: Dictionary, x: PackedFloat32Array) -> PackedFloat64Array:
	var y := PackedFloat64Array(); y.resize(N)
	for c in N: y[c] = x[c]
	if o.act != "":
		var acts: Dictionary = ACTS[o.act]
		for c in acts: y[c] += at_(acts[c], o.t) * o.far
	return y

## Where this feeling sends the eyes: at once, they lead the face (head_motion moves them there).
func eyes(i: int) -> Vector2:
	var to: PackedFloat32Array = _on[i].to if _on[i].left > 0.0 else _calm; return Vector2(to[EYE_X], to[EYE_Y])

## Its face over what head_motion gives (jaw, throat, covers, skull). A mouth or cover already further open stays so.
func face(i: int, d: Color) -> Color:
	if not _on.has(i): return d
	var op: Vector2 = _on[i].held
	return Color(clampf(maxf(d.r, maxf(ch(i, JAW), op.x)), 0, 1), clampf(maxf(d.g, maxf(ch(i, THROAT), 0.7 * op.x)), 0, 1), clampf(maxf(d.b, maxf(ch(i, COVER), op.y)), 0, 1), d.a)

## How far fish i holds its gill covers open on purpose (an `open` of its moment), 0 .. 1.
func asks_cover(i: int) -> float: return clampf(_on[i].held.y, 0.0, 1.0) if _on.has(i) else 0.0

## Back (spiny, soft), belly and tail fins, for head.unpaired; only asked of a fish that feels something.
func fins(i: int) -> Color: return Color(ch(i, SPINY), ch(i, SOFT), ch(i, BELLY), ch(i, TAIL))

## How its body turns away from its path (deg: yaw, pitch, roll) ...
func body(i: int) -> Vector3:
	if not _on.has(i): return Vector3.ZERO
	var s: float = _on[i].side; var a: float = _on[i].row; var k := clampf(1.0 - ch(i, SPEED), 0.0, 1.0) * minf(ch(i, SCULL), 1.5)
	return Vector3(clampf(ch(i, YAW), -30, 30) * s + SWAY.x * k * sin(a), ch(i, PITCH) + SWAY.y * k * sin(0.5 * a), ch(i, ROLL) * s + SWAY.z * k * cos(a))
## ... how it curves (added to the bend of its turn) ...
func bend(i: int) -> float: return ch(i, BEND) * _on[i].side if _on.has(i) else 0.0
## ... and how it swims (x speed, x the tail's rate, x its swing).
func swims(i: int) -> Vector3: return Vector3(ch(i, SPEED), maxf(ch(i, BEAT), 0.0), maxf(ch(i, STROKE), 0.0))
func stroke(i: int) -> float: return maxf(ch(i, STROKE), 0.0)
func feeling() -> Array: return _on.keys()
